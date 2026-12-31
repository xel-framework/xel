-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- No phone on them, no phone in the hand (Config.needItem). The game gives one to everybody: its key does nothing until the server has
-- said that they carry one, in their pockets or their bag. When it goes while it is out, dropped, given, stolen or left in a trunk,
-- nothing in it can be chosen any more, and it is put away. The server refuses what a phone asks for without one in any case.

if not Config.needItem or type(phone) ~= "table" or type(input.block) ~= "function" then
	return
end

local KEY = "INPUT_PHONE"
-- What the phone does with a press, but for going back: that is the way to put it away.
local USES = { "INPUT_GAME_MENU_ACCEPT", "INPUT_FRONTEND_ACCEPT", "INPUT_FRONTEND_RDOWN", "INPUT_GAME_MENU_OPTION", "INPUT_FRONTEND_X", "INPUT_FRONTEND_RLEFT" }
local AGAIN = 4 -- seconds before it is said again

local have = nil -- whether they carry one; nil: the server hasn't said
local blocked, useless = false, false
local said = -AGAIN

local function out(): boolean
	return type(phone.state) == "function" and (tonumber((phone.state())) or -1) ~= -1
end

local function settle()
	local none = have ~= true
	if none ~= blocked then
		blocked = none
		pcall(input.block, KEY, none, "pocket")
	end
	local dead = none and out()
	if dead ~= useless then
		useless = dead
		for _, one in USES do
			pcall(input.block, one, dead, "pocket")
		end
	end
end

local function say_why()
	if now() - said >= AGAIN then
		said = now()
		XEL.notify(PHONE_SAY(if have == false then "noPhone" else "wait"))
	end
end

-- Whether a menu or a page has the arrows: up is one of its keys then.
local function elsewhere(): boolean
	if input.overlay_busy() or (type(ped) == "table" and type(ped.aiming) == "function" and ped.aiming()) then
		return true
	end
	local ok, open = pcall(call, "xel_core", "menuOpen")
	return ok and open == true
end

on("tick", function()
	settle()
	if blocked and XEL.isLoaded() and (input.pressed("up") or input.pad_pressed("up")) and not elsewhere() then
		say_why()
	end
end)

table.insert(PHONE_STATES, function(got)
	local had = have
	have = if type(got) == "table" then got.phone == true else nil
	settle()
	if had and have == false and out() then
		say_why() -- it was in their hand
	end
end)
settle()
