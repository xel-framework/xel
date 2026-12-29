-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Messages between players, on the phone's own conversations: the list with each last line, one open with its bubbles and photos,
-- and the contacts, since the stock app for them crashes the game. The server keeps them all, and decides what is sent.

local NAME, SCREEN = "messages", "de4c1007" -- the stock screen it borrows, which goes from the phone while ours is there

if not Config.messages or type(phone) ~= "table" or type(phone.screen_messages) ~= "function" then
	return
end

local THREADS, ROWS = 24, 40 -- shown at most: conversations, and rows of one
local BYTES = 255 -- of one bubble; a longer message goes on in the next
local LETTERS, NAME_LETTERS = 250, 40 -- until the server says
local APART = 3600000 -- milliseconds between two messages: the hour is written again
local AGAIN = 1 -- seconds before the same is read again
local LATER = { not_ready = true, slow_down = true, timeout = true, database = true } -- worth asking again for

local say = PHONE_SAY
local loaded = 0 -- counts the characters: an answer for the last one is dropped
local tile = nil -- our app's id
local limits, number = {}, nil
local without = nil -- why there is no number, in the server's words
local threads, contacts, names = {}, {}, {} -- names: number -> contact
local talk = nil -- the open conversation: {id, messages}
local book = false -- the list is of the contacts, not of the conversations
local stale, reading, last = false, false, -AGAIN

local function tell(why)
	XEL.notify(PHONE_WORDS and PHONE_WORDS[why] or say("failed"))
end

---------------------------------------------------------------------------
-- What the screen shows
---------------------------------------------------------------------------

-- A message in lines of the length a bubble takes, cut between two words where it can be.
local function split(text): { string }
	text = tostring(text or "")
	if not utf8.len(text) then
		return {}
	end
	text = text:gsub("%c", " ")
	local out = {}
	while #text > BYTES do
		local stop = BYTES
		while bit32.band(text:byte(stop + 1), 0xC0) == 0x80 do
			stop -= 1
		end
		local space = text:sub(1, stop):match("^.*() ")
		if space and space > BYTES // 2 then
			stop = space
		end
		table.insert(out, text:sub(1, stop))
		text = text:sub(stop + 1)
	end
	table.insert(out, text)
	local kept = {}
	for _, one in out do
		local clean = PHONE_CLEAN(one)
		if clean then
			table.insert(kept, clean)
		end
	end
	return kept
end

local function name_of(id: string): string
	local contact = names[id]
	return contact and PHONE_CLEAN(contact.name) or id
end

local function face(id: string): string?
	return names[id] and names[id].key
end

-- The rows of a conversation, the oldest first; when there are too many, the newest stay.
local function rows_of(messages)
	local newest = {} -- from the newest back
	for i, message in messages do -- the server gives the newest first
		local mine = message.mine == true
		local parts = split(message.text)
		for k = #parts, 1, -1 do
			table.insert(newest, { text = parts[k], mine = mine })
		end
		if message.photo then
			table.insert(newest, if message.key then { picture = message.key, mine = mine } else { text = say("photo"), mine = mine })
		end
		local older = messages[i + 1]
		if not older or message.at - older.at >= APART then
			local ok, when = pcall(os.date, say("when"), message.at // 1000)
			if ok and type(when) == "string" then
				table.insert(newest, { line = when })
			end
		end
		if #newest >= ROWS then
			break
		end
	end
	local out = {}
	for i = math.min(#newest, ROWS), 1, -1 do
		table.insert(out, newest[i])
	end
	return out
end

local function draw()
	if not tile then
		return
	end
	local list, above = {}, {}
	if not number then
		above[1] = { id = "none", name = PHONE_CLEAN(without) or say("noNumber"), opens = false }
	elseif book then
		above[1] = { id = "back", name = say("allMessages"), opens = false }
		above[2] = { id = "add", name = say("newContact"), opens = false }
		for _, one in contacts do
			if #list < THREADS then
				table.insert(list, { id = one.number, name = name_of(one.number), text = PHONE_CLEAN(one.number), avatar = one.key })
			end
		end
	else
		above[1] = { id = "new", name = say("newMessage"), text = say("newMessageHint"), opens = false }
		above[2] = { id = "book", name = say("contacts"), text = say("myNumber") .. " " .. number, opens = false }
		for _, one in threads do
			if #list < THREADS then
				local text = PHONE_CLEAN(one.text) or say(one.photo and "photo" or "nothing")
				table.insert(list, {
					id = one.number, name = name_of(one.number), avatar = face(one.number), unread = (tonumber(one.unread) or 0) > 0,
					text = PHONE_CLEAN(if one.mine then say("you") .. " " .. text else text),
				})
			end
		end
	end
	local open = talk and { id = talk.id, name = name_of(talk.id), avatar = face(talk.id), write = say("write"), messages = rows_of(talk.messages) }
	local ok, why = pcall(phone.screen_messages, NAME, { threads = list, suggested = above, conversation = open or nil })
	if not ok then
		print("xel_phone: " .. tostring(why))
	end
end

---------------------------------------------------------------------------
-- What the server says
---------------------------------------------------------------------------

-- Waits. The photos come after the words: they take longer.
local function read_talk(who: number)
	local mine = talk
	if not mine then
		return
	end
	local got, why = XEL.callback("messages.read", mine.id)
	if who ~= loaded or talk ~= mine then
		return
	elseif type(got) ~= "table" or type(got.messages) ~= "table" then
		stale = stale or LATER[why] == true
		return
	end
	local keys = {}
	for _, message in mine.messages do
		if message.photo then
			keys[message.photo] = message.key
		end
	end
	for _, message in got.messages do
		message.key = message.photo and keys[message.photo]
	end
	mine.messages = got.messages
	for _, one in threads do
		if one.number == mine.id then
			one.unread = 0
		end
	end
	draw()
	for _, message in got.messages do
		if message.photo and not message.key then
			message.key = PHONE_PICTURE(message.photo)
			if who ~= loaded or talk ~= mine then
				return
			elseif message.key then
				draw()
			end
		end
	end
end

-- Waits.
local function read(who: number)
	local list, why = XEL.callback("messages.threads")
	if who ~= loaded then
		return
	end
	stale = stale or LATER[why] == true
	threads = type(list) == "table" and list or threads
	local got = XEL.callback("contacts.list")
	if who ~= loaded then
		return
	elseif type(got) == "table" and type(got.contacts) == "table" then
		contacts, names = got.contacts, {}
		for _, one in contacts do
			names[one.number] = one
		end
	end
	draw()
	read_talk(who)
	for _, one in contacts do
		if one.photo and not one.key then
			one.key = PHONE_PICTURE(one.photo)
			if who ~= loaded then
				return
			end
		end
	end
	draw()
end

local function refresh()
	if not tile then
		return
	elseif reading or now() - last < AGAIN then
		stale = true
		return
	end
	reading, stale, last = true, false, now()
	local who = loaded
	XEL.thread(function()
		local ok, why = pcall(read, who)
		if not ok then
			print("xel_phone: " .. tostring(why))
		end
		reading = false
	end)
end

---------------------------------------------------------------------------
-- What they choose. These wait.
---------------------------------------------------------------------------

local function send(to: string, next: boolean?): boolean
	local text = PHONE_WRITE(name_of(to), limits.message or LETTERS, next)
	if not text or text == "" then
		return false
	end
	local sent, why = XEL.callback("messages.send", { to = to, text = text })
	if not sent then
		tell(why)
		return false
	end
	refresh()
	return true
end

-- Someone they typed: a contact by name, the whole of it or its start if it is the only one, else a number as it is.
local function someone(text: string): string
	local wanted, found = text:lower(), nil
	for _, one in contacts do
		local name = tostring(one.name):lower()
		if name == wanted then
			return one.number
		elseif name:sub(1, #wanted) == wanted then
			found = if found == nil then one.number else false
		end
	end
	return found or text
end

local function choose(id: string)
	if id == "book" or id == "back" then
		book = id == "book"
		draw()
	elseif id == "new" then
		local who = PHONE_WRITE(say("to"), limits.name or NAME_LETTERS)
		if who and who ~= "" then
			send(someone(who), true)
		end
	elseif id == "add" then
		local name = PHONE_WRITE(say("contactName"), limits.name or NAME_LETTERS)
		local other = name and name ~= "" and PHONE_WRITE(say("contactNumber"), 16, true)
		if other and other ~= "" then
			local kept, why = XEL.callback("contacts.save", { name = name, number = other })
			if kept then
				XEL.notify(say("contactKept"))
				refresh()
			else
				tell(why)
			end
		end
	end
end

local function open_talk(id: string)
	talk = { id = id, messages = {} }
	draw() -- its page and the way to write, before what is in it
	refresh()
end

table.insert(PHONE_HEARS, function(e): boolean
	if not tile or (e.app ~= tile and e.kind ~= "exit") then
		return false
	elseif e.kind == "exit" then
		talk, book = nil, false
		draw()
		return false -- the others' too
	elseif e.kind == "focus" and e.action == nil then
		talk, book = nil, false
		refresh() -- on the tile: there when it opens
	elseif e.action == "open" then
		open_talk(e.thread)
	elseif e.action == "close" then
		talk = nil
		draw()
	elseif e.action == "pick" then
		XEL.thread(choose, e.thread)
	elseif e.action == "write" and talk then
		XEL.thread(send, talk.id)
	end
	return true
end)

---------------------------------------------------------------------------
-- The app
---------------------------------------------------------------------------

local function close()
	if tile then
		tile, talk, book = nil, nil, false
		pcall(phone.app_remove, NAME)
		pcall(phone.hide, SCREEN, false)
	end
end

local function open()
	local ok, there = pcall(phone.available)
	if not ok or not there then
		return
	end
	local fine, id = pcall(phone.app_add, NAME, say("messages"), SCREEN, SCREEN)
	if not fine or type(id) ~= "string" then
		return
	end
	tile = id
	pcall(phone.hide, SCREEN)
	draw()
	refresh()
end

table.insert(PHONE_STATES, function(got)
	if not got then
		loaded += 1
		threads, contacts, names, number, stale, reading = {}, {}, {}, nil, false, false
		return close()
	end
	limits = type(got.limits) == "table" and got.limits or limits
	local words = PHONE_WORDS or {}
	local why = if (tonumber(got.blocked) or 0) > 0 then words.sim_blocked or words.no_sim else words.no_sim
	local changed = got.number ~= number or not number and why ~= without
	number, without = got.number, why
	if changed then
		threads, contacts, names, talk, book = {}, {}, {}, nil, false -- another card: none of the last one's
	end
	if not got.phone then
		close()
	elseif not tile then
		open()
	elseif changed then
		draw()
		refresh()
	end
end)

net.on("xel_phone:changed", function(what)
	if what == "messages" or what == "contacts" then
		refresh()
	end
end)

net.on("xel_phone:message", refresh)

set_interval(500, function()
	if stale and not reading then
		refresh()
	end
end)
