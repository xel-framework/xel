-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Alerts for the jobs on duty, as a police dispatch: a zone on their map that flashes, and a question each one answers
-- with a key: yes sets their GPS route there and tells the others who goes, no puts it away. One question at a time
-- for each of them: the others wait their turn. Other resources raise one (a robbery's alarm):
--
--   local id = call("xel_jobs", "alert", { x = 1, y = 2, z = 3, place = "Grove St. shop", text = "Alarm: hold-up at
--     Grove St. shop.", label = "Hold-up", icon = "blip_cash_robbery", colour = "red", jobs = { "law" },
--     seconds = 300, radius = 40, key = "robbery:12" })
--
-- Gives the alert's number, or nil and why. The same `key` while it lasts is the same alert, moved and made longer,
-- never asked again. call("xel_jobs", "alertEnd", id or key, seconds?) ends one early, at once or in that many seconds.
-- Whoever is there on duty ends it too, with a command (`clear`).

local say = Jobs.say
local rule = Config.dispatch.alerts

local alerts = {} -- id -> {id, key, jobs, x, y, z, place, text, label, icon, colour, radius, raised, till, going}
local last = 0
-- source -> {current = {id, serial}?, queue = {id}}: what each one is asked, and what waits.
local offers = {}
local serial = 0

local function hears(p, a): boolean
	return p.source ~= nil and p.job ~= nil and p.job.onDuty == true and table.find(a.jobs, p.job.type) ~= nil
end

local function live(id)
	local a = alerts[id]
	return a and a.till > now() and a or nil
end

-- What their map shows: every alert they hear, with what is left of it.
local function send_map(p)
	if not p.source then
		return
	end
	local list = {}
	for _, a in alerts do
		local left = a.till - now()
		if left > 0 and hears(p, a) then
			table.insert(list, {
				id = a.id,
				x = a.x, y = a.y, z = a.z,
				label = a.label,
				icon = a.icon,
				colour = a.colour,
				radius = a.radius,
				seconds = math.ceil(left),
				flash = math.max(0, math.ceil(a.raised + rule.flash - now())),
			})
		end
	end
	table.sort(list, function(x, y)
		return x.id > y.id -- the newest first: past the map's limit, the oldest go
	end)
	net.emit(p.source, "xel_jobs:alerts", list, { ring = rule.ring, blink = rule.blink, build = rule.buildFlash == true })
end

local function send_maps()
	for _, p in XEL.getPlayers() do
		send_map(p)
	end
end

local function keys()
	return string.upper(rule.keys.yes), string.upper(rule.keys.no)
end

local ask_next -- below

-- Their question is over (answered, too late, gone): the next one waiting.
local function done(p)
	local o = offers[p.source]
	if o then
		o.current = nil
	end
	ask_next(p)
end

function ask_next(p)
	local o = p.source and offers[p.source]
	if not o or o.current then
		return
	end
	while #o.queue > 0 do
		local a = live(table.remove(o.queue, 1))
		if a and hears(p, a) and not a.going[p.source] then
			serial += 1
			local mine = serial
			o.current = { id = a.id, serial = mine }
			local yes, no = keys()
			net.emit(p.source, "xel:ui:notify", {
				text = say("alertAsk", { text = a.text, yes = yes, no = no }),
				type = "warning",
				title = say("alertTitle"),
				ms = rule.ask * 1000,
				tag = "xel_jobs:ask", -- the officer's own client takes it off when the question is over
			})
			net.emit(p.source, "xel_jobs:offer", { id = a.id, seconds = rule.ask, yes = rule.keys.yes, no = rule.keys.no })
			set_timeout(rule.ask * 1000, function()
				local still = p.source and offers[p.source]
				if still and still.current and still.current.serial == mine then
					net.emit(p.source, "xel_jobs:offer", false)
					done(p)
				end
			end)
			return
		end
	end
	net.emit(p.source, "xel_jobs:offer", false)
end

-- Asks `p` about alert `a`: now, or after the one they are asked about.
local function offer(p, a)
	local o = offers[p.source]
	if not o then
		o = { queue = {} }
		offers[p.source] = o
	end
	if (o.current and o.current.id == a.id) or table.find(o.queue, a.id) then
		return
	end
	table.insert(o.queue, a.id)
	while #o.queue > math.max(1, rule.queue) do
		table.remove(o.queue, 1)
	end
	ask_next(p)
end

-- Whether `v` is a list of job types.
local function job_list(v): boolean
	if type(v) ~= "table" or #v == 0 then
		return false
	end
	for _, t in v do
		if type(t) ~= "string" then
			return false
		end
	end
	return true
end

local function text(v, most: number): string?
	if type(v) ~= "string" then
		return nil
	end
	local s = XEL.trim((v:gsub("%c", " ")))
	return #s > 0 and s:sub(1, most) or nil
end

-- The alert's number and how many were told, or nil and why.
local function raise(def)
	if type(def) ~= "table" then
		return nil, "the alert must be a table"
	end
	local x, y, z = tonumber(def.x), tonumber(def.y), tonumber(def.z)
	if not (x and y and z) or x ~= x or y ~= y or z ~= z or math.abs(x) > 99999 or math.abs(y) > 99999 or math.abs(z) > 99999 then
		return nil, "x, y and z must be numbers"
	end
	local jobs = def.jobs == nil and { "law" } or def.jobs
	if not job_list(jobs) then
		return nil, "jobs must be a list of job types"
	end
	local place = text(def.place, 80) or say("whereUnknown")
	local key = def.key ~= nil and tostring(def.key):sub(1, 64) or nil
	local seconds = math.clamp(tonumber(def.seconds) or 300, 5, 3600)
	if key then
		for _, a in alerts do
			if a.key == key and a.till > now() then
				-- The same thing again: moved and longer, not a new question.
				a.x, a.y, a.z, a.till = x, y, z, math.max(a.till, now() + seconds)
				send_maps()
				return a.id, 0
			end
		end
	end
	last += 1
	local a = {
		id = last,
		key = key,
		jobs = table.clone(jobs),
		x = x, y = y, z = z,
		place = place,
		text = text(def.text, 200) or place,
		label = text(def.label, 32) or place:sub(1, 32),
		icon = text(def.icon, 64),
		colour = text(def.colour, 16),
		radius = math.clamp(tonumber(def.radius) or rule.radius, 0, 1000),
		raised = now(),
		till = now() + seconds,
		going = {},
	}
	alerts[a.id] = a
	local told = 0
	for _, p in XEL.getPlayers() do
		if hears(p, a) then
			told += 1
			-- The line in the chat can be read again once the notice has gone.
			net.emit(p.source, "chat:add", { kind = "system", text = a.text })
			if rule.ask > 0 then
				offer(p, a)
			else
				p:notify(a.text, "warning", Config.dispatch.ms)
			end
		end
	end
	send_maps()
	return a.id, told
end

local function finish(id)
	if alerts[id] then
		alerts[id] = nil
		send_maps()
		for source, o in offers do
			local p = XEL.getPlayer(source)
			if p and o.current and o.current.id == id then
				net.emit(source, "xel_jobs:offer", false)
				done(p)
			end
		end
	end
end

Jobs.alert = raise

-- Whether an alert is under way within `metres` of there.
function Jobs.alertNear(x: number, y: number, metres: number): boolean
	for _, a in alerts do
		if a.till > now() and math.sqrt((a.x - x) ^ 2 + (a.y - y) ^ 2) <= metres then
			return true
		end
	end
	return false
end

provide("alert", function(def)
	return raise(def)
end)

provide("alertEnd", function(which, seconds)
	local left = tonumber(seconds) or 0
	for id, a in alerts do
		if a.till > now() and (id == which or (a.key ~= nil and a.key == which)) then
			if left > 0 then
				a.till = math.min(a.till, now() + left) -- never longer than it had
				send_maps()
			else
				finish(id)
			end
			return true
		end
	end
	return false
end)

-- "Nothing left to do here": the one on duty who is at an alert's place ends it for everybody it reached.
if rule.clear ~= "" then
	XEL.registerCommand(rule.clear, {
		help = function() return say("helpClear") end,
		playersOnly = true,
	}, function(ctx)
		local p = ctx.player
		local best = nil -- the newest of those they are at
		for _, a in alerts do
			if a.till > now() and hears(p, a) and p:isNear(a, math.max(a.radius, rule.clearReach)) and (not best or a.id > best.id) then
				best = a
			end
		end
		if not best then
			return p:notify(say("clearNone"), "warning")
		end
		local line = say("cleared", { name = p.fullname, place = best.place })
		for _, other in XEL.getPlayers() do
			if hears(other, best) then
				other:notify(line, "success")
				net.emit(other.source, "chat:add", { kind = "system", text = line })
			end
		end
		finish(best.id)
	end)
end

-- Their answer. Only to what they are asked now, and checked again: the alert may be over, they may be off duty.
net.on("xel_jobs:answer", function(source, id, yes)
	local p = XEL.getPlayer(source)
	local o = offers[source]
	if not p or not o or not o.current or o.current.id ~= id or type(yes) ~= "boolean" then
		return
	end
	local a = live(id)
	if not yes then
		p:notify(say("alertNo"), "info", 3000)
	elseif not a or not hears(p, a) then
		p:notify(say("alertGone"), "warning")
	else
		a.going[source] = true
		net.emit(source, "xel_jobs:route", { x = a.x, y = a.y, z = a.z, fail = say("alertNoRoute") })
		p:notify(say("alertGo", { place = a.place }), "success")
		if rule.others then
			local line = say("alertOther", { name = p.fullname, place = a.place })
			for _, other in XEL.getPlayers() do
				if other ~= p and hears(other, a) then
					other:notify(line, "info")
					net.emit(other.source, "chat:add", { kind = "system", text = line })
				end
			end
		end
	end
	done(p)
end)

-- Once a second: alerts that are over. While one flashes, the maps are sent again now and then, for whoever came on
-- duty since.
set_interval(1000, function()
	local gone = false
	for id, a in alerts do
		if a.till <= now() then
			alerts[id] = nil
			gone = true
		end
	end
	if gone then
		send_maps()
	end
end)
set_interval(15000, function()
	if next(alerts) then
		send_maps()
	end
end)

XEL.on("playerLoaded", send_map)
XEL.on("jobChanged", function(p)
	send_map(p)
	-- Off duty, or another job: what they were asked about no longer reaches them.
	local o = offers[p.source]
	if o and o.current then
		local a = live(o.current.id)
		if not a or not hears(p, a) then
			net.emit(p.source, "xel_jobs:offer", false)
			done(p)
		end
	end
end)
XEL.on("playerUnloaded", function(_, _, source)
	if source then
		offers[source] = nil
	end
end)
