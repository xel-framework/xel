-- xel_dev in the game: the live panel, and XEL's menus drawn at the same place.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    dev: " .. name) else failed += 1 HOST.print("FAIL  dev: " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end
-- xel_core's answer to `call("xel_core", "menuOpen")`: HOST.menu.
function call(to, name)
	if to == "xel_core" and name == "menuOpen" then
		return HOST.menu == true
	end
	return nil
end
-- The panel as the page shows it: the last word on it.
local function panel()
	for i = #HOST.page, 1, -1 do
		if HOST.page[i].panel ~= nil then return HOST.page[i].panel end
	end
	return nil
end
local function rows(): number
	local n = 0
	for _, m in HOST.page do n += m.rows and 1 or 0 end
	return n
end

LOAD()
emit("resource_started", "xel_dev")

case("the panel hides while a menu or a page of XEL is open, and is back after", function()
	HOST.server("xel_dev:panel", true)
	eq(panel(), true, "on")
	HOST.wait(0.6)
	assert(rows() > 0, "no rows drawn")
	HOST.menu = true
	HOST.wait(0.3)
	eq(panel(), false, "over a menu")
	local drawn = rows()
	HOST.wait(1)
	eq(rows(), drawn, "rows drawn under a menu")
	HOST.menu = false
	HOST.wait(0.3)
	eq(panel(), true, "back after")
end)

case("switched on while a menu is open: hidden until it closes; switched off: stays off", function()
	HOST.server("xel_dev:panel", false)
	HOST.menu = true
	HOST.server("xel_dev:panel", true)
	eq(panel(), false, "over a menu")
	HOST.menu = false
	HOST.wait(0.3)
	eq(panel(), true, "after")
	HOST.server("xel_dev:panel", false)
	HOST.menu = true HOST.wait(0.3) HOST.menu = false HOST.wait(0.3)
	eq(panel(), false, "came back though off")
end)

case("a core without menuOpen: the panel as before", function()
	local was = call
	call = function() error("no such function") end
	HOST.server("xel_dev:panel", true)
	HOST.wait(0.3)
	eq(panel(), true)
	call = was
end)

HOST.print(`\n{passed} passed, {failed} failed`)
