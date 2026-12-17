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
	if Config.needs.deadly and s.starving >= 5 then
		s.starving = nil
		net.emit(source, "xel:body:kill")
	elseif s.starving % 3 == 1 then
		Core.tell(source, "need.empty", nil, "error")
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
---------------------------------------------------------------------------

local FAR = 30 -- metres from where they fell: the game was faster, and took them away

local function fee(): number
	return math.max(0, math.floor(tonumber(Config.death.fee) or 0))
end

local function accounts(): { string }
	local list = Config.death.payFrom
	return type(list) == "table" and #list > 0 and list or { "bank" }
end

-- Whether they have the fee, in their accounts together.
local function can_pay(c): boolean
	local have = 0
	for _, account in accounts() do
		have += tonumber(c.money[account]) or 0
	end
	return have >= fee()
end

-- Takes the fee: from the first account that has it all, else from them in turn.
-- `partial`: what they have when it isn't enough (the game took them away first).
local function pay(source: number, c, partial: boolean?): boolean
	local due = fee()
	if due == 0 then
		return true
	end
	if not can_pay(c) then
		if not partial then
			return false
		end
		local have = 0
		for _, account in accounts() do
			have += math.max(0, tonumber(c.money[account]) or 0)
		end
		due = math.min(due, have)
		if due == 0 then
			return true
		end
	end
	local from = nil
	for _, account in accounts() do
		if (tonumber(c.money[account]) or 0) >= due then
			from = account
			break
		end
	end
	if from then
		Core.money.remove(c, from, due, "hospital bill", "xel_core")
	else
		local left = due
		for _, account in accounts() do
			local part = math.min(left, tonumber(c.money[account]) or 0)
			if part > 0 then
				Core.money.remove(c, account, part, "hospital bill", "xel_core")
				left -= part
			end
		end
	end
	Core.tell(source, "death.fee", { amount = XEL.money(due) }, "info")
	return true
end

-- What the death screen offers: paying at once (the hospital or the start), or the
-- hospital for free once the time is up.
local function start_timer(source: number, s)
	s.downAt = now()
	net.emit(source, "xel:client:death", {
		visible = true,
		seconds = Config.death.seconds,
		fee = fee(),
		canPay = can_pay(s.character),
		spawn = Core.places.spot("spawn") ~= nil or Core.spawnPoint ~= nil,
		canRespawn = true,
	})
end

-- Once for each time they go down: what they lose besides money.
local function bill(source: number, s)
	if s.paidFor == s.downAt then
		return
	end
	s.paidFor = s.downAt
	if Config.death.loseItems then
		Core.inventory.clear(s.character.inventory)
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
	net.emit(p.id, "xel:body:lift")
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
	net.emit(source, "xel:client:death", { visible = false })
	net.emit(source, "xel:body:revive", at)
	emit("xel:playerRevived", source)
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
			-- Not the wait, nor the death screen's choice: always the fee, or what they have.
			pay(p.id, s.character, true)
			bill(p.id, s)
			get_up(p.id, s, nil)
		end
	end)
end)

-- They give up on being found: the hospital (free once the time is up, paid before),
-- or where new characters start (always paid). `where`: "hospital" or "spawn".
net.on("xel:respawn", function(source, where)
	local s = Core.sessions[source]
	if not s or not s.character or not s.character.metadata.isDead or not s.downAt or not XEL.cooldown(source, "respawn", 3) then
		return
	end
	where = where == "spawn" and "spawn" or "hospital"
	local c = s.character
	local who = player(source)
	local pos = who and who.pos
	local at
	if where == "spawn" then
		at = Core.places.spot("spawn", pos) or Core.spawnPoint
		if not at then
			return Core.tell(source, "error.not_found", nil, "error")
		end
	else
		at = pos and Core.places.spot("hospital", pos) -- none: they get up where they lie
	end
	local free = where == "hospital" and now() - s.downAt >= Config.death.seconds - 1
	if not free and not pay(source, c) then
		return Core.tell(source, "error.not_enough_money", nil, "error")
	end
	bill(source, s)
	for _, need in { "hunger", "thirst" } do
		Core.characters.setMeta(c, need, math.max(50, tonumber(c.metadata[need]) or 100))
	end
	get_up(source, s, at)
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
