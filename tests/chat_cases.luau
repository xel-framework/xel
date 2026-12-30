-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.

-- xel_chat in the game: typing without a click, commands, what is drawn.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    chat: " .. name) else failed += 1 HOST.print("FAIL  chat: " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end
local function type_in(text) HOST.typed = text HOST.frame() end
-- The key that opens it, then the character that key gives, which must not end up in the line.
local function open(action, char)
	HOST.actions[action] = true HOST.frame() HOST.actions[action] = nil
	HOST.typed = char HOST.frame()
end
local function line() return HOST.shown("typing") end

LOAD()
emit("resource_started", "xel_chat")

case("asks until the server answers, then shows what it was told", function()
	HOST.wait(4.5)
	assert(HOST.count("xel_chat:hello") >= 3, "hellos: " .. HOST.count("xel_chat:hello"))
	HOST.route("ready", {})
	HOST.server("xel_chat:init", { theme = { accent = "#ff93b2" }, fadeSeconds = 8, locale = { ooc = "HRP" }, words = { commands = "Commandes : {list}", unknown = "Pas de /{name}" } })
	eq(HOST.shown("init").theme.accent, "#ff93b2")
	eq(HOST.shown("init").locale.ooc, "HRP")
	local n = HOST.count("xel_chat:hello")
	HOST.wait(5)
	eq(HOST.count("xel_chat:hello"), n, "asked again")
end)

case("one key and you type: no focus, no click, the key itself isn't in the line", function()
	open("chat", "t")
	eq(HOST.shown("open").open, true) eq(HOST.captured, true) eq(HOST.typing, true)
	eq(HOST.focus, false, "browser focus")
	eq(line().text, "", "the opening key")
	type_in("Salut ça va")
	eq(line().text, "Salut ça va") eq(line().caret, 11, "caret in characters")
	type_in("\r")
	eq(HOST.last("xel_chat:say")[1], "Salut ça va")
	eq(HOST.shown("open").open, false) eq(HOST.captured, false) eq(HOST.typing, false)
end)

case("caret: left, right, home, end, backspace and delete", function()
	open("chat", "t")
	type_in("abé")
	HOST.press("left") type_in("X")
	eq(line().text, "abXé") eq(line().caret, 3)
	type_in("\8")
	eq(line().text, "abé")
	HOST.press("home") HOST.press("delete")
	eq(line().text, "bé") eq(line().caret, 0)
	HOST.press("end") type_in("!")
	eq(line().text, "bé!")
	HOST.press("escape")
	eq(HOST.shown("open").open, false)
	eq(HOST.last("xel_chat:say")[1], "Salut ça va", "sent on escape")
end)

case("commands: suggested as you type, Tab completes, Enter runs", function()
	HOST.server("chat:suggestions", {
		{ name = "givecash", help = "Hand cash", usage = "/givecash <player> <amount>", details = { "player: who" } },
		{ name = "giveitem", help = "Give items", usage = "/giveitem <player> <item>" },
		{ name = "place", help = "Places", usage = "/place [action]" },
	})
	open("command_chat", "/")
	eq(line().text, "/") eq(HOST.shown("open").command, true)
	type_in("gi")
	eq(#HOST.shown("suggest").items, 2) eq(HOST.shown("suggest").items[1].name, "/givecash")
	eq(HOST.shown("suggest").items[1].usage, "<player> <amount>") eq(HOST.shown("suggest").at, 1)
	HOST.press("down")
	eq(HOST.shown("suggest").at, 2)
	HOST.press("tab")
	eq(line().text, "/giveitem ")
	eq(#HOST.shown("suggest").items, 1, "how to use it") eq(HOST.shown("suggest").at, nil)
	type_in("me pistol\r")
	eq(HOST.executed[#HOST.executed], "giveitem me pistol")
end)

case("commands: Tab on one that doesn't exist changes nothing", function()
	open("command_chat", "/")
	type_in("zzz")
	eq(#HOST.shown("suggest").items, 0)
	HOST.press("tab")
	eq(line().text, "/zzz")
	HOST.press("escape")
end)

case("what was sent comes back with the arrows, then what was being typed", function()
	open("chat", "t")
	type_in("wip")
	HOST.press("up") eq(line().text, "/giveitem me pistol")
	HOST.press("up") eq(line().text, "Salut ça va")
	HOST.press("up") eq(line().text, "Salut ça va", "past the oldest")
	HOST.press("down") HOST.press("down")
	eq(line().text, "wip")
	HOST.press("escape")
end)

case("nothing opens over a menu or the console", function()
	HOST.busy = true
	local n = #HOST.page
	open("chat", "t")
	eq(#HOST.page, n) eq(HOST.captured, false)
	HOST.busy = false
end)

case("an empty line sends nothing; a very long one stops growing", function()
	local n = HOST.count("xel_chat:say")
	open("chat", "t") type_in("   \r")
	eq(HOST.count("xel_chat:say"), n)
	open("chat", "t") type_in(string.rep("a", 5000))
	assert(#line().text <= 300, "too long: " .. #line().text)
	HOST.press("escape")
end)

case("lines from anyone: ours, the platform's, and `chat:addMessage`", function()
	HOST.server("chat:add", { kind = "near", author = "Ann Moss", text = "hello" })
	eq(HOST.shown("line").author, "Ann Moss") eq(HOST.shown("line").kind, "near")
	emit("server_notice", "kicked")
	eq(HOST.shown("line").text, "kicked") eq(HOST.shown("line").kind, "system")
	emit("chat:addMessage", { args = { "Shop", "open" } })
	eq(HOST.shown("line").author, "Shop") eq(HOST.shown("line").text, "open")
	HOST.server("chat:add", "nonsense")
	HOST.server("chat:add", { kind = "near" })
	eq(HOST.shown("line").text, "open", "took rubbish")
end)

case("/help and /clear, in the server's language", function()
	HOST.commands.help.fn(0, {})
	assert(HOST.shown("line").text:find("Commandes : /clear, /givecash", 1, true), HOST.shown("line").text)
	HOST.commands.help.fn(0, { "/givecash" })
	assert(HOST.shown("line").text:find("player: who", 1, true), HOST.shown("line").text)
	HOST.commands.help.fn(0, { "zzz" })
	eq(HOST.shown("line").text, "Pas de /zzz")
	HOST.commands.clear.fn(0, {})
	assert(HOST.shown("clear"), "not cleared")
end)

case("the browser starts again: the lines come back", function()
	HOST.server("chat:add", { kind = "say", author = "Ann", text = "still here" })
	emit("nui_unloaded")
	table.clear(HOST.page)
	HOST.route("ready", {})
	eq(HOST.page[1].action, "init") eq(HOST.shown("line").text, "still here")
end)

case("follows the HUD the player moved", function()
	HOST.server("xel:client:load", { source = 7, citizenid = "A", metadata = { hudZone = 0.4 } }, { config = {} })
	eq(HOST.shown("init").safeZone, 0.4)
end)

HOST.print(`\n{passed} passed, {failed} failed`)
