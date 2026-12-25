-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Draws the papers the server sends. Nothing on them comes from here.

local can = type(SendNUIMessage) == "function" and type(SetNuiFocus) == "function"
local mine = false -- theirs, in their hands: the keys are for it
local turn = 0

local function away()
	turn += 1
	if mine then
		mine = false
		SetNuiFocus(false, false)
	end
	SendNUIMessage({ card = false })
end

-- `own`: theirs, until they put it back. Else someone holds it out: they go on as they were, for `seconds`.
net.on("xel_id:card", function(card, own, seconds, hints)
	if not can or type(card) ~= "table" then
		return
	end
	away()
	mine = own == true
	SendNUIMessage({ card = card, mine = mine, hints = hints })
	if mine then
		return SetNuiFocus(true, true)
	end
	local this = turn
	set_timeout((tonumber(seconds) or 20) * 1000, function()
		if turn == this then
			away()
		end
	end)
end)

net.on("xel_id:away", function()
	if can then
		away()
	end
end)
net.on("xel:client:unload", function()
	if can then
		away()
	end
end)

if can then
	RegisterNUICallback("close", function(_, cb)
		cb({ ok = true })
		away()
	end)
	-- Only with a page that really runs: without one the server goes on with its menu.
	RegisterNUICallback("ready", function(_, cb)
		cb({ ok = true })
		net.emit("xel_id:hello")
	end)
	-- A controller, on a build that says its buttons: the game doesn't get them meanwhile.
	local PAD = { "a", "b", "up", "down", "left", "right" }
	on("tick", function()
		if mine and type(input) == "table" and type(input.pad_pressed) == "function" then
			for _, name in PAD do
				if input.pad_pressed(name) then
					SendNUIMessage({ pad = name })
				end
			end
		end
	end)
	local kept = false
	set_interval(100, function()
		if kept ~= mine and type(input) == "table" and type(input.hide_pad) == "function" then
			kept = mine
			for _, name in PAD do
				pcall(input.hide_pad, name, kept)
			end
		end
	end)
	on("resource_started", function()
		SendNUIMessage({ card = false }) -- makes the page
	end)
	on("resource_stopping", function()
		if mine then
			SetNuiFocus(false, false)
		end
	end)
end
