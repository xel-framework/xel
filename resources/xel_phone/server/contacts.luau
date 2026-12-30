-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Contacts and blocked numbers of a SIM card, and giving a number to somebody close by.

local Store, say = Phone.store, Phone.say
local RULES = Config.contacts

-- sort: the name as Phone.plain makes it.
table.insert(Phone.tables, [[CREATE TABLE IF NOT EXISTS xel_phone_book(id TEXT PRIMARY KEY, number TEXT NOT NULL, other TEXT NOT NULL,
	name TEXT NOT NULL, sort TEXT NOT NULL, photo TEXT, UNIQUE(number, other))]])
table.insert(Phone.tables, "CREATE INDEX IF NOT EXISTS xel_phone_book_sort ON xel_phone_book(number, sort, other)")
table.insert(Phone.tables, "CREATE INDEX IF NOT EXISTS xel_phone_book_photo ON xel_phone_book(photo) WHERE photo IS NOT NULL")
table.insert(Phone.tables, "CREATE TABLE IF NOT EXISTS xel_phone_blocks(number TEXT NOT NULL, other TEXT NOT NULL, PRIMARY KEY(number, other))")

local function shown(row)
	return { id = row.id, name = row.name, number = row.other, photo = row.photo, blocked = row.blocked ~= nil }
end

-- Waits. What the holder of `number` calls `other`, or nil.
function Phone.nameFor(number: string, other: string): string?
	local row = Store.one("SELECT name FROM xel_phone_book WHERE number = ? AND other = ?", { number, other })
	return row and row.name
end

-- Waits. Whether `number` doesn't want to hear of `other`. When it can't be known, or nobody has the number: yes.
function Phone.blocks(number: string, other: string): boolean
	if not Phone.given(number) then
		return true
	end
	local row, why = Store.one("SELECT other FROM xel_phone_blocks WHERE number = ? AND other = ?", { number, other })
	return row ~= nil or why ~= nil
end

-- Waits. What a card says of a number: {id?, name?, number, photo?, blocked}, or nil and why.
function Phone.person(number: string, other: string)
	local row, why = Store.one(
		[[SELECT n.other, c.id, c.name, c.photo, b.other AS blocked FROM (SELECT ? AS number, ? AS other) n
		LEFT JOIN xel_phone_book c ON c.number = n.number AND c.other = n.other
		LEFT JOIN xel_phone_blocks b ON b.number = n.number AND b.other = n.other]],
		{ number, other }
	)
	if not row then
		return nil, why or "database"
	end
	return shown(row)
end

-- A page of a list of people, in the order of their names: {people, more}. `after`: the number the page before ended with.
local function people(from: string, values, after: string?, start: string)
	local sql = `SELECT p.id, p.name, p.other, p.photo, b.other AS blocked FROM {from} p LEFT JOIN xel_phone_blocks b ON b.number = p.number AND b.other = p.other`
	values = table.clone(values)
	if after then
		sql ..= " WHERE (p.sort, p.other) > (?, ?)"
		table.insert(values, start)
		table.insert(values, after)
	end
	table.insert(values, Store.PAGE + 1)
	local rows, why = Store.all(sql .. " ORDER BY p.sort, p.other LIMIT ?", values)
	if not rows then
		return nil, why
	end
	local out = {}
	out.people, out.more = Store.page(rows, Store.PAGE, shown)
	return out
end

local FIELDS = "SELECT id, number, name, other, photo, sort FROM xel_phone_book WHERE number = ?"

-- Waits. Where a page begins: how the last one of the page before is sorted. A number without a name is sorted by itself.
local function place(number: string, after: string?): (string?, string?)
	if after == nil then
		return ""
	elseif type(after) ~= "string" or #after > 40 or not utf8.len(after) then
		return nil, "invalid"
	end
	local row, why = Store.one("SELECT sort FROM xel_phone_book WHERE number = ? AND other = ?", { number, after })
	return if why then nil elseif row then row.sort else after, why
end

Phone.answer("contacts.list", { sim = "read" }, function(_, line, after)
	local start, why = place(line.number, after)
	if not start then
		return nil, why
	end
	return people(`({FIELDS})`, { line.number }, after, start)
end)

-- What the card says of one number.
Phone.answer("contacts.person", { sim = "read" }, function(_, line, value)
	local other, why = Phone.number(value)
	if not other then
		return nil, why
	end
	return Phone.person(line.number, other)
end)

-- A number without what stands between its digits.
local BARE = "other"
for _, sign in { "-", " ", ".", "(", ")", "+", "/" } do
	BARE = `replace({BARE}, '{sign}', '')`
end

-- People by a part of their name, whatever its accents, or of their number: contacts, and whoever is in a conversation. `exact`: the
-- only one it can mean, as when a message is sent to a name.
Phone.answer("contacts.find", { sim = "read" }, function(_, line, value, after)
	local wanted, why = Phone.text(value, 40)
	if not wanted then
		return nil, why
	elseif wanted == "" then
		return nil, "empty"
	end
	local start
	start, why = place(line.number, after)
	if not start then
		return nil, why
	end
	local plain = Phone.plain(wanted)
	local from, values = FIELDS .. " AND sort LIKE ? ESCAPE '!'", { line.number, "%" .. plain:gsub("[%%_!]", "!%0") .. "%" }
	local digits = if wanted:find("^[%d%s%-%.%(%)%+/]+$") then wanted:gsub("%D", "") else ""
	if digits ~= "" then
		local like = `%{digits}%`
		from = `{FIELDS} AND (sort LIKE ? ESCAPE '!' OR {BARE} LIKE ?) UNION ALL SELECT NULL, t.number, NULL, t.other, NULL, t.other FROM xel_phone_threads t `
			.. `WHERE t.number = ? AND {(BARE:gsub("other", "t.other"))} LIKE ? AND NOT EXISTS (SELECT 1 FROM xel_phone_book c WHERE c.number = t.number AND c.other = t.other)`
		for _, one in { like, line.number, like } do
			table.insert(values, one)
		end
	end
	local out
	out, why = people(`({from})`, values, after, start)
	if not out then
		return nil, why
	elseif after == nil then
		local same = Store.all("SELECT other FROM xel_phone_book WHERE number = ? AND sort = ? LIMIT 2", { line.number, plain }) or {}
		if #same == 1 then
			out.exact = same[1].other
		elseif digits ~= "" then
			out.exact = Phone.number(wanted)
		end
		if not out.exact and #out.people == 1 then
			out.exact = out.people[1].number
		end
	end
	return out
end)

-- The numbers that are blocked, with a name or not: to find them again.
Phone.answer("contacts.blocked", { sim = "read" }, function(_, line, after)
	local _, why = place(line.number, after)
	if why then
		return nil, why
	end
	return people(
		"(SELECT c.id, l.number, c.name, l.other, c.photo, '' AS sort FROM xel_phone_blocks l LEFT JOIN xel_phone_book c ON c.number = l.number AND c.other = l.other WHERE l.number = ?)",
		{ line.number }, after, ""
	)
end)

-- Waits. A new contact, or nil and why.
local function put(number: string, other: string, name: string, photo: string?)
	if Store.one("SELECT id FROM xel_phone_book WHERE number = ? AND other = ?", { number, other }) then
		return nil, "exists"
	end
	local id = Phone.id()
	if not Store.run("INSERT INTO xel_phone_book(id, number, other, name, sort, photo) VALUES(?, ?, ?, ?, ?, ?)", { id, number, other, name, Phone.plain(name), Store.maybe(photo) }) then
		return nil, "database"
	end
	return { id = id, name = name, number = other, photo = photo }
end

-- One at a time on a card: the same one twice at once is said to be there already.
local function add(number: string, other: string, name: string, photo: string?)
	local done, why
	Phone.inTurn("contact:" .. number, function()
		done, why = put(number, other, name, photo)
	end)
	return done, why
end

Phone.answer("contacts.save", { sim = "write", rate = { 20, 30 } }, function(player, line, form)
	if type(form) ~= "table" then
		return nil, "invalid"
	end
	local name, why = Phone.text(form.name, RULES.name)
	if not name then
		return nil, why
	elseif name == "" then
		return nil, "empty"
	end
	local other
	other, why = Phone.number(form.number)
	if not other then
		return nil, why
	elseif other == line.number then
		return nil, "yourself"
	end
	local photo = form.photo
	if photo and not Phone.ownPhoto(player.citizenid, photo) then
		return nil, "not_found"
	end
	local done
	if form.id == nil then
		done, why = add(line.number, other, name, photo or nil)
	else
		local old = Phone.isId(form.id) and Store.one("SELECT * FROM xel_phone_book WHERE id = ? AND number = ?", { form.id, line.number })
		if not old then
			return nil, "not_found"
		elseif old.other ~= other and Store.one("SELECT id FROM xel_phone_book WHERE number = ? AND other = ?", { line.number, other }) then
			return nil, "exists"
		end
		if photo == nil then
			photo = old.photo
		end
		if Store.run("UPDATE xel_phone_book SET other = ?, name = ?, sort = ?, photo = ? WHERE id = ? AND number = ?",
			{ other, name, Phone.plain(name), Store.maybe(photo or nil), old.id, line.number }) then
			done = { id = old.id, name = name, number = other, photo = photo or nil }
			if old.photo and old.photo ~= photo then
				Phone.sweep()
			end
		end
	end
	if done then
		Phone.changed(player, "contacts")
	end
	return done, if done then nil else why or "database"
end)

Phone.answer("contacts.remove", { sim = "write" }, function(player, line, id)
	if not Phone.isId(id) then
		return nil, "invalid"
	elseif not Store.run("DELETE FROM xel_phone_book WHERE id = ? AND number = ?", { id, line.number }) then
		return nil, "database"
	end
	Phone.sweep()
	Phone.changed(player, "contacts")
	return true
end)

Phone.answer("contacts.block", { sim = "write" }, function(player, line, value, on_)
	local other, why = Phone.number(value)
	if not other then
		return nil, why
	elseif other == line.number then
		return nil, "yourself"
	end
	local sql = if on_ == true
		then "INSERT INTO xel_phone_blocks(number, other) VALUES(?, ?) ON CONFLICT(number, other) DO NOTHING"
		else "DELETE FROM xel_phone_blocks WHERE number = ? AND other = ?"
	if not Store.run(sql, { line.number, other }) then
		return nil, "database"
	end
	Phone.changed(player, "contacts")
	return true
end)

---------------------------------------------------------------------------
-- Giving a number to somebody close by
---------------------------------------------------------------------------

local asked = {} -- citizen id -> true: a number is being offered to them
local refusals = {} -- "from>to" -> until when

-- Waits, up to a minute. Whether they kept it. `id`: one of the contacts, or nil for one's own number. `begun` is called
-- once the question is on their screen.
local function share(player, line, to, id, begun): (boolean?, string?)
	local pair = to and `{player.citizenid}>{to.citizenid}`
	if not to or to == player or not to:isStillHere() or not player:isNear(to, RULES.reach) then
		return nil, "too_far"
	elseif asked[to.citizenid] then
		return nil, "busy"
	elseif (refusals[pair] or 0) > now() then
		return nil, "refused"
	elseif not Phone.able(to) then
		return nil, "they_cannot"
	end
	asked[to.citizenid] = true
	local ok, done, why = pcall(function()
		local theirs = Phone.look(to)
		if not theirs or not theirs.item or not theirs.mine then -- on somebody else's card nothing is written
			return nil, "they_cannot"
		end
		local name, number = player.fullname, line.number
		if id ~= nil then
			local row = Phone.isId(id) and Store.one("SELECT * FROM xel_phone_book WHERE id = ? AND number = ?", { id, line.number })
			if not row then
				return nil, "not_found"
			end
			name, number = row.name, row.other
		end
		if number == theirs.number then
			return nil, "exists"
		end
		player:notify(say("shareAsked", { name = to.fullname }))
		if begun then
			begun()
		end
		local yes = to:confirm(say("shareTitle"), say("shareText", { name = player.fullname, contact = name, number = number }))
		if not yes then
			refusals[pair] = now() + RULES.pause
			player:notify(say("shareRefused", { name = to.fullname }), "warning")
			return nil, "refused"
		end
		-- Up to a minute has gone by.
		theirs = Phone.able(to) and Phone.look(to)
		if not theirs or not theirs.item or not theirs.mine then
			return nil, "they_cannot"
		elseif not player:isStillHere() or not player:isNear(to, RULES.reach * 2) then
			return nil, "too_far"
		end
		local contact, no = add(theirs.number, number, name)
		if not contact then
			to:notify(Phone.why(no), "error")
			return nil, no
		end
		to:notify(say("shareSaved", { contact = name }), "success")
		player:notify(say("shareKept", { name = to.fullname }), "success")
		Phone.changed(to, "contacts")
		return true
	end)
	asked[to.citizenid] = nil
	if not ok then
		error(done, 0)
	end
	return done, why
end

set_interval(60000, function()
	for pair, till in refusals do
		if till <= now() then
			refusals[pair] = nil
		end
	end
end)

Phone.answer("contacts.near", { sim = "write" }, function(player)
	local out = {}
	for _, other in XEL.nearbyPlayers(player.source, RULES.reach) do
		table.insert(out, { source = other.source, name = other.fullname })
	end
	return out
end)

-- true: they are being asked. What they say comes later, as `shared`: a game waits 15 seconds for an answer, a person may
-- take longer to give one.
Phone.answer("contacts.share", { sim = "write", rate = { 6, 60 } }, function(player, line, form)
	if type(form) ~= "table" or type(form.to) ~= "number" then
		return nil, "invalid"
	end
	local to = XEL.getPlayer(form.to)
	return XEL.await(function(resolve)
		XEL.thread(function()
			local begun = false
			local kept, why = share(player, line, to, form.contact, function()
				begun = true
				resolve(true)
			end)
			if begun then
				return Phone.push(player, "shared", { to = form.to, kept = kept == true, why = why })
			end
			resolve(nil, why)
		end)
	end)
end)

-- On the game's own list of what one can do with a player.
XEL.registerAction("givenumber", {
	label = function() return say("giveNumber") end,
	icon = "phone",
	everyone = true,
	target = "player",
	reach = RULES.reach,
	order = 70,
}, function(player, to)
	local line, why
	if not Phone.ready then
		why = "not_ready"
	elseif not Phone.able(player) then
		why = "unable"
	elseif not Phone.allow(player.citizenid, "contacts.share", { 6, 60 }) then
		why = "slow_down"
	else
		line, why = Phone.look(player)
		if line and not line.item then
			why = "no_phone"
		elseif line and not line.number then
			why = Phone.whyNoNumber(line)
		elseif line and not line.mine then
			why = "not_yours"
		end
	end
	local done
	if not why then
		done, why = share(player, line, to)
	end
	if not done and why ~= "refused" and player:isStillHere() then
		player:notify(Phone.why(why), "error")
	end
end)
