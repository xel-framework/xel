-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Writing a line with the phone in hand: what is typed shows in the game's own box, and its own button sends it.
--
-- PHONE_WRITE(what, most, next?): string?    waits; what they wrote (nothing: ""), nil if they gave up. `most`: letters;
--                                            `next`: a second question right after the first, not opened by a button
-- PHONE_WRITING(): boolean
-- PHONE_BUTTON(who, words?): boolean   each tick: a button of ours beside the phone, or none; whether it was just pressed

local SHOWN = 150 -- bytes of it in the box: its end, where they type
local SECONDS = 120 -- without a letter, it is given up

local AGAIN = 0.5 -- seconds: the button that sends is the one that opens, and one press must not do both

local now_writing -- {what, most, letters, done, from, till}
local ended = -AGAIN
local button, holder = nil, nil -- the one shown, and who asked for it

local function box(line)
	local text = table.concat(line.letters)
	if #text > SHOWN then
		local from = #text - SHOWN + 1
		while bit32.band(text:byte(from), 0xC0) == 0x80 do
			from += 1
		end
		text = "..." .. text:sub(from)
	end
	-- "~" is an order to the game's own boxes.
	pcall(ui.game_notice, "tip", `{line.what} ({#line.letters}/{line.most}): {text:gsub("~", "-")}_`, nil, SECONDS)
end

local function finish(text: string?)
	local line = now_writing
	if not line then
		return
	end
	now_writing, ended = nil, now()
	input.text(false)
	input.capture(false)
	pcall(ui.prompt)
	pcall(ui.game_notice, "tip", PHONE_SAY(if text then "wait" else "givenUp"), nil, 2) -- takes the box's place; the server hasn't said yes yet
	line.done(text)
end

function PHONE_WRITING(): boolean
	return now_writing ~= nil
end

function PHONE_BUTTON(who: string, words: string?): boolean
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
	return (ok and there == true) or input.pad_pressed("a") or input.pressed("enter")
end

function PHONE_WRITE(what: string, most: number, next: boolean?): string?
	if now_writing or type(ui.game_notice) ~= "function" then
		return nil
	end
	-- Right after the first question the keys still count as held, by us.
	if not next and (now() - ended < AGAIN or input.overlay_busy()) then
		return nil
	end
	local co = coroutine.running()
	now_writing = {
		what = what, most = most, letters = {}, from = now(), till = now() + SECONDS,
		done = function(text)
			set_timeout(0, function() -- out of the tick's own work
				local ok, why = coroutine.resume(co, text)
				if not ok then
					print("xel_phone: " .. tostring(why))
				end
			end)
		end,
	}
	input.capture(true)
	input.text(true)
	pcall(ui.prompt, PHONE_SAY("send"))
	box(now_writing)
	return coroutine.yield()
end

on("tick", function()
	local line = now_writing
	if not line then
		return
	end
	local open = now() - line.from >= AGAIN
	local text = input.typed()
	for _, code in utf8.codes(utf8.len(text) and text or "") do
		if code == 13 or code == 10 then
			if open then
				return finish(XEL.trim(table.concat(line.letters)))
			end
		elseif code == 27 then
			return finish(nil)
		elseif code == 8 then
			table.remove(line.letters)
		elseif code >= 32 and code ~= 127 and #line.letters < line.most then
			table.insert(line.letters, utf8.char(code))
		end
	end
	if text ~= "" then
		line.till = now() + SECONDS
		box(line)
	elseif open and input.pad_pressed("a") then
		finish(XEL.trim(table.concat(line.letters)))
	elseif input.pad_pressed("b") or now() > line.till or (type(phone.state) == "function" and phone.state() == -1) then
		finish(nil) -- the phone went away with what they were writing it on
	end
end)

XEL.on("playerUnloaded", function()
	finish(nil)
end)
