-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The school. The theory test is a list of menus. The driving test is a way along check points that the
-- staff put down, in a vehicle that belongs to nobody and goes when it is over. Speed, the way and who
-- sits where are what the server sees; only a knock is told by the driver's game, which can just say less.

local record = player -- the platform's player(id): below, `player` is a character
local english = Config.text.en
local KEY = "school" -- metadata: {theory, theoryAt, testAt = {id -> when}}

local function texts()
	return Config.text[XEL.language(Config.locale)] or english
end

local function say(key: string, values): string
	return ((texts()[key] or english[key]):gsub("{(%w+)}", values or {}))
end

local function name_of(id: string): string
	return (texts().licences or english.licences)[id] or english.licences[id] or id
end

local function well(player): boolean
	return player.source ~= nil
		and XEL.getPlayer(player.source) == player
		and not player.metadata.isDead
		and not player.metadata.cuffed
end

local function book_of(player)
	local book = player:getMeta(KEY)
	book = type(book) == "table" and table.clone(book) or {}
	book.testAt = type(book.testAt) == "table" and table.clone(book.testAt) or {}
	return book
end

-- Seconds left before `at` + `pause`; 0: now.
local function left(at: any, pause: number): number
	return math.max(0, (tonumber(at) or 0) + pause - os.time())
end

local function later(seconds: number): string
	return say("later", { minutes = math.ceil(seconds / 60) })
end

---------------------------------------------------------------------------
-- Paying
---------------------------------------------------------------------------

-- Waits. The account it was taken from, or nil; and true when they stepped back from choosing one.
local function charge(player, place, title: string, price: number, reason: string): (string?, boolean?)
	if price <= 0 then
		return Config.accounts[1]
	end
	local ways = {}
	for _, account in Config.accounts do
		local have = player:getMoney(account)
		table.insert(ways, { label = say(account), right = XEL.money(have), disabled = have < price, value = account, short = `{say(account)} ({XEL.money(price)})` })
	end
	local account = player:menu({ title = title, subtitle = XEL.money(price), items = ways, game = true })
	if not account then
		return nil, true
	elseif not well(player) or not player:isNear(place, 6) then
		return nil
	end
	if not player:removeMoney(account, price, reason) then
		player:notify(say("noMoney"), "error")
		return nil
	end
	return account
end

local function refund(player, account: string, price: number, reason: string)
	if price > 0 and not player:addMoney(account, price, reason) then
		print(`owed: {price} ({account}) to {player.fullname} {player.citizenid}, {reason}`)
	end
end

---------------------------------------------------------------------------
-- The theory test
---------------------------------------------------------------------------

local function shuffled(list)
	local out = table.clone(list)
	for i = #out, 2, -1 do
		local j = math.random(i)
		out[i], out[j] = out[j], out[i]
	end
	return out
end

local busy = {} -- citizen id -> true: a theory test, or a driving test being made ready

-- The tablet, for a game with our page. A question has an id of its own: an answer to another counts for nothing.
local pages = {} -- player number -> true
local waits = {} -- player number -> {id, most, resolve}
local last_id = 0

net.on("xel_school:page", function(source)
	pages[source] = true
end)
local function said(source: number, value)
	local wait = waits[source]
	if wait then
		waits[source] = nil
		wait.resolve(value)
	end
end
net.on("xel_school:answer", function(source, id, at)
	local wait = waits[source]
	if wait and wait.id == id and type(at) == "number" and at % 1 == 0 and at >= 1 and at <= wait.most then
		said(source, at)
	end
end)
net.on("xel_school:leave", function(source)
	said(source, "leave")
end)

-- Waits. The number of the answer, "leave", or nil when the time is up.
local function ask(source: number, id: string, most: number, seconds: number)
	return (XEL.await(function(resolve)
		waits[source] = { id = id, most = most, resolve = resolve }
		set_timeout(seconds * 1000, function()
			if waits[source] and waits[source].id == id then
				said(source, nil)
			end
		end)
	end))
end

-- Waits. True and false for right and wrong, nil when they give up.
local function on_tablet(player, q, n: number, count: number): boolean?
	local rule, source = Config.theory, player.source
	local order = {}
	for i = 2, #q do
		order[i - 1] = i
	end
	order = shuffled(order)
	local answers = {}
	for i, k in order do
		answers[i] = q[k]
	end
	last_id += 1
	local id = tostring(last_id)
	net.emit(source, "xel_school:tablet", { question = {
		id = id,
		n = n,
		count = count,
		seconds = rule.seconds,
		text = q[1],
		answers = answers,
		picture = q.picture,
		words = { title = say("theory"), count = say("question", { n = n, count = count }), leave = say("giveUp") },
	} })
	local at = ask(source, id, #answers, rule.seconds + 1)
	if at == "leave" or not player.source then
		return nil
	end
	local right = table.find(order, 2)
	net.emit(source, "xel_school:tablet", { verdict = { right = right, chosen = at or 0 } })
	-- Time to read it; giving up goes faster.
	local ok = at == right
	if ask(source, id .. "r", 0, ok and 1.4 or 3.2) == "leave" then
		return nil
	end
	return ok
end

local function theory(player, place)
	local rule = Config.theory
	local account, back = charge(player, place, say("theory"), rule.price, say("reasonTheory"))
	if not account then
		return back
	end
	local list = shuffled(Questions[XEL.language(Config.locale)] or Questions.en)
	local count = math.min(rule.questions, #list)
	local need, right = math.min(rule.right, count), 0
	local tablet, wrong = pages[player.source] == true, {}
	for n = 1, count do
		local q = list[n]
		if tablet then
			local ok = on_tablet(player, q, n, count)
			if ok == nil or not well(player) or not player:isNear(place, 10) then
				if player.source then
					net.emit(player.source, "xel_school:tablet", false)
					player:notify(say("leftEarly"), "warning")
				end
				right = 0
				break
			elseif ok then
				right += 1
			else
				table.insert(wrong, { q[1], q[2] })
			end
			continue
		end
		local items = {}
		for i = 2, #q do
			items[i - 1] = { label = q[i], value = i }
		end
		local answer = player:menu({
			title = say("question", { n = n, count = count }),
			subtitle = q[1],
			items = shuffled(items),
			timeout = rule.seconds,
			back = false, -- nobody goes back to a question, and closing one leaves the next
			reach = 10,
		})
		-- Closed or too late is a wrong answer; gone is the end.
		if not well(player) or not player:isNear(place, 10) then
			if player.source then
				player:notify(say("leftEarly"), "warning")
			end
			break
		end
		if answer == 2 then
			right += 1
			player:notify(say("right"), "success", 2500)
		else
			player:notify(say("wrong", { answer = q[2] }), "error", 6000)
		end
	end
	local book = book_of(player)
	local passed = right >= need
	local words = say(passed and "theoryPassed" or "theoryFailed", { right = right, count = count, need = need })
	if passed then
		book.theory = true
	else
		book.theoryAt = os.time()
	end
	player:setMeta(KEY, book)
	if not player.source then
		return
	elseif tablet and well(player) and player:isNear(place, 10) then
		net.emit(player.source, "xel_school:tablet", { result = {
			passed = passed,
			right = right,
			count = count,
			wrong = wrong,
			words = { title = say("theory"), verdict = words, review = say("review"), perfect = say("perfect"), done = say("done") },
		} })
	else
		player:notify(words, passed and "success" or "error", 8000)
	end
end

---------------------------------------------------------------------------
-- The driving test
---------------------------------------------------------------------------

-- citizen id -> {player, licence, object, stops, at, till, faults, limit, last, ...}
local tests = {}
local blind = {} -- player number -> true: their game shows no marks

-- The check points for a licence, by their `step`: those of this school if it has a name of its own for them.
local function route(licence: string, school)
	local stops = {}
	for _, p in XEL.getPlaces("driving_check") or {} do
		local only = p.data.only
		if (only == nil or only == licence) and (p.data.school == nil or p.data.school == school.name) then
			table.insert(stops, { x = p.x, y = p.y, z = p.z, step = tonumber(p.data.step) or p.id, limit = tonumber(p.data.limit), label = p.label })
		end
	end
	table.sort(stops, function(a, b)
		return a.step < b.step
	end)
	return stops
end

local function show(test)
	local player, stop = test.player, test.stops[test.at]
	if not player.source then
		return
	end
	local label = test.at == #test.stops and say("place") or `{say("check")} {test.at}`
	net.emit(player.source, "xel_school:spot", { x = stop.x, y = stop.y, z = stop.z, label = label })
end

-- The test vehicle goes, after `seconds` to read what they were told. The platform takes away only an
-- empty car: whoever sits in it is asked to get out first, for `Config.test.out` seconds at most.
local function take_away(object: number, seconds: number)
	XEL.thread(function()
		XEL.wait(seconds * 1000)
		local till = now() + Config.test.out
		while true do
			local inside = false
			for _, p in players() do
				if type(p.car) == "table" and p.car.object == object then
					inside = true
					net.emit(p.id, "xel_school:out", object)
				end
			end
			if (not inside and remove_object(object)) or now() > till then
				break
			end
			XEL.wait(500)
		end
		pcall(remove_object, object)
	end)
end

-- Over. `key`: what to tell them; nil when they passed.
local function finish(test, key: string?)
	local player = test.player
	if tests[player.citizenid] ~= test then
		return
	end
	tests[player.citizenid] = nil
	if player.source then
		net.emit(player.source, "xel_school:test", false)
	end
	-- A failed test is over at once: out of the vehicle, and it goes. They start again from the desk.
	take_away(test.object, key and Config.test.leave or 8)
	if key then
		if not player.source then
			return
		end
		XEL.thread(function()
			local book = book_of(player)
			book.testAt[test.licence.id] = os.time()
			player:setMeta(KEY, book)
		end)
		return player:notify(say(key), "error", 8000)
	end
	XEL.thread(function()
		local held = player:getMeta("licences")
		held = type(held) == "table" and table.clone(held) or {}
		held[test.licence.id] = true
		if player:setMeta("licences", held) then
			player:notify(say("testPassed", { licence = name_of(test.licence.id) }), "success", 10000)
		else
			refund(player, test.account, test.licence.price, say("reasonTest"))
			player:notify(say("notSaved"), "error")
		end
	end)
end

local function fault(test, kind: string, values)
	local t = now()
	if t - (test.told[kind] or -100) < Config.test.again then
		return
	end
	test.told[kind] = t
	test.faults += 1
	values = values or {}
	values.n, values.faults = test.faults, Config.test.faults
	test.player:notify(say(kind, values), "warning", 6000)
	if test.faults >= Config.test.faults then
		finish(test, "failedFaults")
	end
end

-- How much of the straight line between two check points the server must have seen them drive. Not all of it: a game that
-- stops answering for some seconds is seen to jump.
local DRIVEN = 0.5

local function watch(test)
	local rule, player = Config.test, test.player
	local p = player.source and record(player.source)
	local t = now()
	if not p or not p.pos then
		return finish(test, "failedDown")
	elseif player.metadata.isDead then
		return finish(test, "failedDown")
	elseif t > test.till then
		return finish(test, "failedTime")
	elseif type(car_model) == "function" and not car_model(test.object) then
		return finish(test, "failedWreck")
	end
	local there = type(p.car) == "table" and p.car.object == test.object and p.car.driver == true
	if not there then
		test.last, test.fastSince = nil, nil
		test.outSince = test.outSince or t
		-- Longer before they have ever sat in it: it may still be on its way.
		local most = test.sat and rule.away or rule.away + 30
		if t - test.outSince > most then
			return finish(test, "failedAway")
		elseif test.sat and not test.warned then
			test.warned = true
			player:notify(say("getBack", { seconds = rule.away }), "warning")
		end
		return
	end
	test.sat, test.outSince, test.warned = true, nil, nil
	local last = test.last
	test.last = { pos = p.pos, t = t }
	if last and t > last.t then
		local speed = XEL.distance(p.pos, last.pos) / (t - last.t) * 3.6
		if speed > 600 then
			return -- moved by something else than the engine: no way made, no fault either
		end
		test.way += speed / 3.6 * (t - last.t)
		if speed > test.limit + rule.margin then
			test.fastSince = test.fastSince or last.t
			if t - test.fastSince >= rule.grace then
				test.fastSince = nil
				fault(test, "fast", { speed = math.floor(speed), limit = test.limit })
				if tests[player.citizenid] ~= test then
					return
				end
			end
		else
			test.fastSince = nil
		end
	end
	local stop = test.stops[test.at]
	if XEL.distance(p.pos, stop) > Config.reach then
		return
	elseif test.way < (XEL.distance(test.from, stop) - Config.reach) * DRIVEN then
		-- There without having driven there: a changed game can put its car anywhere.
		if not test.skipped then
			test.skipped = true
			player:notify(say("notDriven"), "warning", 8000)
		end
		return
	end
	test.from, test.way, test.skipped = p.pos, 0, nil
	if test.at == #test.stops then
		return finish(test)
	end
	test.limit = stop.limit or test.limit
	test.at += 1
	if test.at == #test.stops then
		player:notify(say("back"), "info", 8000)
	else
		player:notify(say("next", { n = test.at, count = #test.stops - 1, limit = test.limit }), "info", 6000)
	end
	show(test)
end

set_interval(500, function()
	for _, test in table.clone(tests) do
		watch(test)
	end
end)

local function drive(player, place, licence)
	local stops = route(licence.id, place)
	if #stops == 0 then
		return player:notify(say("noRoute"), "warning")
	end
	local reason = say("reasonTest")
	local account, back = charge(player, place, name_of(licence.id), licence.price, reason)
	if not account then
		return back
	end
	-- Where the staff said, or in front of them.
	local spot, least = nil, 200
	for _, p in XEL.getPlaces("driving_start") or {} do
		local d = XEL.distance(p, place)
		if d < least then
			spot, least = p, d
		end
	end
	local object = spawn_car(player.source, licence.model, {
		handoff = true,
		at = spot and { spot.x, spot.y, spot.z } or nil,
		heading = spot and spot.heading or nil,
	})
	if not object then
		refund(player, account, licence.price, reason)
		return player:notify(say("noCar"), "error")
	end
	-- The way back: where the vehicle was brought, else the school.
	local home = spot or place
	table.insert(stops, { x = home.x, y = home.y, z = home.z, label = place.label })
	local test = {
		player = player,
		licence = licence,
		object = object,
		account = account,
		stops = stops,
		at = 1,
		till = now() + Config.test.minutes * 60,
		faults = 0,
		from = home, -- the last check point
		way = 0, -- metres driven since
		told = {},
		limit = licence.limit,
	}
	tests[player.citizenid] = test
	net.emit(player.source, "xel_school:test", object, Config.test.dent)
	show(test)
	player:notify(say("getIn", { limit = licence.limit, faults = Config.test.faults }), "info", 10000)
	if blind[player.source] then
		player:notify(say("noMarks"), "warning")
	end
end

net.on("xel_school:knock", function(source)
	local player = XEL.getPlayer(source)
	local test = player and tests[player.citizenid]
	if test and test.sat then
		fault(test, "knock")
	end
end)

net.on("xel_school:hello", function(source, able)
	blind[source] = able ~= true or nil
end)
on("player_left", function(p)
	blind[p.id], pages[p.id] = nil, nil
	said(p.id, "leave")
end)
XEL.on("playerUnloaded", function(player)
	local test = tests[player.citizenid]
	if test then
		finish(test, "failedDown")
	end
	busy[player.citizenid] = nil
end)
XEL.on("playerUnloaded", function(_, _, source)
	said(source, "leave")
end)
on("resource_stopping", function()
	for _, test in tests do
		remove_object(test.object)
	end
end)

---------------------------------------------------------------------------
-- The desk
---------------------------------------------------------------------------

XEL.registerPlaceType("driving_check", {
	label = function() return say("check") end,
	hidden = true,
	group = "school",
	next = "driving_check", -- one after the other, along the way
	fields = {
		step = "its turn on the way: 1, 2, 3...",
		limit = "km/h from here on",
		only = "for one licence: driver, bike or truck",
		school = "for one school: the name of its place",
	},
}, function() end)
XEL.registerPlaceType("driving_start", {
	label = function() return say("start") end,
	hidden = true,
	group = "school",
	next = "driving_check",
}, function() end)

local function desk(player, place)
	local book, held = book_of(player), player:getMeta("licences")
	local wait = left(book.theoryAt, Config.theory.pause)
	local items = { {
		label = say("theory"),
		description = say("theoryHelp", { count = Config.theory.questions, right = Config.theory.right }),
		right = book.theory and say("passed") or wait > 0 and later(wait) or XEL.money(Config.theory.price),
		disabled = book.theory == true or wait > 0,
		icon = "id",
		value = "theory",
	} }
	for _, licence in Config.licences do
		local has = type(held) == "table" and held[licence.id] == true
		local pause = left(book.testAt[licence.id], Config.test.pause)
		local no = if has then say("held") elseif not book.theory then say("first") elseif pause > 0 then later(pause) elseif #route(licence.id, place) == 0 then say("noRoute") else nil
		table.insert(items, {
			label = name_of(licence.id),
			description = no,
			right = not no and XEL.money(licence.price) or nil,
			disabled = no ~= nil,
			icon = licence.icon,
			value = licence,
		})
	end
	local back
	repeat -- again when they step back from paying
		local choice = player:menu({ title = place.label, items = items })
		if not choice or not well(player) or not player:isNear(place, 6) then
			return
		end
		if choice == "theory" then
			back = theory(player, place)
		else
			back = drive(player, place, choice)
		end
	until back ~= true
end

XEL.registerPlaceType("driving_school", {
	label = function() return say("place") end,
	prompt = function() return say("prompt") end,
	group = "school",
	need = true,
	next = "driving_start",
}, function(player, place)
	local id = player.citizenid
	if not well(player) then
		return player:notify(say("unable"), "error")
	elseif busy[id] or tests[id] then
		return player:notify(say("busy"), "warning")
	end
	busy[id] = true
	local ok, problem = pcall(desk, player, place)
	busy[id] = nil
	if not ok then
		error(problem, 0)
	end
end)

XEL.registerCommand("stoptest", { help = function() return say("help") end, playersOnly = true }, function(ctx)
	local test = tests[ctx.player.citizenid]
	if not test then
		return ctx.player:notify(say("noTest"), "info")
	end
	finish(test, "gaveUp")
end)
