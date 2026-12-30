-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Notices: a line any script can put in somebody's phone, kept until they read it, whether or not they are here.
--
--     call("xel_phone", "notify", source or citizenid, { title = "Garage", text = "Your car is ready", app = "garage",
--         action = { plate = "ABC 123" } })
--     on("xel_phone:action", function(source, app, action) ... end) -- they opened it

local Store = Phone.store
local RULES = Config.notices

table.insert(Phone.tables, [[CREATE TABLE IF NOT EXISTS xel_phone_notices(id TEXT PRIMARY KEY, citizenid TEXT NOT NULL, app TEXT NOT NULL,
	title TEXT NOT NULL, body TEXT, action TEXT, at BIGINT NOT NULL)]])
table.insert(Phone.tables, "CREATE INDEX IF NOT EXISTS xel_phone_notices_who ON xel_phone_notices(citizenid, at)")

local draws = {} -- player number -> true: their game shows what comes by itself
net.on("xel_phone:draws", function(source, on_)
	draws[source] = on_ == true or nil
end)
-- The conversation they have before their eyes, as their game says: it only spares them words about what they see come.
local reading = {} -- player number -> digits
net.on("xel_phone:reading", function(source, number)
	reading[source] = if type(number) == "string" and #number <= 40 then number:gsub("%D", "") else nil
end)
function Phone.reads(player, number: string): boolean
	return player.source ~= nil and reading[player.source] == number:gsub("%D", "")
end
on("player_left", function(p)
	draws[p.id], reading[p.id] = nil, nil
end)
XEL.on("playerUnloaded", function(_, _, source)
	if source then
		reading[source] = nil
	end
end)

function Phone.toast(player, text: string, kind: string?)
	if RULES.toast and player.source and not draws[player.source] then
		player:notify(text, kind or "info", 6000)
	end
end

local function shown(row)
	local action = nil
	if row.action then
		local ok, value = pcall(json.decode, row.action)
		action = if ok then value else nil
	end
	return { id = row.id, app = row.app, title = row.title, text = row.body, action = action, at = tonumber(row.at) }
end

-- Waits.
local function store(citizenid: string, app: string, title: string, text: string?, action: string?)
	local live = XEL.getPlayerByCitizenId(citizenid)
	if not live and not XEL.getCharacter(citizenid) then
		return
	end
	local row = { id = Phone.id(), citizenid = citizenid, app = app, title = title, body = text, action = action, at = Phone.stamp() }
	local kept = Store.together({
		{
			"INSERT INTO xel_phone_notices(id, citizenid, app, title, body, action, at) VALUES(?, ?, ?, ?, ?, ?, ?)",
			{ row.id, citizenid, app, title, Store.maybe(text), Store.maybe(action), row.at },
		},
		-- What players do on the network has its own room: nobody's likes push out a script's notice, or one of the staff.
		if app == "social"
			then Store.last("xel_phone_notices", "citizenid = ? AND app = 'social'", { citizenid }, RULES.network, true)
			else Store.last("xel_phone_notices", "citizenid = ? AND app <> 'social'", { citizenid }, RULES.max),
	})
	live = kept and XEL.getPlayerByCitizenId(citizenid)
	local line = live and Phone.look(live)
	if line and line.item and not line.off and live:isStillHere() then
		Phone.push(live, "notice", shown(row))
		Phone.changed(live, "notices")
		Phone.toast(live, if text then `{title}: {text}` else title)
	end
end

-- Answers at once: whether it is well formed. It is written a moment later.
function Phone.notify(who: any, notice: any): (boolean, string?)
	if not Phone.ready then
		return false, "not_ready"
	elseif type(notice) ~= "table" then
		return false, "invalid"
	end
	local citizenid = who
	if type(who) == "number" then
		local player = XEL.getPlayer(who)
		if not player then
			return false, "offline"
		end
		citizenid = player.citizenid
	end
	if type(citizenid) ~= "string" or #citizenid > 40 or not citizenid:match("^[%w_%-]+$") then
		return false, "invalid"
	end
	local title, why = Phone.text(notice.title, RULES.title)
	if not title or title == "" then
		return false, why or "empty"
	end
	local text
	text, why = Phone.text(notice.text, RULES.text)
	if not text then
		return false, why
	end
	local app = if notice.app == nil then "" else notice.app
	if type(app) ~= "string" or #app > 40 or not app:match("^[%w_%-]*$") then
		return false, "invalid"
	end
	local action
	if notice.action ~= nil then
		local ok, encoded = pcall(json.encode, notice.action)
		if not ok or #encoded > 500 then
			return false, "invalid"
		end
		action = encoded
	end
	XEL.thread(store, citizenid, app, title, if text ~= "" then text else nil, action)
	return true
end

if type(provide) == "function" then
	provide("notify", Phone.notify)
end
-- The same for a platform without calls between resources. Only scripts of the server can say it.
on("xel_phone:notify", function(who, notice)
	Phone.notify(who, notice)
end)

Phone.answer("notices.list", {}, function(player)
	local rows, why = Store.all("SELECT * FROM xel_phone_notices WHERE citizenid = ? ORDER BY at DESC LIMIT 200", { player.citizenid })
	if not rows then
		return nil, why
	end
	for i, row in rows do
		rows[i] = shown(row)
	end
	return rows
end)

-- Waits. Notices of the staff were first kept among the network's, which push each other out.
function Phone.oldNotices()
	Store.run("UPDATE xel_phone_notices SET app = 'staff' WHERE app = 'social' AND title = ?", { Phone.say("removedTitle") })
end

-- One, some, or all of them. A screen that doesn't show them all names those it shows.
Phone.answer("notices.read", {}, function(player, _, id)
	local done
	if type(id) == "table" then
		local marks, values = {}, { player.citizenid }
		if #id == 0 or #id > 200 then
			return nil, "invalid"
		end
		for i = 1, #id do
			if not Phone.isId(id[i]) then
				return nil, "invalid"
			end
			marks[i], values[i + 1] = "?", id[i]
		end
		done = Store.run(`DELETE FROM xel_phone_notices WHERE citizenid = ? AND id IN ({table.concat(marks, ", ")})`, values)
	elseif id == "all" then
		done = Store.run("DELETE FROM xel_phone_notices WHERE citizenid = ?", { player.citizenid })
	elseif Phone.isId(id) then
		done = Store.run("DELETE FROM xel_phone_notices WHERE citizenid = ? AND id = ?", { player.citizenid, id })
	else
		return nil, "invalid"
	end
	Phone.changed(player, "notices")
	return if done then true else nil, if done then nil else "database"
end)

Phone.answer("notices.open", {}, function(player, _, id)
	local opened, why
	-- One at a time: opened twice at once, the script hears of it once.
	local free = Phone.isId(id) and XEL.once("open:" .. id, function()
		local row
		row, why = Store.one("SELECT * FROM xel_phone_notices WHERE citizenid = ? AND id = ?", { player.citizenid, id })
		if row and Store.run("DELETE FROM xel_phone_notices WHERE id = ?", { id }) then
			opened = shown(row)
		end
	end)
	if not free or not opened then
		return nil, why or "not_found"
	end
	Phone.changed(player, "notices")
	if player.source then
		emit("xel_phone:action", player.source, opened.app, opened.action)
	end
	return { app = opened.app, action = opened.action }
end)
