-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The game's own wheel is off, and this one is on its key. What is in it comes from XEL's server through xel_core's
-- `inventoryScreen`, and what the player does goes back the same way: a weapon is taken out exactly as from the pockets.
-- The key of XEL's inventory opens the items here. XEL's own page is left for the controller, which the grid doesn't know, and for a
-- server without this resource.

local ME = "xel_wheel"
local can = type(SendNUIMessage) == "function" and type(SetNuiFocus) == "function" and type(input) == "table"
	and type(input.block) == "function" and type(call) == "function" and type(provide) == "function"
if not can then
	print("xel_wheel: this build of the platform can't draw it: the game's own wheel stays")
	return
end

-- While it is open: what its own keys and the mouse would do in the game. The view stays where it was.
local STILL = { "attack", "aim", "punch", "grapple", "enter", "INPUT_DUCK", "INPUT_RELOAD", "INPUT_LOOK_LR", "INPUT_LOOK_UD" }
local PAUSE = { "INPUT_FRONTEND_PAUSE", "INPUT_FRONTEND_PAUSE_ALTERNATE" } -- Escape closes this, and must not open the game's menu
-- The same key, tapped, puts the weapon away or takes it out in the game by itself. With ours on it too, the two undid each other.
local HOLSTER = "INPUT_TOGGLE_HOLSTER"
local mode = nil -- "hold": the key is down, let go to choose; "stay": the grid, until it is closed
local was, pointed = false, nil -- the button of the controller a frame ago; the place its stick last pointed at
local down = nil -- since when the key is down, before the wheel opens
local asked = -10 -- when the pockets were last asked for: only that answer is ours
local again = -10 -- when they were asked for once more: that answer is ours too, though it comes after this has closed
local painted = false -- XEL's side counts it as open
local own = -10 -- when XEL's own page was asked for, with the controller: that answer isn't ours
local half = 1 -- of the page: 1 the weapons, 2 the items
local view, aim = nil, nil -- the pockets as last seen; the slot of the weapon aimed at, 0 for bare hands

local PART = 24000 -- characters in one message: the page takes no message much longer
-- What is behind: the game as through frosted glass, drawn by XEL's own page so that its HUD stays sharp over it.
local function glass(on_: boolean): boolean
	local ok, drawn = pcall(call, "xel_core", "glass", ME, on_)
	return ok and drawn == true
end

local function act(...): boolean
	local ok, sent = pcall(call, "xel_core", "inventoryAct", ME, ...)
	return ok and sent == true
end

-- The game's wheel is off only while XEL answers this one, and knows it: an older core has no `glass`, nor the places of the weapons.
local ours, told = nil, false
local function claim()
	local ok, yes = pcall(call, "xel_core", "inventoryScreen", ME, { pad = true })
	local known, drawn = pcall(call, "xel_core", "glass", ME, mode ~= nil)
	local mine = ok and yes == true and known and type(drawn) == "boolean"
	if mine ~= ours then
		ours = mine
		input.block("wheel", mine)
		pcall(input.block, HOLSTER, mine)
	end
	if ok and yes == true and not mine and not told then
		told = true
		print("xel_wheel: it needs the xel_core it came with: the game's own wheel stays")
	end
end
claim()
if type(SetNuiPersistent) == "function" then
	SetNuiPersistent(true) -- else the page is loaded at the first press, and shows seconds later
end
act("close") -- started again with it open: XEL would go on counting it as open, and open nothing any more
glass(false)
set_interval(1000, function()
	claim()
end)

local paused = false
local function pause(off: boolean)
	if paused ~= off then
		paused = off
		for _, name in PAUSE do
			pcall(input.block, name, off)
		end
	end
end

local function words()
	local lang = type(locale) == "table" and type(locale.get) == "function" and locale.get() or "en"
	return Config.text[string.sub(tostring(lang), 1, 2)] or Config.text.en
end

-- The controller now, nil without one or while the keys belong to something else.
local function stick()
	local ok, p = pcall(function()
		return input.pad()
	end)
	return ok and type(p) == "table" and p.connected ~= false and p or nil
end
local by_pad = false -- opened with the controller

local function hands(on_: boolean)
	for _, name in STILL do
		pcall(input.block, name, on_)
	end
	for name, button in Config.pad do
		if name ~= "key" then
			pcall(input.hide_pad, button, on_)
		end
	end
	if by_pad then
		return -- no pointer: the stick is read here
	end
	SetNuiFocusKeepInput(on_) -- they walk on: only the pointer is the page's
	SetNuiFocus(false, on_)
	if on_ and type(SetCursorLocation) == "function" then
		SetCursorLocation(0.5, 0.5) -- left at an edge, it would not move any further that way
	end
end

-- The rounds of each gun: all of them, and those in its magazine. The game says the magazine of the one in the hand only, so
-- each one's is remembered from when it was there.
local clips = {}
local function magazine()
	local ok, hash = pcall(function()
		return weapon.current()
	end)
	local read, n = pcall(function()
		return ammo.clip()
	end)
	if ok and hash and read and type(n) == "number" then
		clips[hash] = n
	end
end
set_interval(500, magazine)

local function rounds()
	magazine()
	local out = {}
	for _, item in view and view.player.items or {} do
		if item.weaponKind == "thrown" then
			out[item.weapon] = { all = item.count } -- the game holds fewer than the pockets do
		elseif item.weapon then
			local ok, have = pcall(function()
				return (ammo.count(item.weapon))
			end)
			if ok and type(have) == "number" then
				local clip = if have == 0 then 0 else clips[item.weapon]
				out[item.weapon] = { all = have, clip = clip and math.min(clip, have) }
			end
		end
	end
	return out
end

local function away()
	if mode then
		mode = nil
		glass(false)
		hands(false)
		SendNUIMessage({ open = false })
	end
	if painted then
		painted = false
		act("close")
	end
	if view and view.other and not view.carried then
		view.other, view.carried, view.bag = view.bag, view.bag and true, nil -- what the wheel shows until its own answer comes
	end
	set_timeout(400, function() -- the key that closed it is still down
		if not mode then
			pause(false)
		end
	end)
end

local function held(): number?
	for _, item in view and view.player.items or {} do
		if item.held then
			return item.slot
		end
	end
	return nil
end

-- The key is up: what was aimed at goes in the hand. Using what is in it already would put it away.
local function choose()
	local now_ = held()
	local want = aim
	if want == 0 then
		want = now_
	elseif want == now_ then
		want = nil
	end
	if want then
		act("use", want)
	end
	away()
end

-- A full container with a bag beside it is more than one message holds.
local function show(more)
	local text = json.encode(view)
	for at = 1, #text, PART do
		SendNUIMessage({ view = text:sub(at, at + PART - 1), first = at == 1, last = at + PART > #text })
	end
	SendNUIMessage(more)
end

-- The server's own pictures of items (ui/pictures.js): xel_core has them, and says when they are others. An older one doesn't know.
local function core(name: string, ...)
	local ok, a, b = pcall(call, "xel_core", name, ...)
	if ok then
		return a, b
	end
	return nil, nil
end
RegisterNUICallback("itemImages", function(d, cb)
	cb({ files = (core("itemImages", type(d) == "table" and d.names or {})) })
end)
RegisterNUICallback("itemImage", function(d, cb)
	local text, parts = core("itemImage", type(d) == "table" and d.file, type(d) == "table" and d.part)
	cb({ text = text, parts = parts })
end)
RegisterNUICallback("itemImageBad", function(d, cb)
	cb({ ok = true })
	core("itemImageBad", type(d) == "table" and d.file)
end)

local function opening(tab: number)
	local _, pictures = core("itemImages", {})
	return { pictures = pictures, open = true, tab = tab, glass = glass(true), rounds = rounds(), text = words(), stats = Config.stats, pad = by_pad, keys = if by_pad then Config.pad else Config.keys }
end

-- Straight to the items: a boot, a storage, somebody's bag. The weapons' half isn't there meanwhile.
local function box(message): boolean
	return message.other ~= nil and not message.carried
end

provide("showInventory", function(message)
	local mine = now() - math.max(asked, again) <= 3 -- asked by our key, and closed before it came
	if not mode and (now() - own < 3 or message.pad and not mine) then
		own = -10
		return false -- for the controller: XEL's page
	end
	if not mode then
		again = -10
	end
	view, asked = message, -10 -- one answer to one question: the next may be to XEL's own key
	if mode then
		painted = true
		if box(message) then
			half = 2
			mode = "stay"
		end
		show({ rounds = rounds() })
	elseif box(message) or not mine then
		mode, half, painted, aim, by_pad = "stay", 2, true, nil, false
		hands(true)
		pause(true)
		show(opening(2))
	else
		-- Let go before the answer came. XEL has it as open once this has returned, and not before: asked again until then.
		local left = 20
		local function shut()
			left -= 1
			if not mode and not act("close") and left > 0 then
				set_timeout(50, shut)
			end
		end
		set_timeout(50, shut)
	end
	return true
end)
provide("inventoryNotice", function(n)
	if mode and type(n) == "table" and type(n.text) == "string" then
		SendNUIMessage({ notice = n.text, kind = n.type })
		return true
	end
	return false
end)
-- The inventory's key while this is open: from the weapons to the items; there, it closes.
provide("inventoryKey", function()
	if mode and half == 1 and not by_pad then
		SendNUIMessage({ switch = true })
		return true
	end
	return false
end)
provide("closeInventory", function()
	painted = false
	away()
end)

local function open(pad_: boolean)
	if not act("open") then
		return -- a menu, the map, someone down
	end
	asked, mode, half, aim, by_pad, pointed = now(), "hold", 1, nil, pad_, nil
	hands(true)
	pause(true)
	show(opening(1))
end

on("tick", function()
	local p = stick()
	local button = p ~= nil and p[Config.pad.key] == true
	if not mode then
		if not ours then
			down, was = nil, button
			return
		end
		if input.pressed(Config.key) or (button and not was) then
			down, by_pad = now(), button
		elseif down and not (if by_pad then button else input.down(Config.key)) then
			down = nil
			act("hand")
		elseif down and now() - down >= Config.hold then
			down = nil
			open(by_pad)
		end
		was = button
		return
	end
	was = button
	if not painted and asked > 0 and now() - asked > 0.7 then
		-- Seen once: empty places, as no answer came. Asked again.
		if now() - again < 3 then
			return away() -- nor to the second: handcuffs, or a server that has other things to do
		end
		print("xel_wheel: no answer to the pockets, asked again")
		asked, again = now(), now()
		act("open")
	end
	if input.pressed("escape") or (mode == "stay" and input.pressed(Config.key)) then
		return away()
	end
	if by_pad and mode == "hold" then
		if p and math.sqrt(p.rx * p.rx + p.ry * p.ry) > 0.4 then
			-- As with the mouse (ui/aim.js): a little past the border before the place changes.
			local turn = math.atan2(p.rx, p.ry) / math.pi * 4 -- in places, from the top
			if not pointed or math.abs((turn - pointed + 4) % 8 - 4) > 0.5 + 4 / 45 then
				pointed = math.floor(turn + 8.5) % 8
				SendNUIMessage({ place = pointed })
			end
		end
		for name, b in Config.pad do
			if name ~= "key" and input.pad_pressed(b) then
				if name == "switch" then
					away()
					set_timeout(150, function()
						if not mode then
							asked, again, own = -10, -10, now()
							act("open")
						end
					end)
					return
				end
				SendNUIMessage({ pressed = name })
			end
		end
		if not button then
			choose()
		end
		return
	end
	if input.pressed(Config.switch) and not (view and box(view)) then
		SendNUIMessage({ switch = true })
	end
	for name, key in Config.keys do
		if mode == "hold" and input.pressed(key) then
			SendNUIMessage({ pressed = name })
		end
	end
	if mode == "hold" and not input.down(Config.key) then
		choose()
	end
end)

local function route(name: string, run)
	RegisterNUICallback(name, function(d, cb)
		cb({ ok = true })
		if mode and type(d) == "table" then
			run(d)
		end
	end)
end
route("aim", function(d)
	aim = tonumber(d.slot)
end)
-- The weapons go when the key does. The grid stays: there is more to do in it.
route("tab", function(d)
	aim, half = nil, if d.tab == 2 then 2 else 1
	if d.tab == 2 then
		mode = "stay"
	elseif input.down(Config.key) then
		mode = "hold"
	end
end)
route("take", function(d) -- the weapons, opened again from the grid with the key up: a click takes it
	if mode == "stay" then
		aim = tonumber(d.slot)
		choose()
	end
end)
route("act", function(d)
	if d.what == "use" then
		act("use", d.slot)
	elseif d.what == "drop" then
		act("drop", d.slot, d.count)
	elseif d.what == "give" then
		act("give", d.slot, d.count, d.to)
	elseif d.what == "destroy" then
		act("destroy", d.slot, d.count)
	elseif d.what == "fold" or d.what == "partoff" then
		act(d.what)
	elseif d.what == "move" then
		act("move", d.from, d.fromSlot, d.to, d.toSlot, d.count)
	end
end)
