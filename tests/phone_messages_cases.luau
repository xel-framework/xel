-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- xel_phone: the messages screen, its contacts, and what is written in it.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    the phone's messages: " .. name) else failed += 1 HOST.print("FAIL  the phone's messages: " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end
local LEA_ = "512-3456"
local BOOK_ = "0badf0df"
local apps, queue, hidden, shown, book = {}, {}, {}, nil, nil -- shown: what the messages have; book: the contacts
local skin, playing = nil, nil
local texts = {}
HELD = 9
function call(who, what, name, which, volume)
	if what ~= "sound" then return nil end
	assert(who == "xel_core" and name == "xel_phone", "whose") assert(which == false or volume > 0 and volume <= 1, "how it plays")
	playing = which or nil
	return true
end
me = function() return { id = 7 } end
players = function() return {} end
ui.prompt = function() end
ui.prompt_pressed = function() return false end
ui.game_notice = function() error("a box in the corner") end
text = { set = function() return true end }
local function heard() return playing or "" end
-- As the platform checks them.
local function words(value, empty) assert(value == nil and empty or type(value) == "string" and #value > 0 and #value <= 255 and not value:find("%c"), "words: " .. tostring(value)) end
local function people(list, most)
	assert(#list <= most, "too many people")
	local seen = {}
	for _, p in list do
		assert(#p.id > 0 and #p.id <= 16 and p.id:match("^%g+$") and not seen[p.id], "id: " .. tostring(p.id))
		seen[p.id] = true words(p.name) words(p.text, true)
	end
end
phone = {
	available = function() return true end, state = function() return HELD, "home" end,
	app_add = function(name, _, _, _, place) apps[name] = place or true return ({ messages = "0badf0de", contacts = BOOK_ })[name] or "00000001" end,
	app_remove = function(name) apps[name] = nil return true end,
	app_icon = function() end, capture = function() return true end, screen_rows = function() end, screen_texts = function(name, t) texts[name] = t end, screen_list = function() end,
	picture = function(name) return string.format("%016x", #name * 100 + name:byte(-1)) end,
	picture_drop = function() return true end,
	hide = function(id, on_) hidden[id] = on_ ~= false or nil return true end,
	screen_messages = function(name, given)
		people(given.threads, 24) people(given.suggested, 24)
		local talk = given.conversation
		if talk then
			words(talk.name) assert(#talk.buttons <= 6, "buttons") for _, one in talk.buttons do words(one) end assert(#talk.messages <= 40, "too many messages")
			for _, m in talk.messages do if m.line then words(m.line) elseif not m.picture then words(m.text) end end
		end
		if name == "contacts" then book = given else shown = given end
	end,
	skin = function(name) skin = name end,
	events = function() local q = queue queue = {} return q end,
}

LOAD()
emit("resource_started", "xel_phone")
local SHARED = { config = { interaction = "native", locale = "en", currency = "$" }, jobs = {}, gangs = {}, items = {}, groups = {} }
local function load(id)
	HOST.server("xel:client:load", { source = 7, citizenid = id, job = { name = "unemployed", onDuty = false, grade = { level = 0 } }, items = {}, money = { bank = 1, cash = 1, dirty = 0 }, metadata = {} }, SHARED)
end
local function asked(name)
	for i = #HOST.sent, 1, -1 do
		local s = HOST.sent[i]
		local args = s.args or s
		if s.name == "xel:cb:xel_phone" and args[2] == name then return args end
	end
	return nil
end
local function times(name) local n = 0 for _, s in HOST.sent do if s.name == "xel:cb:xel_phone" and (s.args or s)[2] == name then n += 1 end end return n end
local function answer(name, ...) local q = asked(name) assert(q, "not asked: " .. name) HOST.server("xel:cbr:xel_phone", q[1], true, ...) end
local function refuse(name, why) local q = asked(name) assert(q, "not asked: " .. name) HOST.server("xel:cbr:xel_phone", q[1], false, why) end
local function event(e) table.insert(queue, e) HOST.wait(0.1) end
local function press(button) HOST.pad = button HOST.wait(0.02) HOST.pad = nil HOST.wait(0.1) end
local function type_in(text) HOST.wait(0.5) HOST.typed = text HOST.wait(0.1) end
local function ring(state, more) local c = { id = "c1", number = LEA_, state = state } for k, v in more or {} do c[k] = v end HOST.server("xel_phone:call", c) end
local function button(n) HOST.wait(1.1) event({ app = "0badf0de", kind = "select", thread = LEA_, action = "write", button = n }) end
local function buttons() return table.concat(shown.conversation.buttons, ",") end
local function sent(name) for i = #HOST.sent, 1, -1 do if HOST.sent[i].name == name then return HOST.sent[i] end end return nil end
local function say(e) e.app = "0badf0de" event(e) end
local LEA, MARCO = LEA_, "555-0142"
local function state(more) local s = { phone = true, number = "512-0001", holder = true, words = { no_sim = "No SIM card.", unknown_number = "Nobody has this number.", not_yours = "Not your card." }, limits = { message = 250, name = 24 } } for k, v in more or {} do s[k] = v end return s end
local PEOPLE = { { id = 1, name = "Lea", number = LEA }, { id = 2, name = "Leon", number = "512-7777" } }
local function talks(list, more) for _, t in list do t.name = t.name or t.number == LEA_ and "Lea" or nil end answer("messages.threads", { threads = list, more = more == true }) end
local function bubbles(list, person) answer("messages.read", { messages = list, more = false, person = person or { id = 1, number = LEA_, name = "Lea", blocked = false } }) end
local HOUR = 3600000
local function reread(person) HOST.wait(1.1) answer("messages.threads", { threads = { { number = LEA, name = person and person.name or not person and "Lea" or nil, text = "Hi", at = 9, unread = 0 } }, more = false }) bubbles({ { at = 9 * HOUR, text = "Hi" } }, person) end

case("our app takes the stock one's place, with nobody of the game's", function()
	eq(apps.messages, nil, "not before there is a phone")
	load("A1")
	answer("state", state())
	eq(apps.messages, 1, "its place") eq(hidden["de4c1007"], true) eq(#shown.threads, 0) eq(shown.conversation, nil)
	eq(shown.suggested[1].id, "new") eq(shown.suggested[1].opens, false) eq(shown.suggested[2].id, "find") eq(shown.suggested[3].text, "My number: 512-0001")
end)

case("each conversation with its last line, by the contact's name, unread or not", function()
	talks({ { number = LEA, text = "On my way ~r~", at = 9, unread = 2 }, { number = MARCO, text = "", photo = true, mine = true, at = 5, unread = 0 } })
	eq(#shown.threads, 2) eq(shown.threads[1].name, "Lea") eq(shown.threads[1].text, "On my way -r-") eq(shown.threads[1].unread, true)
	eq(shown.threads[2].name, MARCO, "nobody's name") eq(shown.threads[2].text, "You: Photo") eq(shown.threads[2].unread, false)
end)

case("one opens: its bubbles, the oldest first, on the right sides, a line with the hour when time went by", function()
	HOST.wait(1.1)
	say({ kind = "row", thread = LEA, action = "person" })
	eq(shown.conversation, nil, "only looked at")
	say({ kind = "select", thread = LEA, action = "open" })
	eq(shown.conversation.id, LEA) eq(shown.conversation.name, "Lea") eq(table.concat(shown.conversation.buttons, ","), "Write a message") eq(#shown.conversation.messages, 1)
	talks({ { number = LEA, text = "On my way", at = 9, unread = 2 } })
	eq(asked("messages.read")[3], LEA)
	bubbles({ { at = 9 * HOUR, text = "On my way" }, { at = 9 * HOUR - 5, text = "Where are you?", mine = true }, { at = HOUR, text = "Hi" } })
	local m = shown.conversation.messages
	eq(m[6].line, "R: send a photo", "one small line, no other button") eq(#m, 6) eq(type(m[1].line), "string") eq(m[2].text, "Hi") eq(m[2].mine, false) eq(type(m[3].line), "string") eq(m[4].mine, true) eq(m[5].text, "On my way")
	eq(shown.threads[1].unread, false, "read now")
end)

case("one that comes in while it is open shows at once, with its photo after", function()
	HOST.wait(1.1)
	HOST.server("xel_phone:message", { number = LEA, text = "Look", photo = "abcd", at = 10 * HOUR })
	talks({ { number = LEA, text = "Look", at = 10 * HOUR, unread = 1 } })
	bubbles({ { at = 10 * HOUR, text = "Look", photo = "abcd" } })
	local m = shown.conversation.messages
	eq(m[#m - 1].text, "Look") eq(m[#m - 2].text, "Photo", "its words until it is there")
	eq(asked("photos.get")[3], "abcd") answer("photos.get", { data = "AAAA", parts = 1 })
	m = shown.conversation.messages
	eq(type(m[#m - 2].picture), "string")
end)

case("a long message goes on in the next bubble, whole letters, and only the newest rows stay", function()
	HOST.wait(1.1)
	HOST.server("xel_phone:changed", "messages")
	talks({ { number = LEA, text = "x", at = 9, unread = 0 } })
	local many = { { at = 99 * HOUR, text = string.rep("\u{e9}t\u{e9} ", 60) } }
	for i = 1, 29 do many[i + 1] = { at = (99 - i) * HOUR, text = "m" .. i } end
	bubbles(many)
	local m = shown.conversation.messages
	eq(#m, 40) eq(m[#m - 2].text:sub(1, 5), "\u{e9}t\u{e9}") assert(#m[#m - 1].text + #m[#m - 2].text >= 358, "a part is lost")
	for _, one in m do assert(one.line or utf8.len(one.text), "half a letter") end
end)

case("writing: the bar is the field, and is there again for the next message; the server's answer, and a refusal in its words", function()
	HOST.wait(1.1)
	say({ kind = "row", thread = LEA, action = "reply" })
	eq(PHONE_WRITING(), false, "the bar is only under their finger")
	say({ kind = "select", thread = LEA, action = "write" })
	eq(PHONE_WRITING(), true)
	eq(shown.conversation.name, "Lea", "still theirs") eq(buttons(), "| Type here")
	local m = shown.conversation.messages
	eq(m[#m].line, "Enter: send \u{b7} Escape: done")
	say({ kind = "select", thread = LEA, action = "write" })
	HOST.typed = " \r" HOST.wait(0.1)
	eq(PHONE_WRITING(), true, "the press that opened it") eq(buttons(), "| Type here")
	type_in("Hel") HOST.wait(0.4) eq(buttons(), "Hel|", "as they type")
	type_in("lo") HOST.wait(0.4) eq(buttons(), "Hello|")
	type_in("\r")
	eq(PHONE_WRITING(), true, "ready for the next one") eq(buttons(), "| Type here") m = shown.conversation.messages
	eq(m[#m - 2].text, "Hello") eq(m[#m - 2].mine, true) eq(m[#m - 1].line, "Sending...", "not sent before the server says so")
	eq(times("messages.send"), 1) eq(asked("messages.send")[3].to, LEA) eq(asked("messages.send")[3].text, "Hello")
	HOST.typed = "ok\r" HOST.wait(0.1) eq(times("messages.send"), 1, "one after the other") m = shown.conversation.messages eq(m[#m - 2].text, "ok")
	answer("messages.send", { at = 9 * HOUR }) HOST.wait(0.1) eq(times("messages.send"), 2) eq(asked("messages.send")[3].text, "ok")
	type_in("three\r") refuse("messages.send", "slow_down") HOST.wait(0.1)
	eq(times("messages.send"), 2, "nor the one behind a refused one") eq(PHONE_WRITING(), false, "nothing was written: it shows what came back")
	eq(buttons(), "Not sent: ok three", "nor written twice")
	HOST.wait(0.6) say({ kind = "select", thread = LEA, action = "write" }) eq(buttons(), "ok three|") type_in(string.rep("\b", 8) .. "Hello\r")
	type_in("mid") refuse("messages.send", "unknown_number") HOST.wait(0.1) eq(PHONE_WRITING(), true, "in the middle of the next one") type_in("\27")
	eq(buttons(), "Not sent: Hello mid", "both") HOST.wait(0.6) say({ kind = "select", thread = LEA, action = "write" }) type_in("\b\b\b\b\27") eq(buttons(), "Not sent: Hello")
end)

case("the empty bar lets them go: by itself after a while, with Backspace, not at the end of what it erased, and for a call", function()
	local function open_bar() HOST.wait(0.6) say({ kind = "select", thread = LEA, action = "write" }) eq(PHONE_WRITING(), true) end
	open_bar() type_in(string.rep("\b", 5) .. "Yo\r") answer("messages.send", { at = 9 * HOUR }) HOST.wait(5) eq(PHONE_WRITING(), true) HOST.wait(6) eq(PHONE_WRITING(), false, "they walk again") eq(HOST.captured, false)
	open_bar() type_in("ab\b\b\b\b") eq(PHONE_WRITING(), true, "held down") type_in("\b") eq(PHONE_WRITING(), false)
	eq(HOST.blocked.INPUT_GAME_MENU_CANCEL, true, "that press leaves nothing else") HOST.wait(0.6)
	open_bar() ring("incoming", { name = "Lea" }) eq(PHONE_WRITING(), false) ring("ended", { why = "lost" }) HOST.wait(3.5)
	open_bar() type_in("Hello\27") eq(buttons(), "Not sent: Hello")
end)

case("the finger up in the messages: Enter or A writes all the same, with the bar in sight", function()
	HOST.wait(0.6) say({ kind = "row", thread = LEA, action = "message" }) HOST.press("enter") HOST.wait(0.1)
	eq(PHONE_WRITING(), true) eq(#shown.conversation.messages, 3, "the last ones, and the keys") type_in("\27") assert(#shown.conversation.messages > 3, "they are back")
	HOST.wait(0.6) HOST.press("mouse1") HOST.wait(0.1) eq(PHONE_WRITING(), true, "a click too") type_in("\27")
	HOST.wait(0.6) say({ kind = "row", thread = LEA, action = "message" }) press("a") eq(PHONE_WRITING(), true) HOST.wait(0.5) press("b") HOST.wait(1)
	eq(shown.conversation.messages[#shown.conversation.messages].line, "X: send a photo", "with a controller") HOST.press("up") HOST.wait(0.1)
	eq(shown.conversation.messages[#shown.conversation.messages].line, "R: send a photo")
end)

case("given up: the words are there the next time; the end of a long one shows; the keys are the ones in use", function()
	HOST.wait(1.1)
	say({ kind = "select", thread = LEA, action = "write" })
	eq(buttons(), "Hello|")
	type_in(string.rep("\u{e9}", 200) .. "end") HOST.wait(0.4)
	local words = shown.conversation.buttons[1]
	assert(words:sub(1, 3) == "\u{2026}" and words:sub(-4) == "end|" and utf8.len(words) and #words <= 255, words)
	press("up") HOST.wait(0.4)
	local m = shown.conversation.messages
	eq(m[#m].line, "A: send \u{b7} B: done", "with a controller")
	eq(HOST.blocked.INPUT_GAME_MENU_CANCEL, true, "the phone would go back with it")
	type_in("\27")
	eq(HOST.blocked.INPUT_GAME_MENU_CANCEL, true, "until the press is over") HOST.wait(0.5) eq(HOST.blocked.INPUT_GAME_MENU_CANCEL, nil)
	eq(PHONE_WRITING(), false) assert(shown.conversation.buttons[1]:find("^Not sent: Hello"), "lost")
	HOST.wait(1.1) say({ kind = "select", thread = LEA, action = "write" })
	type_in(string.rep("\b", 250)) HOST.wait(0.4) eq(buttons(), "| Type here") press("b")
	eq(buttons(), "Write a message") eq(PHONE_WRITING(), false)
	HOST.wait(1.1) say({ kind = "select", thread = LEA, action = "write" }) type_in("x")
	say({ kind = "back", thread = LEA, action = "close" })
	eq(PHONE_WRITING(), false, "the page it was written on has gone") eq(HOST.captured, false)
	say({ kind = "select", thread = LEA, action = "open" })
	eq(buttons(), "Not sent: x") HOST.wait(1.1)
	say({ kind = "select", thread = LEA, action = "write" }) type_in("\bYes") press("a")
	eq(asked("messages.send")[3].text, "Yes") answer("messages.send", { at = 9 * HOUR })
	m = shown.conversation.messages
	eq(m[#m - 1].text, "Yes") eq(m[#m - 1].mine, true, "there at once") eq(PHONE_WRITING(), false, "A opens it again") eq(buttons(), "Write a message")
end)

case("a new message: the server says who is meant; several: they are shown; nobody: it is said", function()
	local function new(words) HOST.wait(1.1) say({ kind = "select", thread = "new", action = "pick" }) type_in(words) press("a") eq(asked("contacts.find")[3], words) end
	HOST.wait(1.1) say({ kind = "select", thread = "new", action = "pick" })
	eq(#shown.suggested, 2, "a page to write on, and nothing else") eq(#shown.threads, 0) eq(shown.suggested[1].id, "new", "where their finger is")
	eq(shown.suggested[1].name, "To whom?") eq(shown.suggested[1].text, "| Type on the keyboard") eq(shown.suggested[2].name, "A: next") eq(shown.suggested[2].text, "B: cancel")
	HOST.keys.down = true HOST.wait(0.02) HOST.keys.down = nil HOST.wait(0.7)
	eq(shown.suggested[1].text, "| By name or number") eq(shown.suggested[2].name, "Enter: next") eq(shown.suggested[2].text, "Escape: cancel")
	press("b") assert(#shown.suggested > 2, "the list again")
	new("leo") eq(shown.suggested[1].text, "leo") eq(shown.suggested[2].name, "One moment...")
	answer("contacts.find", { people = { PEOPLE[2] }, more = false, exact = "512-7777" }) HOST.wait(0.1)
	eq(shown.suggested[1].name, "Write to Leon") eq(shown.suggested[2].name, "A: send", "in the same place")
	type_in("Hey") HOST.wait(0.2) eq(shown.suggested[1].text, "Hey|") press("a")
	eq(asked("messages.send")[3].to, "512-7777") eq(asked("messages.send")[3].text, "Hey") refuse("messages.send", "unknown_number")
	local before = times("messages.send")
	new("nobody") answer("contacts.find", { people = {}, more = false })
	eq(PHONE_WRITING(), false) eq(shown.suggested[1].name, "Nobody found") eq(shown.suggested[2].id, "add", "what to do then")
	say({ kind = "select", thread = "back", action = "pick" }) eq(shown.suggested[1].id, "new")
	new("le") answer("contacts.find", { people = PEOPLE, more = false })
	eq(PHONE_WRITING(), false) eq(#shown.threads, 2) eq(shown.threads[2].name, "Leon") eq(shown.threads[2].text, "512-7777") eq(shown.suggested[2].id, "back") eq(shown.suggested[1].text, "le")
	say({ kind = "select", thread = "back", action = "pick" }) eq(shown.suggested[1].id, "new")
	new("Lea") answer("contacts.find", { people = { PEOPLE[1] }, more = false, exact = LEA }) HOST.wait(0.5) press("b")
	eq(times("messages.send"), before, "given up")
end)

case("the server hears which conversation is on the screen, once, and when it closes", function()
	local e = sent("xel_phone:reading")
	eq((e.args or e)[1], LEA)
end)

local function lower(given) local out = {} for _, one in given.threads do table.insert(out, one.name) end return table.concat(out, ",") end
local function talk_close() event({ app = "0badf0de", kind = "back", thread = LEA_, action = "close" }) end

case("the page of whoever the finger is on in the list: one key, and calling is there", function()
	talk_close() eq(shown.conversation, nil) eq(texts.messages["f32d9425"], "R or X: options", "said above the conversations")
	HOST.wait(0.6) HOST.press("r") HOST.wait(0.1) eq(shown.suggested[1].id, "new", "the finger is on nobody")
	say({ kind = "row", thread = LEA, action = "person" }) HOST.press("r") HOST.wait(0.1)
	eq(#shown.suggested, 0) eq(lower(shown), "Call", "alone, for the finger to go to it")
	HOST.wait(0.8)
	eq(shown.suggested[1].name, "Lea") eq(shown.suggested[1].text, LEA) eq(type(shown.suggested[1].avatar), "string", "a letter")
	eq(lower(shown), "Call,Message,Send a photo,Change the name,Change the number,Block,Delete the conversation,Delete the contact")
	eq(HOST.blocked.INPUT_GAME_MENU_CANCEL, true, "the game would leave the app")
	HOST.press("r") HOST.wait(0.8) eq(shown.suggested[1].id, "new", "and closes it") say({ kind = "row", thread = LEA, action = "person" }) HOST.press("r") HOST.wait(0.8)
	eq(shown.suggested[1].name, "Lea")
end)

case("a call has a page: it rings, lasts, and says why it ended; the row that called hangs up", function()
	say({ kind = "row", thread = "call", action = "person" })
	say({ kind = "select", thread = "call", action = "pick" })
	eq(asked("calls.start")[3], LEA) answer("calls.start", { id = "c1", number = LEA })
	ring("calling")
	eq(heard(), "tone") eq(skin, nil, "the phone is out already")
	eq(lower(shown), "Hang up") eq(shown.suggested[1].text, LEA, "one row after the other") HOST.wait(0.8) eq(shown.suggested[1].text, "Ringing...")
	say({ kind = "select", thread = "call", action = "pick" })
	eq(times("calls.hangup"), 0, "with the press that called")
	ring("talking") HOST.wait(2.1)
	assert(shown.suggested[1].text:match("^On the phone, 0:0[1-4]$"), shown.suggested[1].text)
	press("b")
	HOST.wait(0.8) eq(shown.suggested[1].name, "Lea") assert(shown.threads[1].id == "oncall", "the way back to it")
	say({ kind = "select", thread = "oncall", action = "pick" }) HOST.wait(0.8) eq(lower(shown), "Hang up")
	say({ kind = "select", thread = "call", action = "pick" })
	eq(times("calls.hangup"), 1) answer("calls.hangup", true)
	ring("ended", { why = "hung_up" })
	eq(heard(), "", "quiet") HOST.wait(0.8) eq(shown.suggested[1].text, "The call is over.") eq(#shown.threads, 0)
	HOST.wait(2) assert(lower(shown):find("^Call,Message"), lower(shown))
end)

case("Backspace goes back too, once; Enter chooses when the game does not hear it, and once when it does", function()
	HOST.press("backspace") HOST.wait(0.1)
	eq(shown.suggested[1].id, "new") HOST.wait(0.6) eq(HOST.blocked.INPUT_GAME_MENU_CANCEL, nil, "the game's own again")
	say({ kind = "row", thread = "find", action = "person" })
	HOST.press("enter") eq(PHONE_WRITING(), false, "the game has a moment to say it") HOST.wait(0.5) eq(PHONE_WRITING(), true)
	HOST.press("backspace") eq(PHONE_WRITING(), true, "it erases") type_in("\27") HOST.wait(0.7)
	say({ kind = "row", thread = "find", action = "person" })
	HOST.press("enter") say({ kind = "select", thread = "find", action = "pick" }) eq(PHONE_WRITING(), true)
	type_in("Le") HOST.keys.enter = true HOST.wait(0.02) HOST.keys.enter = nil HOST.wait(0.1)
	eq(times("contacts.find") > 0, true) answer("contacts.find", { people = {}, more = false }) HOST.wait(1)
	eq(PHONE_WRITING(), false, "the Enter that sent it opened nothing")
	press("b") eq(shown.suggested[1].id, "new")
	say({ kind = "row", thread = LEA, action = "person" })
	HOST.press("enter") HOST.wait(0.5) eq(shown.conversation, nil, "that page is the game's to open")
	say({ kind = "select", thread = LEA, action = "open" }) HOST.wait(1.1) reread()
end)

case("a photo to send: one key, left and right for the others, the bar sends it; going back leaves the photos alone", function()
	local function key(name) HOST.wait(0.6) HOST.press(name) HOST.wait(0.1) end
	local function last() return shown.conversation.messages[#shown.conversation.messages].line end
	key("r") eq(buttons(), "Send this photo", "the one thing there") answer("photos.list", { photos = { { id = "p1" }, { id = "p2" } } }) HOST.wait(0.1)
	eq(last(), "\u{2039}  1/2  \u{203a}") eq(#shown.conversation.messages, 2, "no message behind it") answer("photos.get", { data = "AAAA", parts = 1 }) eq(type(shown.conversation.messages[1].picture), "string")
	key("right") eq(last(), "\u{2039}  2/2  \u{203a}") answer("photos.get", { data = "AAAA", parts = 1 })
	key("right") eq(last(), "\u{2039}  1/2  \u{203a}", "round again") press("left") eq(last(), "\u{2039}  2/2  \u{203a}")
	local before = times("messages.send")
	eq(HOST.blocked.INPUT_GAME_MENU_CANCEL, true, "the game would leave the conversation") press("b") eq(buttons(), "Write a message") eq(shown.conversation ~= nil, true) HOST.wait(0.6)
	eq(HOST.blocked.INPUT_GAME_MENU_CANCEL, nil) eq(times("messages.send"), before)
	key("r") answer("photos.list", { photos = { { id = "p2" } } }) HOST.wait(0.1) button()
	eq(times("messages.send"), before + 1) eq(asked("messages.send")[3].photo, "p2") eq(asked("messages.send")[3].to, LEA)
	answer("messages.send", { at = 1 })
	eq(buttons(), "Write a message") eq(type(shown.conversation.messages[#shown.conversation.messages - 1].picture), "string", "there at once")
	press("x") answer("photos.list", { photos = {} }) HOST.wait(0.1) eq(buttons(), "Write a message", "none: it is said") eq(times("messages.send"), before + 1)
end)

case("a conversation goes from their page, after a second press, and the list is there without it", function()
	talk_close() say({ kind = "row", thread = LEA, action = "person" }) HOST.wait(0.6) press("x") HOST.wait(0.8)
	say({ kind = "row", thread = "noTalk", action = "person" }) say({ kind = "select", thread = "noTalk", action = "pick" })
	eq(times("messages.delete"), 0, "asked first") eq(lower(shown), "Sure? Press again", "alone, for the finger to go to it") HOST.wait(0.8) eq(lower(shown), "Sure? Press again,No, keep it") eq(shown.threads[1].text, "Delete the conversation")
	press("b") HOST.wait(0.8) eq(shown.threads[7].name, "Delete the conversation", "not that one after all") eq(shown.suggested[1].name, "Lea")
	HOST.wait(1) say({ kind = "select", thread = "noTalk", action = "pick" }) eq(times("messages.delete"), 0)
	say({ kind = "select", thread = "noTalk", action = "pick" }) eq(times("messages.delete"), 0, "a press too many") HOST.wait(1)
	say({ kind = "select", thread = "noTalk", action = "pick" })
	eq(asked("messages.delete")[3], LEA) answer("messages.delete", true) HOST.wait(0.1)
	eq(shown.suggested[1].id, "new") eq(#shown.threads, 0) HOST.wait(1.1)
	say({ kind = "select", thread = LEA, action = "open" }) reread()
end)

case("a photo from their page: the conversation opens on it", function()
	talk_close() say({ kind = "select", thread = "p:" .. LEA, action = "open" }) eq(shown.conversation.id, "p:" .. LEA) eq(buttons(), "Send this photo")
	answer("photos.list", { photos = { { id = "p2" } } }) HOST.wait(0.6) press("b") eq(buttons(), "Write a message") talk_close()
	HOST.wait(1.1) say({ kind = "select", thread = LEA, action = "open" }) reread()
end)

case("a call comes in while they write to somebody: said there, and its page is behind", function()
	ring("incoming", { name = "Lea" })
	eq(heard(), "ring") eq(skin, "messages", "the phone comes out on it")
	local m = shown.conversation.messages
	eq(shown.conversation.name, "Lea is calling you") eq(m[#m].line, "Go back to answer")
	talk_close() HOST.wait(0.8)
	eq(shown.suggested[1].id, "who") eq(shown.suggested[1].text, "Incoming call") eq(lower(shown), "Answer,Refuse")
	say({ kind = "select", thread = "call", action = "pick" })
	eq(asked("calls.answer")[3], "c1") eq(asked("calls.answer")[4], true) answer("calls.answer", true)
	ring("talking", { name = "Lea" })
	eq(heard(), "") eq(skin, nil) eq(lower(shown), "Hang up")
	local before = times("calls.hangup")
	say({ kind = "select", thread = "call", action = "pick" })
	eq(times("calls.hangup"), before, "with the press that answered")
	HOST.wait(1.1)
	say({ kind = "select", thread = "call", action = "pick" })
	eq(times("calls.hangup"), before + 1)
	ring("ended", { id = "other", why = "lost" })
	eq(lower(shown), "Hang up", "another call's end")
	ring("ended", { why = "hung_up" }) HOST.wait(3.5)
	eq(shown.suggested[1].id, "new")
end)

case("the phone has just come out: the finger is on who calls, and choosing them answers", function()
	event({ kind = "exit" }) ring("incoming", { name = "Lea" })
	say({ kind = "launch" }) say({ kind = "row", thread = "who", action = "person" }) HOST.wait(0.8)
	eq(#shown.threads, 0) eq(shown.suggested[1].id, "who") eq(shown.suggested[2].id, "call") eq(shown.suggested[3].id, "refuse")
	local before = times("calls.answer")
	say({ kind = "select", thread = "who", action = "pick" }) eq(times("calls.answer"), before + 1) eq(asked("calls.answer")[4], true) answer("calls.answer", true)
	ring("talking", { name = "Lea" })
	press("b") HOST.wait(0.8) eq(shown.suggested[1].id, "who") eq(shown.suggested[2].id, "new", "the list, the call on top")
	ring("ended", { why = "lost" }) HOST.wait(3.5) eq(shown.suggested[1].id, "new")
end)

case("one refused, one whose end is never heard, one during a character that goes", function()
	ring("incoming")
	say({ kind = "select", thread = "refuse", action = "pick" })
	eq(asked("calls.answer")[4], false)
	HOST.wait(62)
	eq(heard(), "", "it stops by itself") eq(skin, nil)
	HOST.server("xel_phone:call", "rubbish") HOST.server("xel_phone:call", { id = 5 }) HOST.wait(0.8)
	eq(shown.suggested[1].id, "new")
	say({ kind = "select", thread = LEA, action = "open" })
	reread()
end)

case("the server half restarts while it rings: nobody is left to say it ended", function()
	ring("incoming", { name = "Lea" })
	eq(heard(), "ring")
	HOST.server("xel:client:again:xel_phone")
	eq(heard(), "", "it rang for another minute") eq(skin, nil) eq(PHONE_CALL(), nil)
end)

local function pick(id) HOST.wait(1.1) say({ kind = "select", thread = id, action = "pick" }) end
local function some(from, n, name) local list = {} for i = from, from + n - 1 do list[i - from + 1] = { id = "c" .. i, number = "530-" .. (1000 + i), name = name and name .. i or nil, blocked = false, text = "x", at = 5000 - i, unread = 0 } end return list end

case("contacts: their list, one is added, the blocked ones", function()
	HOST.wait(1.1)
	say({ kind = "back", thread = LEA, action = "close" })
	eq(shown.conversation, nil)
	pick("book") eq(shown.suggested[1].id, "new", "until they are there") answer("contacts.list", { people = PEOPLE, more = false })
	eq(#shown.threads, 2) eq(shown.threads[2].text, "512-7777") eq(shown.suggested[1].id, "back")
	say({ kind = "select", thread = "add", action = "pick" })
	eq(#shown.suggested, 2) eq(shown.suggested[1].name, "Name of the contact") eq(shown.suggested[2].id, "keys") eq(#shown.threads, 0)
	type_in("Marco") press("a") type_in(MARCO) press("a")
	eq(asked("contacts.save")[3].name, "Marco") eq(asked("contacts.save")[3].number, MARCO) refuse("contacts.save", "unknown_number")
	HOST.wait(0.7) eq(PHONE_WRITING(), true, "the number is there to be put right") eq(shown.suggested[1].text, MARCO .. "|") press("b") eq(PHONE_WRITING(), false)
	pick("blocked") answer("contacts.blocked", { people = { { number = "530-9999", blocked = true } }, more = false })
	eq(shown.threads[1].name, "530-9999") eq(shown.threads[1].text, "blocked")
	pick("back")
	eq(shown.suggested[1].id, "new") for _ = 1, 3 do talks({}) HOST.wait(1.6) end -- what was asked meanwhile
end)

case("hundreds of them: a page at a time, on and back, never more rows than the phone takes", function()
	pick("book") answer("contacts.list", { people = some(1, 22, "P"), more = true })
	eq(#shown.threads, 23) eq(shown.threads[23].id, "older1") eq(shown.threads[1].name, "P1")
	pick("older1") eq(shown.threads[1].name, "P1", "until it is there") eq(asked("contacts.list")[3], "530-1022", "after the last one")
	say({ kind = "select", thread = "older1", action = "pick" })
	answer("contacts.list", { people = some(23, 22, "P"), more = true })
	eq(#shown.threads, 1, "one row, for the finger to go to") eq(shown.threads[1].id, "newer2") HOST.wait(1)
	eq(#shown.threads, 24) eq(shown.threads[1].id, "newer2") eq(shown.threads[2].name, "P23") eq(shown.threads[24].text, "Page 3")
	pick("older1") pick("older2") eq(asked("contacts.list")[3], "530-1044", "one page for two presses") refuse("contacts.list", "slow_down") eq(shown.threads[2].name, "P23", "refused: still there")
	pick("newer2") eq(asked("contacts.list")[3], nil) answer("contacts.list", { people = some(1, 22, "P"), more = true })
	eq(shown.threads[1].name, "P1") eq(#shown.threads, 23)
	pick("back") for _ = 1, 3 do talks(some(1, 22), true) HOST.wait(1.6) end
	pick("older1") eq(asked("messages.threads")[3], 4978, "by its hour") talks(some(23, 5), false) HOST.wait(1)
	eq(#shown.threads, 6) eq(shown.threads[6].id, "530-1027")
	HOST.server("xel_phone:changed", "messages") HOST.wait(1.1)
	eq(asked("messages.threads")[3], 4978, "the page they look at") talks({}, false) HOST.wait(1.6)
	eq(asked("messages.threads")[3], nil, "nothing left on it: the first one") talks(some(1, 3), false) eq(#shown.threads, 3)
	pick("find") type_in("p") press("a") answer("contacts.find", { people = some(1, 22, "P"), more = true })
	pick("older1") eq(asked("contacts.find")[3], "p") eq(asked("contacts.find")[4], "530-1022") answer("contacts.find", { people = some(23, 1, "P"), more = false }) HOST.wait(1)
	eq(#shown.threads, 2)
	pick("back") eq(#shown.threads, 3)
end)

local function touch(id, action, n) HOST.wait(1.1) event({ app = BOOK_, kind = "select", thread = id, action = action or "pick", button = n }) end
local function settle(name, value) local n repeat n = times(name) pcall(answer, name, value) HOST.wait(1.7) until n == times(name) end
local function rows(given) local out = {} for _, one in given.suggested do table.insert(out, one.id) end return table.concat(out, ",") end
local function card() HOST.wait(0.8) return lower(book) end
local KNOWN = "Call,Message,Send a photo,Change the name,Change the number,Block,Delete the contact"

case("the contacts are an app of their own: everybody, and what one does first at the top", function()
	eq(apps.contacts, 2, "its place") eq(rows(book), "add,find,calls,mine,blocked")
	HOST.wait(2) event({ app = BOOK_, kind = "focus" }) answer("contacts.list", { people = PEOPLE, more = false })
	eq(#book.threads, 2) eq(book.threads[1].name, "Lea") eq(book.threads[1].text, LEA) eq(book.suggested[4].name, "My number: 512-0001")
	touch("add") type_in("Marco") press("a") type_in("555") press("a")
	refuse("contacts.save", "unknown_number") HOST.wait(0.7) eq(book.suggested[1].text, "555|", "still there") type_in("0142") press("a")
	eq(asked("contacts.save")[3].name, "Marco") eq(asked("contacts.save")[3].number, "5550142")
	answer("contacts.save", { id = "m", name = "Marco", number = MARCO }) eq(PHONE_WRITING(), false) eq(rows(book), "add,find,calls,mine,blocked")
	settle("contacts.list", { people = PEOPLE, more = false })
end)

case("a contact's own page: who, and what can be done with them; what waits there stays unread", function()
	local reads, lists = times("messages.read"), times("contacts.list")
	event({ app = BOOK_, kind = "row", thread = LEA, action = "person" })
	touch(LEA) eq(book.conversation, nil, "never bubbles") eq(lower(book), "Call") eq(card(), KNOWN) answer("contacts.person", { id = "l", name = "Lea", number = LEA, blocked = false })
	eq(book.suggested[1].name, "Lea") eq(book.suggested[1].text, LEA)
	eq(times("messages.read"), reads, "nothing was read") eq(times("contacts.list"), lists, "nor the list")
	touch("rename") eq(book.suggested[1].id, "who", "it stays") eq(book.threads[1].text, "Lea|") type_in("h") press("a")
	eq(asked("contacts.save")[3].id, "l") eq(asked("contacts.save")[3].name, "Leah") eq(asked("contacts.save")[3].number, LEA) answer("contacts.save", { id = "l", name = "Leah", number = LEA })
	touch("renumber") type_in(string.rep("\b", 8) .. "512-7777") press("a") refuse("contacts.save", "exists") HOST.wait(0.7)
	eq(book.threads[1].text, "512-7777|", "said, and still there") type_in("\b8") press("a")
	answer("contacts.save", { id = "l", name = "Lea", number = "512-7778" })
	eq(card(), KNOWN) eq(book.suggested[1].text, "512-7778")
	touch("call") eq(asked("calls.start")[3], "512-7778") refuse("calls.start", "busy")
	touch("block") eq(asked("contacts.block")[3], "512-7778") eq(asked("contacts.block")[4], true) answer("contacts.block", true)
	HOST.wait(0.8) eq(book.threads[6].name, "Unblock") eq(book.threads[6].text, "Blocked")
	touch("block") eq(asked("contacts.block")[4], false) answer("contacts.block", true) eq(card(), KNOWN)
	local gone = times("contacts.remove")
	touch("delete") eq(times("contacts.remove"), gone) eq(card(), "Sure? Press again,No, keep it") touch("keep") eq(card(), KNOWN) touch("delete")
	event({ app = BOOK_, kind = "select", thread = "delete", action = "pick" }) eq(times("contacts.remove"), gone, "a press too many")
	press("b") eq(card(), KNOWN, "asked again the next time")
end)

case("writing to a contact from their page: the game opens the conversation, and back is their page", function()
	eq(book.threads[2].opens, true)
	touch("m:512-7778", "open") eq(book.conversation.id, "m:512-7778") answer("messages.read", { messages = { { at = 9 * HOUR, text = "Hi" } }, more = false, person = { id = "l", name = "Lea", number = "512-7778", blocked = false } })
	touch("m:512-7778", "write", 1) type_in("Yo") press("a") eq(asked("messages.send")[3].to, "512-7778") answer("messages.send", { at = 9 * HOUR })
	event({ app = BOOK_, kind = "back", action = "close" }) eq(book.conversation, nil) eq(card(), KNOWN)
	touch("delete") HOST.wait(1) touch("delete") eq(asked("contacts.remove")[3], "l") answer("contacts.remove", true)
	HOST.wait(0.8) eq(book.suggested[1].id, "add", "the list, when they are gone")
end)

case("a search never ends on an empty page: a number is written to, called or saved, a name says what to do", function()
	pcall(answer, "contacts.person", false) -- what was asked of the last page
	settle("contacts.list", { people = PEOPLE, more = false })
	local function find(words) touch("find") type_in(words) press("a") eq(asked("contacts.find")[3], words) end
	find("512 9999") answer("contacts.find", { people = {}, more = false, exact = "512-9999" })
	HOST.wait(0.8) eq(rows(book), "who,call,m:512-9999,p:512-9999,rename,block", "the same page, at once") eq(book.suggested[1].text, "Not in your contacts") eq(book.suggested[5].name, "Save the number")
	touch("call") eq(asked("calls.start")[3], "512-9999") refuse("calls.start", "busy")
	press("b") HOST.wait(0.8) eq(rows(book), "n:512-9999,find,back")
	touch("n:512-9999") HOST.wait(0.8) eq(rows(book), "who,call,m:512-9999,p:512-9999,rename,block")
	touch("rename") type_in("Kim") press("a") eq(asked("contacts.save")[3].number, "512-9999") eq(asked("contacts.save")[3].name, "Kim") answer("contacts.save", { id = "k" })
	settle("contacts.person", { id = "k", name = "Kim", number = "512-9999", blocked = false }) eq(book.suggested[1].name, "Kim") press("b") HOST.wait(1.1) answer("contacts.find", { people = { { id = "k", name = "Kim", number = "512-9999" } }, more = false, exact = "512-9999" })
	eq(rows(book), "find,back") eq(book.threads[1].name, "Kim", "a contact now")
	find("Zed") answer("contacts.find", { people = {}, more = false }) eq(rows(book), "nobody,add,find,back")
	touch("add") HOST.wait(0.7) eq(book.suggested[1].text, "Zed|", "the name is written already") press("b")
	find("512") answer("contacts.find", { people = {}, more = false }) eq(book.suggested[1].text, "Not a whole number")
	find("512-0001") answer("contacts.find", { people = {}, more = false, exact = "512-0001" }) eq(rows(book), "nobody,add,find,back", "one's own")
end)

case("a missed call: it is counted, and whoever it was from can be saved", function()
	HOST.server("xel_phone:state", state({ unread = { calls = 2 } }))
	touch("back") eq(book.suggested[3].text, "Missed: 2") eq(book.suggested[3].unread, true)
	touch("calls") answer("calls.log", { calls = { { number = "530-4444", at = 9 * HOUR, mine = false, answered = false }, { number = LEA, name = "Lea", at = 8 * HOUR, mine = true }, { number = "530-4444", at = 7 * HOUR, answered = true } }, more = false })
	eq(#book.threads, 2, "each once") eq(book.threads[1].id, "c:530-4444") eq(book.threads[1].name, "530-4444") assert(book.threads[1].text:find("^Missed, "), book.threads[1].text)
	event({ app = BOOK_, kind = "row", thread = "c:530-4444", action = "person" })
	touch("c:530-4444") answer("contacts.person", { number = "530-4444", blocked = false })
	eq(card(), "Call,Message,Send a photo,Save the number,Block") eq(book.suggested[1].text, "Not in your contacts")
	touch("rename") type_in("Cab") press("a") eq(asked("contacts.save")[3].number, "530-4444") answer("contacts.save", { id = "c" }) HOST.wait(0.6) press("b")
end)

case("writing goes on when the game says there is no phone, though they use one; and ends when it is put away", function()
	touch("back") HELD = -1
	touch("find") type_in("Le") eq(PHONE_WRITING(), true) HOST.wait(0.5) eq(book.suggested[1].text, "Le|")
	HELD = 9 HOST.wait(0.2) eq(PHONE_WRITING(), true) HELD = -1 HOST.wait(0.2) eq(PHONE_WRITING(), false) HELD = 9
	touch("calls") answer("calls.log", { calls = {}, more = false })
end)

case("my number, given to somebody close by", function()
	touch("back") touch("mine") answer("contacts.near", { { source = 12, name = "Bob Roy" } })
	eq(book.threads[1].name, "Bob Roy") touch("to12") eq(asked("contacts.share")[3].to, 12) answer("contacts.share", true)
	touch("back") touch("mine") answer("contacts.near", {}) eq(rows(book), "back,empty") touch("back")
end)

case("somebody else's card: all of it is there to read, no button the server would refuse, and it isn't read for them", function()
	HOST.wait(1.1)
	HOST.server("xel_phone:state", state({ number = "512-0009", holder = false }))
	talks({ { number = LEA, text = "Hi", at = 9, unread = 2 } })
	eq(shown.suggested[1].name, "Read only") eq(shown.suggested[2].id, "find") eq(shown.suggested[3].text, "Its number: 512-0009") eq(#shown.suggested, 3)
	local told = 0 local notify = XEL.notify XEL.notify = function(text, ...) if text == "Not your card." then told += 1 end return notify(text, ...) end
	pick("none") eq(PHONE_WRITING(), false) eq(told, 1, "why, in full")
	say({ kind = "select", thread = LEA, action = "open" }) HOST.wait(1.1)
	talks({ { number = LEA, text = "Hi", at = 9, unread = 2 } }) bubbles({ { at = 9 * HOUR, text = "Hi" } })
	eq(buttons(), "Read only") eq(shown.conversation.messages[2].text, "Hi") eq(shown.threads[1].unread, true, "for its holder")
	local before, PHOTOS = #HOST.sent, times("photos.list")
	for i = 1, 6 do button(i) end HOST.press("r") HOST.wait(0.2) eq(times("photos.list"), PHOTOS)
	for i = before + 1, #HOST.sent do local a = HOST.sent[i].args or HOST.sent[i] assert(a[2] ~= "messages.send" and a[2] ~= "calls.start", "sent") end
	eq(told > 1, true, "and in the conversation") XEL.notify = notify
	say({ kind = "back", thread = LEA, action = "close" })
	pick("book") answer("contacts.list", { people = PEOPLE, more = false }) eq(#shown.suggested, 3) eq(shown.suggested[2].id, "find", "none is added")
	-- Handed over at a counter while they look: everything is there.
	HOST.server("xel_phone:state", state({ number = "512-0009" }))
	eq(shown.suggested[1].id, "new")
	HOST.server("xel_phone:state", state())
end)

case("another card, or none: nothing of the last one's stays", function()
	HOST.server("xel_phone:state", state({ number = "512-0002" }))
	eq(#shown.threads, 0) eq(shown.suggested[3].text, "My number: 512-0002") eq(#book.threads, 0)
	HOST.server("xel_phone:state", { phone = true, words = { no_sim = "No SIM card." } })
	eq(#shown.suggested, 1) eq(shown.suggested[1].name, "No SIM card.")
	HOST.server("xel_phone:state", { phone = true, blocked = 1, words = { no_sim = "No SIM card.", sim_blocked = "This card is blocked." } })
	eq(shown.suggested[1].name, "This card is blocked.", "their number moved to another card while the phone was up")
	HOST.server("xel_phone:state", { phone = false })
	eq(apps.messages, nil) eq(apps.contacts, nil) eq(hidden["de4c1007"], nil, "the stock one is back")
end)

case("an answer for the last character is nobody's", function()
	HOST.wait(1.1)
	HOST.server("xel_phone:state", state())
	HOST.wait(1.1)
	local q = asked("messages.threads")
	ring("incoming")
	HOST.server("xel:client:unload")
	eq(heard(), "", "the ringing went with them") eq(skin, nil)
	shown = nil
	HOST.server("xel:cbr:xel_phone", q[1], true, { threads = { { number = LEA, text = "secret", at = 1, unread = 1 } }, more = false })
	eq(shown, nil) eq(apps.messages, nil)
end)

HOST.print(`\n{passed} passed, {failed} failed`)
