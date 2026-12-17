-- The page's other half: what it should show is kept here, so it can be shown
-- again if the browser unloads or restarts, and focus follows what is open.

Page = {
	works = false, -- the page has said it is there
	given_up = false, -- it never did: menus go through TextUI
}

local state = {} -- action -> the last message, for those that stay on screen
local hud = { visible = false }
local modal = {} -- which of the screens that take the mouse are open
local typing, typing_since = false, 0
local has_page = type(SendNUIMessage) == "function"

local function send(message)
	if Page.works then
		SendNUIMessage(message)
	end
end

-- The black loading screen over everything, with a spinner (the move to the scene, a spawn).
-- Kept with the rest, so that a page that only now got ready shows it too (joining).
function Page.loading(on_: boolean)
	state.loading = { action = "loading", on = on_ }
	send(state.loading)
end

-- A page can have the screen and still not get the keyboard: on build 192 it only does
-- the first time, and anyone can lose it by switching windows. So while a screen is open,
-- this side reads the keys too and hands them over; the page uses them when it has none
-- of its own.
local function set_typing(on_: boolean)
	if typing ~= on_ then
		typing, typing_since = on_, now()
		HoldKeys("form", on_)
		input.text(on_)
	end
end

local function focus()
	if not has_page then
		return
	end
	local want = Page.works and next(modal) ~= nil
	if want ~= IsNuiFocused() then
		set_typing(false)
		if want and type(input.overlay_busy) == "function" and input.overlay_busy() then
			return -- the console or a menu of the platform is open: later
		end
		if want then
			SetNuiFocusKeepInput(true) -- so that this side can read the keys
		end
		SetNuiFocus(want, want)
	end
	set_typing(want)
end

local HANDED = { "left", "right", "up", "down", "home", "end", "delete", "tab" }
on("tick", function()
	if not typing then
		return
	end
	local text, pressed = input.typed(), {}
	if now() - typing_since < 0.15 then
		return -- the key that opened the screen, and its letter a moment later
	end
	for _, key in HANDED do
		if input.pressed(key) then
			table.insert(pressed, key)
		end
	end
	if text ~= "" or #pressed > 0 then
		send({ action = "typed", text = text, keys = pressed })
	end
end)

-- A screen that stays: shown now and after a reload.
function Page.show(action: string, message, takes_mouse: boolean?)
	message.action = action
	state[action] = message
	if takes_mouse then
		modal[action] = true
	end
	send(message)
	focus()
end

function Page.hide(action: string, message)
	state[action], modal[action] = nil, nil
	message = message or { open = false }
	message.action = action
	send(message)
	focus()
end

function Page.isOpen(): boolean
	return next(modal) ~= nil or TextUI.isOpen()
end

function Page.notify(n)
	if Page.works then
		send({ action = "notify", text = n.text, type = n.type, title = n.title, ms = n.ms or 5000 })
	else
		ui.notify(n.text, n.ms)
	end
end

-- What came into the pockets and what left them: {{name, label, by}}.
net.on("xel:client:items", function(news)
	if type(news) ~= "table" then
		return
	end
	if Page.works then
		return send({ action = "items", list = news })
	end
	for _, n in news do
		ui.notify(`{n.by > 0 and "+" or ""}{n.by} {n.label}`, 3000)
	end
end)

-- Only what changed goes to the page.
function Page.hud(changes)
	local patch = { action = "hud" }
	local any = false
	for k, v in changes do
		if hud[k] ~= v then
			hud[k], patch[k], any = v, v, true
		end
	end
	if any then
		send(patch)
	end
end

local function everything()
	if state.init then
		send(state.init)
	end
	local all = table.clone(hud)
	all.action = "hud"
	send(all)
	for action, message in state do
		if action ~= "init" then
			send(message)
		end
	end
	focus()
end

---------------------------------------------------------------------------
-- Questions from server scripts: one at a time, the newest wins
---------------------------------------------------------------------------

local asking = {} -- "menu" / "dialog" / "progress" -> request id
local closing = nil

local function answer(kind: string, id: any, value)
	if asking[kind] == nil or asking[kind] ~= id then
		return
	end
	asking[kind] = nil
	net.emit("xel:ui:result", id, value)
	if kind == "progress" then
		return Page.hide("progress")
	end
	-- The script often asks the next thing at once: leave the screen up for a
	-- moment rather than let it blink.
	closing = kind
	set_timeout(250, function()
		if closing == kind and not asking[kind] then
			Page.hide(kind)
			closing = nil
		end
	end)
end

local function ask(kind: string, id: any, def, as_text)
	if type(id) ~= "string" or type(def) ~= "table" then
		return
	end
	if not Page.works then
		if Page.given_up then
			return as_text(id, def)
		end
		return net.emit("xel:ui:result", id, false)
	end
	for _, other in kind == "progress" and { "progress" } or { "menu", "dialog" } do
		if asking[other] then
			net.emit("xel:ui:result", asking[other], false)
			asking[other] = nil
		end
		if other ~= kind then
			Page.hide(other)
		end
	end
	closing = nil
	asking[kind] = id
	local message = table.clone(def)
	message.open, message.id = true, id
	Page.show(kind, message, kind ~= "progress")
end

net.on("xel:ui:menu", function(id, def)
	ask("menu", id, def, TextUI.menu)
end)
net.on("xel:ui:dialog", function(id, def)
	ask("dialog", id, def, TextUI.dialog)
end)
net.on("xel:ui:progress", function(id, def)
	ask("progress", id, def, TextUI.progress)
	if Page.works then
		set_timeout(def.ms, function()
			answer("progress", id, true)
		end)
	end
end)
net.on("xel:ui:close", function(id)
	TextUI.close(id)
	for kind, open in asking do
		if open == id then
			asking[kind] = nil
			Page.hide(kind)
			break
		end
	end
end)
net.on("xel:ui:notify", Page.notify)

-- A bar that fills takes no mouse, so stopping it is a key.
on("tick", function()
	local id = asking.progress
	if id and state.progress and state.progress.cancel and Page.pressed("cancel") then
		answer("progress", id, false)
	end
end)

-- Anything open on the player's screen goes (they went down, they left).
function Page.dismiss()
	for kind, id in table.clone(asking) do
		asking[kind] = nil
		net.emit("xel:ui:result", id, false)
		Page.hide(kind)
	end
	TextUI.close()
	if modal.inventory then
		Page.hide("inventory")
		net.emit("xel:inv:close")
	end
end

---------------------------------------------------------------------------
-- What the page sends back
---------------------------------------------------------------------------

local function route(name: string, fn)
	RegisterNUICallback(name, function(data, cb)
		cb({ ok = true })
		fn(type(data) == "table" and data or {})
	end)
end

if has_page then
	route("ready", function()
		Page.works, Page.given_up = true, false
		everything()
	end)
	route("characterSelect", function(d)
		Body.leaving()
		net.emit("xel:char:select", d.citizenid)
	end)
	route("characterCreate", function(d)
		Body.leaving()
		net.emit("xel:char:create", d)
	end)
	-- The look someone is choosing, or the character they point at: shown as a person on
	-- the scene's spot, or put on them as soon as the platform allows (Body.point).
	route("characterLook", function(d)
		if not modal.characters then
			return
		end
		local look = type(d.model) == "string" and #d.model <= 16 and d.model:match("^%x+$") and d.model:lower() or nil
		local preset = type(d.preset) == "string" and #d.preset == 8 and d.preset:match("^%x+$") and d.preset:lower() or nil
		-- `roll`: a new character's outfit at random, a new one for each number.
		local roll = type(d.roll) == "number" and d.roll >= 1 and d.roll < 2 ^ 31 and math.floor(d.roll) or nil
		-- Clothes: a character's own ({items}, as the server listed them), or those being chosen.
		local items = nil
		if type(d.items) == "table" and #d.items <= 32 then
			items = {}
			for _, hash in d.items do
				if type(hash) == "string" and #hash <= 8 and hash:match("^%x+$") then
					table.insert(items, hash:lower())
				end
			end
			items = #items > 0 and items or nil
		end
		if look then
			Body.point(look, preset, roll, items or Page.clothesOf(d.sex, d.clothes))
		end
	end)
	route("characterDelete", function(d)
		net.emit("xel:char:delete", d.citizenid)
	end)
	route("inventoryMove", function(d)
		net.emit("xel:inv:move", d.from, d.fromSlot, d.to, d.toSlot, d.count)
	end)
	route("inventoryUse", function(d)
		net.emit("xel:inv:use", d.slot)
	end)
	route("inventoryGive", function(d)
		net.emit("xel:inv:give", d.slot, d.count, d.target)
	end)
	route("inventoryDestroy", function(d)
		net.emit("xel:inv:destroy", d.slot, d.count)
	end)
	route("inventoryClose", function()
		Page.hide("inventory")
		net.emit("xel:inv:close")
	end)
	route("menuSelect", function(d)
		answer("menu", d.id, d.index)
	end)
	route("menuClose", function(d)
		answer("menu", d.id, false)
	end)
	route("dialogSubmit", function(d)
		answer("dialog", d.id, type(d.values) == "table" and d.values or {})
	end)
	route("dialogClose", function(d)
		answer("dialog", d.id, false)
	end)
	route("progressCancel", function(d)
		answer("progress", d.id, false)
	end)
	route("respawn", function()
		net.emit("xel:respawn")
	end)
	on("nui_unloaded", function()
		Page.works = false
	end)
end

-- Sent again when the player moves their HUD (/hudzone).
function Page.init()
	local m = Page.settings
	Page.show("init", {
		locale = m.locale,
		currency = m.currency,
		keys = m.keys,
		theme = m.theme,
		hudMode = m.hudMode,
		hudShift = m.hudShift,
		safeZone = XEL.player and tonumber(XEL.player.metadata.hudZone) or 0,
	})
end

-- Which the player uses now, the keyboard or a controller: the last one pressed. The platform
-- doesn't say, so watch a few buttons of each. Page.onInput(fn) runs fn when it changes.
Page.onPad = false
local changed = {}
function Page.onInput(fn)
	table.insert(changed, fn)
end
local PAD_BUTTONS = { "a", "b", "x", "y", "up", "down", "left", "right", "lb", "rb" }
local KEYS = { "w", "a", "s", "d", "e", "f", "space", "shift", "enter", "escape" }
local function set_pad(on: boolean)
	if Page.onPad ~= on then
		Page.onPad = on
		for _, fn in changed do
			fn()
		end
	end
end
on("tick", function()
	if type(input.pad_pressed) == "function" then
		for _, b in PAD_BUTTONS do
			if input.pad_pressed(b) then
				return set_pad(true)
			end
		end
	end
	for _, k in KEYS do
		if input.pressed(k) then
			return set_pad(false)
		end
	end
end)

-- What to show for one of our own keys: the keyboard's, or the controller's while that is in use.
local PAD_LABEL = {
	a = "A", b = "B", x = "X", y = "Y", lb = "LB", rb = "RB",
	up = "\u{2191}", down = "\u{2193}", left = "\u{2190}", right = "\u{2192}",
}
function Page.keyLabel(name: string): string
	local m = Page.settings
	local pad = m and m.pad and m.pad[name]
	if Page.onPad and pad ~= nil and pad ~= "" then
		local parts = {}
		for part in string.gmatch(pad, "[^+]+") do
			table.insert(parts, PAD_LABEL[part] or part:upper())
		end
		return table.concat(parts, " ")
	end
	return m and m.keys[name] and m.keys[name]:upper() or ""
end

-- One of our own keys went down, on the keyboard or the controller.
function Page.pressed(name: string): boolean
	local m = Page.settings
	if not m then
		return false
	end
	local pad = m.pad and m.pad[name]
	return (m.keys[name] ~= nil and input.pressed(m.keys[name]))
		or (pad ~= nil and pad ~= "" and type(input.pad_pressed) == "function" and input.pad_pressed(pad))
end

net.on("xel:client:init", function(message)
	Page.settings = message
	Page.init()
	if has_page then
		SetNuiPersistent(true) -- loads it now and keeps it
	end
	set_timeout(20000, function()
		if not Page.works then
			Page.given_up = true
			if state.characters then
				ui.notify("The interface can't open here. Type /char in chat.", 15000)
			end
		end
	end)
end)

net.on("xel:client:characters", function(message)
	if message.open then
		-- A face of one's own needs a version of sixm that can make people.
		if not (type(skin) == "table" and type(skin.make) == "function") then
			for sex, list in message.models do
				local left = {}
				for _, m in list do
					if not m.made then
						table.insert(left, m)
					end
				end
				message.models[sex] = left
			end
		end
		Page.hud({ visible = false })
		-- The loading screen first, so the list never shows over the trip to the scene.
		Body.scene(message.scene)
		Page.show("characters", message, true)
		if Page.given_up then
			ui.notify("Type /char in chat to choose a character.", 15000)
		end
	else
		Page.hide("characters")
	end
end)

-- What a new character can wear (from xel_clothing, through the server): the hashes stay
-- here, the page gets names and how many colours, and says {slot = {style, colour}}.
local wardrobe = nil
net.on("xel:client:clothes", function(list)
	if type(list) ~= "table" then
		return
	end
	wardrobe = list
	local page = {}
	for _, sex in { "m", "f" } do
		local one = type(list[sex]) == "table" and list[sex] or { slots = {} }
		local slots = {}
		for i, slot in one.slots do
			local styles = {}
			for j, style in slot.styles do
				styles[j] = { label = style.label, n = #style.colours }
			end
			slots[i] = { id = slot.id, label = slot.label, optional = slot.optional == true, styles = styles }
		end
		page[sex] = { slots = slots }
	end
	-- Kept with the rest, so a page that only gets ready later has it too.
	state.characterClothes = { action = "characterClothes", clothes = page }
	send(state.characterClothes)
end)

-- The items for what the page picked, in the order of the list's parts; nil for none.
function Page.clothesOf(sex: any, picks: any): { string }?
	local one = wardrobe and type(sex) == "string" and wardrobe[sex]
	if not one or type(picks) ~= "table" then
		return nil
	end
	local items = {}
	for _, slot in one.slots do
		local pick = picks[slot.id]
		local style = type(pick) == "table" and type(pick[1]) == "number" and slot.styles[pick[1]]
		local hash = style and type(pick[2]) == "number" and style.colours[pick[2]]
		if type(hash) == "string" then
			table.insert(items, hash)
		end
	end
	return #items > 0 and items or nil
end

net.on("xel:client:charactersError", function(text)
	Body.stay()
	if Page.works then
		send({ action = "charactersError", text = text })
	else
		ui.notify(text, 8000)
	end
end)

net.on("xel:client:inventory", function(message)
	if message.open and Page.works then
		Page.show("inventory", message, true)
	elseif message.open then
		ui.notify("The inventory needs the interface, which can't open here.", 6000)
		net.emit("xel:inv:close")
	else
		Page.hide("inventory")
	end
end)

-- Focus can be lost to the console, or refused while it is open.
set_interval(700, focus)

-- While the list is open: whether the character pointed at stands there yet, and how
-- long before the next look can be put on. Said when it changes.
local told_look = ""
set_interval(250, function()
	if not modal.characters then
		told_look = ""
		return
	end
	-- With people shown nothing waits: their own look changes once, under the loading screen.
	local ready, wait, coming = true, 0, false
	if not Preview.on() then
		ready, wait = Look.status()
	else
		coming = Preview.waiting()
	end
	local outfits = Preview.outfits()
	local read = Preview.read
	local key = `{ready}:{wait}:{outfits}:{read and read.roll or ""}:{coming}`
	if key ~= told_look then
		told_look = key
		send({ action = "characterState", ready = ready, wait = wait, outfits = outfits, read = read, coming = coming })
	end
end)

on("resource_stopping", function()
	set_typing(false)
	if has_page then
		SetNuiFocus(false, false)
	end
end)
