-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Our page on the screen of the game's own cash machines (Config.screen). The game does the rest: its key at the machine,
-- its walk up to it, its camera on the screen and the hand. While its camera is that close, our page covers what it shows.

local able = type(SendNUIMessage) == "function" and type(SetNuiFocus) == "function"
	and type(atm) == "table" and type(atm.near) == "function"
	and type(camera) == "table" and type(camera.get) == "function"
if not Config.screen or not able then
	return
end

local CLOSE = 0.6 -- metres, on the ground, between the camera and the machine: 0.33 on its screen, 2.5 behind the player
local STILL = 0.02 -- metres the camera may move between two looks, once it is there
local ready = false -- the page runs
local open = nil -- the machine whose screen is ours, {x, y, z}
local focused = false
local before = nil -- where the camera was at the last look
local left = false -- they chose to leave: the keys are the game's until its camera is gone
local lost = 0 -- how often the keys were lost at this machine
local again = 0 -- not asked before then, after the server said no

local function focus(on_: boolean)
	if focused ~= on_ then
		focused = on_
		SetNuiFocus(on_, on_)
	end
end

local function shut()
	if open then
		open, left = nil, false
		focus(false)
		SendNUIMessage({ close = true })
	end
end

local function show(machine)
	open = { x = machine.x, y = machine.y, z = machine.z }
	local mine = open
	SendNUIMessage({ wait = true })
	focus(true)
	XEL.callback("screen", mine, function(state)
		if open ~= mine then
			return
		elseif type(state) ~= "table" then
			again = now() + 5
			return shut() -- the game's own, then
		end
		state.away = type(atm.leave) ~= "function"
		SendNUIMessage({ open = state })
	end)
end

-- The machine the game's camera is on, standing still.
local function on_screen()
	local c = camera.get()
	local was = before
	before = c
	if not c or not was then
		return nil
	end
	local ok, a = pcall(atm.near, 2)
	if not ok or type(a) ~= "table" or not tonumber(a.x) then
		return nil
	end
	if math.sqrt((a.x - c.x) ^ 2 + (a.y - c.y) ^ 2) > CLOSE then
		return nil
	end
	-- The one that follows them comes as close when a wall pushes it, and so does the one that wanders about someone idle.
	-- Both look at the player; on the screen the player is behind it, and the machine before it.
	local turn = math.rad(tonumber(c.heading) or 0)
	local function before(at): number
		return -math.sin(turn) * (at.x - c.x) + math.cos(turn) * (at.y - c.y)
	end
	local self = me()
	local mine = self and player(self.id)
	if not mine or not mine.pos or before(mine.pos) > 0 or before(a) < 0 then
		return nil
	end
	if not open and math.abs(c.x - was.x) + math.abs(c.y - was.y) + math.abs(c.z - was.z) > STILL then
		return nil -- on its way there
	end
	return a
end

set_interval(150, function()
	if not ready or not XEL.isLoaded() then
		return shut()
	end
	local a = on_screen()
	if a and not open then
		if now() >= again and lost < 3 then
			show(a)
		end
	elseif not a then
		lost = 0
		shut()
	end
end)

-- What the page asks the server, with the machine they are at.
local ASK = { move = "screenMove", find = "screenFind", send = "screenSend", history = "screenHistory" }
for name, callback in ASK do
	RegisterNUICallback(name, function(d, cb)
		cb({ ok = true })
		local mine = open
		if not mine or type(d) ~= "table" then
			return
		end
		XEL.callback(callback, mine, d.a, d.b, function(answer)
			if open == mine then
				SendNUIMessage({ answer = type(answer) == "table" and answer or {}, to = name })
			end
		end)
	end)
end

RegisterNUICallback("ready", function(_, cb)
	cb({ ok = true })
	ready = true
	shut() -- a page made again while it was open knows nothing: it is filled at the next look
end)

-- The keys lost to another page or given back by the platform: the page is filled anew, a few times at most.
set_interval(700, function()
	if not focused or left or type(IsNuiFocused) ~= "function" or IsNuiFocused() then
		return
	elseif type(input) == "table" and type(input.overlay_busy) == "function" and input.overlay_busy() then
		return
	end
	lost += 1
	shut()
end)

-- Out of the machine: by the game itself where the platform can, else with the game's key, which it shows beside the screen.
RegisterNUICallback("leave", function(_, cb)
	cb({ ok = true })
	left = true
	focus(false)
	if type(atm.leave) == "function" then
		pcall(atm.leave)
	end
end)

-- A controller: the game doesn't get its buttons meanwhile.
local PAD = { "a", "b", "up", "down", "left", "right" }
on("tick", function()
	if focused and type(input) == "table" and type(input.pad_pressed) == "function" then
		for _, name in PAD do
			if input.pad_pressed(name) then
				SendNUIMessage({ pad = name })
			end
		end
	end
end)
local kept = false
set_interval(100, function()
	if kept ~= focused and type(input) == "table" and type(input.hide_pad) == "function" then
		kept = focused
		for _, name in PAD do
			pcall(input.hide_pad, name, kept)
		end
	end
end)

XEL.on("playerUnloaded", shut)
on("resource_stopping", function()
	focus(false)
end)
XEL.onStart(function()
	shut() -- the server half started again: what was asked of it is gone
	SendNUIMessage({ close = true }) -- makes the page
end)
