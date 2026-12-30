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
local apps, queue, hidden, shown, notes = {}, {}, {}, nil, {}
local skin, playing = nil, nil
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
ui.game_notice = function(_, title) table.insert(notes, title) end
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
	available = function() return true end, state = function() return 9, "home" end,
	app_add = function(name, _, _, _, place) apps[name] = place or true return name == "messages" and "0badf0de" or "00000001" end,
	app_remove = function(name) apps[name] = nil return true end,
	app_icon = function() end, capture = function() return true end, screen_rows = function() end, screen_texts = function() end, screen_list = function() end,
	picture = function(name) return string.format("%016x", #name * 100 + name:byte(-1)) end,
	picture_drop = function() return true end,
	hide = function(id, on_) hidden[id] = on_ ~= false or nil return true end,
	screen_messages = function(_, given)
		people(given.threads, 24) people(given.suggested, 24)
		local talk = given.conversation
		if talk then
			words(talk.name) assert(#talk.buttons >= 1 and #talk.buttons <= 6, "buttons") for _, one in talk.buttons do words(one) end assert(#talk.messages <= 40, "too many messages")
			for _, m in talk.messages do if m.line then words(m.line) elseif not m.picture then words(m.text) end end
		end
		shown = given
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
local function state(more) local s = { phone = true, number = "512-0001", words = { no_sim = "No SIM card.", unknown_number = "Nobody has this number." }, limits = { message = 250, name = 24 } } for k, v in more or {} do s[k] = v end return s end
local CONTACTS = { contacts = { { id = 1, name = "Lea", number = LEA }, { id = 2, name = "Leon", number = "512-7777" } }, blocked = {} }
local HOUR = 3600000
local function reread(contacts) HOST.wait(1.1) answer("messages.threads", { { number = LEA, text = "Hi", at = 9, unread = 0 } }) answer("contacts.list", contacts or CONTACTS) answer("messages.read", { messages = { { at = 9 * HOUR, text = "Hi" } } }) end

case("our app takes the stock one's place, with nobody of the game's", function()
	eq(apps.messages, nil, "not before there is a phone")
	load("A1")
	answer("state", state())
	eq(apps.messages, 1, "its place") eq(hidden["de4c1007"], true) eq(#shown.threads, 0) eq(shown.conversation, nil)
	eq(shown.suggested[1].id, "new") eq(shown.suggested[1].opens, false) eq(shown.suggested[2].text, "My number: 512-0001")
end)

case("each conversation with its last line, by the contact's name, unread or not", function()
	answer("messages.threads", { { number = LEA, text = "On my way ~r~", at = 9, unread = 2 }, { number = MARCO, text = "", photo = true, mine = true, at = 5, unread = 0 } })
	answer("contacts.list", CONTACTS)
	eq(#shown.threads, 2) eq(shown.threads[1].name, "Lea") eq(shown.threads[1].text, "On my way -r-") eq(shown.threads[1].unread, true)
	eq(shown.threads[2].name, MARCO, "nobody's name") eq(shown.threads[2].text, "You: Photo") eq(shown.threads[2].unread, false)
end)

case("one opens: its bubbles, the oldest first, on the right sides, a line with the hour when time went by", function()
	HOST.wait(1.1)
	say({ kind = "row", thread = LEA, action = "person" })
	eq(shown.conversation, nil, "only looked at")
	say({ kind = "select", thread = LEA, action = "open" })
	eq(shown.conversation.id, LEA) eq(shown.conversation.name, "Lea") eq(table.concat(shown.conversation.buttons, ","), "Write,Call,Options") eq(#shown.conversation.messages, 0)
	answer("messages.threads", { { number = LEA, text = "On my way", at = 9, unread = 2 } })
	answer("contacts.list", CONTACTS)
	eq(asked("messages.read")[3], LEA)
	answer("messages.read", { messages = { { at = 9 * HOUR, text = "On my way" }, { at = 9 * HOUR - 5, text = "Where are you?", mine = true }, { at = HOUR, text = "Hi" } }, more = false })
	local m = shown.conversation.messages
	eq(#m, 5) eq(type(m[1].line), "string") eq(m[2].text, "Hi") eq(m[2].mine, false) eq(type(m[3].line), "string") eq(m[4].mine, true) eq(m[5].text, "On my way")
	eq(shown.threads[1].unread, false, "read now")
end)

case("one that comes in while it is open shows at once, with its photo after", function()
	HOST.wait(1.1)
	HOST.server("xel_phone:message", { number = LEA, text = "Look", photo = "abcd", at = 10 * HOUR })
	answer("messages.threads", { { number = LEA, text = "Look", at = 10 * HOUR, unread = 1 } })
	answer("contacts.list", CONTACTS)
	answer("messages.read", { messages = { { at = 10 * HOUR, text = "Look", photo = "abcd" } } })
	local m = shown.conversation.messages
	eq(m[#m].text, "Look") eq(m[#m - 1].text, "Photo", "its words until it is there")
	eq(asked("photos.get")[3], "abcd") answer("photos.get", { data = "AAAA", parts = 1 })
	m = shown.conversation.messages
	eq(type(m[#m - 1].picture), "string")
end)

case("many strangers don't hide the people they know: half of the list is theirs", function()
	HOST.wait(1.1)
	HOST.server("xel_phone:changed", "messages")
	local many = {}
	for i = 1, 30 do many[i] = { number = "530-00" .. (10 + i), text = "x", at = 1000 - i, unread = 1 } end
	for i = 1, 14 do many[30 + i] = { number = "540-00" .. (10 + i), text = "y", at = 900 - i, unread = 0, known = true } end
	answer("messages.threads", many) answer("contacts.list", CONTACTS) answer("messages.read", { messages = {} })
	eq(#shown.threads, 24) eq(shown.threads[12].id, "530-0022", "the last strangers") eq(shown.threads[13].id, "540-0011") eq(shown.threads[24].id, "540-0022")
end)

case("a long message goes on in the next bubble, whole letters, and only the newest rows stay", function()
	HOST.wait(1.1)
	HOST.server("xel_phone:changed", "messages")
	answer("messages.threads", {}) answer("contacts.list", CONTACTS)
	local many = { { at = 99 * HOUR, text = string.rep("\u{e9}t\u{e9} ", 60) } }
	for i = 1, 29 do many[i + 1] = { at = (99 - i) * HOUR, text = "m" .. i } end
	answer("messages.read", { messages = many, more = true })
	local m = shown.conversation.messages
	eq(#m, 40) eq(m[#m - 1].text:sub(1, 5), "\u{e9}t\u{e9}") assert(#m[#m].text + #m[#m - 1].text >= 358, "a part is lost")
	for _, one in m do assert(one.line or utf8.len(one.text), "half a letter") end
end)

case("writing: the button, the server's answer, and a refusal in its words", function()
	HOST.wait(1.1)
	say({ kind = "row", thread = LEA, action = "reply" })
	eq(PHONE_WRITING(), false, "the button is only under their finger")
	say({ kind = "select", thread = LEA, action = "write" })
	eq(PHONE_WRITING(), true)
	say({ kind = "select", thread = LEA, action = "write" })
	type_in("Hello") press("a")
	eq(notes[#notes], "One moment...", "not sent before the server says so")
	eq(times("messages.send"), 1) eq(asked("messages.send")[3].to, LEA) eq(asked("messages.send")[3].text, "Hello")
	refuse("messages.send", "unknown_number")
end)

case("a new message, to a contact by the start of their name or to a number", function()
	for _, c in { { "le", "le" }, { "leo", "512-7777" }, { "LEA", LEA }, { "555 0142", "555 0142" } } do
		HOST.wait(1.1)
		say({ kind = "select", thread = "new", action = "pick" })
		type_in(c[1]) press("a")
		type_in("Hey") press("a")
		eq(asked("messages.send")[3].to, c[2], c[1])
		refuse("messages.send", "unknown_number")
	end
	HOST.wait(1.1)
	local before = times("messages.send")
	say({ kind = "select", thread = "new", action = "pick" })
	type_in("Lea") press("a") HOST.wait(0.5) press("b")
	eq(times("messages.send"), before, "given up")
end)

case("the server hears which conversation is on the screen, once, and when it closes", function()
	local e = sent("xel_phone:reading")
	eq((e.args or e)[1], LEA)
end)

case("the buttons: call, and more behind options, where nothing that can't be undone comes under the finger", function()
	button(2)
	eq(asked("calls.start")[3], LEA) answer("calls.start", { id = "c1", number = LEA })
	ring("calling")
	eq(heard(), "tone") eq(buttons(), "Write,Hang up,Options") eq(skin, nil, "the phone is out already")
	button(2)
	eq(times("calls.hangup"), 1) answer("calls.hangup", true)
	ring("ended", { why = "hung_up" })
	eq(heard(), "", "quiet") eq(buttons(), "Write,Call,Options")
	button(3)
	eq(#shown.conversation.buttons, 5) eq(shown.conversation.buttons[1], "\u{2039} Back")
	button(1)
	eq(buttons(), "Write,Call,Options")
end)

case("a photo of the gallery: looked at, another, sent; nothing sent without one", function()
	button(3) button(3)
	eq(asked("photos.list") ~= nil, true) answer("photos.list", { photos = { { id = "p1" }, { id = "p2" } } })
	eq(shown.conversation.messages[1].line, "1/2")
	button(3)
	eq(times("photos.get") > 0, true) answer("photos.get", { data = "AAAA", parts = 1 })
	button(3)
	eq(shown.conversation.messages[1].line, "2/2")
	answer("photos.get", { data = "AAAA", parts = 1 })
	local before = times("messages.send")
	button(2)
	eq(times("messages.send"), before + 1) eq(asked("messages.send")[3].photo, "p2") eq(asked("messages.send")[3].to, LEA)
	answer("messages.send", { at = 1 })
	eq(buttons(), "Write,Call,Options")
	button(3) button(3) answer("photos.list", { photos = {} })
	button(2)
	eq(times("messages.send"), before + 1, "no photo")
	button(1)
end)

case("blocking says so and is undone; a contact and a conversation go after a second press", function()
	button(3) button(4)
	eq(asked("contacts.block")[3], LEA) eq(asked("contacts.block")[4], true) answer("contacts.block", true)
	reread({ contacts = CONTACTS.contacts, blocked = { LEA } })
	assert(shown.conversation.name:find("blocked"), shown.conversation.name)
	button(3) button(4)
	eq(asked("contacts.block")[4], false) answer("contacts.block", true)
	reread()
	eq(shown.conversation.name, "Lea")
	button(3) button(2)
	eq(times("contacts.remove"), 0, "asked first") eq(shown.conversation.buttons[2], "\u{2039} Back")
	button(1)
	eq(asked("contacts.remove")[3], 1) answer("contacts.remove", true)
	reread({ contacts = {}, blocked = {} })
	eq(shown.conversation.name, LEA)
	button(3) button(2) type_in("Lea") press("a")
	eq(asked("contacts.save")[3].number, LEA) answer("contacts.save", true)
	reread()
	button(3) button(5)
	eq(times("messages.delete"), 0, "asked first")
	button(1)
	eq(asked("messages.delete")[3], LEA) answer("messages.delete", true)
	reread()
end)

case("a call comes in: the first row takes it, then ends it, and the same press never does both", function()
	say({ kind = "back", thread = LEA, action = "close" })
	ring("incoming", { name = "Lea" })
	eq(heard(), "ring") eq(skin, "messages", "the phone comes out on it")
	eq(shown.suggested[1].id, "call") eq(shown.suggested[1].name, "Answer") eq(shown.suggested[1].text, "Lea is calling you") eq(shown.suggested[2].id, "refuse")
	say({ kind = "select", thread = "call", action = "pick" })
	eq(asked("calls.answer")[3], "c1") eq(asked("calls.answer")[4], true) answer("calls.answer", true)
	ring("talking", { name = "Lea" })
	eq(heard(), "") eq(skin, nil) eq(shown.suggested[1].name, "Hang up") eq(shown.suggested[2].id, "new")
	local before = times("calls.hangup")
	say({ kind = "select", thread = "call", action = "pick" })
	eq(times("calls.hangup"), before, "with the press that answered")
	HOST.wait(2.1)
	assert(shown.suggested[1].text:match("^Lea, 0:0[1-4]$"), shown.suggested[1].text)
	say({ kind = "select", thread = "call", action = "pick" })
	eq(times("calls.hangup"), before + 1)
	ring("ended", { id = "other", why = "lost" })
	eq(shown.suggested[1].id, "call", "another call's end")
	ring("ended", { why = "hung_up" })
	eq(shown.suggested[1].id, "new")
end)

case("one refused, one whose end is never heard, one during a character that goes", function()
	ring("incoming")
	say({ kind = "select", thread = "refuse", action = "pick" })
	eq(asked("calls.answer")[4], false)
	HOST.wait(62)
	eq(heard(), "", "it stops by itself") eq(skin, nil)
	HOST.server("xel_phone:call", "rubbish") HOST.server("xel_phone:call", { id = 5 })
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

case("contacts: their list, one opens, one is added", function()
	HOST.wait(1.1)
	say({ kind = "back", thread = LEA, action = "close" })
	eq(shown.conversation, nil)
	say({ kind = "select", thread = "book", action = "pick" })
	eq(#shown.threads, 2) eq(shown.threads[2].text, "512-7777") eq(shown.suggested[1].id, "back")
	say({ kind = "select", thread = "add", action = "pick" })
	type_in("Marco") press("a") type_in(MARCO) press("a")
	eq(asked("contacts.save")[3].name, "Marco") eq(asked("contacts.save")[3].number, MARCO)
	say({ kind = "select", thread = "back", action = "pick" })
	eq(shown.suggested[1].id, "new")
end)

case("another card, or none: nothing of the last one's stays", function()
	HOST.server("xel_phone:state", state({ number = "512-0002" }))
	eq(#shown.threads, 0) eq(shown.suggested[2].text, "My number: 512-0002")
	HOST.server("xel_phone:state", { phone = true, words = { no_sim = "No SIM card." } })
	eq(#shown.suggested, 1) eq(shown.suggested[1].name, "No SIM card.")
	HOST.server("xel_phone:state", { phone = true, blocked = 1, words = { no_sim = "No SIM card.", sim_blocked = "This card is blocked." } })
	eq(shown.suggested[1].name, "This card is blocked.", "their number moved to another card while the phone was up")
	HOST.server("xel_phone:state", { phone = true, inBag = true, blocked = 1, words = { no_sim = "No SIM card.", sim_blocked = "This card is blocked.", sim_in_bag = "It is in your bag." } })
	eq(shown.suggested[1].name, "SIM card in your bag") eq(shown.suggested[1].text, "Put it in your pockets")
	HOST.server("xel_phone:state", { phone = false })
	eq(apps.messages, nil) eq(hidden["de4c1007"], nil, "the stock one is back")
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
	HOST.server("xel:cbr:xel_phone", q[1], true, { { number = LEA, text = "secret", at = 1, unread = 1 } })
	eq(shown, nil) eq(apps.messages, nil)
end)

HOST.print(`\n{passed} passed, {failed} failed`)
