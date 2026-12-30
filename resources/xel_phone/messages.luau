-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Messages between players, on the phone's own conversations: the list with each last line, one open with its bubbles and photos,
-- and the contacts, since the stock app for them crashes the game. Each list is read a page at a time. What else can be done with somebody is in the buttons under
-- their conversation: calling them, a photo of the gallery, their contact, blocking. A call shows here too: at the top of the
-- list, and in the buttons. The server keeps it all, and decides what is sent.

local NAME, SCREEN = "messages", "de4c1007" -- the stock screen it borrows, which goes from the phone while ours is there

if not Config.messages or type(phone) ~= "table" or type(phone.screen_messages) ~= "function" then
	return
end

local ROWS = 40 -- of a conversation, shown at most. Its lists: 24, a page of the server's and the two that turn it
local BYTES = 255 -- of one bubble; a longer message goes on in the next
local LETTERS, NAME_LETTERS = 250, 40 -- until the server says
local CALM = 0.35 -- seconds between two drawings of the field in a conversation: the bubbles above it hop each time
local WIDE = 24 -- letters a row of the list shows of its second line, whole
local APART = 3600000 -- milliseconds between two messages: the hour is written again
local NARROW = 700 -- milliseconds: the phone changes no row until the press is over, then takes a few frames
local AGAIN = 1 -- seconds before the same is read again
local LATER = { not_ready = true, slow_down = true, timeout = true, database = true } -- worth asking again for

local say = PHONE_SAY
local loaded = 0 -- counts the characters: an answer for the last one is dropped
local tile = nil -- our app's id
local limits, number = {}, nil
local without = nil -- why there is no number, in the server's words
local own = false -- the line is in their name; if not they only read, and see no button the server would refuse
local names = {} -- number -> what the card says of it: {id?, name?, photo?, key?, blocked}
local LISTS = { -- what the server is asked for each, where its rows are, and what its next page begins after
	talks = { ask = "messages.threads", rows = "threads", after = "at" },
	book = { ask = "contacts.list", rows = "people", after = "number" },
	blocked = { ask = "contacts.blocked", rows = "people", after = "number" },
	found = { ask = "contacts.find", rows = "people", after = "number" },
}
local function list_of(kind: string, words: string?)
	return { kind = kind, words = words, rows = {}, page = 1, from = {}, more = false } -- from: page -> what it begins after
end
local first = list_of("talks") -- the newest conversations, where one comes back to
local view = first -- the list on the screen
local turning = false -- another one is on its way
local narrow = false -- only the first row of the list, for a moment: the finger goes to it
local talk = nil -- the open conversation: {id, messages, menu?, photos?, photo?}
local typing = nil -- what they write in a row of the list: {id, field}
local drafts = {} -- number -> a message they gave up or that wasn't sent
local shown = {} -- the ids of the buttons under it, the lowest first, as the phone has them
local stale, busy, last = false, false, -AGAIN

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
	local one = names[id]
	return one and PHONE_CLEAN(one.name or "") or id
end

local function is_blocked(id: string): boolean
	return names[id] ~= nil and names[id].blocked == true
end

-- What the server has just said of a number. id: of the contact, which a list of conversations doesn't say.
local function learn(number, name, photo, blocked, id)
	local old = names[number]
	names[number] = {
		name = name, photo = photo, blocked = blocked == true, id = id or (name and old and old.id) or nil,
		key = if photo and old and old.photo == photo then old.key else nil,
	}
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

-- The call there is, in the rows that take, refuse or end it: the first on the screen, so the first press is for it. Taking and
-- ending it is one row, which the finger stays on.
local function call_rows(above)
	local call = PHONE_CALL()
	if not call then
		return
	end
	local known = names[call.number]
	local who = if known and known.name then name_of(call.number) else call.name or call.number
	if call.state == "incoming" then
		table.insert(above, { id = "call", name = say("answer"), text = PHONE_CLEAN(PHONE_CALL_WORDS(who)), avatar = face(call.number), opens = false })
		table.insert(above, { id = "refuse", name = say("refuse"), opens = false })
	else
		table.insert(above, { id = "call", name = say("hangUp"), text = PHONE_CLEAN(PHONE_CALL_WORDS(who)), avatar = face(call.number), opens = false })
	end
end

-- What the way to write says: what was left there, or what it does.
local function write_words(id: string): string
	local left = drafts[id]
	return if left then `{say("draft")} {left}` else say("writeMessage")
end

-- The buttons under a conversation, the lowest first: {id, words}. The finger stays on the same place when they change: what
-- comes under it, the press before, is never what can't be undone.
local function buttons_of(mine)
	local call, contact = PHONE_CALL(), names[mine.id] and names[mine.id].name
	if not own then
		return { { "readOnly", say("readOnly") } } -- says why, and does nothing else
	elseif mine.menu == "photo" then
		return { { "less", say("back") }, { "sendPhoto", say("sendThis") }, { "nextPhoto", say("nextPhoto") } }
	elseif mine.menu == "noContact" or mine.menu == "noTalk" then
		return { { mine.menu .. "Yes", say(mine.menu) }, { "less", say("back") } }
	elseif mine.menu == "more" then
		return {
			{ "less", say("back") },
			if contact then { "noContact", say("noContact") } else { "addContact", say("addContact") },
			{ "photo", say("sendPhoto") },
			if is_blocked(mine.id) then { "unblock", say("unblock") } else { "block", say("block") },
			{ "noTalk", say("noTalk") },
		}
	elseif call and call.state == "incoming" then
		return { { "answer", say("answer") .. (if call.number == mine.id then "" else ": " .. (call.name or call.number)) }, { "refuse", say("refuse") } }
	elseif call then
		return { { "write", write_words(mine.id) }, { "hangup", say("hangUp") }, { "more", say("options") } }
	end
	return { { "write", write_words(mine.id) }, { "call", say("call") }, { "more", say("options") } }
end

local function talk_of(mine)
	local call, words = PHONE_CALL(), {}
	local field = mine.field
	shown = {}
	for i, button in if field then { { "field", field.text } } else buttons_of(mine) do
		shown[i], words[i] = button[1], PHONE_CLEAN(button[2])
	end
	local name = name_of(mine.id)
	if call and call.number == mine.id and (not field or call.state == "incoming") then
		name = PHONE_CLEAN(PHONE_CALL_WORDS(name))
	elseif field then
		name = PHONE_CLEAN(field.what)
	elseif is_blocked(mine.id) then
		name = PHONE_CLEAN(`{name} ({say("blocked")})`)
	end
	local rows
	if mine.menu == "photo" then
		local one = mine.photos and mine.photos[mine.photo]
		local line = if not mine.photos then say("wait") elseif one then `{mine.photo}/{#mine.photos}` else say("noPhotos")
		rows = { { line = line } }
		if one and one.key then
			table.insert(rows, { picture = one.key, mine = true })
		end
	else
		rows = rows_of(mine.messages)
		if mine.sending then
			table.insert(rows, { text = PHONE_CLEAN(mine.sending) or "?", mine = true })
			table.insert(rows, { line = say("sending") })
		end
		if field then
			table.insert(rows, { line = PHONE_CLEAN(if field.stop then `{field.send} \u{b7} {field.stop}` else field.send) })
		end
		while #rows > ROWS do
			table.remove(rows, 1)
		end
	end
	return { id = mine.id, name = name, avatar = face(mine.id), write = words[1], buttons = words, messages = rows }
end

local function draw()
	if not tile then
		return
	end
	local list, above = {}, {}
	call_rows(above)
	if not number then
		table.insert(above, { id = "none", name = PHONE_CLEAN(without) or say("noNumber"), opens = false })
	else
		if view.kind ~= "talks" then
			table.insert(above, { id = "back", name = say("allMessages"), opens = false })
		elseif own then
			table.insert(above, { id = "new", name = say("newMessage"), text = say("newMessageHint"), opens = false })
		else
			table.insert(above, { id = "none", name = say("readOnly"), text = say("readOnlyHint"), opens = false })
		end
		if view.kind == "book" and own then
			table.insert(above, { id = "add", name = say("newContact"), opens = false })
		end
		if view.kind ~= "blocked" then
			table.insert(above, { id = "find", name = say("find"), text = PHONE_CLEAN(view.words or say("findHint")), opens = false })
		end
		if view.kind == "talks" then
			table.insert(above, { id = "book", name = say("contacts"), text = say(if own then "myNumber" else "itsNumber") .. " " .. number, opens = false })
		elseif view.kind == "book" then
			table.insert(above, { id = "blocked", name = say("blockedNumbers"), opens = false })
		end
		if view.page > 1 then
			table.insert(list, { id = "newer" .. view.page, name = say("previous"), text = `{say("page")} {view.page - 1}`, opens = false })
		end
		for _, one in view.rows do
			local row = { id = one.number, name = name_of(one.number), avatar = face(one.number) }
			if view.kind == "talks" then
				local text = PHONE_CLEAN(one.text) or say(one.photo and "photo" or "nothing")
				row.unread, row.text = (tonumber(one.unread) or 0) > 0, PHONE_CLEAN(if one.mine then say("you") .. " " .. text else text)
			else
				local under = if names[one.number].name then one.number else nil
				row.text = if is_blocked(one.number) then (if under then `{under} ({say("blocked")})` else say("blocked")) else under
			end
			table.insert(list, row)
		end
		if view.more then
			table.insert(list, { id = "older" .. view.page, name = say("more"), text = `{say("page")} {view.page + 1}`, opens = false })
		end
	end
	if narrow then
		list = { list[1] }
	end
	if typing then
		-- A page of its own: the field, then the keys (with another row after it, the phone changes a row without a jump). The
		-- finger is on one of the two, and moves nothing until the end.
		local field = typing.field
		above = {
			{ id = typing.id, name = PHONE_CLEAN(field.what), text = PHONE_CLEAN(field.text), opens = false },
			{ id = "keys", name = PHONE_CLEAN(field.send), text = field.stop and PHONE_CLEAN(field.stop), opens = false },
		}
		list = {}
	end
	local ok, why = pcall(phone.screen_messages, NAME, { threads = list, suggested = above, conversation = talk and talk_of(talk) or nil })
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
	if type(got.person) == "table" then
		learn(mine.id, got.person.name, got.person.photo, got.person.blocked, got.person.id)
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
	for _, one in if own then first.rows else {} do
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

-- Waits. One page of a list, as the server has it now: whether it came, or why not.
local function fetch(list): (boolean, string?)
	local def, who = LISTS[list.kind], loaded
	local got, why
	if list.words then
		got, why = XEL.callback(def.ask, list.words, list.from[list.page])
	else
		got, why = XEL.callback(def.ask, list.from[list.page])
	end
	if who ~= loaded then
		return false, nil
	elseif type(got) ~= "table" or type(got[def.rows]) ~= "table" then
		return false, why or "failed"
	end
	local rows = got[def.rows]
	for _, one in rows do
		if list.kind == "talks" then
			learn(one.number, one.name, one.face, one.blocked)
		else
			learn(one.number, one.name, one.photo, one.blocked, one.id)
		end
	end
	list.rows, list.more, list.exact = rows, got.more == true, got.exact
	list.from[list.page + 1] = rows[#rows] and rows[#rows][def.after]
	return true
end

-- Waits. The faces of who is on the page, one after the other.
local function faces(list, who: number)
	for _, row in list.rows do
		local one = names[row.number]
		if one and one.photo then -- each time: the game holds a few pictures only, and one from another page may be gone
			local key = PHONE_PICTURE(one.photo)
			if who ~= loaded or view ~= list then
				return
			elseif key and names[row.number] and names[row.number].photo == one.photo and names[row.number].key ~= key then
				names[row.number].key = key
				draw()
			end
		end
	end
end

-- Waits.
local function read(who: number)
	local list = view
	local there, why = fetch(list)
	if who ~= loaded then
		return
	end
	stale = stale or LATER[why] == true
	if there and #list.rows == 0 and list.page > 1 then
		list.page, list.from, stale = 1, {}, true -- what was on it has gone
		if view == list and list.kind == "talks" then
			view = first
		end
	end
	draw()
	read_talk(who)
	if who == loaded then
		faces(list, who)
	end
end

local function refresh()
	if not tile then
		return
	elseif busy or now() - last < AGAIN then
		stale = true
		return
	end
	busy, stale, last = true, false, now()
	local who = loaded
	XEL.thread(function()
		local ok, why = pcall(read, who)
		if not ok then
			print("xel_phone: " .. tostring(why))
		end
		if who == loaded then
			busy = false
		end
	end)
end

---------------------------------------------------------------------------
-- What they choose. These wait.
---------------------------------------------------------------------------

-- Where a field shows: in the conversation, in the place of its buttons, or in a row of the list.
local function in_talk(mine)
	return function(field)
		mine.field = field
		if talk == mine then
			draw()
		end
	end
end

local function in_list(id: string)
	return function(field)
		typing = field and { id = id, field = field }
		draw()
	end
end

-- Waits. A message to somebody. `mine`: their conversation, when it is open; else it is written in the list's row `id`, after another question.
local function send(to: string, mine, id: string?)
	local who = loaded
	local show = if mine then in_talk(mine) else in_list(id :: string)
	local text, left = PHONE_WRITE({
		what = say("writingTo") .. " " .. name_of(to), verb = "send", most = limits.message or LETTERS, text = drafts[to],
		show = show, fits = if mine then nil else WIDE, every = if mine then CALM else nil, next = mine == nil, keep = mine == nil,
	})
	if who ~= loaded then
		return
	end
	drafts[to] = left ~= "" and left or nil
	if text and text ~= "" then
		if mine then
			drafts[to], mine.sending = nil, text
			draw()
		end
		local sent, why = XEL.callback("messages.send", { to = to, text = text })
		if who ~= loaded then
			return
		end
		if mine then
			mine.sending = nil
		end
		if sent then
			drafts[to] = nil
			if mine then -- there until the server's own list has it
				table.insert(mine.messages, 1, { text = text, mine = true, at = if mine.messages[1] then mine.messages[1].at else tonumber(sent.at) or 0 })
			end
		else
			drafts[to] = text -- they don't write it twice
			tell(why)
		end
		refresh()
	end
	if mine then
		draw()
	else
		show(nil)
	end
end

-- Waits. Another list on the screen, or another page of it: what is there stays until it has come. Whether it did.
local function turn(list): boolean
	if turning then
		return false
	end
	local who = loaded
	turning = true
	local ok, there, why = pcall(fetch, list)
	turning = false
	if who ~= loaded then
		return false
	elseif not ok or not there then
		tell(why)
		return false
	end
	view = list
	if list.page > 1 then
		-- The finger is on the last row and would stay down there: with one row left it has nowhere else to be.
		narrow = true
		draw()
		XEL.wait(NARROW)
		narrow = false
		if who ~= loaded then
			return false
		end
	end
	draw()
	XEL.thread(faces, list, who)
	return true
end

local function back()
	view, first.page, first.from = first, 1, {}
	draw()
	refresh()
end

-- The same list at another page.
local function page(by: number)
	local list = table.clone(view)
	list.page += by
	if list.page == 1 and list.kind == "talks" then
		return back()
	end
	turn(list)
end

local CALLS = {
	answer = function() PHONE_CALL_ANSWER(true) end,
	refuse = function() PHONE_CALL_ANSWER(false) end,
	hangup = function() PHONE_CALL_END() end,
}

local function choose(id: string)
	if id == "call" then
		local call = PHONE_CALL()
		if call and call.state == "incoming" then
			CALLS.answer()
		elseif call and now() - call.since > 1 then -- not with the press that answered
			CALLS.hangup()
		end
	elseif id == "refuse" then
		CALLS.refuse()
	elseif id == "none" then -- its row is too short for the whole of it
		if number then
			tell("not_yours")
		elseif without then
			XEL.notify(without)
		end
	elseif id == "back" then
		back()
	elseif id == "book" or id == "blocked" then
		turn(list_of(id))
	elseif id == "older" .. view.page then -- of the page that is there: a second press doesn't skip one
		page(1)
	elseif id == "newer" .. view.page then
		page(-1)
	elseif id == "find" then
		local words = PHONE_WRITE({ what = say("find"), verb = "search", most = limits.name or NAME_LETTERS, show = in_list(id), fits = WIDE, hint = say("findHint") })
		if words and words ~= "" and turn(list_of("found", words)) and #view.rows == 0 then
			XEL.notify(say("nobodyFound"))
		end
	elseif id == "new" then
		-- Someone by their name or number. When it can be several people, they are shown, to choose.
		local who, show = loaded, in_list(id)
		local words = PHONE_WRITE({ what = say("to"), verb = "next", most = limits.name or NAME_LETTERS, show = show, fits = WIDE, hint = say("findHint"), keep = true })
		if not words then
			return
		elseif words == "" then
			return show(nil)
		end
		local list = list_of("found", words)
		local there, why = fetch(list)
		if who ~= loaded then
			return
		elseif there and list.exact then
			return send(list.exact, nil, id)
		elseif not there then
			tell(why)
		elseif #list.rows == 0 then
			XEL.notify(say("nobodyFound"))
		else
			view = list
		end
		show(nil)
	elseif id == "add" then
		local who, show = loaded, in_list(id)
		local name = PHONE_WRITE({ what = say("contactName"), verb = "next", most = limits.name or NAME_LETTERS, show = show, fits = WIDE, keep = true })
		if not name then
			return
		elseif name == "" then
			return show(nil)
		end
		local other = PHONE_WRITE({ what = `{say("contactNumber")} {name}`, verb = "save", most = 16, show = show, fits = WIDE, next = true })
		if who == loaded and other and other ~= "" then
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

-- What the server answered to a change of one's own: it says itself what is to be read again.
local function done_(words: string, done, why)
	if done then
		XEL.notify(say(words))
		refresh()
	else
		tell(why)
	end
end

-- The next photo of theirs to send, the first one the first time.
local function next_photo(mine)
	if not mine.photos then
		local got, why = XEL.callback("photos.list")
		if talk ~= mine or mine.menu ~= "photo" then
			return
		elseif type(got) ~= "table" or type(got.photos) ~= "table" then
			mine.menu = nil
			draw()
			return tell(why)
		end
		mine.photos, mine.photo = got.photos, 0
	end
	mine.photo = if mine.photo >= #mine.photos then 1 else mine.photo + 1
	local one = mine.photos[mine.photo]
	draw()
	if one and not one.key then
		one.key = PHONE_PICTURE(one.id)
		if talk == mine then
			draw()
		end
	end
end

local BUTTONS = {
	readOnly = function() tell("not_yours") end,
	write = function(mine) send(mine.id, mine) end,
	call = function(mine) PHONE_CALL_TO(mine.id) end,
	photo = function(mine)
		mine.photos = nil
		next_photo(mine)
	end,
	nextPhoto = next_photo,
	sendPhoto = function(mine)
		local one = mine.photos and mine.photos[mine.photo]
		if not one then
			return
		end
		mine.menu = nil
		draw()
		done_("photoSent", XEL.callback("messages.send", { to = mine.id, photo = one.id }))
	end,
	addContact = function(mine)
		local name = PHONE_WRITE({ what = say("contactName"), verb = "save", most = limits.name or NAME_LETTERS, show = in_talk(mine), every = CALM })
		if name and name ~= "" then
			done_("contactKept", XEL.callback("contacts.save", { name = name, number = mine.id }))
		end
	end,
	noContactYes = function(mine)
		local contact = names[mine.id]
		if contact and contact.id then
			done_("contactGone", XEL.callback("contacts.remove", contact.id))
		end
	end,
	noTalkYes = function(mine) done_("talkGone", XEL.callback("messages.delete", mine.id)) end,
	block = function(mine) done_("blockDone", XEL.callback("contacts.block", mine.id, true)) end,
	unblock = function(mine) done_("unblockDone", XEL.callback("contacts.block", mine.id, false)) end,
	answer = CALLS.answer,
	refuse = CALLS.refuse,
	hangup = CALLS.hangup,
}
local PAGES = { more = "more", photo = "photo", nextPhoto = "photo", noContact = "noContact", noTalk = "noTalk" } -- what is under the conversation after one; the rest: the first buttons

local function press(id: string?)
	local mine = talk
	if not mine or not id or mine.busy or now() - (mine.pressed or 0) < 0.5 then -- the press that sent a text is no other one
		return
	end
	if id ~= "sendPhoto" then
		mine.menu = PAGES[id]
		draw()
	end
	if BUTTONS[id] then
		mine.busy = true -- one at a time: an answer can take a while
		local ok, why = pcall(BUTTONS[id], mine)
		mine.busy, mine.pressed = nil, now()
		if not ok then
			print("xel_phone: " .. tostring(why))
		end
	end
end

-- The server shows no words on the screen for a message they have before their eyes.
local told = nil
local function reading()
	local id = talk and talk.id or nil
	if id ~= told then
		told = id
		net.emit("xel_phone:reading", id or false)
	end
end

local function open_talk(id: string)
	talk = { id = id, messages = {} }
	reading()
	draw() -- its page and the way to write, before what is in it
	refresh()
end

table.insert(PHONE_HEARS, function(e): boolean
	if not tile or (e.app ~= tile and e.kind ~= "exit") then
		return false
	elseif e.kind == "exit" then
		talk, view = nil, first
		reading()
		draw()
		return false -- the others' too
	elseif e.kind == "focus" and e.action == nil then
		talk = nil
		reading()
		back() -- on the tile: there when it opens
	elseif e.action == "open" then
		open_talk(e.thread)
	elseif e.action == "close" then
		talk = nil
		reading()
		draw()
	elseif e.action == "pick" then
		XEL.thread(choose, e.thread)
	elseif e.action == "write" and talk then
		XEL.thread(press, shown[tonumber(e.button) or 1])
	end
	return true
end)

---------------------------------------------------------------------------
-- The app
---------------------------------------------------------------------------

local function close()
	if tile then
		tile, talk, view = nil, nil, first
		reading()
		pcall(phone.app_remove, NAME)
		pcall(phone.hide, SCREEN, false)
	end
end

local function open()
	local ok, there = pcall(phone.available)
	if not ok or not there then
		return
	end
	local fine, id = pcall(phone.app_add, NAME, say("messages"), SCREEN, SCREEN, PHONE_PLACE(NAME))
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
		first, names, number, stale, busy, turning, typing, drafts = list_of("talks"), {}, nil, false, false, false, nil, {}
		view = first
		return close()
	end
	limits = type(got.limits) == "table" and got.limits or limits
	local words = PHONE_WORDS or {}
	local why = if (tonumber(got.blocked) or 0) > 0 then words.sim_blocked or words.no_sim else words.no_sim
	local changed = got.number ~= number or (got.holder == true) ~= own or not number and why ~= without
	number, own, without = got.number, got.holder == true, why
	if changed then
		loaded += 1 -- nor an answer about it that is still on its way
		first, names, talk, busy, turning, typing, drafts = list_of("talks"), {}, nil, false, false, nil, {} -- another card: none of the last one's
		view = first
		reading()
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
	if talk and type(phone.state) == "function" and phone.state() == -1 then
		talk = nil -- the phone went without a word
		reading()
	end
	if stale and not busy then
		refresh()
	end
end)

table.insert(PHONE_CALL_HEARS, function()
	if PHONE_CALL() and talk and talk.menu then
		talk.menu = nil -- its own buttons first
	end
	draw()
end)

-- How long it has lasted, while they look.
set_interval(1000, function()
	local call = PHONE_CALL()
	if call and call.state == "talking" and (type(phone.state) ~= "function" or phone.state() ~= -1) then
		draw()
	end
end)
