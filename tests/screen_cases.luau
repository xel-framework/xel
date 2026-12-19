-- The loading screen of docs/addons/xel_loading.md, "Your own loading screen", as it is written there,
-- with the core's own side of it.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    own screen: " .. name) else failed += 1 HOST.print("FAIL  own screen: " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end

LOAD()
emit("resource_started", "xel_core")
HOST.server("xel:client:init", { locale = {}, currency = "$", keys = { inventory = "f2", interact = "e", hud = "z", cancel = "x" }, pad = { inventory = "rb+down", interact = "right" }, theme = {}, death = true, blips = { enabled = true, max = 3 } })
HOST.route("ready", {}) -- the core's page
-- Something open in the core all along, as the character list would be: it wants the mouse.
HOST.server("xel:ui:dialog", "q", { title = "x", fields = {} })
HOST.wait(1)
assert(HOST.focus == true, "the core doesn't want the mouse")

-- Its own page and mouse, apart from the core's. `joined`: what the core says of the game, or nil for its own word.
local mine, joined
local function start()
	mine = { focus = false, visible = true, sent = {}, routes = {}, told = {} }
	local me = mine
	EXAMPLE(
		function(on_) me.focus = on_ return true end, -- SetNuiFocus
		function() return me.focus end, -- IsNuiFocused
		function(m) -- SendNUIMessage, and what its page does with it
			me.sent[m.action] = (me.sent[m.action] or 0) + 1
			if m.action == "alive" and not me.broken then me.routes.alive({}, function() end) end
			return true
		end,
		function(name, fn) me.routes[name] = fn end, -- RegisterNUICallback
		function(on_) me.visible = on_ return true end, -- SetNuiVisible
		function(...) me.rect = { ... } return true end, -- SetNuiRect
		function(resource, name, up, ...) -- call
			assert(resource == "xel_core", resource)
			table.insert(me.told, if up == nil then "ask" else up)
			local answer = HOST.provided[name](up, ...)
			if joined ~= nil then answer.joined = joined end
			return answer
		end
	)
end
local function enter() mine.routes.enter({}, function() end) end

case("over everything, with the mouse; the core told once its page is there, and kept told", function()
	joined = false
	start()
	eq(mine.rect and mine.rect[5], true, "not above the other pages") eq(mine.focus, true, "no mouse")
	HOST.wait(1.6)
	HOST.focus = false
	HOST.wait(30)
	eq(HOST.focus, false, "the core took the mouse back from a screen that shows") eq(mine.told[#mine.told], true, "not told") eq(mine.visible, true, "gone")
	enter()
	HOST.wait(4)
	eq(mine.visible, true, "in before the game was ready") eq(mine.sent.ready, nil, "ready before the game was")
end)

case("ready, they go in: the mouse back to the core, and nothing more said", function()
	joined = true
	HOST.wait(1)
	eq(mine.sent.ready, 1, "not told it is ready")
	enter()
	HOST.wait(2)
	eq(mine.visible, true, "cut short") eq(HOST.focus, false, "the mouse taken on the way in")
	HOST.wait(1.5)
	eq(mine.visible, false, "still there") eq(mine.focus, false, "the mouse kept") eq(HOST.focus, true, "the core without its mouse") eq(mine.told[#mine.told], false, "the core not told")
	local n = #mine.told
	HOST.wait(5)
	eq(#mine.told, n, "still talking")
end)

case("a page that breaks, or never comes, holds nobody", function()
	for _, breaks in { true, false } do
		joined = false
		HOST.focus = false
		start()
		if breaks then HOST.wait(2) end
		mine.broken = true
		HOST.wait(15)
		eq(mine.visible, true, "gone too soon")
		HOST.wait(8)
		eq(mine.visible, false, "held by a page that is broken") eq(mine.focus, false, "the mouse held") eq(HOST.focus, true, "the core without its mouse")
	end
end)

case("a core that never says ready: they get in all the same", function()
	joined = false
	start()
	HOST.wait(125)
	eq(mine.sent.ready, 1, "no way in")
	enter()
	HOST.wait(4)
	eq(mine.visible, false)
end)

case("started again in the middle of play: nothing", function()
	joined = true
	start()
	HOST.wait(3)
	eq(mine.rect, nil, "shown") eq(mine.focus, false, "the mouse taken") eq(mine.sent.alive, nil, "its page loaded")
end)

HOST.print(`{passed} passed, {failed} failed`)
