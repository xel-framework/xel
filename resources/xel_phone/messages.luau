-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Messages between players and their contacts, on the phone's own conversations: two apps on one screen, since the stock one for
-- contacts crashes the game. Messages is the list with each last line, and one open with its bubbles and photos. Contacts is everybody
-- by the alphabet. Each list is read a page at a time. Two pages take the place of the list, in its own rows: a contact's (their
-- picture and number, then calling, writing and what else can be done), and that of a call (who, how it stands, answering, hanging
-- up). The game knows of one page only there: going back from those is done here. The server keeps it all, and decides what is sent.
--
-- A conversation has one thing to choose: the bar they write in. Everything else has the phone's own key for more, R or X: in a
-- conversation it takes a photo to send, in the list it opens the page of whoever the finger is on.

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
local TRIES = 5 -- times a photo to send is asked for
local SHORT = 2 -- rows of a conversation shown above the bar while they write with the finger up in it
local IDLE = 10 -- seconds the bar waits for the next message before it lets them walk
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
		narrow = false, -- only the first row of the list, or a page's first choice, for a moment: the finger goes to it
		talk = nil, -- the open conversation: {id, thread, messages, field?, out?, photos?, photo?, up?, chatting?, refused?}. thread: the row it
		-- was opened by; out: messages on their way; refused: words that came back while they write; photos: they choose one; up: the
		-- finger is on a message
		card = nil, -- whose page is in the place of the list: {id, sure, at}. sure: the row that deletes and was chosen once
		under = nil, -- the row the finger is on, in its lists
		where = {}, -- row -> 1 for the upper list, 2 for the lower
		finger = 1, -- which of them it is in
		below = false, -- what can be done on a page is in the lower list
		called = nil, -- the id of the last call its page was made for
		aside = nil, -- the id of the call whose page they left: a row on top of the list goes back to it
		typing = nil, -- what they write in a row of the list: {id, field}
		shown = nil, -- what its bar is, as the phone has it: a key of BAR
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

-- Whether the call's page is what the app shows: until they leave it, and a moment after its end.
local function on_call(a): boolean
	local call = PHONE_CALL() or PHONE_CALL_LAST()
	return call ~= nil and a.aside ~= call.id
end

-- Somebody at the top of their page: their picture, or the first letter of their name.
local function face_or_letter(id: string, name: string?): string?
	return face(id) or PHONE_LETTER(name)
end

-- Who is called or calls, and how it stands: the first row of its page, and what leads back to it from elsewhere. The same row:
-- the finger stays on it.
local function call_row(id: string?)
	local with = PHONE_CALL() or PHONE_CALL_LAST()
	local known = names[with.number]
	local name = if known and known.name then name_of(with.number) else with.name
	return { id = id or "who", name = name or with.number, text = PHONE_CLEAN(PHONE_CALL_STATE()), avatar = face_or_letter(with.number, name), opens = false }
end

-- Taking a call and ending it are one row, and calling from a contact's page is that row too: the finger stays on it.
local function call_page()
	local call = PHONE_CALL()
	local rows = { call_row() }
	if call and call.state == "incoming" then
		table.insert(rows, { id = "call", name = say("answer"), avatar = PHONE_FACE("call"), opens = false })
		table.insert(rows, { id = "refuse", name = say("refuse"), avatar = PHONE_FACE("hangup"), opens = false })
	elseif call then
		table.insert(rows, { id = "call", name = say("hangUp"), avatar = PHONE_FACE("hangup"), opens = false })
	end
	return rows
end

-- Whether there is a conversation with them, as far as the lists that were read say.
local function has_talk(id: string): boolean
	for _, list in { TALKS.first, TALKS.view } do
		for _, one in if list.kind == "talks" then list.rows else {} do
			if one.number == id then
				return true
			end
		end
	end
	return false
end

-- What can be done with somebody. What can't be undone comes last.
local function card_page(a)
	local id = a.card.id
	local contact = is_contact(id)
	local name = if contact then name_of(id) else nil
	local sure = a.card.sure
	local rows = { { id = "who", name = name or id, text = if contact then id else say("notContact"),
		avatar = face_or_letter(id, name), opens = false } }
	local function row(what: string, words: string, icon: string, under: string?)
		table.insert(rows, { id = what, name = say(words), text = under, avatar = PHONE_FACE(icon), opens = false })
	end
	if sure then
		-- A page of its own: the finger was seen to be on none when the words of its row alone changed.
		row(sure, "sure", "delete", say(if sure == "noTalk" then "noTalk" else "noContact"))
		row("keep", "keep", "block")
		return rows
	elseif PHONE_CALL() then
		table.insert(rows, call_row("oncall"))
	elseif own then
		row("call", "call", "call")
	end
	row("m:" .. id, "message", "message")
	rows[#rows].opens = true -- the game itself goes to the conversation
	if own then
		row("p:" .. id, "sendPhoto", "photo")
		rows[#rows].opens = true
	end
	if not own then
		row("none", "readOnly", "block", say("readOnlyHint"))
		return rows
	end
	row("rename", if contact then "rename" else "addContact", "pen") -- one row: the finger is on it once they are saved
	if contact then
		row("renumber", "renumber", "number")
	end
	row("block", if is_blocked(id) then "unblock" else "block", "block", if is_blocked(id) then say("isBlocked") else nil)
	if has_talk(id) then
		row("noTalk", "noTalk", "delete")
	end
	if contact then
		row("delete", "noContact", "delete")
	end
	return rows
end

-- What the way to write says: what was left there, or what it does.
local function write_words(id: string): string
	local left = drafts[id]
	return if left then `{say("draft")} {left}` else say("writeMessage")
end

-- The key for more, in words: the phone's own, as its home screen shows it.
local function key_for(what: string): string
	return PHONE_KEY(if PHONE_PAD() then "padMore" else "keyMore", what)
end

-- The one thing that can be chosen: the bar, or what stands in its place. The finger is on it, and stays when its words change.
local function bar_of(mine): (string, string)
	if mine.field then
		return "field", mine.field.text
	elseif not own then
		return "readOnly", say("readOnly") -- says why, and does nothing else
	elseif mine.photos then
		return "sendPhoto", say("sendThis")
	end
	return "write", write_words(mine.id)
end

-- One small line above the bar, never a button.
local function hint_of(a, mine): string?
	local call, field = PHONE_CALL(), mine.field
	if field then
		return if field.stop then `{field.send} \u{b7} {field.stop}` else field.send
	elseif mine.photos then
		return if #mine.photos == 0 then say("wait") else `\u{2039}  {mine.photo}/{#mine.photos}  \u{203a}`
	elseif call and on_call(a) then
		return say(if call.state == "incoming" then "backToAnswer" else "backToCall")
	elseif own then
		return key_for("photoVerb")
	end
	return nil
end

local function talk_of(a, mine)
	local call, field = PHONE_CALL(), mine.field
	local bar, words = bar_of(mine)
	a.shown = bar
	local name = name_of(mine.id)
	if call and (call.state == "incoming" or call.number == mine.id and not field) then
		local known = names[call.number]
		name = PHONE_CLEAN(PHONE_CALL_WORDS(if known and known.name then name_of(call.number) else call.name or call.number))
	elseif is_blocked(mine.id) then
		name = PHONE_CLEAN(`{name} ({say("blocked")})`)
	end
	local rows = {}
	if mine.photos then
		local one = mine.photos[mine.photo]
		if one then
			rows = { if one.key then { picture = one.key, mine = true } else { line = say("wait") } }
		end
	else
		rows = rows_of(mine.messages)
		for _, text in mine.out or {} do
			for _, part in split(text) do
				table.insert(rows, { text = part, mine = true })
			end
		end
		if mine.out and #mine.out > 0 then
			table.insert(rows, { line = say("sending") })
		end
		while mine.short and #rows > SHORT do
			table.remove(rows, 1)
		end
	end
	local hint = PHONE_CLEAN(hint_of(a, mine) or "")
	if hint then
		table.insert(rows, { line = hint })
	end
	while #rows > ROWS do
		table.remove(rows, 1)
	end
	words = PHONE_CLEAN(words) or "?"
	return { id = mine.thread, name = name, avatar = face_or_letter(mine.id, if is_contact(mine.id) then name else nil), write = words, buttons = { words }, messages = rows }
end

local function is_number(words): boolean
	return words ~= nil and words:find("%d") ~= nil and words:find("^[%d%s%-%.%(%)%+/]+$") ~= nil
end

-- The number they looked for, when it isn't one of their contacts. Whether somebody has it isn't said: the server doesn't tell.
local function stranger(list): string?
	local other = list.exact
	return if other and is_number(list.words) and other ~= number and not is_contact(other) then other else nil
end

local draw

-- With two rows that changed at once the phone was seen to show the finger on none. So who a page is about, which nobody's finger
-- needs, waits when what can be chosen changes too.
local function calm(a, above, list)
	local who = above[1]
	if not who or who.id ~= "who" then
		a.who, a.others = nil, nil
		return
	end
	local others = {}
	for _, rows in { above, list } do
		for _, row in rows do
			if row ~= who then
				table.insert(others, row.name .. (row.text or ""))
			end
		end
	end
	local key = table.concat(others, "\n")
	if a.who and a.others ~= key and (a.who.name ~= who.name or a.who.text ~= who.text or a.who.avatar ~= who.avatar) then
		above[1] = a.who
		set_timeout(NARROW, function() draw(a) end)
	end
	a.who, a.others = above[1], key
end

function draw(a)
	if not a.tile then
		return
	end
	local list, above = {}, {}
	local call = PHONE_CALL()
	local mine = if on_call(a) then call_page() elseif a.card and number then card_page(a) else nil
	if mine and a.below then
		above, list = { table.remove(mine, 1) }, mine
	elseif mine then
		above = mine
	elseif call then
		table.insert(above, call_row())
	end
	if mine then
		if a.narrow then
			above = if a.below then {} else { above[1] }
		end
	elseif not number then
		table.insert(above, { id = "none", name = PHONE_CLEAN(without) or say("noNumber"), opens = false })
	else
		local list_, kind = a.view, a.view.kind
		local function row(id: string, name: string, under: string?)
			table.insert(above, { id = id, name = name, text = PHONE_CLEAN(under), opens = false })
		end
		if kind == "found" then -- what can be done with it first: the finger comes back to the top
			local other = stranger(list_)
			if other then
				if a == TALKS and own then
					row("say", say("writeMessage"), other)
				end
				row("n:" .. other, if a == TALKS then say("card") else other, say("notContact"))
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
			local row = { id = if kind == "calls" then "c:" .. one.number else one.number, name = name_of(one.number), avatar = face(one.number), opens = a == TALKS }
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
		if a.alone and #above > 0 then
			above, list = { above[1] }, {}
		else
			list = { list[1] }
		end
	end
	calm(a, above, list)
	if a.typing then
		-- A page of its own: the field, then the keys (with another row after it, the phone changes a row without a jump). The
		-- finger is on one of the two, and moves nothing until the end.
		local field = a.typing.field
		local rows = {
			{ id = a.typing.id, name = PHONE_CLEAN(field.what), text = PHONE_CLEAN(field.text), opens = false },
			{ id = "keys", name = PHONE_CLEAN(field.send), text = field.stop and PHONE_CLEAN(field.stop), opens = false },
		}
		if mine and a.below then
			list = rows -- where the row was; who it is about stays
		else
			above, list = rows, {}
		end
	end
	a.where = {}
	for i, rows in { above, list } do
		for _, row in rows do
			a.where[row.id] = i
		end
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

-- Waits. What the card says of whoever's page is there. What they wrote stays unread: it isn't on the screen.
local function read_card(a, who: number)
	local card = a.card
	local person = XEL.callback("contacts.person", card.id)
	if who ~= loaded or type(person) ~= "table" or not person.number then
		return
	end
	learn(person.number, person.name, person.photo, person.blocked, person.id)
	draw(a)
	local key = person.photo and PHONE_PICTURE(person.photo)
	if key and who == loaded and names[person.number] and names[person.number].photo == person.photo then
		names[person.number].key = key
		draw(a)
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
	if a.card then
		read_card(a, who) -- the list is read again when they come back to it
		return who == loaded and read_talk(a, who)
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

-- Where a field shows: in the conversation, in the place of its bar, or in a row of the list.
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

-- Waits. The messages they wrote go one after the other, while they write the next one. One that is refused stops those behind it:
-- they are in the bar again, as not sent.
local function deliver(a, mine)
	local who = loaded
	while #mine.out > 0 do
		local text = mine.out[1]
		local sent, why = XEL.callback("messages.send", { to = mine.id, text = text })
		if who ~= loaded then
			return
		elseif not sent then
			local back = table.concat(mine.out, " ")
			mine.out = {}
			if mine.chatting then
				mine.refused = back -- they write: it joins what is in the bar then
			else
				drafts[mine.id] = if drafts[mine.id] then `{back} {drafts[mine.id]}` else back
			end
			tell(why)
			if a.talk == mine then
				PHONE_STOP() -- to show it, unless they are in the middle of the next one
			end
			break
		end
		table.remove(mine.out, 1)
		-- There until the server's own list has it.
		table.insert(mine.messages, 1, { text = text, mine = true, at = if mine.messages[1] then mine.messages[1].at else tonumber(sent.at) or 0 })
		draw(a)
	end
	draw(a)
	refresh(a)
end

-- Waits. The bar: what they write is sent with Enter, and the bar is there for the next one, until they give up or leave it alone.
-- With a controller it closes each time: the words come from the keyboard, and A is in the hand to open it again.
local function chat(a, mine)
	local who, to, first = loaded, mine.id, true
	-- The finger is up in the messages and stays there, with the page around it: so the last ones alone, and the bar is in sight.
	mine.short, mine.chatting = mine.up, true
	repeat
		local text, left = PHONE_WRITE({
			what = say("writingTo") .. " " .. name_of(to), verb = "send", over = "done", most = limits.message or LETTERS, text = drafts[to],
			show = in_talk(a, mine), every = CALM, next = not first, idle = if first then nil else IDLE,
		})
		if who ~= loaded then
			return
		end
		local more = text ~= nil and text ~= ""
		local kept = XEL.trim((mine.refused or "") .. " " .. (if more then "" else left))
		drafts[to], mine.refused = if kept ~= "" then kept else nil, nil
		if more then
			mine.out = mine.out or {}
			table.insert(mine.out, text)
			if #mine.out == 1 then
				XEL.thread(deliver, a, mine)
			end
		end
		first = false
		if a.talk == mine then
			draw(a)
		end
	until not more or a.talk ~= mine or PHONE_PAD()
	mine.chatting = nil
	if mine.short then
		mine.short = nil
		if a.talk == mine then
			draw(a)
		end
	end
end

-- Waits. A message to somebody whose conversation isn't open, written in the row `id` of the list, after another question.
local function send(a, to: string, id: string)
	local who, show = loaded, in_list(a, id)
	local text, left = PHONE_WRITE({
		what = say("writingTo") .. " " .. name_of(to), verb = "send", most = limits.message or LETTERS, text = drafts[to], show = show, fits = WIDE,
		next = true, keep = true,
	})
	if who ~= loaded then
		return
	end
	drafts[to] = left ~= "" and left or nil
	if text and text ~= "" then
		local sent, why = XEL.callback("messages.send", { to = to, text = text })
		if who ~= loaded then
			return
		elseif sent then
			drafts[to] = nil
		else
			tell(why) -- and it is kept: they don't write it twice
		end
		refresh(a)
	end
	show(nil)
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
		a.narrow, a.alone = true, false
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

-- What the server answered to a change of one's own: it says itself what is to be read again.
local function done_(a, words: string, done, why)
	if done then
		XEL.notify(say(words))
		refresh(a)
	else
		tell(why)
	end
end

-- A page in the place of the list. The screen has two lists, and the finger stays in the one it is in: seen to be shown in both, or
-- lost, when it had to change. So what can be done is in that one: under who it is about, or after it.
-- It comes to a row by that one being alone for a moment.
local function narrow(a, alone: boolean)
	local mine = {}
	a.narrow, a.alone = mine, alone
	draw(a)
	set_timeout(NARROW, function()
		if a.narrow == mine then
			a.narrow = false
			draw(a)
		end
	end)
end

local function turn_page(a)
	a.below = a.finger == 2
	narrow(a, false)
end

-- Back from a page to the list. In the lower one the finger finds its row again by itself; in the upper one, with the row it was on
-- gone, it was seen to be on none.
local function leave_page(a)
	if a.below then
		draw(a)
	else
		narrow(a, true)
	end
end

local function open_card(a, id: string)
	a.card = { id = id }
	turn_page(a)
	refresh(a)
end

local function close_card(a)
	a.card = nil
	leave_page(a)
	refresh(a)
end

-- What can't be undone is asked: true at the second press, and not one that came by itself with the first.
local function sure(a, card, what: string): boolean
	if card.sure ~= what then
		card.sure, card.at = what, now()
		turn_page(a)
		return false
	end
	return now() - card.at >= 0.8
end

local function unsure(a, card)
	card.sure = nil
	if a.card == card then
		turn_page(a)
	end
end

-- Waits. The rows of a contact's page.
local CARD = {
	rename = function(a, card)
		local contact, who = names[card.id], loaded
		if is_contact(card.id) and not contact.id then
			return refresh(a) -- not known yet
		end
		local was = contact and contact.name
		local name = PHONE_WRITE({ what = say("contactName"), verb = "save", most = limits.name or NAME_LETTERS, text = was, show = in_list(a, "rename"), fits = WIDE })
		if who == loaded and name and name ~= "" and name ~= was then
			local kept, why = XEL.callback("contacts.save", { id = contact and contact.id, name = name, number = card.id })
			if who == loaded then
				tell_kept(kept, why)
				refresh(a)
			end
		end
	end,
	renumber = function(a, card)
		local contact, who = names[card.id], loaded
		if not contact or not contact.id then
			return refresh(a)
		end
		local show = in_list(a, "renumber")
		local kept = save_number(a, { id = contact.id, name = contact.name }, { what = `{say("contactNumber")} {contact.name}`, verb = "save", most = 16, text = card.id, show = show, fits = WIDE, keep = true })
		if who ~= loaded then
			return
		elseif kept then
			names[card.id] = nil
			card.id = kept.number
			learn(kept.number, kept.name, kept.photo, false, kept.id) -- blocked or not: the server says it next
		end
		show(nil)
	end,
	block = function(a, card)
		local on_ = not is_blocked(card.id)
		local who = loaded
		local done, why = XEL.callback("contacts.block", card.id, on_)
		if who == loaded then
			done_(a, if on_ then "blockDone" else "unblockDone", done, why)
			if done and a.card == card then
				names[card.id] = names[card.id] or {}
				names[card.id].blocked = on_
				turn_page(a) -- this row changed under the finger, which was seen to be on none then
			end
		end
	end,
	delete = function(a, card)
		if not sure(a, card, "delete") then
			return
		end
		local contact, who = names[card.id], loaded
		if contact and contact.id then
			local gone, why = XEL.callback("contacts.remove", contact.id)
			if who ~= loaded then
				return
			end
			done_(a, "contactGone", gone, why)
			if gone and a.card == card then
				names[card.id] = nil
				return close_card(a)
			end
		end
		unsure(a, card)
	end,
	noTalk = function(a, card)
		if not sure(a, card, "noTalk") then
			return
		end
		local who = loaded
		local gone, why = XEL.callback("messages.delete", card.id)
		if who ~= loaded then
			return
		end
		done_(a, "talkGone", gone, why)
		if gone then
			for _, list in { TALKS.first, TALKS.view } do -- gone at once: the list comes back before the server's
				for i = #list.rows, 1, -1 do
					if list.kind == "talks" and list.rows[i].number == card.id then
						table.remove(list.rows, i)
					end
				end
			end
		end
		if gone and a == TALKS and a.card == card then
			close_card(a)
		else
			unsure(a, card)
		end
	end,
	keep = unsure,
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
			PHONE_CALL_ANSWER(true)
		elseif call and now() - call.since > 1 then -- not with the press that called, or answered
			PHONE_CALL_END()
		elseif not call and a.card and own and not PHONE_CALL_LAST() then
			PHONE_CALL_TO(a.card.id)
		end
	elseif id == "refuse" then
		PHONE_CALL_ANSWER(false)
	elseif id == "who" or id == "oncall" then
		local call = PHONE_CALL()
		if call and not on_call(a) and (id == "oncall" or not a.card) then
			a.aside = nil
			turn_page(a)
		elseif on_call(a) and call and call.state == "incoming" then
			PHONE_CALL_ANSWER(true) -- the finger is there when the phone has just come out
		end
	elseif on_call(a) then
		return
	elseif a.card and CARD[id] then
		local card = a.card
		if own and not card.busy then
			card.busy = true -- one at a time: an answer can take a while
			local ok, why = pcall(CARD[id], a, card)
			card.busy = nil
			if not ok then
				print("xel_phone: " .. tostring(why))
			end
		end
	elseif a == BOOK and id:match("^[cn]?:?[%d%-]+$") or id:match("^n:") then -- somebody in a list
		open_card(a, id:match("^%a:(.+)") or id)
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
			local other = stranger(a.view)
			if other and a == BOOK then
				open_card(a, other)
			else
				not_found(a.view)
			end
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
	elseif id == "say" then
		local other = stranger(a.view)
		if other then
			send(a, other, id)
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
			return send(a, list.exact, id)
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

---------------------------------------------------------------------------
-- A photo to send: the picture in the place of the messages, left and right for the others, and the bar sends it.
---------------------------------------------------------------------------

-- Waits. `by`: 1 the next one, -1 the one before, 0 the one that is there.
local function turn_photo(a, mine, by: number)
	local count = #mine.photos
	if count == 0 then
		return
	end
	mine.photo = (mine.photo - 1 + by) % count + 1
	draw(a)
	local one = mine.photos[mine.photo]
	for _ = 1, TRIES do
		if one.key or a.talk ~= mine or not mine.photos or mine.photos[mine.photo] ~= one then
			return
		end
		one.key = PHONE_PICTURE(one.id)
		if one.key then
			return draw(a)
		end
		XEL.wait(2000) -- just after a restart the game still holds the picture of before
	end
end

local function no_photo(a, mine)
	mine.photos = nil
	if a.talk == mine then
		draw(a)
	end
end

-- Waits.
local function pick_photo(a, mine)
	mine.photos, mine.photo = {}, 1
	draw(a)
	local got, why = XEL.callback("photos.list")
	if a.talk ~= mine or not mine.photos then
		return
	elseif type(got) ~= "table" or type(got.photos) ~= "table" then
		no_photo(a, mine)
		return tell(why)
	elseif #got.photos == 0 then
		no_photo(a, mine)
		return XEL.notify(say("noPhotosYet"))
	end
	mine.photos = got.photos
	turn_photo(a, mine, 0)
end

-- The server shows no words on the screen for a message they have before their eyes.
local told = nil
local function reading()
	local id = nil
	for _, a in APPS do
		if a.talk then
			id = a.talk.id
		end
	end
	if id ~= told then
		told = id
		net.emit("xel_phone:reading", id or false)
	end
end

local BAR = {
	readOnly = function() tell("not_yours") end,
	write = chat,
	sendPhoto = function(a, mine)
		local one = mine.photos[mine.photo]
		if not one then
			return -- not there yet
		end
		no_photo(a, mine)
		local sent, why = XEL.callback("messages.send", { to = mine.id, photo = one.id })
		if sent then
			table.insert(mine.messages, 1, { text = "", photo = one.id, key = one.key, mine = true, at = tonumber(sent.at) or 0 })
			draw(a)
		end
		done_(a, "photoSent", sent, why)
	end,
}

-- The bar was chosen.
local function press(a)
	local mine, what = a.talk, a.shown
	if not mine or not BAR[what] or mine.busy or now() - (mine.pressed or 0) < 0.5 then -- the press that ended a text is no other one
		return
	end
	mine.busy = true -- one at a time: an answer can take a while
	local ok, why = pcall(BAR[what], a, mine)
	mine.busy, mine.pressed = nil, now()
	if not ok then
		print("xel_phone: " .. tostring(why))
	end
end

local function open_talk(a, id: string)
	local mine = { id = id:match("^%a:(.+)") or id, thread = id, messages = {} }
	a.talk = mine
	reading()
	draw(a) -- its page and the bar, before what is in it
	refresh(a)
	if id:sub(1, 2) == "p:" and own then -- "Send a photo", on their page
		XEL.thread(pick_photo, a, mine)
	end
end

local function left(a)
	a.talk = nil
	reading()
end

---------------------------------------------------------------------------
-- Going back. The game sees one page where there are several, and would leave the app: its own way back is off until they are at
-- the first one, and the keys that are it, or that one expects, are read here.
---------------------------------------------------------------------------

local CANCEL = { "INPUT_GAME_MENU_CANCEL", "INPUT_FRONTEND_CANCEL", "INPUT_FRONTEND_RRIGHT" }
local BACK_KEYS = { "backspace", "ctrl", "mouse2" }
local HELD = 0.4 -- seconds: the press that came back to the first page doesn't leave it too
local front = nil -- the app on the screen
local stopped, until_ = false, 0

local function deep(a): boolean
	if a ~= nil and a.talk then
		return a.talk.photos ~= nil
	end
	return a ~= nil and not a.typing and (on_call(a) or a.view ~= a.first or a.card ~= nil and number ~= nil)
end

local function step_back(a)
	if a.talk then
		no_photo(a, a.talk)
	elseif on_call(a) then
		a.aside = (PHONE_CALL() or PHONE_CALL_LAST()).id
		if a.card then
			turn_page(a)
		else
			leave_page(a)
		end
	elseif a.card and a.card.sure then
		a.card.sure = nil -- not that one after all
		turn_page(a)
	elseif a.card then
		close_card(a)
	else
		back(a)
	end
end

if type(input.block) == "function" then
	on("tick", function()
		local inside = front ~= nil and deep(front) and not PHONE_AWAY()
		if inside then
			until_ = now() + HELD
		end
		local wanted = inside or stopped and now() < until_
		if wanted ~= stopped then
			stopped = wanted
			for _, one in CANCEL do
				pcall(input.block, one, wanted, "back")
			end
			return -- the game had this one
		elseif not inside or PHONE_WRITING() or PHONE_WROTE() < HELD or input.overlay_busy() then
			return
		end
		local pressed = input.pad_pressed("b")
		for _, key in BACK_KEYS do
			pressed = pressed or input.pressed(key)
		end
		if pressed then
			step_back(front)
		end
	end)
end

---------------------------------------------------------------------------
-- The key for more, left and right, a click anywhere, and choosing with the finger up in the messages, where the game has nothing to
-- choose.
---------------------------------------------------------------------------

local pad_was = false
local side_was = 0

-- -1 or 1 when left or right was just pressed, on the keyboard, the cross or the left stick.
local function side(): number
	local pad = type(input.pad) == "function" and input.pad() or nil
	local x = pad and tonumber(pad.lx) or 0
	local stick = if x > 0.6 then 1 elseif x < -0.6 then -1 else 0
	local moved = if stick ~= side_was then stick else 0
	side_was = stick
	if input.pressed("left") or input.pad_pressed("left") then
		return -1
	elseif input.pressed("right") or input.pad_pressed("right") then
		return 1
	end
	return moved
end

on("tick", function()
	local a = front
	if not a or not own then
		return
	end
	local mine, by = a.talk, side()
	if PHONE_WRITING() or PHONE_WROTE() < HELD or PHONE_AWAY() or input.overlay_busy() then
		return
	end
	if pad_was ~= PHONE_PAD() then
		pad_was = PHONE_PAD()
		if mine then
			draw(a) -- the key it names
		end
	end
	local more = input.pressed("r") or input.pad_pressed("x")
	if mine and mine.photos then
		if more then
			no_photo(a, mine)
		elseif by ~= 0 and not mine.busy then
			XEL.thread(turn_photo, a, mine, by)
		end
	elseif mine and more and not mine.busy then
		XEL.thread(pick_photo, a, mine)
	elseif mine and (input.pressed("mouse1") or mine.up and (input.pressed("enter") or input.pressed("space") or input.pad_pressed("a"))) then
		XEL.thread(press, a)
	elseif not mine and more and a.card and not a.card.busy and not a.typing and not on_call(a) then
		close_card(a) -- the key that opened it
	elseif not mine and more and a.under and not a.card and not a.typing and not on_call(a) and a.where[a.under] == 2 then
		local id = a.under:match("^[%d%-]+$")
		if id then
			open_card(a, id)
		end
	end
end)

local function reset(a)
	left(a)
	a.finger, a.under = 1, nil
	a.card, a.aside = nil, nil
end

-- The titles of its two lists. Above the conversations, the key that opens the page of whoever the finger is on: for a keyboard and
-- a controller at once, as the phone reads a title when the app opens and never again.
local function titles(a)
	if type(phone.screen_texts) == "function" then
		pcall(phone.screen_texts, a.name, { [HEADS[1]] = say(a.name), [HEADS[2]] = if a == TALKS and own then say("moreHint") else "\u{a0}" })
	end
end

table.insert(PHONE_HEARS, function(e): boolean
	if e.kind == "exit" then
		front = nil
		for _, a in APPS do
			if a.tile then
				reset(a)
				a.view = a.first
				draw(a)
			end
		end
		return false -- the others' too
	end
	local a = if not e.app then nil elseif e.app == TALKS.tile then TALKS elseif e.app == BOOK.tile then BOOK else nil
	if not a then
		return false
	end
	front = if e.kind == "focus" and e.action == nil or e.kind == "back" and e.action ~= "close" then nil else a
	if e.action == "person" or e.action == "pick" or e.action == "open" then
		a.finger = a.where[e.thread] or a.finger
		a.under = e.thread
	elseif e.kind == "row" and a.talk then
		a.talk.up = e.action == "message" or nil
	end
	if e.kind == "focus" and e.action == nil then
		reset(a)
		titles(a) -- it reads them as it opens
		back(a) -- on the tile: there when it opens
	elseif e.action == "open" then
		open_talk(a, e.thread)
	elseif e.action == "close" then
		left(a)
		draw(a)
		if a.card or a == BOOK then
			refresh(a)
		end
	elseif e.action == "pick" then
		XEL.thread(choose, a, e.thread)
	elseif e.action == "write" and a.talk then
		XEL.thread(press, a)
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
			reset(a)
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
				titles(a)
				draw(a)
				refresh(a)
			end
		end
	end
	if TALKS.tile then
		pcall(phone.hide, SCREEN)
	end
	-- The round pictures, one at a time: a script is stopped when it works too long at once.
	XEL.thread(function()
		for name in PHONE_FACES do
			PHONE_FACE(name)
			XEL.wait(100)
		end
	end)
end

-- Nothing of the last card's, or of the last character's.
local function forget()
	loaded += 1 -- nor an answer about it that is still on its way
	names, drafts = {}, {}
	for _, a in APPS do
		a.first = list_of(a.home)
		a.view, a.stale, a.busy, a.turning, a.narrow, a.typing = a.first, false, false, false, false, nil
		reset(a)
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
			reset(a) -- the phone went without a word
		end
		if a.stale and not a.busy then
			refresh(a)
		end
	end
end)

table.insert(PHONE_CALL_HEARS, function()
	if PHONE_CALL() and PHONE_CALL().state == "incoming" then
		PHONE_STOP() -- an empty bar gives its keys back: they may want to answer
	end
	for _, a in APPS do
		local call = PHONE_CALL()
		if call and a.called ~= call.id then
			a.called = call.id
			if not (a.card and a.card.id == call.number and call.state == "calling") then -- else the finger is on the row that called
				turn_page(a)
			end
		elseif a.called and not on_call(a) and not call then
			a.called = nil
			if a.aside == nil and not a.card then
				leave_page(a) -- its page goes by itself, a moment after its end
			end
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
