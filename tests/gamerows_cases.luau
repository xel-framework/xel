-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- XEL.changeGameMenu: what it asks the platform for, before and after the game's texts are there, and a row chosen. OLD: a
-- platform that can't.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    game rows: " .. name) else failed += 1 HOST.print("FAIL  game rows: " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end

local rows, words, picked = nil, nil, nil
text = { get = function(id) return if id == "c0381474" then words else nil end }
ui.game_rows = if OLD then nil else function(list) rows = list return true end
ui.game_row_chosen = function() local a = picked picked = nil return a end
LOAD()

if OLD then
	case("a platform that can't: false, and nothing breaks", function()
		eq(XEL.changeGameMenu("station", { { row = "repair", remove = true } }), false)
		HOST.wait(6)
	end)
else
	case("waits for the game's texts, and never puts a row of ours without the one it is beside", function()
		eq(XEL.changeGameMenu("station", { { row = "repair", remove = true }, { label = "Wash", event = "wash:pay" } }), true)
		eq(#rows, 0, "rows at first")
		words = "Repair"
		HOST.wait(6)
		eq(#rows, 2, "rows")
		eq(rows[1].row, "Repair") eq(rows[1].remove, true) eq(rows[1].script, "5b5eeffe")
		eq(rows[2].words, "Wash") eq(rows[2].beside, "Repair") eq(rows[2].row, nil, "a row of the game's")
	end)
	case("a row chosen: its event goes to the server, once", function()
		local from = #HOST.sent
		picked = rows[2].action
		HOST.wait(1)
		eq(#HOST.sent - from, 1, "sent") eq(HOST.sent[#HOST.sent].name, "wash:pay")
	end)
	case("a row of the game's taken over runs a function, which may wait", function()
		local done = false
		XEL.changeGameMenu("station", { { row = "repair", onSelect = function() XEL.wait(100) done = true end } })
		eq(#rows, 1, "said again: in its place") eq(rows[1].words, nil, "words") eq(rows[1].beside, nil, "beside")
		picked = rows[1].action
		HOST.wait(1)
		eq(done, true, "done")
	end)
	case("nil gives the game its menu back", function()
		XEL.changeGameMenu("station", nil)
		eq(#rows, 0, "rows")
	end)
	case("what can't be is said", function()
		for _, bad in { { remove = true }, { row = "repair" }, { label = "Wash" }, { event = "a" }, { row = "repair", remove = true, label = "x" } } do
			eq(pcall(XEL.changeGameMenu, "station", { bad }), false)
		end
		eq(pcall(XEL.changeGameMenu, "nowhere", {}), false)
	end)
end
HOST.print(`{passed} passed, {failed} failed`)
