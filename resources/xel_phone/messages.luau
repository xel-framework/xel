-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Messages between players and their contacts, on the phone's own conversations: two apps on one screen, since the stock one for
-- contacts crashes the game. Messages is the list with each last line, and one open with its bubbles and photos. Contacts is everybody
-- by the alphabet, and one's own page: the number, writing, calling, and what else can be done with it. Each list is read a page at
-- a time. A call shows here too: at the top of the list, and in the buttons. The server keeps it all, and decides what is sent.

local SCREEN = "de4c1007" -- the stock screen they borrow, which goes from the phone while ours are there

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
local limits, number = {}, nil
local without = nil -- why there is no number, in the server's words
local own = false -- the line is in their name; if not they only read, and see no button the server would refuse
local missed = 0 -- calls they haven't seen
local names = {} -- number -> what the card says of it: {id?, name?, photo?, key?, blocked}
local LISTS = { -- what the server is asked for each, where its rows are, and what its next page begins after
	talks = { ask = "messages.threads", rows = "threads", after = "at" },
	book = { ask = "contacts.list", rows = "people", after = "number" },
	blocked = { ask = "contacts.blocked", rows = "people", after = "number" },
	found = { ask = "contacts.find", rows = "people", after = "number" },
	calls = { ask = "calls.log", rows = "calls", after = "at" },
	near = { ask = "contacts.near" }, -- players close by: all of them at once
}
local function list_of(kind: string, words: string?)
	return { kind = kind, words = words, rows = {}, page = 1, from = {}, more = false } -- from: page -> what it begins after
end
local HEADS = { "ef8ca568", "f32d9425" } -- the labels of the two titles of that screen: above what one can do, and above the list
local function app_of(name: string, icon: string, home: string)
	return {
		name = name, icon = icon, -- the stock app whose picture it has
		home = home, -- the list it opens on
		tile = nil, -- its id in the phone
		first = list_of(home), -- where one comes back to
		view = nil, -- the list on the screen
		turning = false, -- another one is on its way
		narrow = false, -- only the first row of the list, for a moment: the finger goes to it
		talk = nil, -- who is open: {id, thread, card, messages, menu?, photos?, photo?}. thread: the row it was opened by; card: their page, not the conversation
		typing = nil, -- what they write in a row of the list: {id, field}
		shown = {}, -- the ids of the buttons under it, the lowest first, as the phone has them
		stale = false, busy = false, last = -AGAIN,
	}
end
local TALKS, BOOK = app_of("messages", SCREEN, "talks"), app_of("contacts", "daaf4950", "book")
local APPS = { TALKS, BOOK }
for _, a in APPS do
	a.view = a.first
end
local drafts = {} -- number -> a message they gave up or that wasn't sent

local function tell(why)
	XEL.notify(PHONE_WORDS and PHONE_WORDS[why] or say("failed"))
end

local function hour(at): string?
	local ok, when = pcall(os.date, say("when"), at // 1000)
	return if ok and type(when) == "string" then when else nil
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

local function is_contact(id: string): boolean
	return names[id] ~= nil and names[id].name ~= nil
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
			local when = hour(message.at)
			if when then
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
local function buttons_of(a, mine)
	local call, contact = PHONE_CALL(), is_contact(mine.id)
	if not own then
		return { { "readOnly", say("readOnly") } } -- says why, and does nothing else
	elseif mine.menu == "photo" then
		return { { "less", say("back") }, { "sendPhoto", say("sendThis") }, { "nextPhoto", say("nextPhoto") } }
	elseif mine.menu == "noTalk" or (mine.menu == "noContact" and not mine.card) then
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
	end
	local ring = if call then { "hangup", say("hangUp") } else { "call", say("call") }
	if mine.card then
		local block = if is_blocked(mine.id) then { "unblock", say("unblock") } else { "block", say("block") }
		local message = { "message", say("writeMessage") }
		if not contact then
			return { message, ring, { "addContact", say("addContact") }, block } -- the finger was seen to come to the third after "Delete the contact"
		end
		return {
			message, ring, { "rename", say("rename") },
			-- Asked in its own place: with two buttons that changed at once, the phone showed the finger on none.
			if mine.menu == "noContact" then { "noContactYes", say("sure") } else { "noContact", say("noContact") },
			{ "renumber", say("renumber") }, block,
		}
	end
	local out = { { "write", write_words(mine.id) }, ring, { "more", say("options") } }
	if not contact then
		table.insert(out, { "addContact", say("addContact") }) -- in sight, not behind the options
	else
		table.insert(out, { "card", say("card") }) -- in the same place: the finger is on it after "Save the number"
	end
	return out
end

local function talk_of(a, mine)
	local call, words = PHONE_CALL(), {}
	local field = mine.field
	a.shown = {}
	-- A field takes the place of the button that was pressed, and the others stay: a button that goes takes the finger with it,
	-- and it was seen to be lost on a line of words. In the place of the lowest, it can be alone.
	local under = if not field then buttons_of(a, mine) elseif mine.under then mine.under else { {} }
	for i, button in under do
		if field and i == (mine.place or 1) then
			button = { "field", field.text }
		end
		a.shown[i], words[i] = button[1], PHONE_CLEAN(button[2])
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
		if mine.card then
			rows = { { line = if is_contact(mine.id) then mine.id else say("notContact") } }
			if is_blocked(mine.id) then
				table.insert(rows, { line = say("blocked") })
			end
		else
			rows = rows_of(mine.messages)
		end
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
	return { id = mine.thread, name = name, avatar = face(mine.id), write = words[1], buttons = words, messages = rows }
end

local function is_number(words): boolean
	return words ~= nil and words:find("%d") ~= nil and words:find("^[%d%s%-%.%(%)%+/]+$") ~= nil
end

-- The number they looked for, when it isn't one of their contacts. Whether somebody has it isn't said: the server doesn't tell.
local function stranger(list): string?
	local other = list.exact
	return if other and is_number(list.words) and other ~= number and not is_contact(other) then other else nil
end

local function draw(a)
	if not a.tile then
		return
	end
	local list, above = {}, {}
	call_rows(above)
	if not number then
		table.insert(above, { id = "none", name = PHONE_CLEAN(without) or say("noNumber"), opens = false })
	else
		local list_, kind = a.view, a.view.kind
		local function row(id: string, name: string, under: string?)
			table.insert(above, { id = id, name = name, text = PHONE_CLEAN(under), opens = false })
		end
		if kind == "found" then -- what can be done with it first: the finger comes back to the top
			local other = stranger(list_)
			if other and own then
				row("say", say("writeMessage"), other)
				row("ring", say("call"), other)
				row("keep", say("addContact"), other)
			elseif #list_.rows == 0 then
				row("nobody", say("nobody"), say(if is_number(list_.words) then "notNumber" else "notInContacts"))
				if own then
					row("add", say("newContact"), say("askNumber"))
				end
			end
		elseif kind ~= a.home then
			row("back", say(if a == BOOK then "allContacts" else "allMessages"))
		elseif not own then
			row("none", say("readOnly"), say("readOnlyHint"))
		elseif a == TALKS then
			row("new", say("newMessage"), say("newMessageHint"))
		end
		if kind == "book" and own then
			row("add", say("newContact"))
		end
		if kind == "talks" or kind == "book" then
			row("find", say("find"), say("findHint"))
		end
		if kind == "talks" then
			row("book", say("contacts"), `{say(if own then "myNumber" else "itsNumber")} {number}`)
		elseif kind == "book" then
			if a == BOOK then
				table.insert(above, { id = "calls", name = say("calls"), text = if missed > 0 then `{say("missedCalls")} {missed}` else nil, unread = missed > 0, opens = false })
				row("mine", `{say(if own then "myNumber" else "itsNumber")} {number}`, if own then say("giveHint") else nil)
			end
			row("blocked", say("blockedNumbers"))
		elseif kind == "found" then
			row("find", say("find"), list_.words)
			row("back", say(if a == BOOK then "allContacts" else "allMessages"))
		elseif #list_.rows == 0 and kind ~= "talks" then
			row("empty", say(if kind == "near" then "nobodyNear" else "nothing"))
		end
		if list_.page > 1 then
			table.insert(list, { id = "newer" .. list_.page, name = say("previous"), text = `{say("page")} {list_.page - 1}`, opens = false })
		end
		local there = {}
		for _, one in list_.rows do
			if kind == "near" then
				table.insert(list, { id = "to" .. one.source, name = PHONE_CLEAN(one.name) or "?", opens = false })
				continue
			elseif there[one.number] then
				continue -- their last call only
			end
			there[one.number] = true
			-- A call has an id of its own: with that of the contact in the list before, two rows had the finger at once.
			local row = { id = if kind == "calls" then "c:" .. one.number else one.number, name = name_of(one.number), avatar = face(one.number) }
			if kind == "talks" then
				local text = PHONE_CLEAN(one.text) or say(one.photo and "photo" or "nothing")
				row.unread, row.text = (tonumber(one.unread) or 0) > 0, PHONE_CLEAN(if one.mine then say("you") .. " " .. text else text)
			elseif kind == "calls" then
				row.text = PHONE_CLEAN(`{say(if one.mine then "callOut" elseif one.answered then "callIn" else "callMissed")} {hour(one.at) or ""}`)
			else
				local under = if is_contact(one.number) then one.number else nil
				row.text = if is_blocked(one.number) then (if under then `{under} ({say("blocked")})` else say("blocked")) else under
			end
			table.insert(list, row)
		end
		if list_.more then
			table.insert(list, { id = "older" .. list_.page, name = say("more"), text = `{say("page")} {list_.page + 1}`, opens = false })
		end
	end
	if a.narrow then
		list = { list[1] }
	end
	if a.typing then
		-- A page of its own: the field, then the keys (with another row after it, the phone changes a row without a jump). The
		-- finger is on one of the two, and moves nothing until the end.
		local field = a.typing.field
		above = {
			{ id = a.typing.id, name = PHONE_CLEAN(field.what), text = PHONE_CLEAN(field.text), opens = false },
			{ id = "keys", name = PHONE_CLEAN(field.send), text = field.stop and PHONE_CLEAN(field.stop), opens = false },
		}
		list = {}
	end
	local ok, why = pcall(phone.screen_messages, a.name, { threads = list, suggested = above, conversation = a.talk and talk_of(a, a.talk) or nil })
	if not ok then
		print("xel_phone: " .. tostring(why))
	end
end

local function draw_all()
	for _, a in APPS do
		draw(a)
	end
end

---------------------------------------------------------------------------
-- What the server says
---------------------------------------------------------------------------

-- Waits. The photos come after the words: they take longer.
local function read_talk(a, who: number)
	local mine = a.talk
	if not mine then
		return
	elseif mine.card then -- what they wrote stays unread: it isn't on the screen
		local person = XEL.callback("contacts.person", mine.id)
		if who == loaded and type(person) == "table" and person.number then
			learn(person.number, person.name, person.photo, person.blocked, person.id)
			draw(a)
		end
		return
	end
	local got, why = XEL.callback("messages.read", mine.id)
	if who ~= loaded or a.talk ~= mine then
		return
	elseif type(got) ~= "table" or type(got.messages) ~= "table" then
		a.stale = a.stale or LATER[why] == true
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
	for _, one in if own then TALKS.first.rows else {} do
		if one.number == mine.id then
			one.unread = 0
		end
	end
	draw(a)
	for _, message in got.messages do
		if message.photo and not message.key then
			message.key = PHONE_PICTURE(message.photo)
			if who ~= loaded or a.talk ~= mine then
				return
			elseif message.key then
				draw(a)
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
	elseif list.kind == "near" then
		if type(got) == "table" then
			list.rows = got
		end
		return type(got) == "table", why
	elseif type(got) ~= "table" or type(got[def.rows]) ~= "table" then
		return false, why or "failed"
	end
	local rows = got[def.rows]
	for _, one in rows do
		if list.kind == "talks" then
			learn(one.number, one.name, one.face, one.blocked)
		elseif list.kind == "calls" then -- says the name alone
			local old = names[one.number]
			if not old or old.name ~= one.name then
				learn(one.number, one.name, old and old.photo, old and old.blocked, nil)
			end
		else
			learn(one.number, one.name, one.photo, one.blocked, one.id)
		end
	end
	list.rows, list.more, list.exact = rows, got.more == true, got.exact
	list.from[list.page + 1] = rows[#rows] and rows[#rows][def.after]
	return true
end

-- Waits. The faces of who is on the page, one after the other.
local function faces(a, list, who: number)
	for _, row in list.rows do
		local one = names[row.number]
		if one and one.photo then -- each time: the game holds a few pictures only, and one from another page may be gone
			local key = PHONE_PICTURE(one.photo)
			if who ~= loaded or a.view ~= list then
				return
			elseif key and names[row.number] and names[row.number].photo == one.photo and names[row.number].key ~= key then
				names[row.number].key = key
				draw(a)
			end
		end
	end
end

-- Waits.
local function read(a, who: number)
	local list = a.view
	if a.talk and a.talk.card then
		return read_talk(a, who) -- the list is read again when they come back to it
	end
	local there, why = fetch(list)
	if who ~= loaded then
		return
	end
	a.stale = a.stale or LATER[why] == true
	if there and #list.rows == 0 and list.page > 1 then
		list.page, list.from, a.stale = 1, {}, true -- what was on it has gone
		if a.view == list and list.kind == a.home then
			a.view = a.first
		end
	end
	draw(a)
	read_talk(a, who)
	if who == loaded then
		faces(a, list, who)
	end
end

local function refresh(a)
	if not a.tile then
		return
	elseif a.busy or now() - a.last < AGAIN then
		a.stale = true
		return
	end
	a.busy, a.stale, a.last = true, false, now()
	local who = loaded
	XEL.thread(function()
		local ok, why = pcall(read, a, who)
		if not ok then
			print("xel_phone: " .. tostring(why))
		end
		if who == loaded then
			a.busy = false
		end
	end)
end

---------------------------------------------------------------------------
-- What they choose. These wait.
---------------------------------------------------------------------------

-- Where a field shows: in the conversation, in the place of its buttons, or in a row of the list.
local function in_talk(a, mine)
	return function(field)
		mine.field = field
		if a.talk == mine then
			draw(a)
		end
	end
end

local function in_list(a, id: string)
	return function(field)
		a.typing = field and { id = id, field = field }
		draw(a)
	end
end

-- Waits. A message to somebody; whether it went. `mine`: their conversation, when it is open; else it is written in the list's row `id`, after another question.
local function send(a, to: string, mine, id: string?): boolean
	local who = loaded
	local show = if mine then in_talk(a, mine) else in_list(a, id :: string)
	local text, left = PHONE_WRITE({
		what = say("writingTo") .. " " .. name_of(to), verb = "send", most = limits.message or LETTERS, text = drafts[to],
		show = show, fits = if mine then nil else WIDE, every = if mine then CALM else nil, next = mine == nil, keep = mine == nil,
	})
	if who ~= loaded then
		return false
	end
	local went = false
	drafts[to] = left ~= "" and left or nil
	if text and text ~= "" then
		if mine then
			drafts[to], mine.sending = nil, text
			draw(a)
		end
		local sent, why = XEL.callback("messages.send", { to = to, text = text })
		if who ~= loaded then
			return false
		end
		if mine then
			mine.sending = nil
		end
		went = sent ~= nil
		if sent then
			drafts[to] = nil
			if mine then -- there until the server's own list has it
				table.insert(mine.messages, 1, { text = text, mine = true, at = if mine.messages[1] then mine.messages[1].at else tonumber(sent.at) or 0 })
			end
		else
			drafts[to] = text -- they don't write it twice
			tell(why)
		end
		refresh(a)
	end
	if mine then
		draw(a)
	else
		show(nil)
	end
	return went
end

-- What the server answered about keeping somebody, in words that fit.
local function tell_kept(kept, why)
	if kept then
		XEL.notify(say("contactKept"))
	elseif why == "exists" then
		XEL.notify(say("contactThere"))
	else
		tell(why)
	end
end

-- Waits. A number asked for and kept: `form` is what the server is to save. One it refuses is there to be put right. The contact, or nil.
local function save_number(a, form, ask)
	local who = loaded
	while true do
		local typed = PHONE_WRITE(ask)
		if who ~= loaded or not typed then
			return nil
		elseif typed ~= "" then
			form.number = typed
			local kept, why = XEL.callback("contacts.save", form)
			if who ~= loaded then
				return nil
			end
			tell_kept(kept, why)
			if kept then
				refresh(a)
				return kept
			end
			ask.text = typed
		end
		ask.next = true
	end
end

-- Waits. Another list on the screen, or another page of it: what is there stays until it has come. Whether it did.
local function turn(a, list): boolean
	if a.turning then
		return false
	end
	local who = loaded
	a.turning = true
	local ok, there, why = pcall(fetch, list)
	a.turning = false
	if who ~= loaded then
		return false
	elseif not ok or not there then
		tell(why)
		return false
	end
	a.view = list
	if list.page > 1 then
		-- The finger is on the last row and would stay down there: with one row left it has nowhere else to be.
		a.narrow = true
		draw(a)
		XEL.wait(NARROW)
		a.narrow = false
		if who ~= loaded then
			return false
		end
	end
	draw(a)
	XEL.thread(faces, a, list, who)
	return true
end

local function back(a)
	a.view, a.first.page, a.first.from = a.first, 1, {}
	draw(a)
	refresh(a)
end

-- The same list at another page.
local function page(a, by: number)
	local list = table.clone(a.view)
	list.page += by
	if list.page == 1 and list.kind == a.home then
		return back(a)
	end
	turn(a, list)
end

local CALLS = {
	answer = function() PHONE_CALL_ANSWER(true) end,
	refuse = function() PHONE_CALL_ANSWER(false) end,
	hangup = function() PHONE_CALL_END() end,
}

-- Nobody by these words: why, and what to do about it.
local function not_found(list)
	if #list.rows == 0 and not stranger(list) then
		if list.exact and list.exact == number then
			tell("yourself")
		elseif is_number(list.words) then
			tell("unknown_number")
		else
			XEL.notify(say("nobodyFound"))
		end
	end
end

local function choose(a, id: string)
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
		back(a)
	elseif id == "book" or id == "blocked" or id == "calls" then
		turn(a, list_of(id))
	elseif id == "older" .. a.view.page then -- of the page that is there: a second press doesn't skip one
		page(a, 1)
	elseif id == "newer" .. a.view.page then
		page(a, -1)
	elseif id == "find" then
		local words = PHONE_WRITE({ what = say("find"), verb = "search", most = limits.name or NAME_LETTERS, show = in_list(a, id), fits = WIDE, hint = say("findHint") })
		if words and words ~= "" and turn(a, list_of("found", words)) then
			not_found(a.view)
		end
	elseif id == "nobody" then
		not_found(a.view)
	elseif id == "mine" then
		if own then
			turn(a, list_of("near"))
		else
			tell("not_yours")
		end
	elseif a.view.kind == "near" and id:match("^to%d+$") then
		local asked, why = XEL.callback("contacts.share", { to = tonumber(id:sub(3)) })
		if not asked then
			tell(why) -- when they are asked, the server says so
		end
	elseif id == "say" or id == "ring" or id == "keep" then
		local other = stranger(a.view)
		if other and id == "say" then
			send(a, other, nil, id)
		elseif other and id == "ring" then
			PHONE_CALL_TO(other)
		elseif other then
			local who = loaded
			local name = PHONE_WRITE({ what = say("contactName"), verb = "save", most = limits.name or NAME_LETTERS, show = in_list(a, id), fits = WIDE })
			if name and name ~= "" then
				local kept, why = XEL.callback("contacts.save", { name = name, number = other })
				if who == loaded then
					tell_kept(kept, why)
					refresh(a)
				end
			end
		end
	elseif id == "new" then
		-- Someone by their name or number. When it can be several people, they are shown, to choose.
		local who, show = loaded, in_list(a, id)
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
			return send(a, list.exact, nil, id)
		elseif not there then
			tell(why)
		else
			a.view = list
			not_found(list)
		end
		show(nil)
	elseif id == "add" then
		local who, show = loaded, in_list(a, id)
		local looked = if a.view.kind == "found" and not is_number(a.view.words) then a.view.words else nil -- the name that wasn't found
		local name = PHONE_WRITE({ what = say("contactName"), verb = "next", most = limits.name or NAME_LETTERS, text = looked, show = show, fits = WIDE, keep = true })
		if not name then
			return
		elseif name == "" then
			return show(nil)
		end
		save_number(a, { name = name }, { what = `{say("contactNumber")} {name}`, verb = "save", most = 16, show = show, fits = WIDE, next = true, keep = true })
		if who == loaded then
			show(nil)
		end
	end
end

-- What the server answered to a change of one's own: it says itself what is to be read again.
local function done_(a, words: string, done, why)
	if done then
		XEL.notify(say(words))
		refresh(a)
	else
		tell(why)
	end
end

-- The next photo of theirs to send, the first one the first time.
local function next_photo(a, mine)
	if not mine.photos then
		local got, why = XEL.callback("photos.list")
		if a.talk ~= mine or mine.menu ~= "photo" then
			return
		elseif type(got) ~= "table" or type(got.photos) ~= "table" then
			mine.menu = nil
			draw(a)
			return tell(why)
		end
		mine.photos, mine.photo = got.photos, 0
	end
	mine.photo = if mine.photo >= #mine.photos then 1 else mine.photo + 1
	local one = mine.photos[mine.photo]
	draw(a)
	if one and not one.key then
		one.key = PHONE_PICTURE(one.id)
		if a.talk == mine then
			draw(a)
		end
	end
end

-- The server shows no words on the screen for a message they have before their eyes.
local told = nil
local function reading()
	local id = nil
	for _, a in APPS do
		if a.talk and not a.talk.card then
			id = a.talk.id
		end
	end
	if id ~= told then
		told = id
		net.emit("xel_phone:reading", id or false)
	end
end

local BUTTONS = {
	readOnly = function() tell("not_yours") end,
	write = function(a, mine) send(a, mine.id, mine) end,
	message = function(a, mine)
		mine.card = false
		reading()
		refresh(a)
		if not send(a, mine.id, mine) and a.talk == mine then
			mine.card = true
			reading()
			draw(a)
		end
	end,
	card = function(a, mine)
		mine.card = true
		reading()
		draw(a)
	end,
	rename = function(a, mine)
		local contact = names[mine.id]
		if not contact or not contact.id then
			return refresh(a) -- not known yet
		end
		local name = PHONE_WRITE({ what = say("contactName"), verb = "save", most = limits.name or NAME_LETTERS, text = contact.name, show = in_talk(a, mine), every = CALM })
		if name and name ~= "" and name ~= contact.name then
			done_(a, "contactKept", XEL.callback("contacts.save", { id = contact.id, name = name, number = mine.id }))
		end
	end,
	renumber = function(a, mine)
		local contact, who = names[mine.id], loaded
		if not contact or not contact.id then
			return refresh(a)
		end
		local form = { id = contact.id, name = contact.name }
		local show = in_talk(a, mine)
		local kept = save_number(a, form, { what = `{say("contactNumber")} {contact.name}`, verb = "save", most = 16, text = mine.id, show = show, every = CALM, keep = true })
		if kept then
			names[mine.id] = nil
			mine.id, mine.messages = kept.number, {}
			learn(kept.number, kept.name, kept.photo, false, kept.id) -- blocked or not: the server says it next
		end
		if who == loaded then
			show(nil)
		end
	end,
	call = function(a, mine) PHONE_CALL_TO(mine.id) end,
	photo = function(a, mine)
		mine.photos = nil
		next_photo(a, mine)
	end,
	nextPhoto = next_photo,
	sendPhoto = function(a, mine)
		local one = mine.photos and mine.photos[mine.photo]
		if not one then
			return
		end
		mine.menu = nil
		draw(a)
		done_(a, "photoSent", XEL.callback("messages.send", { to = mine.id, photo = one.id }))
	end,
	addContact = function(a, mine)
		local name = PHONE_WRITE({ what = say("contactName"), verb = "save", most = limits.name or NAME_LETTERS, show = in_talk(a, mine), every = CALM })
		if name and name ~= "" then
			done_(a, "contactKept", XEL.callback("contacts.save", { name = name, number = mine.id }))
		end
	end,
	noContactYes = function(a, mine)
		local contact = names[mine.id]
		if contact and contact.id then
			done_(a, "contactGone", XEL.callback("contacts.remove", contact.id))
		end
	end,
	noTalkYes = function(a, mine) done_(a, "talkGone", XEL.callback("messages.delete", mine.id)) end,
	block = function(a, mine) done_(a, "blockDone", XEL.callback("contacts.block", mine.id, true)) end,
	unblock = function(a, mine) done_(a, "unblockDone", XEL.callback("contacts.block", mine.id, false)) end,
	answer = CALLS.answer,
	refuse = CALLS.refuse,
	hangup = CALLS.hangup,
}
local PAGES = { more = "more", photo = "photo", nextPhoto = "photo", noContact = "noContact", noTalk = "noTalk" } -- what is under the conversation after one; the rest: the first buttons

local IN_PLACE = { rename = true, renumber = true, addContact = true } -- followed by a field, in the place of the button

local function press(a, n: number)
	local mine, id = a.talk, a.shown[n]
	if not mine or not id or mine.busy or now() - (mine.pressed or 0) < 0.5 then -- the press that sent a text is no other one
		return
	end
	if id ~= "sendPhoto" then
		mine.menu = PAGES[id]
		mine.place, mine.under = nil, nil
		if IN_PLACE[id] then
			mine.place, mine.under = n, buttons_of(a, mine)
		end
		draw(a)
	end
	if id == "noContact" and mine.card then
		mine.pressed = now() + 0.5 -- the next one is for good: not by a press too many
	end
	if BUTTONS[id] then
		mine.busy = true -- one at a time: an answer can take a while
		local ok, why = pcall(BUTTONS[id], a, mine)
		mine.busy, mine.pressed = nil, now()
		if not ok then
			print("xel_phone: " .. tostring(why))
		end
	end
end

local function open_talk(a, id: string)
	a.talk = { id = id:match("^c:(.+)") or id, thread = id, card = a.home == "book", messages = {} }
	reading()
	draw(a) -- its page and the way to write, before what is in it
	refresh(a)
end

local function left(a)
	a.talk = nil
	reading()
end

table.insert(PHONE_HEARS, function(e): boolean
	if e.kind == "exit" then
		for _, a in APPS do
			if a.tile then
				left(a)
				a.view = a.first
				draw(a)
			end
		end
		return false -- the others' too
	end
	local a = if not e.app then nil elseif e.app == TALKS.tile then TALKS elseif e.app == BOOK.tile then BOOK else nil
	if not a then
		return false
	elseif e.kind == "focus" and e.action == nil then
		left(a)
		back(a) -- on the tile: there when it opens
	elseif e.action == "open" then
		open_talk(a, e.thread)
	elseif e.action == "close" then
		left(a)
		draw(a)
		if a == BOOK then
			refresh(a)
		end
	elseif e.action == "pick" then
		XEL.thread(choose, a, e.thread)
	elseif e.action == "write" and a.talk then
		XEL.thread(press, a, tonumber(e.button) or 1)
	end
	return true
end)

---------------------------------------------------------------------------
-- The apps
---------------------------------------------------------------------------

local function close()
	for _, a in APPS do
		if a.tile then
			a.tile, a.view = nil, a.first
			left(a)
			pcall(phone.app_remove, a.name)
		end
	end
	pcall(phone.hide, SCREEN, false)
end

local function open()
	local ok, there = pcall(phone.available)
	if not ok or not there then
		return
	end
	for _, a in APPS do
		if not a.tile then
			local fine, id = pcall(phone.app_add, a.name, say(a.name), a.icon, SCREEN, PHONE_PLACE(a.name))
			if fine and type(id) == "string" then
				a.tile = id
				if type(phone.screen_texts) == "function" then
					pcall(phone.screen_texts, a.name, { [HEADS[1]] = say(a.name), [HEADS[2]] = say(if a == BOOK then "people" else "talks") })
				end
				draw(a)
				refresh(a)
			end
		end
	end
	if TALKS.tile then
		pcall(phone.hide, SCREEN)
	end
end

-- Nothing of the last card's, or of the last character's.
local function forget()
	loaded += 1 -- nor an answer about it that is still on its way
	names, drafts = {}, {}
	for _, a in APPS do
		a.first = list_of(a.home)
		a.view, a.stale, a.busy, a.turning, a.narrow, a.typing = a.first, false, false, false, false, nil
		left(a)
	end
end

table.insert(PHONE_STATES, function(got)
	if not got then
		number = nil
		forget()
		return close()
	end
	limits = type(got.limits) == "table" and got.limits or limits
	local words = PHONE_WORDS or {}
	local why = if (tonumber(got.blocked) or 0) > 0 then words.sim_blocked or words.no_sim else words.no_sim
	local changed = got.number ~= number or (got.holder == true) ~= own or not number and why ~= without
	local calls = type(got.unread) == "table" and tonumber(got.unread.calls) or 0
	local rang = calls ~= missed
	number, own, without, missed = got.number, got.holder == true, why, calls
	if changed then
		forget()
	end
	if not got.phone then
		close()
	elseif not TALKS.tile then
		open()
	elseif changed then
		for _, a in APPS do
			draw(a)
			refresh(a)
		end
	elseif rang then
		draw(BOOK)
	end
end)

local function refresh_all()
	for _, a in APPS do
		refresh(a)
	end
end

net.on("xel_phone:changed", function(what)
	if what == "contacts" then
		refresh_all()
	elseif what == "messages" then
		refresh(TALKS)
		if BOOK.talk then
			refresh(BOOK)
		end
	elseif what == "calls" and BOOK.view.kind == "calls" then
		refresh(BOOK)
	end
end)

net.on("xel_phone:message", function()
	refresh(TALKS)
	if BOOK.talk then
		refresh(BOOK)
	end
end)

set_interval(500, function()
	for _, a in APPS do
		if a.talk and PHONE_AWAY() then
			left(a) -- the phone went without a word
		end
		if a.stale and not a.busy then
			refresh(a)
		end
	end
end)

table.insert(PHONE_CALL_HEARS, function()
	for _, a in APPS do
		if PHONE_CALL() and a.talk and a.talk.menu then
			a.talk.menu = nil -- its own buttons first
		end
	end
	draw_all()
end)

-- How long it has lasted, while they look.
set_interval(1000, function()
	local call = PHONE_CALL()
	if call and call.state == "talking" and not PHONE_AWAY() then
		draw_all()
	end
end)
