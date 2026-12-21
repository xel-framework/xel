-- What the dev menu knows: who has what switched on, the errors since it started, which scripts run, and the tests they
-- offer. The menu itself is in menu.luau, the tryouts in tryouts.luau.

Dev = {}

local record = player -- the platform's player(id): elsewhere `player` is a character
Dev.record = record

function Dev.say(key: string, values): string
	local own = Config.text[XEL.language(Config.locale)] or Config.text.en
	local text = own[key] or Config.text.en[key] or key
	return (text:gsub("{(%w+)}", values or {}))
end
local say = Dev.say

-- Asked again before everything that does something: a group can change while the menu is open.
function Dev.may(p): boolean
	return p ~= nil and p.source ~= nil and XEL.getPlayer(p.source) == p and p:can(Config.permission)
end

-- The beginning of a text, never in the middle of a letter.
function Dev.cut(text: any, most: number): string
	text = tostring(text)
	local stop = utf8.offset(text, most + 1)
	return stop and text:sub(1, stop - 1) .. "…" or text
end

function Dev.clock(at: number?): string
	return os.date("%H:%M", at or os.time())
end

-- Who did what, for the server's window.
function Dev.log(p, what: string)
	print(`{p.fullname} (#{p.source or 0}): {what}`)
end

Dev.began = os.time()

---------------------------------------------------------------------------
-- What each has switched on: kept, so that it is the same after joining again
---------------------------------------------------------------------------

local kept = store.get("dev")
if type(kept) ~= "table" then
	kept = {}
end
for _, part in { "people", "scripts", "clips" } do
	kept[part] = type(kept[part]) == "table" and kept[part] or {}
end
local function keep()
	pcall(store.set, "dev", kept)
end
Dev.clips = kept.clips -- {{dict, clip, once, ms, thing}}
Dev.keep = keep

local SWITCHES = { panel = true, watch = true, errors = true }

function Dev.switched(p, what: string): boolean
	local mine = kept.people[p.citizenid]
	return mine ~= nil and mine[what] == true
end

local function tell_game(p)
	if p.source then
		net.emit(p.source, "xel_dev:panel", Dev.may(p) and Dev.switched(p, "panel"))
	end
end

function Dev.switch(p, what: string)
	if not SWITCHES[what] then
		return
	end
	local mine = kept.people[p.citizenid] or {}
	mine[what] = not mine[what] or nil
	kept.people[p.citizenid] = if next(mine) then mine else nil
	keep()
	tell_game(p)
end

XEL.on("playerLoaded", tell_game)
net.on("xel_dev:hello", function(source)
	local p = XEL.getPlayer(source)
	if p then
		tell_game(p)
	end
end)

-- A line on the screen of everyone who has that switched on.
local function feed(what: string, kind: string, text: string)
	for _, p in XEL.getPlayers() do
		if Dev.switched(p, what) and Dev.may(p) then
			net.emit(p.source, "xel_dev:feed", kind, Dev.cut(text, 160))
		end
	end
end

---------------------------------------------------------------------------
-- Errors
---------------------------------------------------------------------------

local MOST = 60
local errors, same = {}, {} -- the latest last; what it is known by -> the error

local function add_error(side: string, name: any, text: any)
	if type(name) ~= "string" or type(text) ~= "string" or #name > 64 or text == "" then
		return
	end
	text = text:sub(1, 700)
	local key = name .. "\n" .. side .. "\n" .. text
	local e = same[key]
	if e then
		e.count += 1
		table.remove(errors, table.find(errors, e))
	else
		e = { name = name, side = side, text = text, count = 1, key = key, first = os.time() }
		same[key] = e
		if #errors >= MOST then
			same[table.remove(errors, 1).key] = nil
		end
	end
	e.last = os.time()
	table.insert(errors, e)
	-- Every frame the same: once in ten seconds is enough on a screen.
	if not e.told or now() - e.told > 10 then
		e.told = now()
		feed("errors", "error", `{name}: {text}`)
	end
end

on("xel:bug:error", function(name, text)
	add_error(say("server"), name, text)
end)
-- From a player's game, so it is only ever shown, and not too much of it.
local sent = {}
net.on("xel:bug:error", function(source, name, text)
	local s = sent[source]
	if not s or now() - s.since > 60 then
		s = { since = now(), count = 0 }
		sent[source] = s
	end
	s.count += 1
	local p = record(source)
	if p and s.count <= 30 and type(name) == "string" and name:match("^[%w_%-]+$") then
		add_error(say("game", { who = p.name }), name, text)
	end
end)

function Dev.errors()
	return errors
end

function Dev.forget(e)
	local i = table.find(errors, e)
	if i then
		table.remove(errors, i)
		same[e.key] = nil
	end
end

local function errors_of(name: string, since: number): number
	local n = 0
	for _, e in errors do
		if e.name == name and e.last >= since then
			n += 1
		end
	end
	return n
end
Dev.errorsOf = errors_of

---------------------------------------------------------------------------
-- What happens, as scripts hear of it
---------------------------------------------------------------------------

local function show(text: string)
	feed("watch", "event", text)
end
XEL.on("moneyChanged", function(p, account, balance, delta, reason)
	show(`{p.fullname}: {account} {delta > 0 and "+" or ""}{delta} = {balance} ({tostring(reason)})`)
end)
XEL.on("jobChanged", function(p, new)
	show(`{p.fullname}: job {new.name} {new.grade.level}, {new.onDuty and "on" or "off"} duty`)
end)
XEL.on("gangChanged", function(p, new)
	show(`{p.fullname}: gang {new.name} {new.grade.level}`)
end)
XEL.on("itemUsed", function(p, item)
	show(`{p.fullname}: used {item.name}`)
end)
XEL.on("placeUsed", function(p, place)
	show(`{p.fullname}: place {place.type} #{place.id}`)
end)
XEL.on("playerDown", function(p, death)
	show(`{p.fullname}: down{type(death) == "table" and death.killer and " by #" .. tostring(death.killer) or ""}`)
end)
XEL.on("playerRevived", function(p)
	show(`{p.fullname}: up again`)
end)
XEL.on("vehicleEntered", function(p, vehicle, drives)
	show(`{p.fullname}: in {vehicle.plate or vehicle.id}{drives and ", driving" or ""}`)
end)
XEL.on("vehicleLeft", function(p, vehicle)
	show(`{p.fullname}: out of {vehicle.plate or vehicle.id}`)
end)
XEL.on("vehicleStored", function(p, vehicle)
	show(`{p.fullname}: stored {vehicle.plate or vehicle.id}`)
end)
XEL.on("weaponBlocked", function(p, _, weapon)
	show(`{p.fullname}: a hit with {tostring(weapon)} was blocked`)
end)
XEL.on("playerLoaded", function(p)
	show(`{p.fullname}: came (#{p.source})`)
end)
XEL.on("playerUnloaded", function(p, reason)
	show(`{p.fullname}: went ({tostring(reason)})`)
end)

---------------------------------------------------------------------------
-- Scripts
---------------------------------------------------------------------------

-- When each XEL script last started, as it says itself. One that was restarted and says nothing is the old one: the platform
-- keeps it running when the new one has a mistake.
local started = {}
on("xel:hello", function(name)
	if type(name) == "string" then
		started[name] = now()
	end
end)
on("xel:dev:here", function(name)
	if type(name) == "string" then
		started[name] = started[name] or 0
	end
end)

-- A call for something nobody provides: why it fails says whether the script runs.
function Dev.runs(name: string): boolean
	local _, why = call(name, "xel_dev_is_it_there")
	return not (type(why) == "string" and why:find("is not running", 1, true))
end

-- All that run now or have run since this menu is used, by name. Nil without xel_dev_list: then only the latter.
function Dev.scripts()
	local list, seen = call("xel_dev_list", "list"), {}
	local new = false
	for _, name in type(list) == "table" and list or {} do
		seen[name] = true
		if not kept.scripts[name] and not name:match("^xel_ground_%d$") then
			kept.scripts[name], new = true, true
		end
	end
	if new then
		keep()
	end
	local out = {}
	for name in kept.scripts do
		table.insert(out, { name = name, runs = seen[name] or Dev.runs(name) })
	end
	table.sort(out, function(a, b)
		return a.name < b.name
	end)
	return out
end

function Dev.goodName(name: any): boolean
	return type(name) == "string" and #name <= 64 and name:match("^[%w_%-]+$") ~= nil
end

-- Waits. "restart", "stop" or "start" one, and how it went: a text and its kind.
function Dev.turn(p, verb: string, name: string): (string, string)
	if not Dev.may(p) or not Dev.goodName(name) then
		return say("badName"), "error"
	end
	Dev.log(p, `{verb} {name}`)
	local since, began = os.time(), now()
	local was_up = Dev.runs(name)
	if verb == "start" then
		execute("refresh") -- a folder that is new is looked for
		execute("ensure " .. name)
	elseif verb == "stop" then
		execute("stop " .. name)
	else
		execute((if was_up then "restart " else "ensure ") .. name)
	end
	XEL.wait(2500) -- what goes wrong as it starts is told within this
	local up = Dev.runs(name)
	if up and not kept.scripts[name] then
		kept.scripts[name] = true
		keep()
	end
	if verb == "stop" then
		return say("down", { name = name }), up and "error" or "success"
	elseif not up then
		return say("notUp", { name = name }), "error"
	elseif was_up and started[name] and started[name] < began then
		return say("stillOld", { name = name }), "error"
	end
	local bad = errors_of(name, since)
	if bad > 0 then
		return say("badAgain", { name = name, n = bad }), "warning"
	end
	return say("okAgain", { name = name }), "success"
end

---------------------------------------------------------------------------
-- Tests that scripts offer (XEL.registerTest)
---------------------------------------------------------------------------

local tests = {} -- script -> {{label, about}}
provide("tests", function(name, list)
	if not Dev.goodName(name) or type(list) ~= "table" then
		return false
	end
	local good = {}
	for i, t in ipairs(list) do
		if i <= 60 and type(t) == "table" and type(t.label) == "string" then
			good[i] = { label = Dev.cut(t.label, 60), about = type(t.about) == "string" and Dev.cut(t.about, 120) or nil }
		end
	end
	tests[name] = good
	return true
end)

function Dev.tests()
	local out = {}
	for name, list in tests do
		if Dev.runs(name) then
			for i, t in list do
				table.insert(out, { script = name, i = i, label = t.label, about = t.about })
			end
		else
			tests[name] = nil
		end
	end
	table.sort(out, function(a, b)
		-- Your own temporary ones first.
		local x, y = a.script == "xel_dev_tests", b.script == "xel_dev_tests"
		if x ~= y then
			return x
		end
		return if a.script == b.script then a.i < b.i else a.script < b.script
	end)
	return out
end

function Dev.run(p, test)
	Dev.log(p, `test "{test.label}" of {test.script}`)
	if call(test.script, "xelTest", p.source, test.i) ~= true then
		p:notify(say("testGone"), "error")
	end
end

on("xel:dev:done", function(_, source, label, ok, why)
	local p = type(source) == "number" and XEL.getPlayer(source)
	if p and Dev.may(p) then
		p:notify(if ok then say("testDone", { name = label }) else say("testFailed", { name = label, why = Dev.cut(why or "?", 200) }),
			if ok then "success" else "error", if ok then 4000 else 12000)
	end
end)
emit("xel:dev:hello") -- every script that has some says so again

---------------------------------------------------------------------------
-- The live panel: what only the server knows, once a second. The rest their own game sees.
---------------------------------------------------------------------------

local lag, last = 0, now()
set_interval(1000, function()
	local t = now()
	lag, last = math.max(0, (t - last - 1) * 1000), t
end)

local places, read_at = {}, -100
local function nearest_places(pos, most: number)
	local list = {}
	for _, place in places do
		table.insert(list, { place = place, d = XEL.distance(place, pos) })
	end
	table.sort(list, function(a, b)
		return a.d < b.d
	end)
	return table.move(list, 1, math.min(#list, most), 1, {})
end

-- Waits.
function Dev.placesNear(pos, most: number)
	places, read_at = XEL.call("place.list") or places, now()
	return nearest_places(pos, most)
end

local weapon_names = nil
local function weapon_name(hash: any): string
	if not weapon_names then
		weapon_names = { [tonumber("5595784f", 16)] = "-" }
		for name, hex in call("xel_core", "weapons") or {} do
			weapon_names[tonumber(hex, 16)] = name
		end
	end
	local n = type(hash) == "string" and tonumber(hash, 16)
	return n and weapon_names[n] or tostring(hash or "?")
end

set_interval(1000, function()
	local who = {}
	for _, p in XEL.getPlayers() do
		if Dev.switched(p, "panel") and Dev.may(p) then
			table.insert(who, p)
		end
	end
	if #who == 0 then
		return
	elseif now() - read_at > 20 then
		read_at = now()
		XEL.thread(function()
			places = XEL.call("place.list") or places
		end)
	end
	for _, p in who do
		local at = record(p.source)
		if at and at.pos then
			local near = nearest_places(at.pos, 1)[1]
			local others = {}
			for _, other in XEL.nearbyPlayers(p.source, 30) do
				table.insert(others, `#{other.source} {other.fullname}`)
			end
			net.emit(p.source, "xel_dev:server", {
				zone = at.zone, ping = at.ping, hand = weapon_name(at.weapon), near = #others > 0 and Dev.cut(table.concat(others, ", "), 60) or nil,
				place = near and `{near.place.type} #{near.place.id}, {math.floor(near.d + 0.5)} m` or nil,
				players = #XEL.getPlayers(), lag = math.floor(lag + 0.5), errors = #errors,
				job = `{p.job.name} {p.job.grade.level}{p.job.onDuty and "" or " (off)"}`,
			})
		end
	end
end)

on("player_left", function(p)
	sent[p.id] = nil
end)
