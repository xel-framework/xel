
-- A part of xel_loading's clip in the game (resources/xel_loading/part): its page only when
-- told, the clock times it says, and gone when xel_loading stops talking to it.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    part: " .. name) else failed += 1 HOST.print("FAIL  part: " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end
local function sent(action)
	local list = {}
	for _, m in HOST.page do
		if m.action == action then table.insert(list, m) end
	end
	return list
end

local TOLD = {}
function call(resource, name, what, part, at)
	if resource == "xel_loading" and name == "clip" then
		table.insert(TOLD, { what = what, part = part, at = at })
		return true
	end
	return nil, "no such"
end
function SetNuiRect(l, t, w, h, pinned) HOST.rect = { l, t, w, h, pinned } return true end
function SetNuiVisible(on_) HOST.visible = on_ return true end

LOAD()
local part = HOST.provided.part

case("asked if it is there, it says so and loads nothing", function()
	assert(part, "nothing provided")
	eq(part("hello"), true)
	eq(#HOST.page, 0, "a page loaded") eq(HOST.rect, nil, "placed")
end)

case("loaded: pinned over the whole window, its own piece, once", function()
	eq(part("load", { fit = "contain" }), true)
	local r = HOST.rect
	assert(r and r[1] == 0 and r[3] == 1 and r[4] == 1 and r[5] == true, "not pinned over the window")
	eq(HOST.visible, true)
	local load = sent("load")
	eq(#load, 1) eq(load[1].video, "media/part.webm") eq(load[1].fit, "contain")
	part("load", { fit = "cover" })
	eq(#sent("load"), 1, "loaded twice")
end)

case("what it may be told reaches its page; nothing else", function()
	part("arm", { at = 1700000000123 })
	eq(sent("arm")[1].at, 1700000000123, "the time")
	for _, bad in { {}, { at = "soon" }, { at = 0 / 0 }, "x" } do
		part("arm", bad)
	end
	eq(#sent("arm"), 1, "armed with rubbish")
	part("leave", { at = 1700000000123 })
	eq(sent("leave")[1].at, 1700000000123, "the time to give way")
	part("leave", { at = "now" })
	eq(#sent("leave"), 1, "told to give way with rubbish")
	for _, what in { "play", "pause", "hide", "cancel", "again" } do
		part(what)
		eq(#sent(what), 1, what)
	end
	part("fade", { ms = 2500, wait = 350 }) part("fade") part("fade", { ms = 1e9, wait = "x" })
	eq(sent("fade")[1].ms, 2500) eq(sent("fade")[1].wait, 350) eq(sent("fade")[2].ms, 900, "without a length") eq(sent("fade")[3].ms, 10000, "no limit") eq(sent("fade")[3].wait, 0)
	local n = #HOST.page
	part("explode") part(12) part(nil)
	eq(#HOST.page, n, "something else reached the page")
end)

case("its page says when it will end and that it started: told to xel_loading with its number", function()
	HOST.route("ending", { at = 1700000005000 })
	local t = TOLD[#TOLD]
	eq(t.what, "ending") eq(t.part, 2, "its number") eq(t.at, 1700000005000)
	local n = #TOLD
	HOST.route("ending", { at = "later" }) HOST.route("ending", "x")
	eq(#TOLD, n, "told rubbish")
	HOST.route("started", {})
	eq(TOLD[#TOLD].what, "started") eq(TOLD[#TOLD].part, 2)
end)

case("xel_loading quiet for a few seconds: it goes, and listens no more until loaded again", function()
	HOST.wait(5.5)
	eq(#sent("stop"), 1, "still there") eq(HOST.visible, false, "still shown")
	local n = #HOST.page
	part("play")
	eq(#HOST.page, n, "played while gone")
	eq(part("load", {}), true, "not loaded again")
	eq(#sent("load"), 2)
	part("stop")
	eq(#sent("stop"), 2, "not stopped when told")
end)

HOST.print(`{passed} passed, {failed} failed`)
