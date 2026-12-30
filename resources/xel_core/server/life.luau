-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- What goes on by itself while people play: hunger and thirst, salaries, going
-- down and getting up, and saving where everyone is.

local Life = {}
Core.life = Life

local function playing()
	local list = {}
	for source, s in Core.sessions do
		if s.character then
			list[source] = s
		end
	end
	return list
end

---------------------------------------------------------------------------
-- Needs, once a minute
---------------------------------------------------------------------------

local function needs(source: number, s)
	local c = s.character
	if not Config.needs.enabled or c.metadata.isDead then
		return
	end
	local low = false
	for need, minutes in { hunger = Config.needs.hungerMinutes, thirst = Config.needs.thirstMinutes } do
		local old = tonumber(c.metadata[need]) or 100
		local value = math.max(0, old - 100 / math.max(1, minutes))
		-- Two decimals: what is saved stays short.
		Core.characters.setMeta(c, need, math.floor(value * 100 + 0.5) / 100)
		if old >= 20 and value < 20 then
			Core.tell(source, "need." .. need, nil, "warning")
		end
		low = low or value <= 0
	end
	if not low then
		s.starving = nil
		return
	end
	s.starving = (s.starving or 0) + 1
	if Config.needs.deadly then
		-- A part of their health each minute, as far down as the owner lets it.
		net.emit(source, "xel:body:hurt", math.clamp(tonumber(Config.needs.hurt) or 5, 1, 100), math.clamp(tonumber(Config.needs.least) or 0, 0, 100))
	end
	local remind = math.floor(tonumber(Config.needs.remind) or 10)
	if s.starving == 1 or (remind > 0 and (s.starving - 1) % remind == 0) then
		Core.tell(source, "need.empty", nil, "warning")
	end
end

---------------------------------------------------------------------------
-- Salaries
---------------------------------------------------------------------------

local function salary(source: number, s)
	if Config.paycheck.minutes <= 0 then
		return
	end
	s.worked = (s.worked or 0) + 1
	if s.worked < Config.paycheck.minutes then
		return
	end
	s.worked = 0
	local c = s.character
	local job = Core.shared.jobs[c.job.name]
	local amount = c.job.grade.salary or 0
	if amount <= 0 or not job or not (c.job.onDuty or job.offDutyPay) then
		return
	end
	if Config.paycheck.fromSociety and job.society then
		local ok = Core.society.exchange(c.job.name, c, Config.paycheck.account, amount, false, "salary", "xel_core")
		if not ok then
			return Core.tell(source, "salary.unpaid", { job = job.label }, "warning")
		end
	else
		local ok = Core.money.add(c, Config.paycheck.account, amount, "salary", "xel_core")
		if not ok then
			return
		end
	end
	Core.tell(source, "salary.paid", { amount = XEL.money(amount), job = job.label }, "success")
end

function Life.minute()
	for source, s in playing() do
		needs(source, s)
		salary(source, s)
	end
end

---------------------------------------------------------------------------
-- Down and up again
--
-- The game brings a dead player back by itself after nine seconds, at a hospital of its
-- own, behind a loading screen. So nobody stays dead: their game lifts them at once, where
-- they fell, and keeps them on the ground. `isDead` says who is down; only we say who is up.
--
-- The platform can do that by itself (`down`): they lie for everyone, as a body, and the game lets others pick them up and
-- carry them. Without it, their game lifts them and they lie in a pose, which nobody can carry.
---------------------------------------------------------------------------

local keeps = type(down) == "function"
if keeps and Config.death.carry == false and type(native_carry) == "function" then
	native_carry(false)
end

local FAR = 30 -- metres from where they fell: the game was faster, and took them away

local function start_timer(source: number, s)
	s.downAt = now()
	if keeps then
		down(source, true)
	end
	net.emit(source, "xel:client:death", {
		visible = true,
		native = keeps,
		seconds = Config.death.seconds,
		fee = Config.death.fee,
		canRespawn = true,
	})
end

-- They come back as they left. The platform puts them down on our word; without it, their game says that they died.
function Core.stillDown(source: number, s)
	if keeps and Config.death.enabled and s.character.metadata.isDead and not s.downAt then
		local who = player(source)
		s.fellAt = who and Core.point(who.pos)
		start_timer(source, s)
	end
end

-- Once for each time they go down.
local function bill(source: number, s)
	if s.paidFor == s.downAt then
		return
	end
	s.paidFor = s.downAt
	local c = s.character
	local fee = math.min(Config.death.fee, c.money[Config.death.account])
	if fee > 0 then
		Core.money.remove(c, Config.death.account, fee, "hospital bill", "xel_core")
		Core.tell(source, "death.fee", { amount = XEL.money(fee) }, "info")
	end
	if Config.death.loseItems then
		Core.inventory.clear(c.inventory, true)
	end
end

on("player_died", function(p, death)
	local s = Core.sessions[p.id]
	if not s or not s.character or not Config.death.enabled then
		return
	end
	local c = s.character
	local who = player(p.id)
	s.fellAt = who and Core.point(who.pos)
	if not keeps then
		net.emit(p.id, "xel:body:lift")
	end
	if c.metadata.isDead and s.downAt then
		return -- hurt again on the ground: they were down already
	end
	Core.inventory.close(p.id)
	local before = c.metadata.isDead == true
	Core.characters.setMeta(c, "isDead", true)
	start_timer(p.id, s)
	if not before then
		emit("xel:playerDown", p.id, death)
	end
end)

-- Up again, for everyone: here and in their game. at: where, or nil for where they lie.
local function get_up(source: number, s, at)
	s.downAt, s.fellAt = nil, nil
	Core.characters.setMeta(s.character, "isDead", false)
	if keeps then
		down(source, false)
	end
	net.emit(source, "xel:client:death", { visible = false })
	net.emit(source, "xel:body:revive", at)
	emit("xel:playerRevived", source)
end

if keeps then
	-- Back at the list of characters: they stand there.
	on("xel:playerUnloaded", function(source)
		down(source, false)
	end)

	-- Someone in handcuffs carries nobody.
	on("player_carry", function(carrier, carried, on_, kind)
		local c = Core.sessions[carrier] and Core.sessions[carrier].character
		if on_ and kind == "player" and c and (c.metadata.cuffed or c.metadata.isDead) and type(detach_player) == "function" then
			detach_player(carried)
		end
	end)
end

on("player_respawned", function(p)
	local s = Core.sessions[p.id]
	if not s or not s.character or not s.character.metadata.isDead or not s.downAt then
		return
	end
	-- Lifted where they fell: still down. Elsewhere: the game has taken them to its hospital.
	set_timeout(1500, function()
		local who = player(p.id)
		if Core.sessions[p.id] ~= s or not s.character or not s.downAt or not who or not who.pos then
			return
		end
		if s.fellAt and XEL.distance(who.pos, s.fellAt) > FAR then
			bill(p.id, s)
			get_up(p.id, s, nil)
		end
	end)
end)

-- They ate or drank something of the game's own. Only their game says so, once a bite, and could say it without end: `most`
-- in ten minutes count for each need, as many as someone really hungry has. One that changes nothing isn't counted.
local eaten = {} -- citizenid -> { hunger = {times}, thirst = {times} }
local tells = {} -- citizenid -> true: their game says when they eat

local function feed(c, gives: any)
	local game = Config.needs.game
	if type(gives) ~= "table" or c.metadata.isDead or not Config.needs.enabled then
		return
	end
	local had = eaten[c.citizenid] or { hunger = {}, thirst = {} }
	eaten[c.citizenid] = had
	for need, times in had do
		for i = #times, 1, -1 do
			if now() - times[i] > 600 then
				table.remove(times, i)
			end
		end
		local much = tonumber(gives[need])
		if much and #times < (tonumber(game.most) or 10) and (tonumber(c.metadata[need]) or 0) < 100 then
			table.insert(times, now())
			Core.characters.addMeta(c, need, much, 0, 100)
		end
	end
end

net.on("xel:body:consumed", function(source, kind)
	local s = Core.sessions[source]
	local c = s and s.character
	local game = Config.needs.game
	if not c or not (kind == "food" or kind == "drink" or kind == "alcohol") then
		return
	end
	tells[c.citizenid] = true
	if not Core.meals.bite(source, c) and type(game) == "table" then
		feed(c, game[kind])
	end
end)

-- A platform build that doesn't say what is eaten: something cheap paid in a shop of the game's (wallet.luau) counts when
-- it is bought. It was paid for, so there is nothing to win by lying.
on("xel:moneyChanged", function(source, _, _, delta, reason)
	local s = Core.sessions[source]
	local c = s and s.character
	local bought = type(Config.needs.game) == "table" and Config.needs.game.bought
	if c and type(bought) == "table" and reason == "the game: shop" and delta < 0 and -delta <= (tonumber(bought.upTo) or 0) and not tells[c.citizenid] then
		feed(c, bought)
	end
end)

-- They waited long enough and give up on being found.
net.on("xel:respawn", function(source)
	local s = Core.sessions[source]
	if not s or not s.character or not s.character.metadata.isDead or not s.downAt or not XEL.cooldown(source, "respawn", 3) then
		return
	end
	if now() - s.downAt < Config.death.seconds - 1 then
		return
	end
	local c = s.character
	bill(source, s)
	for _, need in { "hunger", "thirst" } do
		Core.characters.setMeta(c, need, math.max(50, tonumber(c.metadata[need]) or 100))
	end
	local who = player(source)
	local hospital = who and who.pos and Core.places.nearest("hospital", who.pos)
	get_up(source, s, hospital and { x = hospital.x, y = hospital.y, z = hospital.z } or nil)
end)

-- Brings someone back where they lie, or at a point.
function Life.revive(source: any, position: any)
	local s = type(source) == "number" and Core.sessions[source]
	if not s or not s.character then
		return nil, "offline"
	end
	local at = position ~= nil and Core.point(position) or nil
	if position ~= nil and not at then
		return nil, "invalid_place"
	end
	if s.character.metadata.isDead then
		get_up(source, s, at)
	else
		net.emit(source, "xel:body:heal")
	end
	return true
end

function Life.heal(source: any)
	local s = type(source) == "number" and Core.sessions[source]
	if not s or not s.character then
		return nil, "offline"
	end
	if s.character.metadata.isDead then
		return nil, "is_down"
	end
	net.emit(source, "xel:body:heal")
	return true
end

-- Takes the game's own vehicles away around a player. Each game has its own traffic and
-- shows the others': everyone near is asked. Waits; how many went in that player's game.
local clearing = {} -- player number -> {id, resolve}

function Life.clearStreet(source: number, radius: number): number
	local who = player(source)
	local at = who and who.pos
	if not at then
		return 0
	end
	return XEL.await(function(resolve)
		local id = XEL.resource .. tostring(now()) .. "-" .. source
		clearing[source] = { id = id, resolve = resolve }
		for _, p in players() do
			if p.id ~= source and p.zone == who.zone and p.pos and XEL.distance(p.pos, at) < 400 then
				net.emit(p.id, "xel:body:clearStreet", at, radius)
			end
		end
		net.emit(source, "xel:body:clearStreet", at, radius, id)
		set_timeout(3000, function()
			local c = clearing[source]
			if c and c.id == id then
				clearing[source] = nil
				resolve(0)
			end
		end)
	end)
end

net.on("xel:street:cleared", function(source, id, count)
	local c = clearing[source]
	if c and c.id == id then
		clearing[source] = nil
		c.resolve(XEL.int(count, 0, 1000) or 0)
	end
end)

function Life.teleport(source: any, position: any)
	local s = type(source) == "number" and Core.sessions[source]
	if not s or not s.character then
		return nil, "offline"
	end
	local at = Core.point(position)
	if not at then
		return nil, "invalid_place"
	end
	net.emit(source, "xel:body:teleport", at)
	return true
end

-- The same where nobody knows the height: their game finds the ground at x and y.
function Life.toGround(source: any, position: any)
	local s = type(source) == "number" and Core.sessions[source]
	if not s or not s.character then
		return nil, "offline"
	end
	local at = type(position) == "table" and Core.point({ x = position.x, y = position.y, z = 0 })
	if not at then
		return nil, "invalid_place"
	end
	net.emit(source, "xel:body:ground", at)
	return true
end

---------------------------------------------------------------------------
-- Saving
---------------------------------------------------------------------------

-- Places are noted every few seconds, so a player who leaves has a fresh one.
function Life.locate()
	for source, s in playing() do
		Core.sessionsApi.locate(source, s)
	end
end

function Life.saveAll(): number
	local n = 0
	for _, s in playing() do
		Core.characters.save(s.character)
		n += 1
	end
	return n
end
