-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The keys of the game and those of our menus.

-- The game gets no keys while anything here wants them all: a form, a menu that holds
-- the player, someone lying on the ground. The platform knows one wish for the whole
-- resource, so they add up.
local holding = {}
function HoldKeys(why: string, on_: boolean)
	holding[why] = on_ or nil
	input.capture(next(holding) ~= nil)
end

-- The other way: a menu the player walks about with. Only its own keys are kept from the
-- game, and everything else goes on: walking, driving, looking around, talking.
MenuKeys = {}

-- To the game, a keyboard is a controller. Enter is its A, Backspace its B, the arrows its
-- D-pad (up is the phone), so those buttons are hidden from it. `also`: other keys that
-- stand for the same button, as running does. While one is down, the game has its button.
local BUTTONS = {
	{ pad = "up", key = "up", also = {} },
	{ pad = "down", key = "down", also = {} },
	{ pad = "left", key = "left", also = {} },
	{ pad = "right", key = "right", also = { "e" } },
	{ pad = "a", key = "enter", also = { "shift", "space" } },
	{ pad = "b", key = "backspace", also = { "r" } },
}
-- Escape is the button of the game's own menu, which the platform doesn't let anyone hide:
-- what it does is blocked instead. So are the phone (up) and crouching (B): seen in the game
-- to come through with their buttons hidden.
local PAUSE = { "INPUT_FRONTEND_PAUSE", "INPUT_FRONTEND_PAUSE_ALTERNATE", "INPUT_PHONE", "INPUT_DUCK" }

local wishes = {}
local taken, paused, let_go_at = false, false, -10
local screen = false -- a page has the keyboard: the game still hears the controller behind it

-- Without these the game would hear a menu's keys too: menus then hold the player.
function MenuKeys.able(): boolean
	return type(input.block) == "function" and type(input.hide_pad) == "function"
end

-- The key that closed a menu is still down then, and the game would take it as a press of
-- its own: it gets a button back once its key is up. A controller's can't be asked: a moment.
local function still_down(key: string): boolean
	local t = now() - let_go_at
	return t < 0.35 or (t < 2 and input.down(key))
end

local function settle()
	for _, b in BUTTONS do
		local hide = b.hidden == true
		if taken then
			hide = true
			for _, key in b.also do
				hide = hide and not input.down(key)
			end
		elseif hide then
			hide = still_down(b.key)
		end
		if hide ~= (b.hidden == true) then
			b.hidden = hide
			input.hide_pad(b.pad, hide)
		end
	end
	local block = taken or screen or (paused and (still_down("escape") or still_down("backspace")))
	if block ~= paused then
		paused = block
		Body.block("menu", PAUSE, block)
	end
end

function MenuKeys.take(why: string, on_: boolean)
	wishes[why] = on_ or nil
	local want = next(wishes) ~= nil
	if want ~= taken and MenuKeys.able() then
		taken = want
		if not want then
			let_go_at = now()
		end
		settle()
	end
end

function MenuKeys.screen(on_: boolean)
	if on_ ~= screen and MenuKeys.able() then
		screen = on_
		if not on_ then
			let_go_at = now()
		end
		settle()
	end
end

on("tick", function()
	if taken or paused or now() - let_go_at < 3 then
		settle()
	end
end)

-- Escape closes what is open, and the game's pause menu stays away: one place for everything, whoever opened it. The platform says
-- when any resource has the keys or a page with the keyboard. What leaves the player their keys says so itself (`keepEscape`).
-- Never remembered, only looked at: what goes away without a word, its page or its resource with it, gives Escape back too.
local ESCAPE = { "INPUT_FRONTEND_PAUSE", "INPUT_FRONTEND_PAUSE_ALTERNATE" }
local AFTER, MOST = 0.35, 10 -- seconds after it closed; and with the key still held
local LEASE = 3
local keepers = {} -- name -> until when
local kept, seen = false, -10

local function wants_escape(): boolean
	local t, asked = now(), false
	for name, till in keepers do
		if till > t then
			asked = true
		else
			keepers[name] = nil
		end
	end
	if asked or Page.hearsEscape() then
		return true
	end
	-- On the ground the keys are held too, for minutes, and there is nothing to close: that stays as it is without us.
	return not holding.down and type(input.overlay_busy) == "function" and input.overlay_busy() == true
end

on("tick", function()
	local t = now()
	if type(IsTitleOverlayOpen) == "function" and IsTitleOverlayOpen() == true then
		kept = false -- the game's menu or map is up: its keys are its own
	elseif wants_escape() then
		kept, seen = true, t
	elseif kept then
		kept = t - seen < AFTER or (t - seen < MOST and input.down("escape"))
	end
	-- The same action is a controller's Menu button, which closes nothing of ours: it goes on opening the game's menu.
	Body.block("escape", ESCAPE, kept and not Page.onPad)
end)

if type(provide) == "function" then
	provide("keepEscape", function(name, on_)
		if type(name) ~= "string" or name == "" or #name > 64 then
			return false
		end
		keepers[name] = on_ == true and now() + LEASE or nil
		return true
	end)
end

local DELAY, EVERY = 0.4, 0.08 -- an arrow held down goes on by itself
local due = {}
local PLAIN = { home = "home", ["end"] = "end", pageup = "page_up", pagedown = "page_down" }

-- What was pressed for a menu since the last frame: "up", "down", "page_up", "page_down",
-- "home", "end", "accept", "back" (one step), "close" (all of it), and whether it was on a
-- controller. Nothing while someone types in the chat or has the console open.
function MenuKeys.read(): ({ string }, boolean)
	local out, by_pad = {}, false
	local function pad(button: string): boolean
		local hit = type(input.pad_pressed) == "function" and input.pad_pressed(button) == true
		by_pad = by_pad or hit
		return hit
	end
	for _, way in { "up", "down" } do
		if pad(way) or input.pressed(way) or input.action_pressed(way) then
			table.insert(out, way)
			due[way] = now() + DELAY
		elseif due[way] and input.down(way) then
			if now() >= due[way] then
				table.insert(out, way)
				due[way] = now() + EVERY
			end
		else
			due[way] = nil
		end
	end
	for key, name in PLAIN do
		if input.pressed(key) then
			table.insert(out, name)
		end
	end
	if pad("a") or input.pressed("enter") or input.action_pressed("accept") then
		table.insert(out, "accept")
	elseif pad("b") or input.pressed("backspace") then
		table.insert(out, "back")
	elseif input.pressed("escape") or input.action_pressed("back") then
		table.insert(out, "close")
	end
	return out, by_pad
end
