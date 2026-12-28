-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- What the platform lacks, in words, with stand-ins for a full one and an empty one.
local passed, failed, heard = 0, 0, {}
local say = print
print = function(line) table.insert(heard, line) end
local function none() end
local FULL = {
	ui = { "prompt", "prompt_pressed", "list_menu", "list_menu_highlight", "list_menu_pressed" }, target = { "add", "remove" },
	peds = { "focus" }, ped = { "cuff", "hold_item", "held_item", "put_item" }, seat = { "current" }, skin = { "take_off" },
	map = { "blips" }, interaction = { "hide_prompts" }, shop = { "hide" }, objects = { "nearest", "hide" }, atm = { "movements" },
	props = { "carry" },
}
local GLOBALS = { "set_weapon_parts", "attach_player", "detach_player", "car_lock", "cuff" }
local env = getfenv(PLATFORM)
local function world(client: boolean, full: boolean)
	heard = {}
	env.CLIENT = client
	for name, list in FULL do
		local t = {}
		for _, fn in list do t[fn] = none end
		env[name] = if full then t else nil
	end
	for _, name in GLOBALS do env[name] = if full then none else nil end
	PLATFORM()
	return env.Platform
end
local function test(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 else failed += 1 say("FAIL  " .. name .. ": " .. tostring(why)) end
end
local function same(a, b, what)
	if a ~= b then error(`{what}: {a}, not {b}`, 2) end
end

test("a full platform lacks nothing, on either side", function()
	same(#world(true, true).missing(), 0, "game")
	local p = world(false, true)
	same(#p.missing(), 0, "server")
	p.start()
	p.heard({})
	same(#heard, 0, "lines")
	same(p.lines()[1], "This platform has all that XEL can use", "/xel")
end)
test("an empty one: each is named once, and nothing raises", function()
	same(#world(true, false).missing(), 12, "game")
	local p = world(false, false)
	same(#p.missing(), 5, "server")
	p.start()
	same(#heard, 6, "a head and five lines")
end)
test("one function short of a feature is without it", function()
	local p = world(true, true)
	env.ui.list_menu_pressed = nil
	same(table.concat(p.missing(), ","), "menus", "missing")
end)
test("a bag worn by either name", function()
	local p = world(false, true)
	env.props = { wear = none }
	same(#p.missing(), 0, "missing")
	env.props = {}
	same(table.concat(p.missing(), ","), "bag", "missing")
end)
test("what a game says is told once, and again only when it differs", function()
	local p = world(false, true)
	p.heard({ "menus", "cuffs" })
	same(#heard, 3, "first")
	p.heard({ "cuffs", "menus" })
	same(#heard, 3, "the same in another order")
	p.heard({ "cuffs" })
	same(#heard, 5, "another")
	same(#p.lines(), 2, "/xel has the last one")
end)
test("a changed game can't write in the console", function()
	local p = world(false, true)
	p.heard("menus")
	p.heard({ "rm -rf", 5, {}, "\27[2J" })
	same(#heard, 0, "unknown words")
	for _, id in { "menus", "target", "passers", "cuffs", "food", "seat", "marks" } do p.heard({ id }) end
	same(#heard, 10, "five sets at most")
	local many = {}
	for i = 1, 5000 do many[i] = "menus" end
	p.heard(many)
	same(#heard, 10, "a long list")
end)
say(`{passed} passed, {failed} failed`)
