-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The console's logo and the look for newer versions, with a stand-in for the server and for GitHub.
local passed, failed, heard, asked, later = 0, 0, {}, {}, nil
local reply = {} -- status, body, headers, err
local say = print
print = function(line) table.insert(heard, line) end
json = { decode = function(body) if type(body) ~= "table" then error("not json") end return body end }
http = { request = function(url, cb) table.insert(asked, url) cb(reply[1], reply[2], reply[3], reply[4]) end }
set_timeout = function(_, fn) later = fn end
set_interval = function() end
local hello
on = function(name, fn) if name == "xel:hello" then hello = fn end end

local function world(settings, answer)
	heard, asked, later, reply = {}, {}, nil, answer or {}
	Config = settings or {}
	Core = { version = "1.2.0" }
	VERSIONS()
	Core.versions.start()
end
local function test(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 else failed += 1 say("FAIL  " .. name .. ": " .. tostring(why)) end
end
local function same(a, b, what)
	if a ~= b then error(`{what}: {a}, not {b}`, 2) end
end

test("a newer XEL is said once, with where to get it", function()
	world({}, { 200, { xel = "1.10.0", resources = { xel_shops = "1.10.0" } } })
	hello("xel_shops", "1.2.0")
	later() later()
	same(#heard, 1, "lines") same(#asked, 2, "requests")
	assert(heard[1]:find("XEL 1.10.0 is out, this server has 1.2.0", 1, true), heard[1])
	same(#Core.versions.news(), 1, "/xel")
end)
test("up to date, or newer than the last release: nothing", function()
	for _, v in { "1.2.0", "1.1.9", "0.9.0" } do
		world({}, { 200, { xel = v, resources = { xel_shops = v } } })
		hello("xel_shops", "1.2.0") later()
		same(#heard, 0, "lines for " .. v)
	end
end)
test("one resource left behind: its name and both numbers; those that said none are left out", function()
	world({}, { 200, { xel = "1.2.0", resources = { xel_shops = "1.2.0", xel_bag = "1.2.0", mine = "9.0.0" } } })
	hello("xel_shops", "1.1.1") hello("xel_bag", "1.2.0") hello("mine", nil) later()
	same(#heard, 1, "lines")
	same(heard[1], "Resources to update: xel_shops 1.1.1 -> 1.2.0", "line")
end)
test("a list with anything but numbers in it is never written in the console", function()
	for _, body in { "text", { xel = "9.9.9 run this", resources = { xel_shops = "\27[31m9.9.9" } }, { xel = { 9 }, resources = "no" }, {} } do
		world({}, { 200, body })
		hello("xel_shops", "1.1.1") later()
		same(#heard, 0, "lines")
	end
end)
test("not allowed by server.toml: how to allow it, once. GitHub away: nothing", function()
	for _, why in { "network off: server.toml has no [network]", "raw.githubusercontent.com is not allowed for this resource: add it" } do
		world({}, { 0, nil, {}, why })
		later() later()
		same(#heard, 1, "lines") assert(heard[1]:find("server.toml", 1, true))
	end
	world({}, { 0, nil, {}, "timed out" }) later() same(#heard, 0, "lines when it times out")
	world({}, { 404, "no", {} }) later() same(#heard, 0, "lines on a 404")
end)
test("updates = false, or a platform build without http: never asked", function()
	world({ updates = false }) later() same(#asked, 0, "requests")
	local had = http
	http = nil world({}) later() http = had
	same(#heard, 0, "lines")
end)
test("the logo: line by line, with and without colours", function()
	BANNER()
	heard = {} Banner("1.2.0", false)
	same(#heard, 9, "lines") same(heard[9], "XEL 1.2.0, made by Xeltax", "the last line")
	for _, line in heard do assert(not line:find("\27", 1, true) and not line:find("\n", 1, true), line) end
	heard = {} Banner("1.2.0", true)
	for _, line in heard do assert(line:match("^\27%[%d+m.*\27%[0m$"), line) end
end)
say(`{passed} passed, {failed} failed`)
