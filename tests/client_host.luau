-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- A stand-in for what the platform gives a client resource: only what the core
-- uses, with the same shapes (platform build 192), a clock we turn by hand, and a
-- record of everything asked of it.

local clock = 0
local timers, timer_id = {}, 0
local handlers, net_handlers, routes = {}, {}, {}
HOST = { sent = {}, page = {}, calls = {}, keys = {}, actions = {}, focus = false, typed = "", pos = { x = 0, y = 0, z = 0 }, notices = {} }

CLIENT = true
resource = "xel_core"
function now() return clock end
local real_print = print
function print(...) table.insert(HOST.notices, "print: " .. tostring((...))) end
HOST.print = real_print

local function add(list, name, fn)
	list[name] = list[name] or {}
	table.insert(list[name], fn)
end
function on(name, fn) add(handlers, name, fn) end
function emit(name, ...)
	for _, fn in handlers[name] or {} do fn(...) end
end
net = {
	on = function(name, fn) add(net_handlers, name, fn) end,
	emit = function(name, ...) table.insert(HOST.sent, { name = name, args = table.pack(...) }) end,
}
function set_timeout(ms, fn)
	timer_id += 1
	timers[timer_id] = { at = clock + ms / 1000, fn = fn }
	return timer_id
end
function set_interval(ms, fn)
	timer_id += 1
	timers[timer_id] = { at = clock + ms / 1000, every = ms / 1000, fn = fn }
	return timer_id
end
function clear_timer(id) timers[id] = nil end
HOST.commands, HOST.executed = {}, {}
function register_command(name, fn, options) HOST.commands[name] = { name = name, fn = fn, help = options.help, usage = options.usage, details = options.details or {} } end
function execute(line) table.insert(HOST.executed, line) end
function commands()
	local list = {}
	for _, c in HOST.commands do table.insert(list, c) end
	return list
end

function me() return { id = 7, name = "Ann" } end
function player(id) return id == 7 and { id = 7, name = "Ann", pos = HOST.pos, heading = HOST.heading or 0 } or nil end
function roster_session() return { mode = HOST.story and "story" or "free" } end
function IsTitleOverlayOpen() return HOST.map_open == true end

ui = {
	notify = function(text) table.insert(HOST.notices, text) end,
	show = function(_, _, rows) HOST.panel = rows return true end,
	hide = function() HOST.panel = nil end,
}
input = {
	capture = function(v) HOST.captured = v end,
	text = function(v) HOST.typing = v end,
	typed = function() local t = HOST.typed HOST.typed = "" return t end,
	pressed = function(k) return HOST.keys[k] == true end,
	down = function(k) return HOST.held_keys ~= nil and HOST.held_keys[k] == true end,
	pad_pressed = function(k) return HOST.pad == k end,
	action_pressed = function(k) return HOST.actions[k] == true end,
	overlay_busy = function() return HOST.busy == true end,
}
teleport = { to = function(x, y, z) HOST.pos = { x = x, y = y, z = z } HOST.moving = clock + 2 end, busy = function() return clock < (HOST.moving or 0) end }
skin = { set = function(h) HOST.skin = string.rep("0", 16 - #h) .. h end, current = function() return HOST.skin end }
health = {
	hold = function(v) HOST.held = v return true end,
	set = function(n) HOST.health = n return n end,
	revive = function(x) HOST.revived = x or true return true end,
}
anim = {
	play = function(dict, clip, how) HOST.anim = { dict = dict, clip = clip, how = how } return true end,
	stop = function() HOST.anim = nil return true end,
	playing = function() return HOST.anim ~= nil end,
}
-- What the platform has after build 192; the text cases run without it.
if not NO_PAGE then
	HOST.blocked, HOST.hidden, HOST.marker, HOST.removed, HOST.people_asked = {}, {}, {}, {}, 0
	input.hide_pad = function(button, v) HOST.hidden[button] = v or nil end
	-- As the platform does, each claim apart: that of client/passers.luau has its own cases.
	input.block = function(control, v, claim) if claim ~= "passers" then HOST.blocked[control] = v or nil end end
	marker = {
		set = function(id, spot) assert(spot.x and spot.y and spot.z) HOST.marker[id] = spot return true end,
		clear = function(id) HOST.marker[id] = nil return true end,
	}
	peds = { place = function(list)
		if clock - (HOST.people_at or -9) < 1 then return false, "changed less than a second ago" end
		HOST.people_at, HOST.people, HOST.people_asked = clock, list, HOST.people_asked + 1
		HOST.acts = {}
		return true
	end }
	HOST.acts = {}
	-- After build 196 (ACTS): what a placed person does, and who the player aims at. Some scripts tell builds apart by it.
	if ACTS then
		peds.act = function(index, act)
			assert(act == "hands_up" or act == "cower" or act == "stand", "a bad act")
			if not HOST.people or not HOST.people[index] then return false, "nobody" end
			HOST.acts[index] = act
			return true
		end
		peds.aimed = function() return HOST.aimed end
		HOST.passers = {} -- the game's own people: {model, x, y, z, heading, dead}
		peds.near = function(radius, at)
			assert(radius > 0 and radius <= 50 and at.x and at.y and at.z)
			local list = {}
			for _, p in HOST.passers do
				if vector.magnitude(vector.create(p.x - at.x, p.y - at.y, p.z - at.z)) <= radius then table.insert(list, p) end
			end
			return list
		end
	end
	HOST.street = 40
	-- HOST.car: the vehicle they sit in, {model, body, lights (the driver's only), locked}.
	-- `engine`: what was asked of it, in HOST.engine; true while HOST.wheel (at the wheel).
	car = { engine = function(v) table.insert(HOST.engine, tostring(v)) return HOST.wheel end, clear_street = function(radius, at)
		assert(radius >= 1 and radius <= 100 and at.x and at.y and at.z)
		local n = math.min(HOST.street, 32)
		HOST.street -= n
		return n
	end,
		model = function() return HOST.car and HOST.car.model end,
		health = function() return HOST.car and { body = HOST.car.body or 1, parts = 0 } end,
		fuel = function() return HOST.car and HOST.car.fuel end,
		lights = function() return HOST.car and HOST.car.lights end,
		key_locked = function() if HOST.car then return HOST.car.locked == true end return nil end,
	}
	HOST.provided = {}
	function provide(name, fn) HOST.provided[name] = fn end
	weapon = { remove = function(hash)
		if HOST.in_car then return false, "in car" end
		table.insert(HOST.removed, hash)
		return true
	end }
end
-- `marks_max`: a build that takes fewer (20 before build 195) raises on a longer list.
map = { marks = function(list)
	if HOST.marks_max and #list > HOST.marks_max then error("at most 20 race marks") end
	HOST.marks = list
	return true
end }

if not NO_PAGE then
	function SendNUIMessage(m) table.insert(HOST.page, m) return true end
	function RegisterNUICallback(name, fn) routes[name] = fn end
	function SetNuiFocus(a, b) HOST.focus, HOST.keyboard = a or b, a return true end
	function SetNuiFocusKeepInput() return true end
	function IsNuiFocused() return HOST.focus end
	function SetNuiPersistent() HOST.persistent = true return true end
end

-- What the test does to it ------------------------------------------------

function HOST.server(name, ...)
	for _, fn in net_handlers[name] or {} do fn(...) end
end
function HOST.route(name, data)
	local reply
	assert(routes[name], "no route " .. name)(data, function(v) reply = v end)
	return reply
end
HOST.engine, HOST.wheel, HOST.left, HOST.leaves = {}, false, 0, true
seat = { put = function() return true end, leave = function() HOST.left += 1 return HOST.leaves end }
function HOST.frame() emit("tick") end
function HOST.press(key) HOST.keys[key] = true HOST.frame() HOST.keys[key] = nil end
function HOST.action(id) HOST.actions[id] = true HOST.frame() HOST.actions[id] = nil end
-- Time passes, in steps, as the platform runs timers.
function HOST.wait(seconds)
	local till = clock + seconds
	while clock < till do
		clock += 0.05
		for id, t in table.clone(timers) do
			if timers[id] and t.at <= clock then
				if t.every then t.at = clock + t.every else timers[id] = nil end
				t.fn()
			end
		end
		HOST.frame()
	end
end
function HOST.last(name)
	for i = #HOST.sent, 1, -1 do
		if HOST.sent[i].name == name then return HOST.sent[i].args end
	end
end
function HOST.count(name)
	local n = 0
	for _, s in HOST.sent do n += s.name == name and 1 or 0 end
	return n
end
function HOST.shown(action)
	for i = #HOST.page, 1, -1 do
		if HOST.page[i].action == action then return HOST.page[i] end
	end
end
