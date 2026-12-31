-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The owner's own pictures of items, in the game: xel_images hands a file over in parts, xel_core passes them to its page, and
-- the wheel's client asks xel_core. The platform's part is a stand-in.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    images: " .. name) else failed += 1 HOST.print("FAIL  images: " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end

-- xel_images' own half.
local BUNDLE = { ["images/bread.png"] = string.rep("abcd", 7001), ["client.lua"] = "secret" }
local handed, core_told = {}, 0
IMAGES({
	GetCurrentResourceName = function() return "xel_images" end,
	LoadResourceFile = function(of, path) assert(of == "xel_images") return BUNDLE[path] end,
	exports = setmetatable({ xel_core = { itemImagesAgain = function() core_told += 1 end } }, { __call = function(_, name, fn) handed[name] = fn end }),
	CreateThread = function(fn) fn() end,
	Wait = function() end,
})

local running = true
local given = {}
provide = function(name, fn) given[name] = fn end
function call(to, name, ...)
	if to == "xel_images" then
		if not running then return nil, "xel_images is not running" end
		return handed[name](...)
	end
	return nil, "not there"
end

LOAD()
emit("resource_started", resource)
HOST.route("ready", {})

local function told()
	local n = 0
	for _, m in HOST.page do n += m.action == "pictures" and 1 or 0 end
	return n
end
local function shared(items)
	HOST.server("xel:client:shared", "items", items)
end

case("a file comes in parts, and nothing but the files of images/", function()
	eq(core_told, 1, "it says that it started")
	local one, parts = handed.part("bread.png", 1)
	eq(#one, 28000) eq(parts, 2)
	eq((handed.part("bread.png", 2)), "abcd")
	for _, file in { "../client.lua", "gone.png", "a/b.png", ".png", "", 7 } do
		eq(handed.part(file, 1), false, tostring(file))
	end
	for _, n in { 0, -1, 1.5, "1" } do
		eq(handed.part("bread.png", n), false, tostring(n))
	end
end)

case("the page asks which items have one, then for the parts", function()
	HOST.server("xel:client:load", { citizenid = "A1", metadata = {}, money = {}, items = {} }, { jobs = {}, gangs = {}, groups = {}, config = {}, items = {
		bread = { name = "bread", image = "bread.png" }, water = { name = "water" },
	} })
	local r = HOST.route("itemImages", { names = { "bread", "water", "nothing", 5 } })
	eq(r.files.bread, "bread.png") eq(r.files.water, nil) eq(r.files.nothing, nil)
	r = HOST.route("itemImage", { file = "bread.png", part = 2 })
	eq(r.text, "abcd") eq(r.parts, 2)
	eq(HOST.route("itemImage", { file = "gone.png", part = 1 }).text, false, "not in this game")
	eq(next(HOST.route("itemImages", {}).files), nil)
	eq(HOST.route("itemImage", {}).text, false)
	running = false
	eq(HOST.route("itemImage", { file = "bread.png", part = 1 }).text, nil, "nobody knows")
	running = true
end)

case("the page is told only when the pictures are others", function()
	local items = { bread = { name = "bread", image = "bread.png" }, water = { name = "water" } }
	local before = told()
	local _, version = given.itemImages({})
	shared(items)
	eq(told(), before, "the same ones")
	items.water.image = "water.webp"
	shared(items)
	eq(told(), before + 1)
	given.itemImagesAgain()
	eq(told(), before + 2, "xel_images started again")
	local _, later = given.itemImages({})
	eq(later, version + 2)
end)

case("one that doesn't show is told to the server once", function()
	local n = #HOST.sent
	for _ = 1, 3 do HOST.route("itemImageBad", { file = "bread.png" }) end
	HOST.route("itemImageBad", { file = string.rep("a", 200) })
	HOST.route("itemImageBad", {})
	eq(#HOST.sent, n + 1)
	eq(HOST.sent[n + 1].name, "xel:page:image") eq(HOST.sent[n + 1].args[1], "bread.png")
end)

HOST.print(`\n{passed} passed, {failed} failed`)
