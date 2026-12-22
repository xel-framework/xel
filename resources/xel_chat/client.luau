-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The chat in the game. This side reads the keyboard itself and tells the page what to
-- draw: no text field in the browser, so nothing to click before typing.

local MOST = 250 -- characters in the line being typed (the server has its own limit)
local KEEP = 50 -- lines kept to show again

local settings = nil -- what the server said at `xel_chat:init`
local screen_choice = { tags = true } -- what the player chose in /ui: size, height and fade (nil: as it is), tags
local words = {}

local lines = {} -- {message, at}, oldest first
local works, given_up = false, type(SendNUIMessage) ~= "function"

local opened = false
local opener, opened_at = nil, 0 -- the key that opened it, whose letter comes a moment later
local letters = {} -- the line being typed, one entry per character
local caret = 0 -- how many of them are before it
local anchor = nil -- where the chosen part begins or ends, the caret being its other end
local sent, recall, draft = {}, nil, nil -- earlier lines, and where we are in them
local commands_here = {} -- {name, help, usage, details}, by name
local picked = 1 -- which suggestion is lit

---------------------------------------------------------------------------
-- Showing
---------------------------------------------------------------------------

local function send(message)
	if works then
		SendNUIMessage(message)
	end
end

local function typed_text(): string
	return table.concat(letters)
end

-- What the line being typed could become: the commands that begin so, or how to use
-- the one that is there already.
local function suggestions()
	local text = typed_text()
	local start = text:match("^/(%S*)$")
	local found = {}
	if start then
		start = start:lower()
		for _, c in commands_here do
			if c.name:sub(1, #start) == start then
				table.insert(found, c)
			end
		end
		return found, true
	end
	local name = text:match("^/(%S+)%s")
	for _, c in commands_here do
		if name and c.name == name:lower() then
			table.insert(found, c)
		end
	end
	return found, false
end

local ROWS = 6

local function draw_suggestions()
	local found, choosing = suggestions()
	if #found == 0 then
		return send({ action = "suggest", items = {} })
	end
	picked = math.clamp(picked, 1, #found)
	local first = math.clamp(picked - ROWS // 2, 1, math.max(1, #found - ROWS + 1))
	local items = {}
	for i = first, math.min(#found, first + ROWS - 1) do
		local c = found[i]
		-- The usage repeats the command's name: the page shows them side by side.
		local usage = type(c.usage) == "string" and c.usage:gsub("^/?%S+%s*", "") or ""
		table.insert(items, { name = "/" .. c.name, usage = usage, help = c.help })
	end
	send({ action = "suggest", items = items, at = choosing and picked - first + 1 or nil })
end

-- Without the page: the platform's own text panel.
local function draw_panel()
	if not given_up then
		return
	end
	local rows = {}
	local t = now()
	local fade = screen_choice.fade or settings and settings.fadeSeconds or 8
	for i = math.max(1, #lines - 7), #lines do
		local m = lines[i].message
		if opened or t - lines[i].at < fade then
			local who = m.to and "> " .. m.to or m.author
			table.insert(rows, { spans = { { 1, (who and who .. ": " or "") .. tostring(m.text), m.kind == "system" and "dim" or "text" } } })
		end
	end
	if opened then
		table.insert(rows, { band = "selected", spans = { { 1, typed_text() .. "_", "value" } } })
	end
	if #rows == 0 then
		ui.hide("left")
	else
		ui.show("left", 70, rows)
	end
end

-- The chosen part: how many letters are before it, and before its end. Nil without one.
local function chosen(): (number?, number?)
	if anchor and anchor ~= caret then
		return math.min(anchor, caret), math.max(anchor, caret)
	end
	return nil
end

-- Takes the chosen part out. False when there was none.
local function erase(): boolean
	local from, to = chosen()
	anchor = nil
	if not from then
		return false
	end
	for _ = from + 1, to do
		table.remove(letters, from + 1)
	end
	caret = from
	return true
end

local function redraw()
	local from, to = chosen()
	send({ action = "typing", text = typed_text(), caret = caret, from = from, to = to })
	draw_suggestions()
	draw_panel()
end

local function show(message)
	if type(message) ~= "table" or type(message.text) ~= "string" then
		return
	end
	table.insert(lines, { message = message, at = now() })
	if #lines > KEEP then
		table.remove(lines, 1)
	end
	local out = table.clone(message)
	out.action = "line"
	send(out)
	draw_panel()
end

local function note(text: string)
	show({ kind = "system", text = text })
end

---------------------------------------------------------------------------
-- Opening and closing
---------------------------------------------------------------------------

local function close()
	if not opened then
		return
	end
	opened = false
	input.text(false)
	input.capture(false)
	letters, caret, anchor, recall, draft = {}, 0, nil, nil, nil
	send({ action = "open", open = false })
	draw_panel()
end

local function open(start: string)
	-- Someone on the ground has their keys held by the core, and may still call for help.
	local down = XEL.player and XEL.player.metadata.isDead
	if input.overlay_busy() and not down then
		return -- a menu, the console, another page
	end
	opened = true
	opener, opened_at = start == "/" and "/" or "t", now()
	input.capture(true)
	input.text(true)
	letters, caret, anchor, recall, draft, picked = {}, 0, nil, nil, nil, 1
	for _, code in utf8.codes(start) do
		table.insert(letters, utf8.char(code))
		caret += 1
	end
	send({ action = "open", open = true, command = start ~= "" })
	redraw()
end

local function put(text: string)
	letters, caret = {}, 0
	for _, code in utf8.codes(text) do
		table.insert(letters, utf8.char(code))
	end
	caret, anchor = #letters, nil
end

local function submit()
	local text = XEL.trim(typed_text())
	close()
	if text == "" or text == "/" then
		return
	end
	if sent[#sent] ~= text then
		table.insert(sent, text)
		if #sent > 30 then
			table.remove(sent, 1)
		end
	end
	if text:sub(1, 1) == "/" then
		execute(text:sub(2))
	else
		net.emit("xel_chat:say", text)
	end
end

---------------------------------------------------------------------------
-- The keyboard
---------------------------------------------------------------------------

-- The player's own key for it, as set in the platform's settings.
local function action(id: string, key: string): boolean
	if type(input.action_pressed) == "function" then
		return input.action_pressed(id)
	end
	return input.pressed(key)
end

-- One step back or forward in what was sent before; past the newest: what was being typed.
local function remember(step: number)
	if #sent == 0 then
		return
	end
	if recall == nil then
		if step > 0 then
			return
		end
		draft, recall = typed_text(), #sent + 1
	end
	recall = math.max(1, recall + step)
	if recall > #sent then
		put(draft or "")
		recall, draft = nil, nil
	else
		put(sent[recall])
	end
end

local function complete()
	local found, choosing = suggestions()
	local c = choosing and #found > 0 and found[math.clamp(picked, 1, #found)]
	if c then
		put("/" .. c.name .. " ")
		picked = 1
	end
end

-- A key that is held down goes again by itself, as everywhere else: after a moment, then
-- fast, and several at once when a frame took long.
local DELAY, EVERY = 0.4, 0.035
local again = {} -- key -> when it is due next

local function struck(key: string): number
	if input.pressed(key) then
		again[key] = now() + DELAY
		return 1
	end
	local due = again[key]
	if not due or not input.down(key) then
		again[key] = nil
		return 0
	end
	local n = 0
	while due <= now() and n < 10 do
		due += EVERY
		n += 1
	end
	again[key] = math.max(due, now())
	return n
end

-- Where the caret goes. With shift, the letters on the way are chosen; without, the
-- choice ends, and left and right go to its edges.
local function go(to: number, by_step: boolean?)
	local from, till = chosen()
	if input.down("shift") then
		anchor = anchor or caret
	else
		if from and by_step then
			to = to < caret and from or till
		end
		anchor = nil
	end
	caret = math.clamp(to, 0, #letters)
end

-- Moving in the line, and in the lists. True when something changed.
local function moved(): boolean
	local left, right, delete = struck("left"), struck("right"), struck("delete")
	if left + right > 0 then
		go(caret - left + right, true)
		return true
	elseif delete > 0 then
		if not erase() then
			for _ = 1, math.min(delete, #letters - caret) do
				table.remove(letters, caret + 1)
			end
		end
		return true
	elseif input.pressed("home") then
		go(0)
		return true
	elseif input.pressed("end") then
		go(#letters)
		return true
	elseif input.pressed("tab") then
		complete()
		return true
	elseif input.pressed("up") or input.pressed("down") then
		local step = input.pressed("up") and -1 or 1
		local found, choosing = suggestions()
		-- A command half typed: the arrows walk the list. Else they walk what was sent.
		if choosing and recall == nil and #letters > 1 and #found > 1 then
			picked = (picked - 1 + step) % #found + 1
		else
			remember(step)
		end
		return true
	end
	return false
end

local function type_in(code: number): boolean
	if code == 13 or code == 10 then
		submit()
		return false
	elseif code == 27 then
		close()
		return false
	elseif code == 8 then
		if not erase() and caret > 0 then
			table.remove(letters, caret)
			caret -= 1
		end
	elseif code >= 32 and code ~= 127 and (#letters < MOST or chosen()) then
		erase()
		caret += 1
		table.insert(letters, caret, utf8.char(code))
	else
		return true
	end
	picked, recall, draft = 1, nil, nil
	return true
end

-- Pasting. Only a page may read the clipboard, and only while it has the keyboard: it gets
-- it for a moment, and gives back what the keys brought.
local pasting = nil -- till when
local copying = nil -- what a page is putting in the clipboard

local function stop_pasting()
	if pasting then
		pasting, copying = nil, nil
		SetNuiFocus(false, false)
		send({ action = "paste", on = false })
	end
end

local function start_pasting(copied: string?)
	if not works or pasting or type(SetNuiFocus) ~= "function" then
		return
	end
	pasting = now() + 4
	SetNuiFocusKeepInput(true)
	SetNuiFocus(true, false)
	copying = copied
	send({ action = "paste", on = true, copy = copied })
end

local function insert(text: string)
	erase()
	for _, code in utf8.codes(text) do
		if code >= 32 and code ~= 127 and #letters < MOST then
			caret += 1
			table.insert(letters, caret, utf8.char(code))
		end
	end
	picked, recall, draft = 1, nil, nil
end

on("tick", function()
	if pasting and (not opened or now() > pasting) then
		stop_pasting()
	end
	if not opened then
		if settings == nil and now() < 10 then
			return -- without its look for now; without it for good if the core is in trouble
		end
		if action("chat", "t") then
			open("")
		elseif action("command_chat", "slash") then
			open("/")
		end
		return
	end
	local text = input.typed()
	-- That letter isn't for the line, whatever frame it comes in. Nobody types one so soon.
	if opener and text ~= "" then
		if now() - opened_at < 0.15 then
			text = text:sub((utf8.offset(text, 2)) or #text + 1)
		end
		opener = nil
	end
	for _, code in utf8.codes(text) do
		type_in(code)
		if not opened then
			return -- sent, or given up: what follows isn't for a closed line
		end
	end
	-- The platform gives these two as text as well; not on every keyboard.
	if input.pressed("enter") then
		return submit()
	elseif input.pressed("escape") then
		return close()
	end
	if input.down("ctrl") then
		if input.pressed("v") then
			start_pasting()
		elseif input.pressed("a") then
			anchor, caret = 0, #letters
			redraw()
		elseif input.pressed("c") or input.pressed("x") then
			local from, to = chosen()
			if from then
				start_pasting(table.concat(letters, "", from + 1, to))
				if input.pressed("x") then
					erase()
				end
				redraw()
			end
		end
	end
	if input.pressed("pageup") then
		send({ action = "scroll", by = 5 })
	elseif input.pressed("pagedown") then
		send({ action = "scroll", by = -5 })
	end
	if moved() or text ~= "" then
		redraw()
	end
end)

---------------------------------------------------------------------------
-- What comes in
---------------------------------------------------------------------------

net.on("chat:add", show)
on("chat:add", show)

-- The other usual way to say it, `chat:addMessage`: {args = {"name", "text"}} or {"text"}.
local function from_args(message)
	if type(message) == "string" then
		return note(message)
	end
	local args = type(message) == "table" and message.args
	if type(args) == "table" and args[1] ~= nil then
		local two = args[2] ~= nil
		show({
			kind = "system",
			author = two and tostring(args[1]) or nil,
			text = tostring(two and args[2] or args[1]),
			color = type(message.color) == "table" and message.color or nil,
		})
	end
end
on("chat:addMessage", from_args)

on("server_notice", function(text)
	note(tostring(text))
end)

net.on("chat:suggestions", function(list)
	commands_here = {}
	local seen = {}
	local function add(c)
		if type(c) == "table" and type(c.name) == "string" and not seen[c.name] then
			seen[c.name] = true
			table.insert(commands_here, c)
		end
	end
	-- Those of resources in this game first: it is they that run.
	for _, c in commands() do
		add(c)
	end
	for _, c in type(list) == "table" and list or {} do
		add(c)
	end
	table.sort(commands_here, function(a, b)
		return a.name < b.name
	end)
	if opened then
		draw_suggestions()
	end
end)

local function clear()
	table.clear(lines)
	send({ action = "clear" })
	draw_panel()
end

local function help(_, args)
	local name = args[1] and args[1]:gsub("^/", ""):lower()
	if not name then
		local names = {}
		for _, c in commands_here do
			table.insert(names, "/" .. c.name)
		end
		return note(((words.commands or "{list}"):gsub("{list}", function()
			return table.concat(names, ", ")
		end)))
	end
	for _, c in commands_here do
		if c.name == name then
			note(`{c.usage ~= "" and c.usage or "/" .. c.name}: {c.help}`)
			for _, line in type(c.details) == "table" and c.details or {} do
				note("  " .. tostring(line))
			end
			return
		end
	end
	note(((words.unknown or "/{name}?"):gsub("{name}", function()
		return name
	end)))
end

-- Again once the server has said its language.
local function declare()
	register_command("clear", clear, { help = words.clear or "Empties your chat", usage = "/clear" })
	register_command("help", help, { help = words.help or "The commands you may use", usage = "/help [command]" })
end
declare()

---------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------

local zone = 0

local function init()
	if settings then
		send({
			action = "init",
			theme = settings.theme,
			fadeSeconds = settings.fadeSeconds,
			locale = settings.locale,
			safeZone = zone,
		})
		send({ action = "options", size = screen_choice.size, height = screen_choice.height, fade = screen_choice.fade, tags = screen_choice.tags })
	end
end

---------------------------------------------------------------------------
-- Its tab in /ui, the screen of xel_core: how big the chat is, how tall, how long lines stay, and the staff's tags
---------------------------------------------------------------------------

local function page_word(key: string): string
	local all = settings and settings.locale
	return type(all) == "table" and type(all[key]) == "string" and all[key] or key
end

-- What the owner lets players set (config.luau, `screen`, as the server said): a field, or none at all.
local function allowed(id: string): boolean
	local screen = settings and settings.screen
	return type(screen) == "table" and screen[id] == true
end

local function offer()
	local all = {
		{ id = "size", label = page_word("option_size"), kind = "range", min = 70, max = 150, step = 10, now = 100, unit = "%" },
		{ id = "height", label = page_word("option_height"), kind = "range", min = 40, max = 160, step = 10, now = 100, unit = "%" },
		{ id = "fade", label = page_word("option_fade"), kind = "range", min = 2, max = 120, step = 2, now = settings and settings.fadeSeconds or 8, unit = " s" },
		{ id = "tags", label = page_word("option_tags"), kind = "check", now = true },
	}
	local out = {}
	for _, f in all do
		if allowed(f.id) then
			table.insert(out, f)
		end
	end
	return out
end

-- What the player chose, as xel_core says: on the page at once. What the owner doesn't let them set stays as it is.
local function choose(values: any)
	if type(values) ~= "table" then
		return
	end
	screen_choice = {
		size = allowed("size") and tonumber(values.size) or nil,
		height = allowed("height") and tonumber(values.height) or nil,
		fade = allowed("fade") and tonumber(values.fade) or nil,
		tags = not allowed("tags") or values.tags ~= false,
	}
	send({ action = "options", size = screen_choice.size, height = screen_choice.height, fade = screen_choice.fade, tags = screen_choice.tags })
end

if type(provide) == "function" and type(call) == "function" then
	provide("screenChosen", function(values)
		choose(values)
		return true
	end)
	set_interval(3000, function()
		local fields = settings and offer()
		if fields and #fields > 0 then
			choose((call("xel_core", "screenOptions", "xel_chat", page_word("options"), fields)))
		end
	end)
end

-- The player moved their HUD (/hudzone): the chat stays under it.
local function follow()
	local wanted = XEL.player and tonumber(XEL.player.metadata.hudZone) or 0
	if wanted ~= zone then
		zone = wanted
		init()
	end
end
XEL.on("playerLoaded", follow)
XEL.on("playerUpdated", follow)

net.on("xel_chat:init", function(message)
	settings = message
	words = message.words or {}
	declare()
	init()
end)

if type(SendNUIMessage) == "function" then
	RegisterNUICallback("pasted", function(data, cb)
		cb({ ok = true })
		local was_copying = copying ~= nil
		stop_pasting()
		local text = type(data) == "table" and data.text
		if opened and not was_copying and type(text) == "string" and utf8.len(text) then
			insert((text:gsub("%s+", " ")))
			redraw()
		end
	end)
	RegisterNUICallback("ready", function(_, cb)
		cb({ ok = true })
		works, given_up = true, false
		ui.hide("left")
		init()
		-- The browser was started again: what was there comes back.
		for _, line in lines do
			local out = table.clone(line.message)
			out.action = "line"
			send(out)
		end
		if opened then
			send({ action = "open", open = true, command = letters[1] == "/" })
			redraw()
		end
	end)
	on("nui_unloaded", function()
		works = false
	end)
	SetNuiPersistent(true)
	set_timeout(20000, function()
		given_up = not works
	end)
end

-- Until the server answers: the core may still be opening its database.
local function hello()
	if settings == nil then
		net.emit("xel_chat:hello")
	end
end
on("resource_started", hello)
set_interval(2000, hello)
set_interval(1000, draw_panel) -- lines fade in the panel too

on("resource_stopping", close)
