-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The page's other half: what it should show is kept here, so it can be shown
-- again if the browser unloads or restarts, and focus follows what is open.

Page = {
	works = false, -- the page has said it is there
	given_up = false, -- it never did: menus go through TextUI
	joined = false, -- the game has been seen ready once since joining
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
Page.send = send -- for what changes too often to be kept: it is not shown again after a reload

-- The black loading screen over everything (the move to the scene, a spawn).
-- Kept with the rest, so that a page that only now got ready shows it too (joining).
-- `clear`: nothing over the picture, only the list out of sight (the trip through the clouds).
function Page.loading(on_: boolean, clear: boolean?)
	state.loading = { action = "loading", on = on_, clear = clear == true }
	send(state.loading)
	if not on_ then
		Page.joined = true -- the world is in sight: the list in its scene, or the character where they play
	end
end

-- A loading screen of another resource (xel_loading) says every moment that it is up: this
-- page leaves it the mouse and keyboard meanwhile, and takes them back when it stops saying so.
-- `screen_quiet`: how high it wants the camera meanwhile, so that the street isn't heard.
local screen_until, screen_quiet = 0, 0
local screen_going = false -- it said how long the way down takes: once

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

-- The inventory of someone who walks meanwhile: the page has the pointer alone, the keys stay the game's.
local walking = false -- decided when it opens
local field = false -- they are typing an amount: the keyboard is the page's until they are done
local has_keys = false
local VIEW = { "INPUT_LOOK_LR", "INPUT_LOOK_UD" }
function Page.walks(): boolean
	if not walking or field or not modal.inventory then
		return false
	end
	for name in modal do
		if name ~= "inventory" then
			return false -- something over it, which wants the keyboard
		end
	end
	return true
end

-- The browser can have the keyboard and this page not: seen after a player came back to the game from another window. Then
-- neither the page nor this side hears Enter or letters, and Tab alone gets out of it. The page says so (ui/main.js,
-- "unfocused"): the focus is let go of for a moment and taken again, which gives it to the page. The keys stay held meanwhile.
local RETAKE = 0.1
local retaking, retaken, patience = nil, -math.huge, 3
local function retake(pressed: boolean)
	if not typing or retaking or now() - typing_since < 0.5 or now() - retaken < (if pressed then 1 else patience) then
		return
	end
	-- Nobody may be in front of the game for minutes: asked less and less, and at once with a key.
	patience = if pressed then 3 else math.min(patience * 2, 24)
	retaken, retaking = now(), now() + RETAKE
	SetNuiFocus(false, false)
end

local later = false -- something else had the keys: asked again on the next frame
local function focus()
	if not has_page then
		return
	end
	later = false
	local wants = next(modal) ~= nil
	if retaking then
		if wants and now() < retaking then
			return
		end
		retaking = nil
		if wants and typing then
			SetNuiFocusKeepInput(true)
			SetNuiFocus(has_keys, true)
		end
	end
	if not wants then
		retaken, patience = -math.huge, 3
	end
	local want = Page.works and next(modal) ~= nil and now() >= screen_until
	local free = want and Page.walks()
	local keys = want and not free
	local focused = IsNuiFocused()
	if want ~= focused or (want and keys ~= has_keys) then
		set_typing(false)
		if want and not focused and type(input.overlay_busy) == "function" and input.overlay_busy() then
			later = true -- the console or a menu of the platform is open, or the loading screen let go of the keys only now
			return
		end
		if want then
			SetNuiFocusKeepInput(true) -- so that this side can read the keys
		end
		SetNuiFocus(keys, want)
		has_keys = keys
	end
	set_typing(keys)
	-- A menu that leaves the player free: no focus, only its own keys. The same for an inventory they walk with,
	-- whose clicks must not be blows either.
	MenuKeys.take("page", (state.menu ~= nil and not want) or free)
	MenuKeys.screen(keys)
	Body.hands("inventory", free)
	-- The mouse is the page's: the view stays where it is. Without this some games hold the pointer in the middle.
	Body.block("inventory view", VIEW, free)
end

-- These come as text. When the text goes to the browser instead, the key itself stands for them, a moment later.
local LETTERS = { enter = "\r", escape = "\27", backspace = "\b" }
local WAIT = 0.08
local written, due = {}, {} -- key -> when it last came as text; until when that is waited for
local HANDED = { "left", "right", "up", "down", "home", "end", "delete", "tab" }
on("tick", function()
	if later or retaking then
		focus()
	end
	if not typing then
		return
	end
	local text, pressed = input.typed(), {}
	if now() - typing_since < 0.15 then
		table.clear(due)
		return -- the key that opened the screen, and its letter a moment later
	end
	for key, letter in LETTERS do
		if string.find(text, letter, 1, true) then
			written[key], due[key] = now(), nil
		elseif input.pressed(key) and now() - (written[key] or -1) > WAIT then
			due[key] = now() + WAIT
		elseif due[key] and now() >= due[key] then
			due[key] = nil
			text ..= letter
		end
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
	modal[action] = takes_mouse or nil
	send(message)
	focus()
end

-- Closed on this side: what the server had already sent about that opening (the answer to a "use" and the like) comes
-- after this, and must not open it again.
local opening, closed_opening = 0, 0
local function told_closed()
	Body.still(false)
	closed_opening = opening
	net.emit("xel:inv:close")
end

Page.shutAt = -1 -- when the inventory was last taken down
function Page.hide(action: string, message)
	if action == "inventory" and modal.inventory then
		Page.shutAt = now()
	end
	state[action], modal[action] = nil, nil
	message = message or { open = false }
	message.action = action
	send(message)
	focus()
end

-- Another resource draws the inventory in place of this page. As with clearScreen, it says so again at least every
-- three seconds and is forgotten otherwise: then the inventory is this page's again.
local painter, painter_until = nil, 0
local painter_pad = false
local painted = false -- what they have open is on its page
local function painting(): boolean
	return painter ~= nil and now() < painter_until
end

-- Off its page too, when something here needs the player.
local function unpaint()
	if painted then
		painted = false
		pcall(call, painter, "closeInventory")
		told_closed()
	end
end

-- The inventory goes, whoever draws it.
local function put_away()
	unpaint()
	if modal.inventory then
		Page.hide("inventory")
		told_closed()
	end
end

-- Things change places: the server decides, and hears first how many were thrown.
local function handle(what: string, ...)
	if Rounds and what ~= "use" then
		Rounds.tell()
	end
	net.emit("xel:inv:" .. what, ...)
end

local ACTS = { move = true, use = true, give = true, drop = true, destroy = true, fold = true, partoff = true }
if type(provide) == "function" then
	-- `more.pad`: its page can be used with a controller too.
	provide("inventoryScreen", function(name, more)
		if type(name) ~= "string" or name == "" or #name > 64 or (painter ~= name and painting()) then
			return false
		end
		painter, painter_until = name, now() + 3
		painter_pad = type(more) == "table" and more.pad == true
		return true
	end)
	-- What the player did on its page. The server checks it all, as it does for ours.
	provide("inventoryAct", function(name, what, ...)
		if name ~= painter or not painting() then
			return false
		end
		if not painted and (what == "open" or what == "use" or what == "hand") then
			-- The pockets, or a key for one thing in them, as our own key would: only with nothing on the screen,
			-- the game's own map and pause menu included.
			local map = type(IsTitleOverlayOpen) == "function" and IsTitleOverlayOpen() == true
			if XEL.player and not Body.down and not XEL.player.metadata.cuffed and not Page.isOpen() and not Page.clear() and not map then
				net.emit("xel:inv:" .. what, ...)
				return true
			end
		elseif painted and what == "close" then
			painted = false
			told_closed()
			return true
		elseif painted and ACTS[what] then
			handle(what, ...)
			return true
		end
		return false
	end)
	-- It stopped with the inventory open.
	set_interval(500, function()
		if painted and not painting() then
			unpaint()
		end
	end)
end

-- Their pockets, or the edit mode over them.
function Page.inventory(): boolean
	return modal.inventory == true or modal.edit == true or painted
end

-- The inventory is on another resource's page.
function Page.elsewhere(): boolean
	return painted
end

-- The inventory's key while it is there: its page may have a use for it (`inventoryKey`, true: it stays open), else it goes.
function Page.elsewhereKey()
	local ok, kept = pcall(call, painter, "inventoryKey")
	if not (ok and kept == true) then
		unpaint()
	end
end

function Page.isOpen(): boolean
	return next(modal) ~= nil or state.menu ~= nil or TextUI.isOpen() or GameMenu.menuOpen() ~= nil or painted
end

-- Whether Escape has something of ours to close. A page that failed shows nothing and hears nothing: the key is the game's until it is back.
function Page.hearsEscape(): boolean
	return (Page.works and next(modal) ~= nil) or state.menu ~= nil or TextUI.isOpen() or GameMenu.menuOpen() ~= nil or painted
end

-- For other resources' own pages: whether a menu, a form or a page of XEL is on the player's screen now, so as not to
-- draw over it (xel_dev's live panel hides meanwhile). `call("xel_core", "menuOpen")`.
if type(provide) == "function" then
	provide("menuOpen", function()
		return Page.isOpen()
	end)
end

function Page.notify(n)
	-- Its page lies over this one: it says it too, if it can.
	if painted then
		local ok, said = pcall(call, painter, "inventoryNotice", { text = n.text, type = n.type, title = n.title })
		if ok and said == true then
			return
		end
	end
	if Page.works then
		send({ action = "notify", text = n.text, type = n.type, title = n.title, ms = n.ms or 5000, tag = n.tag })
	else
		ui.notify(n.text, n.ms)
	end
end

-- Takes a notice off the screen before its time: the one sent with this `tag` (a string), if still there.
function Page.closeNotice(tag)
	if Page.works and type(tag) == "string" then
		send({ action = "notify_close", tag = tag })
	end
end
if type(provide) == "function" then
	provide("closeNotice", function(tag)
		Page.closeNotice(tag)
	end)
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

-- Another resource has a screen of its own over everything: our HUD, the speedometer and the prompts of places are
-- away meanwhile. The platform doesn't say who asks, nor when they stop: so each gives its name, says it again at least
-- every three seconds, and is forgotten otherwise.
local LEASE = 3
local screens = {} -- name -> until when
local wished = false -- whether the HUD would be there

function Page.clear(): boolean
	local t = now()
	for name, till in screens do
		if till > t then
			return true
		end
		screens[name] = nil
	end
	return false
end

-- Only what changed goes to the page.
function Page.hud(changes)
	if changes.visible ~= nil then
		wished = changes.visible
	end
	changes = table.clone(changes)
	changes.visible = wished and not Page.clear()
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

if type(provide) == "function" then
	provide("clearScreen", function(name, on_)
		if type(name) ~= "string" or name == "" or #name > 64 then
			return false
		end
		screens[name] = on_ == true and now() + LEASE or nil
		Page.hud({})
		return true
	end)
end

-- What the player is busy with, under their money: the work in hand, how much of it is done, the time left. It belongs
-- to one resource at a time, which says it again at least every three seconds. False: the page can't show it.
local task = nil -- {name, till, message}
local shown_task = nil
local function draw_task()
	local want = task and now() < task.till and not Page.clear() and task.message or nil
	if want ~= shown_task then
		shown_task = want
		if want then
			Page.show("task", want)
		else
			Page.hide("task")
		end
	end
end
if type(provide) == "function" then
	provide("task", function(name, values)
		if type(name) ~= "string" or name == "" or (task and task.name ~= name and now() < task.till) then
			return false
		end
		if type(values) ~= "table" then
			task = nil
			draw_task()
			return false
		end
		local m = { open = true }
		for _, key in { "title", "text", "note" } do
			m[key] = type(values[key]) == "string" and values[key]:sub(1, 200) or nil
		end
		for _, key in { "done", "count", "seconds" } do
			m[key] = type(values[key]) == "number" and values[key] or nil
		end
		-- The time runs on the page: the same task again is no news.
		local same = task ~= nil and task.name == name
		for _, key in { "title", "text", "note", "done", "count" } do
			same = same and task.message[key] == m[key]
		end
		same = same and math.abs((m.seconds or -9) - (task.message.seconds and task.ends - now() or -9)) < 2
		if not same then
			task = { name = name, message = m, ends = now() + (m.seconds or 0) }
		end
		task.till = now() + LEASE
		draw_task()
		return Page.works
	end)
	set_interval(1000, draw_task)
end

-- A sound that goes on, such as a phone that rings: "ring" or "tone" (ui/sounds/), from 0 to 1. Nothing shows. It belongs to one
-- resource at a time, which says it again at least every three seconds: it stops by itself otherwise. The page counts too
-- (ui/main.js), for when it is this script that stops. False for `what` stops it at once.
-- true: the page has it. false: another resource's plays, or there is no page.
local SOUNDS = { ring = true, tone = true }
local heard = nil -- {name, till}
local function quiet()
	heard, state.sound = nil, nil
	send({ action = "sound" })
end
if type(provide) == "function" then
	provide("sound", function(name, what, volume)
		if type(name) ~= "string" or name == "" or #name > 64 or (heard and heard.name ~= name and now() < heard.till) then
			return false
		end
		if not SOUNDS[what] then
			if heard then
				quiet()
			end
			return Page.works
		end
		if type(volume) ~= "number" or volume ~= volume then
			volume = 1
		end
		heard = { name = name, till = now() + LEASE }
		state.sound = { action = "sound", name = what, volume = math.clamp(volume, 0, 1) }
		send(state.sound)
		return Page.works
	end)
	set_interval(500, function()
		if heard and now() >= heard.till then
			quiet()
		end
	end)
end

-- The same for the vehicle's (client/drive.luau, which keeps `all`). It can come ten times a second.
function Page.drive(patch, all)
	local message = table.clone(all)
	message.action = "drive"
	state.drive = message
	send(patch)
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

-- Off the screen, whichever way it was drawn.
local function take_down(kind: string)
	if kind == "menu" then
		GameMenu.close()
	end
	Page.hide(kind)
end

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
			take_down(kind)
			closing = nil
		end
	end)
end

local function ask(kind: string, id: any, def, as_text)
	if type(id) ~= "string" or type(def) ~= "table" then
		return
	end
	local none = kind == "menu" and Page.works and GameMenu.only(def)
	if none then
		Page.notify({ text = none, type = "info" })
		return net.emit("xel:ui:result", id, false)
	end
	local game = kind == "menu" and GameMenu.fits(def) -- the game's own list needs no page
	if not Page.works and not game then
		if Page.given_up then
			return as_text(id, def)
		end
		return net.emit("xel:ui:result", id, false)
	end
	if kind ~= "progress" then
		unpaint()
	end
	if kind ~= "progress" and modal.inventory then
		-- Asked from their pockets: left open, these would take the keys from what is asked.
		Page.hide("inventory")
		told_closed()
	end
	for _, other in kind == "progress" and { "progress" } or { "menu", "dialog" } do
		if asking[other] then
			net.emit("xel:ui:result", asking[other], false)
			asking[other] = nil
		end
		if other ~= kind then
			take_down(other)
		end
	end
	if kind ~= "progress" then
		closing = nil -- it takes the place of the one that was about to go. A bar takes nobody's
	end
	asking[kind] = id
	local function draw()
		if not Page.works then
			asking[kind] = nil
			return if Page.given_up then as_text(id, def) else net.emit("xel:ui:result", id, false)
		end
		local message = table.clone(def)
		message.open, message.id = true, id
		local holds = kind == "dialog" or (kind == "menu" and (def.hold == true or not MenuKeys.able()))
		if kind == "menu" then
			message.free, message.pad = not holds, Page.onPad
		end
		Page.show(kind, message, holds)
	end
	if game then
		TextUI.dismiss()
		if GameMenu.open(def, function(value)
			answer("menu", id, value)
		end, draw) then
			return Page.hide("menu") -- the page's own, which this one takes the place of
		end
	end
	if kind == "menu" then
		GameMenu.close()
	end
	draw()
end

net.on("xel:ui:menu", function(id, def)
	ask("menu", id, def, TextUI.menu)
end)
net.on("xel:ui:dialog", function(id, def)
	ask("dialog", id, def, TextUI.dialog)
end)
net.on("xel:ui:progress", function(id, def)
	put_away() -- an item used from the inventory: its bar would be over the page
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
			take_down(kind)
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
		take_down(kind)
	end
	TextUI.dismiss()
	if modal.edit then
		Page.hide("edit")
	end
	put_away()
end

-- At once, and all of it: the script hears that the player closed it.
local function shut_menu()
	local id = asking.menu
	if id then
		asking.menu = nil
		net.emit("xel:ui:result", id, false)
		take_down("menu")
	end
end

-- The keys of a menu that leaves the player free. The page has no keyboard then: it is
-- handed what was pressed.
local function roaming(): boolean
	return state.menu ~= nil and next(modal) == nil
end
on("tick", function()
	if not roaming() then
		return
	end
	local keys, pad = MenuKeys.read()
	if #keys == 0 then
		return
	end
	if Page.works then
		send({ action = "typed", free = true, keys = keys, pad = pad })
	elseif table.find(keys, "close") then
		shut_menu() -- the browser is starting again: they aren't stuck with it
	end
end)

-- A menu of a place closes when they walk away from it, and any menu they walk about with
-- when the game's own map or menu opens, whose keys are its own.
set_interval(250, function()
	local def = state.menu or TextUI.menuOpen() or GameMenu.menuOpen()
	if not def then
		return
	end
	local spot, gone = def.near, false
	if type(spot) == "table" and type(def.reach) == "number" then
		local self = me()
		local p = self and player(self.id)
		gone = p ~= nil and p.pos ~= nil and XEL.distance(spot, p.pos) > def.reach
	end
	if gone or (not def.hold and type(IsTitleOverlayOpen) == "function" and IsTitleOverlayOpen() == true) then
		shut_menu()
		if TextUI.menuOpen() then
			TextUI.dismiss()
		end
	end
end)

---------------------------------------------------------------------------
-- What the page sends back
---------------------------------------------------------------------------

local files_asked, files_told = false, false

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
		-- Once a visit: the page measures its own files against this version's sizes (files.luau).
		if not files_asked and type(UiFiles) == "table" then
			files_asked = true
			SendNUIMessage({ action = "files", files = UiFiles })
		end
	end)
	-- Those that came missing or short: said in their F9 console, and once to the server.
	route("unfocused", function(d)
		retake(d.pressed == true)
	end)
	route("files", function(d)
		if files_told or type(d.bad) ~= "table" or #d.bad == 0 then
			return
		end
		files_told = true
		local list = {}
		for i, f in d.bad do
			if i > 32 or type(f) ~= "table" or type(f.file) ~= "string" or not (type(UiFiles) == "table" and UiFiles[f.file]) then
				continue
			end
			local size = tonumber(f.size) or -1
			print(`XEL's page: resources/xel_core/{f.file} reached this game {if size < 0 then "missing" else `with {size} bytes instead of {UiFiles[f.file]}`}. Check that file on the server.`)
			table.insert(list, { file = f.file, size = size })
		end
		if #list > 0 then
			net.emit("xel:page:files", list)
		end
	end)
	route("characterSelect", function(d)
		Body.leaving()
		net.emit("xel:char:select", d.citizenid, d.look == true or nil)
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
		if look then
			Body.point(look, preset, roll, type(d.pieces) == "table" and d.pieces or nil, type(d.whole) == "table" and d.whole or nil)
		end
	end)
	route("characterDelete", function(d)
		net.emit("xel:char:delete", d.citizenid)
	end)
	route("inventoryMove", function(d)
		handle("move", d.from, d.fromSlot, d.to, d.toSlot, d.count)
	end)
	route("inventoryUse", function(d)
		net.emit("xel:inv:use", d.slot)
	end)
	route("inventoryFold", function()
		net.emit("xel:inv:fold")
	end)
	route("inventoryPartoff", function()
		net.emit("xel:inv:partoff")
	end)
	route("inventoryGive", function(d)
		handle("give", d.slot, d.count, d.target)
	end)
	route("inventoryDestroy", function(d)
		handle("destroy", d.slot, d.count)
	end)
	route("inventoryDrop", function(d)
		handle("drop", d.slot, d.count)
	end)
	-- The player arranges their screen (ui/edit.js): what they chose is theirs, and kept by the server for them.
	route("editOpen", function(d)
		Page.edit(d.scene)
	end)
	route("editSave", function(d)
		if type(d.ui) == "table" and Page.settings then
			Page.settings.ui = d.ui
			Places.try(nil)
			Options.try(nil)
			Page.init() -- for a page that is loaded again
			net.emit("xel:ui:save", d.ui)
		end
	end)
	route("editMap", function(d)
		Places.try(d.map) -- the blips follow while they choose
	end)
	route("editOptions", function(d)
		Options.try(d.options) -- so does what other resources put in /ui
	end)
	route("editClose", function()
		Places.try(nil)
		Options.try(nil)
		Page.hide("edit")
	end)
	route("inventoryClose", function()
		Page.closeInventory()
	end)
	route("inventoryKeys", function(d)
		field = walking and d.on == true
		focus()
	end)
	route("menuSelect", function(d)
		answer("menu", d.id, d.index)
	end)
	route("menuAt", function(d)
		if asking.menu and asking.menu == d.id then
			net.emit("xel:ui:at", d.id, d.index)
		end
	end)
	route("menuBack", function(d)
		answer("menu", d.id, "back")
	end)
	route("menuClose", function(d)
		if asking.menu and asking.menu == d.id then
			shut_menu()
		end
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
	-- It failed: this page is kept loaded otherwise. Loaded again by itself, a moment later should it fail over and over, and what
	-- was open is there once more ("ready").
	local again = 1
	on("nui_unloaded", function()
		Page.works = false
		focus()
		set_timeout(again * 1000, function()
			if not Page.works then
				SetNuiPersistent(true)
			end
		end)
		again = math.min(again * 2, 60)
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
		inventoryLayout = m.inventoryLayout,
		ui = m.ui,
		customize = m.customize,
		hudShift = m.hudShift,
		drive = m.drive,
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

-- The keys a menu names follow it too.
Page.onInput(function()
	if roaming() then
		send({ action = "typed", free = true, keys = {}, pad = Page.onPad })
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
	local key = m.keys[name]
	if type(key) == "string" and key ~= "" and input.pressed(key) then
		Page.onPad = false
		return true
	end
	if pad ~= nil and pad ~= "" and type(input.pad_pressed) == "function" and input.pad_pressed(pad) then
		Page.onPad = true -- which of the two they play with
		return true
	end
	return false
end

-- A text of the locales' "ui." ones, in the server's language, or the English one given.
function Page.word(key: string, english: string): string
	local locale = Page.settings and Page.settings.locale
	local text = type(locale) == "table" and locale[key]
	return if type(text) == "string" then text else english
end

-- The page has that long to say it is there (ui/main.js, "ready") once it is loaded. One that
-- doesn't is missing a file, or has one cut short: said in their F9 console and, once, to the
-- server, whose console says it with their name.
local PAGE_WAIT = 20
local page_told = false
local function page_failed()
	if not has_page or page_told then
		return
	end
	page_told = true
	print(`XEL's page did not load: no word from it in {PAGE_WAIT} s. Check that the files of resources/xel_core/ui/ are all there on the server, whole (index.html, main.js and the rest of resource.toml's files). Menus go through the chat meanwhile.`)
	net.emit("xel:page:failed")
end

net.on("xel:client:init", function(message)
	Page.settings = message
	Page.driveSettings(message.drive)
	Page.init()
	if has_page then
		SetNuiPersistent(true) -- loads it now and keeps it
	end
	set_timeout(PAGE_WAIT * 1000, function()
		if not Page.works then
			Page.given_up = true
			page_failed()
			if state.characters then
				ui.notify(Page.word("page_failed", "XEL's interface didn't open in your game: please tell the server's staff. Meanwhile, type /char in chat."), 15000)
			end
		end
	end)
end)

net.on("xel:client:characters", function(message)
	if message.open then
		-- A face of one's own needs a version of the multiplayer client that can make people.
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
			message.canLook = nil
		elseif message.onlyMade then
			-- Every new character makes their own face: the other looks aren't offered.
			for sex, list in message.models do
				local made = {}
				for _, m in list do
					if m.made then
						table.insert(made, m)
					end
				end
				if #made > 0 then
					message.models[sex] = made
				end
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

net.on("xel:client:charactersError", function(text)
	Body.stay()
	if Page.works then
		send({ action = "charactersError", text = text })
	else
		ui.notify(text, 8000)
	end
end)

-- The edit mode, on the inventory or on the HUD. Not on the list of characters, and not while they are down.
function Page.edit(scene: any)
	if not Page.works then
		return ui.notify("This needs the interface, which can't open here.", 6000)
	end
	if XEL.player and not Body.down and not modal.edit and Page.settings and Page.settings.customize ~= false then
		Page.show("edit", { open = true, scene = (scene == "hud" or scene == "map") and scene or "inventory", elsewhere = painting() or nil, map = Places.kinds(), options = Options.list() }, true)
	end
end
net.on("xel:client:edit", function(scene)
	Page.edit(scene == "map" and "map" or "hud")
end)

function Page.closeInventory()
	Page.hide("inventory")
	told_closed()
end

net.on("xel:client:inventory", function(message)
	if message.open and message.n then
		if message.n <= closed_opening then
			return
		end
		opening = message.n
	end
	Body.still(message.open == true and message.still == true)
	-- With a gamepad only if it says so: this page knows how to be used with one, another may not.
	if message.open and painting() and (painter_pad or not Page.onPad) then
		message.pad = Page.onPad or nil
		local ok, taken = pcall(call, painter, "showInventory", message)
		if ok and taken == true then
			painted = true
			if modal.inventory then
				Page.hide("inventory")
			end
			return
		end
	end
	if painted then
		painted = false
		pcall(call, painter, "closeInventory")
	end
	if message.open and Page.works then
		if not modal.inventory then
			-- On foot, with mouse and keyboard, where the platform can keep single controls from the game.
			walking = Page.settings ~= nil and Page.settings.walk == true and not Page.onPad and MenuKeys.able() and Body.onFoot()
			field = false
		end
		message.free = walking
		Page.show("inventory", message, true)
	elseif message.open then
		ui.notify("The inventory needs the interface, which can't open here.", 6000)
		told_closed()
	else
		Page.hide("inventory")
	end
end)

-- Focus can be lost to the console, or refused while it is open.
set_interval(700, focus)

local function keep_quiet()
	Body.quiet(if now() < screen_until then screen_quiet else 0)
end
set_interval(500, keep_quiet)

-- For a loading screen, in this game: up (true), gone (false), or only asking (nil). With
-- `quiet`, the camera waits that many metres up while it is: give 0 just before the picture
-- shows, and with `arrive` it comes down in one shot of that many milliseconds. Its answer: whether the game is ready behind it, and what it should look and read like.
if type(provide) == "function" then
	provide("loadingScreen", function(up, quiet, arrive)
		if up == true then
			screen_until = now() + 3 -- a screen that stops answering leaves by itself
			quiet = tonumber(quiet)
			screen_quiet = if quiet and quiet == quiet then math.clamp(quiet, 0, 1000) else 0
			arrive = tonumber(arrive)
			if arrive and arrive > 0 and not screen_going then
				screen_going = true
				Body.arrive(math.min(arrive, 10000))
			end
		elseif up == false then
			screen_until, screen_going = 0, false
			Body.land()
		end
		focus()
		keep_quiet()
		local m = Page.settings
		return {
			joined = Page.joined == true or XEL.player ~= nil,
			language = m and m.language or nil,
			accent = m and m.theme and m.theme.accent or nil,
			-- Why it may never be ready, for a screen that gives up: no word from the server yet, or no page.
			settings = m ~= nil,
			page = Page.works,
		}
	end)
end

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
