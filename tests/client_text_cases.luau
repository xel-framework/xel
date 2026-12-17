
-- The same scripts in a game whose browser page never opens.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    no page: " .. name) else failed += 1 HOST.print("FAIL  no page: " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end
local function type_in(text) HOST.typed = text HOST.frame() end
local function panel(): string
	local out = {}
	for _, row in HOST.panel or {} do
		for _, span in row.spans do table.insert(out, (row.band == "selected" and ">" or "") .. span[2]) end
	end
	return table.concat(out, "|")
end

LOAD()
emit("resource_started", "xel_core")
HOST.server("xel:client:init", { locale = {}, currency = "$", keys = { inventory = "f2", interact = "e", hud = "z", cancel = "x", hospital = "e", respawn = "g" }, pad = { inventory = "rb+down", interact = "right", hospital = "left", respawn = "right" }, theme = {}, death = true, blips = { enabled = true, max = 3 } })

case("says how to choose a character by chat", function()
	HOST.server("xel:client:characters", { open = true, max = 3, list = {}, models = {} })
	HOST.wait(21)
	assert(table.concat(HOST.notices, "|"):find("/char", 1, true), "nothing about /char")
end)

case("a menu with the keys", function()
	HOST.server("xel:ui:menu", "a", { title = "Garage", items = { { label = "One" }, { label = "Two", right = "$5" }, { label = "Off", disabled = true } } })
	eq(HOST.captured, true)
	assert(panel():find(">One", 1, true), panel())
	HOST.action("down")
	assert(panel():find(">Two", 1, true), panel())
	HOST.action("accept")
	eq(HOST.last("xel:ui:result")[1], "a") eq(HOST.last("xel:ui:result")[2], 2)
	eq(HOST.panel, nil) eq(HOST.captured, false)
	HOST.server("xel:ui:menu", "b", { title = "Garage", items = { { label = "Off", disabled = true }, { label = "x" } } })
	local n = HOST.count("xel:ui:result")
	HOST.action("accept")
	eq(HOST.count("xel:ui:result"), n, "took a disabled row")
	HOST.action("back")
	eq(HOST.last("xel:ui:result")[2], false)
end)

case("a form, one field after another", function()
	HOST.server("xel:ui:dialog", "c", { title = "Transfer", fields = {
		{ name = "to", label = "To", type = "text", required = true },
		{ name = "amount", label = "Amount", type = "number", required = true },
		{ name = "way", label = "Way", type = "select", options = { { value = "cash", label = "Cash" }, { value = "bank", label = "Bank" } } },
		{ name = "ok", label = "Sure", type = "check" },
	} })
	eq(HOST.typing, true)
	type_in("\r") -- empty but required: stays
	type_in("Zoéx\8")
	assert(panel():find("Zoé_", 1, true), panel())
	type_in("\r")
	type_in("25\r")
	eq(HOST.typing, false)
	HOST.action("down") HOST.action("accept")
	HOST.press("space") HOST.action("accept")
	local v = HOST.last("xel:ui:result")[2]
	eq(v.to, "Zoé") eq(v.amount, 25) eq(v.way, "bank") eq(v.ok, true)
	eq(HOST.captured, false) eq(HOST.panel, nil)
end)

case("a yes/no question", function()
	HOST.server("xel:ui:dialog", "d", { title = "Sure?", fields = {} })
	HOST.action("accept")
	eq(type(HOST.last("xel:ui:result")[2]), "table")
	HOST.server("xel:ui:dialog", "e", { title = "Sure?", fields = {} })
	HOST.action("back")
	eq(HOST.last("xel:ui:result")[2], false)
end)

case("a new question takes the place of the old one", function()
	HOST.server("xel:ui:menu", "f", { title = "x", items = { { label = "x" } } })
	HOST.server("xel:ui:menu", "g", { title = "y", items = { { label = "y" } } })
	eq(HOST.last("xel:ui:result")[1], "f")
	HOST.server("xel:ui:close", "g")
	eq(HOST.panel, nil)
end)

HOST.print(`\n{passed} passed, {failed} failed`)
