-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The SDK alone, in a resource of someone's own: the small helpers of both sides, and those of the player's game.
-- What the server's half adds is in tests/sdk.test.mjs.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    sdk: " .. name) else failed += 1 HOST.print("FAIL  sdk: " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end

resource = "my_job"
LOAD()
emit("resource_started", "my_job")
local function load(locale)
	HOST.server("xel:client:load", { source = 7, citizenid = "ABCD2345", money = {}, metadata = {}, items = {} }, { jobs = {}, gangs = {}, items = {}, groups = {}, config = { locale = locale } })
end

local TEXT = {
	en = { paid = "Paid {amount} to {name}.", bye = "Bye.", ways = { cash = "Cash", bank = "Bank" }, reasons = { offline = "They left.", busy = "Busy.", other = "No." } },
	fr = { paid = "Payé {amount} à {name}.", ways = { cash = "Espèces" }, reasons = { offline = "Plus là." } },
}

case("texts: the server's language once it is known, English where the translation lacks a line", function()
	local words, own = XEL.texts(TEXT), XEL.texts(TEXT, "en")
	eq(words.say("bye"), "Bye.")
	eq(words.say("paid", { amount = 5, name = "Ann" }), "Paid 5 to Ann.")
	load("fr") -- it was asked for before the language was known: looked up again
	eq(words.say("paid", { amount = 5, name = "Ann" }), "Payé 5 à Ann.")
	eq(words.say("bye"), "Bye.", "a line the translation lacks")
	eq(own.say("paid", { amount = 5, name = "Ann" }), "Paid 5 to Ann.", "the config's own language")
	eq(words.say("paid", { amount = 5 }), "Payé 5 à {name}.", "a value that is missing")
	eq(words.say("paid"), "Payé {amount} à {name}.", "no values")
	eq(words.say("nowhere"), "nowhere", "a line nobody wrote")
	eq(select("#", words.say("paid", { amount = 5 })), 1, "values returned")
	eq(XEL.texts(TEXT, "de").say("bye"), "Bye.", "a language the config doesn't have")
	eq(XEL.texts({ fr = TEXT.fr }).say("bye"), "bye", "no English at all")
end)

case("texts: a list, or a line of it", function()
	local words = XEL.texts(TEXT)
	eq(words.get("ways"), TEXT.fr.ways)
	eq(words.get("ways", "cash"), "Espèces")
	eq(words.get("ways", "bank"), "Bank", "a line the translation lacks")
	eq(words.get("ways", "gold"), nil)
	eq(words.get("nowhere"), nil)
	eq(words.get("nowhere", 1), nil)
	eq(words.get("bye", 1), nil, "a line of what isn't a list")
end)

case("texts: a reason in words, and the console told of one without any", function()
	local words = XEL.texts(TEXT)
	local before = #HOST.notices
	eq(words.why("offline"), "Plus là.")
	eq(words.why("busy"), "Busy.")
	eq(#HOST.notices, before, "lines in the console")
	eq(words.why("no_such"), "No.")
	eq(HOST.notices[#HOST.notices], "print: refused: no_such")
	eq(words.why(nil), "No.")
	eq(XEL.texts({ en = {} }).why("busy"), "busy", "no reasons at all")
end)

case("nearest: of a list or of a table by name, within reach, among those that fit", function()
	local a, b, c = { x = 10, y = 0, z = 0 }, { x = 0, y = 4, z = 3 }, { x = 0, y = 0, z = 7 }
	local here = { x = 0, y = 0, z = 0 }
	local item, far = XEL.nearest({ a, b, c }, here)
	eq(item, b) eq(far, 5)
	eq((XEL.nearest({ one = a, two = b }, here)), b, "a table by name")
	eq((XEL.nearest({ a, b, c }, here, 5)), b, "just within reach")
	item, far = XEL.nearest({ a, b, c }, here, 4.9)
	eq(item, nil, "out of reach") eq(far, nil)
	item, far = XEL.nearest({ a, b, c }, here, nil, function(p, d) return p ~= b and d > 5 end)
	eq(item, c, "the nearest that fits") eq(far, 7)
	eq((XEL.nearest({}, here)), nil)
	eq((XEL.nearest(nil, here)), nil, "no list")
	eq((XEL.nearest({ a }, nil)), nil, "nowhere")
end)

case("direction: from 1 for north, clockwise", function()
	local spots = { { 0, 10 }, { 7, 7 }, { 10, 0 }, { 7, -7 }, { 0, -10 }, { -7, -7 }, { -10, 0 }, { -7, 7 } }
	for i, s in spots do
		eq(XEL.direction({ x = 100, y = 50, z = 0 }, { x = 100 + s[1], y = 50 + s[2], z = 9 }), i, `{s[1]}, {s[2]}`)
	end
	eq(XEL.direction({ x = 0, y = 0, z = 0 }, { x = -1, y = 10, z = 0 }), 1, "a little west of north")
	eq(XEL.direction(nil, { x = 0, y = 0, z = 0 }), nil)
	eq(XEL.direction({ x = 0, y = 0, z = 0 }, nil), nil)
end)

case("cleanText: one line, trimmed, counted in letters", function()
	eq(XEL.cleanText("  hello\n\tyou ", 1, 20), "hello  you")
	eq(XEL.cleanText("a\0b\127", 1, 20), "a b")
	eq(XEL.cleanText("éééé", 1, 4), "éééé", "letters, not bytes")
	eq(XEL.cleanText("ééééé", 1, 4), nil, "too long")
	eq(XEL.cleanText("ab", 3, 9), nil, "too short")
	eq(XEL.cleanText(" \n ", 1, 9), nil, "nothing")
	eq(XEL.cleanText(" \n ", 0, 9), "", "nothing, and that is fine")
	eq(XEL.cleanText(string.rep(" ", 100), 0, 9), nil, "too much of it to look at")
	eq(XEL.cleanText("\255\254", 1, 9), nil, "not text")
	for _, junk in { 12, true, { "a" } } do eq(XEL.cleanText(junk, 0, 9), nil, type(junk)) end
	eq(XEL.cleanText(nil, 0, 9), nil)
end)

case("prompt: the core's, in this resource's name", function()
	local asked, answer = nil, false
	eq(XEL.prompt("Knock"), false, "a platform without calls between resources")
	function call(...) asked = table.pack(...) return answer end
	eq(XEL.prompt("Knock"), false)
	eq(table.concat(asked, " "), "xel_core prompt my_job Knock")
	answer = true
	eq(XEL.prompt("Knock"), true, "pressed")
	answer = nil -- the core isn't running
	eq(XEL.prompt("Knock"), false)
	XEL.prompt(false)
	eq(asked[4], false, "taken away")
	call = nil
end)

case("a question of the server: answered with all that the function returns, also after a wait", function()
	XEL.registerCallback("look", function(data) return "ok", nil, data.n + 1 end)
	HOST.server("xel:ask:my_job", "a-1", { name = "look", data = { n = 2 } })
	local said = HOST.last("xel:ui:result")
	eq(said[1], "a-1") eq(said[2], true) eq(said[3], "ok") eq(said[4], nil) eq(said[5], 3) eq(said.n, 5)
	XEL.registerCallback("later", function() XEL.wait(500) return "done" end)
	HOST.server("xel:ask:my_job", "a-2", { name = "later" })
	eq(HOST.last("xel:ui:result")[1], "a-1", "answered too early")
	HOST.wait(0.6)
	said = HOST.last("xel:ui:result")
	eq(said[1], "a-2") eq(said[2], true) eq(said[3], "done")
end)

case("a question nobody answers here, and one whose function stops on an error", function()
	HOST.server("xel:ask:my_job", "a-3", { name = "nowhere" })
	local said = HOST.last("xel:ui:result")
	eq(said[1], "a-3") eq(said[2], false) eq(said[3], "unknown callback")
	XEL.registerCallback("broken", function() error("boom") end)
	HOST.server("xel:ask:my_job", "a-4", { name = "broken" })
	said = HOST.last("xel:ui:result")
	eq(said[1], "a-4") eq(said[2], false) eq(said[3], "failed")
	eq(HOST.notices[#HOST.notices]:match("broken: .*boom") ~= nil, true, "a line in the log")
end)

HOST.print(`\n{passed} passed, {failed} failed`)
