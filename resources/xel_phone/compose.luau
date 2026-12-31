-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Writing with the phone in hand: what is typed shows in the phone's own page, in the place it is written in, with the keys
-- that send it and give it up. The keys are those of what the player uses, the keyboard or a controller.
--
-- PHONE_WRITE(ask): (string?, string)   waits; what they wrote (nothing: ""), nil if they gave up; then what was in the field
--   ask: what     its name ("To")
--        verb     what sending it does, a key of Config.text ("send")
--        most     letters
--        show     how the page draws it, now and then as they type: show(field), and show(nil) at the end. field: {what, text, send,
--                 stop}, `text` with its cursor, `send` and `stop` the keys in words. Without it, the button beside the phone has it all
--        fits     letters the page has room for: the end of a longer one shows
--        every    seconds between two drawings, for a page where the rest moves a little each time
--        hint     what an empty field says
--        text     what is in it already: a draft
--        next     a question right after another one, not opened by a button
--        keep     another one may follow: the field stays, saying to wait, until the page is drawn otherwise
--        over     a key of Config.text for what giving up does; "cancel" without it
--        idle     seconds after which the field closes by itself when nothing is in it: they walk again without a key to press
-- PHONE_STOP()                         gives up what they write, if there is nothing in it
-- PHONE_WRITING(): boolean
-- PHONE_KEY(key, verb): string         a key and what it does, both keys of Config.text: "Enter: send"
-- PHONE_WROTE(): number                seconds since the last time they wrote: the press that ended it is no other one
-- PHONE_BUTTONED(): boolean            a button of ours stands beside the phone: Enter is for that one
-- PHONE_AWAY(): boolean                the phone was put away, or never came out
-- PHONE_PAD(): boolean                 a controller was the last thing they used
-- PHONE_BUTTON(who, words?, click?): boolean   each tick: a button of ours beside the phone, or none; whether it was just pressed.
--                                      `click`: the left mouse button is a press of it too (it does something else on some pages)

local SECONDS = 120 -- without a letter, it is given up
local AGAIN = 0.5 -- seconds: the button that sends is the one that opens, and one press must not do both
local FIRST, EVERY = 0.6, 0.2 -- seconds: the page changes its other rows first; then the field can be drawn again, no faster
local BYTES, BUTTON = 240, 60 -- of a field in a page, of the button's words
local CURSOR = "|"
local PAD_BUTTONS = { "a", "b", "x", "y", "up", "down", "left", "right", "lb", "rb" }
local ACTIONS = { "INPUT_GAME_MENU_CANCEL", "INPUT_GAME_MENU_ACCEPT", "INPUT_GAME_MENU_UP", "INPUT_GAME_MENU_DOWN", "INPUT_GAME_MENU_LEFT", "INPUT_GAME_MENU_RIGHT",
	"INPUT_FRONTEND_CANCEL", "INPUT_FRONTEND_ACCEPT", "INPUT_FRONTEND_RRIGHT", "INPUT_FRONTEND_RDOWN" } -- the phone's own
local KEYS = { "w", "a", "s", "d", "e", "f", "r", "space", "shift", "enter", "escape", "up", "down", "left", "right" }

local now_writing -- what was asked, and {letters, done, from, till, draw}
local ended = -AGAIN
local button, holder = nil, nil -- the one shown, and who asked for it
local on_pad = false
local used = false -- a press on the phone while the game said it was away: it was seen to go on saying so with the phone in the hand

local function pair(key: string, verb: string): string
	return (PHONE_SAY("keyDoes"):gsub("{(%a+)}", { key = key, verb = verb }))
end

local function key_words(key: string, verb: string): string
	return pair(PHONE_SAY(key), PHONE_SAY(verb))
end
PHONE_KEY = key_words

-- The end of what is written, where they type: so many letters, and no more bytes than fit.
local function tail(letters, most: number, bytes: number): string
	local from, size = #letters + 1, 0
	while from > 1 and #letters - from + 1 < most and size + #letters[from - 1] <= bytes do
		from -= 1
		size += #letters[from]
	end
	return (if from > 1 then "\u{2026}" else "") .. table.concat(letters, "", from)
end

local function draw(line)
	line.draw = nil
	line.drawn = now()
	-- The button beside the phone: the game draws its key, which on a keyboard isn't the one that sends. So there is none then, when the
	-- page says it.
	local words = PHONE_SAY(line.verb)
	if not on_pad then
		words = `{words} ({PHONE_SAY("keySend")})`
	end
	if not line.show then
		words = pair(words, tail(line.letters, 40, BUTTON - #pair(words, "") - 4) .. CURSOR) -- 4: the cursor, and what says there is more before
	end
	local beside = if line.show and not on_pad then nil else words
	if beside ~= line.button then
		line.button = beside
		pcall(ui.prompt, beside)
	end
	if line.show then
		local empty = #line.letters == 0
		line.show({
			what = line.what,
			text = if empty then `{CURSOR} {if on_pad then PHONE_SAY("typeOnKeyboard") else line.hint or PHONE_SAY("typeHere")}` else tail(line.letters, line.fits or 140, BYTES) .. CURSOR,
			send = key_words(if on_pad then "padSend" else "keySend", line.verb),
			stop = key_words(if on_pad then "padStop" else "keyStop", line.over or "cancel"),
		})
	end
end

-- Not before the page is ready for it, and not at every letter.
local function again(line)
	line.draw = line.draw or math.max(line.from + FIRST, line.drawn + (line.every or EVERY))
end

-- The phone does nothing by itself while they write: B would leave the page with it, too. Nor does it take the end of the press that
-- ended it. What the buttons do is blocked, not the buttons: those were seen to come through hidden.
local hidden = false
local function hide(on_: boolean)
	if hidden ~= on_ and type(input.block) == "function" then
		hidden = on_
		for _, one in ACTIONS do
			pcall(input.block, one, on_, "phone")
		end
	end
end

local function finish(sent: boolean)
	local line = now_writing
	if not line then
		return
	end
	now_writing, ended = nil, now()
	input.text(false)
	input.capture(false)
	pcall(ui.prompt)
	local text = XEL.trim(table.concat(line.letters))
	if line.show then
		if sent and line.keep then
			line.show({ what = line.what, text = tail(line.letters, line.fits or 140, BYTES), send = PHONE_SAY("wait") })
		else
			line.show(nil)
		end
	end
	line.done(if sent then text else nil, text)
end

function PHONE_WRITING(): boolean
	return now_writing ~= nil
end

function PHONE_STOP()
	if now_writing and #now_writing.letters == 0 then
		finish(false)
	end
end

function PHONE_WROTE(): number
	return now() - ended
end

function PHONE_BUTTONED(): boolean
	return button ~= nil
end

function PHONE_AWAY(): boolean
	return not used and type(phone.state) == "function" and phone.state() == -1
end

function PHONE_PAD(): boolean
	return on_pad
end

function PHONE_BUTTON(who: string, words: string?, click: boolean?): boolean
	if now_writing then
		button, holder = nil, nil -- its own has the place
		return false
	elseif not words then
		if holder == who then
			button, holder = nil, nil
			pcall(ui.prompt)
		end
		return false
	end
	if button ~= words or holder ~= who then
		button, holder = words, who
		pcall(ui.prompt, words)
	end
	local ok, there = pcall(ui.prompt_pressed)
	return (ok and there == true) or input.pad_pressed("a") or input.pressed("enter") or input.pressed("space") or (click == true and input.pressed("mouse1"))
end

function PHONE_WRITE(ask): (string?, string)
	-- Right after the first question the keys still count as held, by us.
	if now_writing or not ask.next and (now() - ended < AGAIN or input.overlay_busy()) then
		return nil, ask.text or ""
	end
	local co = coroutine.running()
	local line = table.clone(ask)
	line.letters, line.from, line.till, line.erased = {}, now(), now() + (ask.idle or SECONDS), now()
	for _, code in utf8.codes(utf8.len(ask.text or "") and ask.text or "") do
		table.insert(line.letters, utf8.char(code))
	end
	line.done = function(text, left)
		set_timeout(0, function() -- out of the tick's own work
			local ok, why = coroutine.resume(co, text, left)
			if not ok then
				print("xel_phone: " .. tostring(why))
			end
		end)
	end
	now_writing = line
	input.capture(true)
	input.text(true)
	hide(true)
	draw(line)
	return coroutine.yield()
end

local function device(typed: boolean)
	local was = on_pad
	if typed then
		on_pad = false
	else
		for _, one in PAD_BUTTONS do
			if input.pad_pressed(one) then
				on_pad = true
				return was ~= on_pad
			end
		end
		for _, one in KEYS do
			if input.pressed(one) then
				on_pad = false
				break
			end
		end
	end
	return was ~= on_pad
end

on("tick", function()
	if used and phone.state() ~= -1 then
		used = false -- it says so again
	end
	local line = now_writing
	local text = line and input.typed() or ""
	local other = device(text ~= "")
	if not line then
		if hidden and now() - ended >= AGAIN then
			hide(false)
		end
		return
	elseif other then
		again(line)
	end
	local open = now() - line.from >= AGAIN
	for _, code in utf8.codes(utf8.len(text) and text or "") do
		if code == 13 or code == 10 then
			if open or line.typed then
				return finish(true)
			end
		elseif code == 27 then
			return finish(false)
		elseif code == 8 then
			if not table.remove(line.letters) and now() - line.erased >= AGAIN then
				return finish(false) -- it goes back, as everywhere in the phone; not at the end of what it erased, held down
			end
			line.erased = now()
		elseif code == 32 and #line.letters == 0 then
			continue -- the space bar opens it too, held or not
		elseif code >= 32 and code ~= 127 and #line.letters < line.most then
			table.insert(line.letters, utf8.char(code))
			line.typed = true
		end
	end
	if text ~= "" then -- a key can come with the text or without it, as the platform has it
		line.till = now() + (if #line.letters == 0 and line.idle then line.idle else SECONDS)
		again(line)
	elseif open and (input.pad_pressed("a") or input.pressed("enter")) then
		return finish(true)
	elseif input.pad_pressed("b") or input.pressed("escape") or now() > line.till or PHONE_AWAY() then
		return finish(false) -- the phone went away with what they were writing it on
	end
	if line.draw and now() >= line.draw then
		draw(line)
	end
end)

-- They left the page they were writing on.
table.insert(PHONE_HEARS, function(e): boolean
	if e.kind == "exit" then
		used = false
	elseif PHONE_AWAY() and (e.kind == "select" or e.kind == "launch" or e.kind == "row" or e.kind == "focus") then
		used = true
	end
	if now_writing and (e.kind == "back" or e.kind == "exit" or (e.kind == "focus" and e.action == nil)) then
		finish(false)
	end
	return false
end)

XEL.on("playerUnloaded", function()
	finish(false)
end)
