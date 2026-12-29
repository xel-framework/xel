-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Rounds of work. The server knows the job as it was at the start, the step, the points, who stands where and since when.
-- A player's game says one thing only: that the key was pressed. What it is worth is worked out here.

Rounds = { of = {} } -- citizen id -> the round they are in
local record = player -- the platform's player(id): elsewhere `player` is a character
local KEY = "xel_farm" -- metadata: {xp = {job -> n}, last = {job -> when}, due = {amount, account}}
local stocks = {} -- "job/step/point" -> {left, at}: points that give a number of times and come back

---------------------------------------------------------------------------
-- What is kept with a character
---------------------------------------------------------------------------

-- One copy for each character, changed first and sent after: two pays at once never write over one another.
local books = {}
function Rounds.book(player)
	local book = books[player.citizenid]
	if not book then
		local saved = player:getMeta(KEY)
		saved = type(saved) == "table" and saved or {}
		book = {
			xp = type(saved.xp) == "table" and table.clone(saved.xp) or {},
			last = type(saved.last) == "table" and table.clone(saved.last) or {},
			due = type(saved.due) == "table" and saved.due or nil,
		}
		books[player.citizenid] = book
	end
	return book
end

local function meta(book, due)
	return { [KEY] = { xp = table.clone(book.xp), last = table.clone(book.last), due = due or book.due } }
end

-- Their level in a job, from 1. A job without levels keeps nothing from anyone.
function Rounds.level(player, job): number
	if job.levelXp <= 0 then
		return 50
	end
	return math.min(job.levelMax, 1 + (Rounds.book(player).xp[job.id] or 0) // job.levelXp)
end

local function raise(player, job): number
	return if job.levelXp > 0 then 1 + (Rounds.level(player, job) - 1) * job.levelPay / 100 else 1
end

-- Waits. The deposit they left, if one is still owed: back in the same step as the note that says so.
local function give_back(player, book): number
	local due = book.due
	if not due then
		return 0
	end
	book.due = nil
	local ok, why = player:exchange({ money = due.amount, account = due.account, meta = meta(book) }, Say("depositReason"))
	if not ok then
		if why ~= "timeout" then
			book.due = due -- the note is still with the character: tried again when they come back
		end
		print(`{player.citizenid}: deposit of {due.amount} not given back: {why}`)
		return 0
	end
	player:notify(Say("depositBack", { price = XEL.money(due.amount) }), "info", 8000)
	return due.amount
end

---------------------------------------------------------------------------
-- Who and where
---------------------------------------------------------------------------

-- On their feet, with free hands, in the shared world. `driving`: in a vehicle will do.
function Rounds.able(player, driving: boolean?): boolean
	local who = player.source and record(player.source)
	return who ~= nil
		and who.zone == 0
		and (driving or type(who.car) ~= "table")
		and XEL.getPlayer(player.source) == player
		and not player.metadata.isDead
		and not player.metadata.cuffed
end

function Rounds.inCar(player): boolean
	local who = player.source and record(player.source)
	return who ~= nil and type(who.car) == "table"
end

-- Why they can't work at a point of this step as they are, on foot or in a vehicle (the step's `by`), or nil.
function Rounds.unfit(player, step): string?
	local by = step and step.by or "foot"
	if not Rounds.able(player, by ~= "foot") then
		return if Rounds.able(player, true) then "getOut" else "unable"
	elseif by == "vehicle" and not Rounds.inCar(player) then
		return "getIn"
	end
	return nil
end

-- Metres from a point to work there: a little more from a vehicle, which is wider than someone on foot.
function Rounds.reach(player, step): number
	return if step and step.by ~= "foot" and Rounds.inCar(player) then Config.reach + 2 else Config.reach
end

function Rounds.allowed(player, job): boolean
	return job.job == "" or player:hasJob(job.job, job.grade)
end

local function point(spot)
	return { x = spot[1], y = spot[2], z = spot[3] }
end

-- The server can't ask where an object is: the vehicle is where someone sat in it last, or where it appeared.
function Rounds.carNear(round, member): boolean
	local at = member.player:position()
	if not round.object or not round.carAt or not at then
		return false
	end
	return XEL.distance(round.carAt, at) <= Config.vehicleReach
end

local function follow_car(round)
	for _, p in players() do
		if type(p.car) == "table" and p.car.object == round.object and p.pos then
			round.carAt = point({ p.pos.x, p.pos.y, p.pos.z })
			return
		end
	end
end

local function stock_key(round, index: number): string
	return `{round.job.id}/{round.step}/{index}`
end

-- How many times a point still gives, or nil for one that always does.
local function stock_left(round, step, index: number): number?
	if (step.stock or 0) == 0 then
		return nil
	end
	local s = stocks[stock_key(round, index)]
	if not s or now() >= s.at then
		return step.stock
	end
	return s.left
end

local function use_stock(round, step, index: number, by: number)
	local left = stock_left(round, step, index)
	if left then
		-- It comes back so long after the first time it was used, whole.
		local s = stocks[stock_key(round, index)]
		local at = if s and now() < s.at then s.at else now() + step.back * 60
		stocks[stock_key(round, index)] = { left = math.clamp(left - by, 0, step.stock), at = at }
	end
end

---------------------------------------------------------------------------
-- What they see
---------------------------------------------------------------------------

local function each(round, fn)
	for _, cid in table.clone(round.order) do
		local member = round.members[cid]
		if member then
			fn(member)
		end
	end
end

local function tell(round, word: string, values, kind: string?)
	each(round, function(member)
		member.player:notify(Say(word, values), kind, 8000)
	end)
end

local function cargo_text(round): string?
	local out = {}
	for name, n in round.cargo do
		if n > 0 then
			table.insert(out, `{name}: {n}`)
		end
	end
	table.sort(out)
	return #out > 0 and table.concat(out, ", ") or nil
end

-- Whole seconds until this step or this round is late, whichever comes first.
local function seconds_left(round): number?
	local step, least = round.job.steps[round.step], nil
	if step and (step.limit or 0) > 0 then
		least = step.limit - (now() - round.since)
	end
	if round.till then
		least = math.min(least or math.huge, round.till - now())
	end
	return least and math.max(0, math.floor(least)) or nil
end

local function state_of(round)
	local step = round.job.steps[round.step]
	local kind = step and Kinds[step.kind]
	if not kind then
		return false
	end
	local spots = {}
	round.empty = 0
	for i in round.todo do
		if stock_left(round, step, i) == 0 then
			round.empty += 1
		else
			local s = round.spots[i]
			-- false: a place of the map stands there and has its mark already (the start, a bank): not a second one.
			table.insert(spots, { s[1], s[2], s[3], s.label or false, if s.marked or Jobs.marked(round.job, s) then false else nil })
		end
	end
	return {
		title = round.test and `{round.job.label} ({Say("test")})` or round.job.label,
		text = StepName(step),
		note = cargo_text(round),
		done = round.left and round.total - round.left or nil,
		count = round.left and round.total or nil,
		seconds = seconds_left(round),
		prompt = not kind.auto and PromptOf(step) or nil,
		reach = kind.auto and step.radius or Config.reach,
		carReach = not kind.auto and step.by ~= "foot" and Config.reach + 2 or nil, -- from a vehicle
		spots = spots,
		mark = Jobs.markOf(round.job, step),
		car = round.object,
		carLabel = round.object and (round.job.carLabel ~= "" and round.job.carLabel or Say("car")) or nil,
	}
end

local function show(round)
	if round.over or not round.started then
		return
	end
	local state = state_of(round)
	each(round, function(member)
		if member.player.source then
			net.emit(member.player.source, "xel_farm:state", state)
		end
	end)
end

---------------------------------------------------------------------------
-- The end of a round
---------------------------------------------------------------------------

-- Over, however it went: from the first line on nothing more can be done in it. `lost`: the deposit stays.
local function finish(round, word: string, values, kind: string?, lost: boolean?)
	if round.over then
		return
	end
	round.over = true
	each(round, function(member)
		local player = member.player
		Rounds.of[member.cid] = nil
		if player.source then
			net.emit(player.source, "xel_farm:state", false)
			player:notify(Say(word, values), kind, 8000)
			if member.earned > 0 then
				player:notify(Say("earned", { price = XEL.money(member.earned) }), "success", 8000)
			end
		end
		if round.test then
			return
		end
		local book = Rounds.book(player)
		XEL.thread(function()
			local keep = round.worked == true
			if keep then
				book.last[round.job.id] = os.time()
			end
			if member.cid == round.leader and book.due then
				if not lost then
					give_back(player, book)
					return
				end
				book.due, keep = nil, true
			end
			if keep then
				player:setMeta(KEY, meta(book)[KEY])
			end
		end)
	end)
	local object = round.object
	if object then
		set_timeout(Config.carStays * 1000, function() -- a moment to get out
			remove_object(object)
		end)
	end
end

-- A crew that never left.
function Rounds.dissolve(round)
	finish(round, "crewOver", nil, "warning")
end

-- One leaves. A round belongs to whoever started it: theirs are the vehicle and its deposit, which comes back with the
-- vehicle taken away by the server, as at any end but a wreck. `word`: why, when it isn't their choice.
function Rounds.leave(player, word: string?)
	local round = Rounds.of[player.citizenid]
	if not round then
		return
	elseif round.leader == player.citizenid then
		if word and player.source then
			player:notify(Say(word, { job = round.job.label }), "warning", 8000)
		end
		return finish(round, "stoppedBy", { name = player.fullname })
	end
	Rounds.of[player.citizenid] = nil
	round.members[player.citizenid] = nil
	local at = table.find(round.order, player.citizenid)
	if at then
		table.remove(round.order, at)
	end
	if player.source then
		net.emit(player.source, "xel_farm:state", false)
		player:notify(Say(word or "youLeft", { job = round.job.label }))
	end
	round.carShown = nil -- the others' maps are told again; theirs is cleared with the state
	tell(round, "leftCrew", { name = player.fullname }, "warning")
	show(round)
	Desk.crewChanged(round)
end

-- A job was changed, switched off or deleted.
function Rounds.changed(id: string)
	for _, round in table.clone(Rounds.of) do
		if round.job.id == id then
			finish(round, "jobChanged", { job = round.job.label }, "warning")
		end
	end
	for key in table.clone(stocks) do
		if key:sub(1, #id + 1) == id .. "/" then
			stocks[key] = nil
		end
	end
end

---------------------------------------------------------------------------
-- From step to step
---------------------------------------------------------------------------

local function shuffled(n: number)
	local list = {}
	for i = 1, n do
		list[i] = i
	end
	for i = n, 2, -1 do
		local j = math.random(1, i)
		list[i], list[j] = list[j], list[i]
	end
	return list
end

-- Whether anyone of the crew still has something to do at this step.
local function pending(round, step): boolean
	local kind, any = Kinds[step.kind], false
	if not kind.pending then
		return true
	end
	each(round, function(member)
		any = any or kind.pending(round, member, step) == true
	end)
	return any
end

local function open_step(round, step)
	local kind = Kinds[step.kind]
	local spots = table.clone(step.spots)
	if step.map then
		for _, s in round.mapSpots do
			table.insert(spots, s)
		end
	end
	if #spots == 0 then
		spots = { round.start } -- a step without a point is done where one starts
	end
	local n = #spots
	round.stamp += 1
	round.spots, round.todo, round.busy, round.doing, round.since = spots, {}, {}, 0, now()
	local count = step.count
	if count == 0 and not kind.open then
		count = n
	elseif step.pick == "random" and not kind.open then
		count = math.min(count, n)
	end
	round.total = count
	round.left = if count > 0 then count else nil
	if step.pick == "order" then
		round.todo[1] = true
	elseif step.pick == "random" and not kind.open then
		local order = shuffled(n)
		for i = 1, count do
			round.todo[order[i]] = true
		end
	else
		for i = 1, n do
			round.todo[i] = true
		end
	end
end

local function pay_bonus(round)
	local job = round.job
	local share = round.test and 0 or math.floor(math.min(job.bonus, Config.maxPay) / #round.order)
	if share <= 0 then
		return
	end
	each(round, function(member)
		member.earned += share
		XEL.thread(function()
			local ok, why = member.player:addMoney(job.account, share, Say("payReason", { job = job.label }))
			if not ok then
				print(`owed: {share} to {member.cid} for a round of {job.id}: {why}`)
			end
		end)
	end)
	tell(round, "bonus", { price = XEL.money(share) }, "success")
end

-- For other resources: docs/addons/xel_farm.md#for-scripts.
local function announce(round)
	local members = {}
	each(round, function(member)
		table.insert(members, { source = member.player.source, citizenid = member.cid, earned = member.earned })
	end)
	emit("xel_farm:finished", { job = round.job.id, label = round.job.label, round = round.loop, members = members, test = round.test })
end

-- The next step this crew can do. At the end of the list: another round, or home.
local function advance(round)
	while not round.over do
		round.step += 1
		local step = round.job.steps[round.step]
		if not step then
			if not round.acts then
				return finish(round, "nothingLeft", nil, "warning") -- nothing at all was done: it would go round for ever
			end
			pay_bonus(round)
			announce(round)
			if round.job.loops > 0 and round.loop >= round.job.loops then
				return finish(round, "allDone", nil, "success")
			end
			round.loop += 1
			round.step, round.acts, round.cargo = 0, nil, {}
			round.till = round.job.minutes > 0 and now() + round.job.minutes * 60 or nil
			tell(round, "again", { n = round.loop }, "success")
		elseif Kinds[step.kind] and step.level <= round.level then
			open_step(round, step)
			if pending(round, step) then
				return show(round)
			end
			tell(round, "skipped", { step = StepName(step) }, "info") -- or they would wonder where it went
		end
	end
end

-- One more done at point `index`; `over`: the step says it is finished.
local function count_one(round, step, index: number, over: boolean?)
	local kind = Kinds[step.kind]
	if round.left then
		round.left -= 1
	end
	if step.pick == "order" then
		round.todo = { [index % #round.spots + 1] = true }
	elseif step.pick == "random" and not kind.open then
		round.todo[index] = nil
	end
	round.acts, round.worked, round.since = true, true, now()
	if over or round.left == 0 or next(round.todo) == nil or not pending(round, step) then
		return advance(round)
	end
	show(round)
end

---------------------------------------------------------------------------
-- One action
---------------------------------------------------------------------------

-- Waits. The tool with the least left, used once more: what goes out, what comes back, and whether it broke.
local function worn_tool(player, step): (any, any, boolean)
	local best = nil
	for _, item in player:getItems() or {} do
		if item.name == step.tool then
			local left = tonumber(item.metadata and item.metadata.left) or 100
			if not best or left < best.left then
				best = { slot = item.slot, inBag = item.inBag, left = left, metadata = item.metadata or {} }
			end
		end
	end
	if not best then
		return nil, nil, false
	end
	local take = { name = step.tool, count = 1, slot = best.slot, inBag = best.inBag }
	local after = best.left - step.wear
	if after <= 0.001 then
		return take, nil, true
	end
	local metadata = table.clone(best.metadata)
	metadata.left = math.floor(after * 100 + 0.5) / 100
	return take, { name = step.tool, count = 1, metadata = metadata, inBag = best.inBag }, false
end

local function learn(book, job, xp: number): boolean
	if xp <= 0 or job.levelXp <= 0 then
		return false
	end
	book.xp[job.id] = math.min((book.xp[job.id] or 0) + xp, job.levelXp * job.levelMax)
	return true
end

local function add_cargo(round, change, sign: number)
	for name, n in change or {} do
		round.cargo[name] = math.max(0, (round.cargo[name] or 0) + n * sign)
	end
end

-- Waits. The others of the crew get their part, each in a step of their own.
local function share_out(round, member, share: number, xp: number)
	local job = round.job
	each(round, function(other)
		if other == member then
			return
		end
		local book = Rounds.book(other.player)
		local learned = learn(book, job, xp)
		if share <= 0 and not learned then
			return
		end
		other.earned += share
		XEL.thread(function()
			local ok, why = other.player:exchange({ account = job.account, money = share, meta = learned and meta(book) or nil }, Say("payReason", { job = job.label }))
			if not ok then
				print(`owed: {share} to {other.cid} for {job.id}: {why}`)
			end
		end)
	end)
end

-- Waits. Gives what an action brings, all or nothing. False: nothing has changed, and they are told.
local function settle(round, member, step, index: number, got): boolean
	local player, job = member.player, round.job
	local spot = round.spots[index]
	-- Nobody gets there that fast. It counts, or they would stand there for ever, but it brings nothing. What is sold was
	-- in their pockets already: that has nothing to do with the way here.
	local void = member.jumped and not got.sale
	member.jumped = false
	local total
	if round.test or void then
		total = 0
	elseif got.sale then
		total = math.floor(got.sale * raise(player, job))
	else
		local base = step.pay * (got.times or 1) + step.perKm * XEL.distance(round.from, point(spot)) / 1000
		total = math.min(Config.maxPay, math.floor(base * (got.part or 1) * raise(player, job) + (got.tip or 0)))
	end
	local share = math.floor(total / #round.order)
	local mine = total - share * (#round.order - 1)

	-- What several could take at once is taken before anything waits.
	add_cargo(round, got.cargo, 1)
	use_stock(round, step, index, 1)

	local deal = { account = job.account, money = mine, take = {}, give = {} }
	if not void then
		deal.take, deal.give = table.clone(got.take or {}), table.clone(got.give or {})
	end
	local broken = false
	if (step.wear or 0) > 0 and step.tool ~= "" then
		local take, give
		take, give, broken = worn_tool(player, step)
		if take then
			table.insert(deal.take, 1, take)
			if give then
				table.insert(deal.give, give)
			end
		end
	end
	local company = XEL.shared.jobs[job.company]
	local part = math.floor(total * job.percent / 100)
	if company and company.society and part > 0 then
		deal.society = { name = job.company, amount = part } -- on top: nothing is taken from them
	end
	local before, book = Rounds.level(player, job), Rounds.book(player)
	local xp = if round.test or void then 0 else step.xp
	local known = book.xp[job.id] or 0
	if learn(book, job, xp) then
		deal.meta = meta(book)
	end
	local ok, why = true, nil
	if mine > 0 or #deal.take + #deal.give > 0 or deal.meta then
		ok, why = player:exchange(deal, Say("payReason", { job = job.label }))
	end
	if not ok and why ~= "timeout" then
		add_cargo(round, got.cargo, -1)
		use_stock(round, step, index, -1)
		if deal.meta then
			book.xp[job.id] = math.max(0, (book.xp[job.id] or 0) - (math.min(known + xp, job.levelXp * job.levelMax) - known))
		end
		member.jumped = void
		player:notify(Why(why), "error")
		return false
	elseif not ok then
		print(`{member.cid}, {job.id}: no answer about {mine} and what goes with it`) -- it may have arrived: never a second time
	end
	member.earned += mine
	share_out(round, member, share, xp)
	round.from = point(spot)

	local words = {}
	if void then
		table.insert(words, Say("tooFast"))
	elseif got.said then
		table.insert(words, Say(got.said[1], got.said[2]))
	end
	if mine > 0 then
		table.insert(words, Say("youGet", { price = XEL.money(mine) }))
	end
	if #words > 0 then
		player:notify(table.concat(words, " "), void and "warning" or "success")
	end
	if broken then
		player:notify(Say("toolBroke", { item = ItemLabel(step.tool) }), "warning")
	end
	local after = Rounds.level(player, job)
	if after > before then
		player:notify(Say("levelUp", { level = after, job = job.label }), "success", 8000)
	end
	return true
end

local function gesture(player, step, ms: number?)
	if not player.source or Rounds.inCar(player) then -- no gesture at the wheel
		return
	end
	local name = step.gesture or ""
	if not ms or name == "" then
		return net.emit(player.source, "xel_farm:gesture", false)
	end
	local own = Gestures[name]
	local dict, clip = name:match("^(.+):(.+)$")
	if own then
		dict, clip = own[1], own[2]
	elseif not dict then
		if type(call) == "function" then
			call("xel_core", "gesture", player.source, name)
		end
		return
	end
	dict = dict:gsub("{sex}", player.sex == "f" and "female" or "male")
	net.emit(player.source, "xel_farm:gesture", dict, clip, ms, step.prop ~= "" and step.prop or nil)
end

-- Waits for their choice. What they carry that this step buys.
local function sell(round, member, step, index: number, still): boolean
	local player = member.player
	local offers = Kinds.offers(round, member, step)
	local shown, items = { ["*"] = 0 }, {}
	for _, o in offers do
		shown[o.name] = o.worth
		shown["*"] += o.worth
		table.insert(items, { label = `{o.count} x {ItemLabel(o.name)}`, right = XEL.money(o.worth), icon = "cash", value = o.name })
	end
	if #offers > 0 then -- even for one: the same line to look for every time
		table.insert(items, 1, { label = Say("sellAll"), right = XEL.money(shown["*"]), icon = "cash", value = "*" })
	end
	local choice = player:menu({ title = StepName(step), subtitle = Say("sellHelp"), items = items, game = true, near = point(round.spots[index]), reach = Config.reach + 2 })
	if not choice or not still() then
		return false
	end
	-- The menu may have been open for minutes: counted again, at today's price.
	local today, sum, take = {}, 0, {}
	for _, o in Kinds.offers(round, member, step) do
		if choice == "*" or choice == o.name then
			table.insert(today, o)
			table.insert(take, { name = o.name, count = o.count })
			sum += o.worth
		end
	end
	if #today == 0 then
		return false
	elseif sum < shown[choice] then
		player:notify(Say("priceFell"), "warning")
		return false
	end
	Kinds.noteSale(round, today, 1) -- before the money moves: the next seller sees it
	if not settle(round, member, step, index, { sale = sum, take = take }) then
		Kinds.noteSale(round, today, -1)
		return false
	end
	return true
end

-- The open point they stand at, the nearest one.
local function spot_at(round, at, reach: number): number?
	local index, least = nil, reach
	for i in round.todo do
		local d = XEL.distance(at, point(round.spots[i]))
		if d <= least then
			index, least = i, d
		end
	end
	return index
end

-- Why they can't do it now, as a word and its values. May wait.
local function refusal(round, member, step, kind, index: number): (string?, any)
	local unfit = Rounds.unfit(member.player, step)
	if unfit then
		return unfit
	elseif stock_left(round, step, index) == 0 then
		return "empty"
	elseif (step.tool or "") ~= "" and not member.player:hasItem(step.tool) then
		return "needTool", { item = ItemLabel(step.tool) }
	elseif kind.ready then
		return kind.ready(round, member, step, round.spots[index])
	end
	return nil
end

local function perform(round, member)
	local player = member.player
	local step, stamp = round.job.steps[round.step], round.stamp
	local kind = step and Kinds[step.kind]
	local at = player:position()
	local index = kind and not kind.auto and at and spot_at(round, at, Rounds.reach(player, step) + 1)
	if not index then
		return
	end
	local no, values = refusal(round, member, step, kind, index)
	if round.over or round.stamp ~= stamp then
		return -- asking may have waited
	elseif not no and ((not kind.open and step.pick ~= "free" and round.busy[index]) or (round.left and round.left - round.doing <= 0)) then
		no = "othersOnIt"
	end
	if no then
		return player:notify(Say(no, values), "warning")
	end
	local spot = round.spots[index]
	local function still(): boolean
		return not round.over
			and round.stamp == stamp
			and round.members[member.cid] == member
			and round.todo[index] == true
			and Rounds.unfit(player, step) == nil
			and XEL.distance(player:position(), point(spot)) <= Rounds.reach(player, step) + 1
	end
	round.doing += 1
	round.busy[index] = true
	local done, over = false, nil
	local ok, problem = pcall(function()
		if kind.menu then
			done = sell(round, member, step, index, still)
			return
		end
		gesture(player, step, step.seconds * 1000)
		local full = player:progress({ label = StepName(step), ms = step.seconds * 1000, stop = function()
			return not still()
		end })
		gesture(player, step)
		if round.over or round.stamp ~= stamp or not player.source then
			return
		elseif not still() then
			return player:notify(Say("walkedAway"), "warning")
		elseif not full then
			return player:notify(Say("stopped"))
		end
		-- The bar took a while: the tool may have gone to someone, the cargo too.
		local word, more = refusal(round, member, step, kind, index)
		if word then
			return player:notify(Say(word, more), "warning")
		elseif not still() then
			return
		end
		member.level = Rounds.level(player, round.job)
		local got, why = kind.act(round, member, step, spot)
		if not got then
			return player:notify(why or Say("failed"), "warning")
		end
		over = got.done
		done = settle(round, member, step, index, got)
	end)
	-- The step may have ended for another reason while the money was on its way.
	if round.stamp == stamp and not round.over then
		round.doing -= 1
		round.busy[index] = nil
		if ok and done then
			count_one(round, step, index, over)
		end
	end
	if not ok then
		error(problem, 0)
	end
end

net.on("xel_farm:use", function(source)
	local player = XEL.getPlayer(source)
	local round = player and Rounds.of[player.citizenid]
	local member = round and round.started and round.members[player.citizenid]
	if not member or member.busy or not XEL.cooldown(source, "use", 0.4) then
		return
	end
	member.busy = true
	XEL.thread(function()
		local ok, problem = pcall(perform, round, member)
		member.busy = false -- also when something broke, or they could never work again
		if not ok then
			error(problem, 0)
		end
	end)
end)

---------------------------------------------------------------------------
-- Twice a second: who got where, and how
---------------------------------------------------------------------------

-- Further than any vehicle goes since the last look. 5 seconds at most: standing still doesn't save up for a jump.
local function watch_way(member, at)
	local last, t = member.at, now()
	local d = last and XEL.distance(last.pos, at) or 0
	if last and d < 0.5 then
		return
	elseif d > Config.maxSpeed * math.min(t - (last and last.t or t), 5) + 20 then
		member.jumped = true
	end
	member.at = { pos = at, t = t }
end

-- A step where being there is enough.
local function arrive(round, member, step, index: number)
	local stamp = round.stamp
	member.busy, round.busy[index] = true, true
	XEL.thread(function()
		local ok, done = pcall(settle, round, member, step, index, {})
		member.busy = false
		if round.stamp == stamp and not round.over then
			round.busy[index] = nil
			if ok and done then
				count_one(round, step, index)
			end
		end
		if not ok then
			error(done, 0)
		end
	end)
end

local function look(round)
	if round.till and now() >= round.till then
		return finish(round, "late", nil, "warning")
	end
	if round.object and type(car_model) == "function" and not car_model(round.object) then
		round.gone = (round.gone or 0) + 1
		if round.gone >= 3 then
			-- A wreck costs the deposit. A vehicle in good order that isn't there any more was taken away by someone else.
			return finish(round, "carGone", nil, "error", round.health < 0.3)
		end
	end
	if round.object then
		follow_car(round)
	end
	local step, stamp = round.job.steps[round.step], round.stamp
	local kind = step and Kinds[step.kind]
	each(round, function(member)
		local who = member.player.source and record(member.player.source)
		if not who or not who.pos then
			return
		end
		watch_way(member, who.pos)
		if kind and kind.auto and not member.busy and not round.over and round.stamp == stamp and not Rounds.unfit(member.player, step) then
			local index = spot_at(round, who.pos, step.radius)
			if index and not round.busy[index] then
				arrive(round, member, step, index)
			end
		end
	end)
	-- A point that is full again shows again.
	if not round.over and round.stamp == stamp and (round.empty or 0) > 0 then
		local empty = 0
		for i in round.todo do
			empty += stock_left(round, step, i) == 0 and 1 or 0
		end
		if empty ~= round.empty then
			show(round)
		end
	end
end

set_interval(500, function()
	local seen = {}
	for _, round in table.clone(Rounds.of) do
		if not seen[round] and round.from then
			seen[round] = true
			look(round)
		end
	end
end)

-- The work vehicle on the map of its crew, and of nobody else: where the platform says it is, else where one of them sat
-- in it last. Gone from the map once it is gone from the world.
local function car_on_maps()
	local where, can = {}, type(objects) == "function"
	if can then
		local ok, list = pcall(objects)
		for _, o in ok and type(list) == "table" and list or {} do
			where[o.id] = o.pos
		end
	end
	local seen = {}
	for _, round in table.clone(Rounds.of) do
		if not seen[round] and round.object and not round.over then
			seen[round] = true
			local at = where[round.object] or (not can and round.carAt) or nil
			local key = at and `{math.round(at.x / 3)},{math.round(at.y / 3)}` or "gone"
			if key ~= round.carShown then
				round.carShown = key
				each(round, function(member)
					if member.player.source then
						net.emit(member.player.source, "xel_farm:carAt", at and { x = at.x, y = at.y, z = at.z } or false)
					end
				end)
			end
		end
	end
end
Rounds.carOnMaps = car_on_maps
set_interval(2000, car_on_maps)

-- The body of the work vehicle, from the game of someone in it. It only ever goes down, and only costs: a lie brings no
-- more than an honest drive would.
net.on("xel_farm:car", function(source, body)
	local player = XEL.getPlayer(source)
	local round = player and Rounds.of[player.citizenid]
	local who = record(source)
	if round and who and type(who.car) == "table" and who.car.object == round.object and type(body) == "number" and body >= 0 and body <= 1 then
		round.health = math.min(round.health, body)
	end
end)

---------------------------------------------------------------------------
-- The start of a round
---------------------------------------------------------------------------

function Rounds.join(player, round): boolean
	if round.over or round.started or Rounds.of[player.citizenid] or #round.order >= math.max(1, round.job.crew) then
		return false
	end
	local cid = player.citizenid
	Rounds.of[cid] = round
	round.members[cid] = { cid = cid, player = player, earned = 0, level = 1, jumped = false }
	table.insert(round.order, cid)
	return true
end

-- A crew of one, or the beginning of a larger one. Nobody works yet. Nil: they are busy with another.
function Rounds.gather(player, job, test: boolean?)
	local round = {
		job = job, test = test == true, leader = player.citizenid, name = player.fullname, members = {}, order = {},
		step = 0, loop = 1, stamp = 0, todo = {}, spots = {}, busy = {}, doing = 0, cargo = {}, health = 1,
		mapSpots = {}, since = now(), level = 1,
	}
	return Rounds.join(player, round) and round or nil
end

-- Seconds before they may start this job again.
function Rounds.wait(player, job): number
	local last = Rounds.book(player).last[job.id]
	return math.max(0, (tonumber(last) or 0) + job.cooldown * 60 - os.time())
end

-- Waits. The deposit leaves in the same step as the note that it is owed. The note counts for us only once the core has
-- said yes: someone who leaves meanwhile must not be given back what was never taken.
local function take_deposit(player, book, job): (boolean, string?)
	local why
	for _, account in { "cash", "bank" } do
		local due, ok = { amount = job.deposit, account = account }, nil
		ok, why = player:exchange({ money = -job.deposit, account = account, meta = meta(book, due) }, Say("depositReason"))
		if ok then
			book.due = due
			return true
		elseif why ~= "not_enough_money" then
			break
		end
	end
	return false, why
end

-- Somebody stands there or sits in something there, or a vehicle is there: the game would make ours inside it, and
-- the two would push each other away or apart. As xel_garage looks at its spots, with the vehicles too.
function Rounds.spotTaken(at): boolean
	for _, p in players() do
		if p.pos and XEL.distance(p.pos, at) < Config.spotRoom then
			return true
		end
	end
	if type(objects) == "function" then
		local ok, list = pcall(objects)
		for _, o in ok and type(list) == "table" and list or {} do
			if o.kind == "vehicle" and type(o.pos) == "table" and (o.zone or 0) == 0 and XEL.distance(o.pos, at) < Config.spotRoom then
				return true
			end
		end
	end
	return false
end

-- The job's spots for its vehicle that are free now, in a random order. Nil: it has none, the vehicle comes beside them.
local function free_spots(job)
	if #job.garage == 0 then
		return nil
	end
	local free = {}
	for _, i in shuffled(#job.garage) do
		if not Rounds.spotTaken(point(job.garage[i])) then
			table.insert(free, job.garage[i])
		end
	end
	return free
end

-- Waits. The vehicle, against its deposit. A word when there is none, and its values: then nothing was taken, and they
-- may try again.
local function bring_car(round, leader): (string?, any)
	local job = round.job
	local free = free_spots(job)
	if free and #free == 0 then
		return "spotsTaken" -- before the deposit: nothing to give back
	end
	local book = nil
	if job.deposit > 0 and not round.test then
		book = Rounds.book(leader)
		local ok, why = take_deposit(leader, book, job)
		if not ok then
			return "noDeposit", { why = Why(why) }
		elseif round.over then
			give_back(leader, book) -- they left, or the job changed, while it was taken
			return "noCar"
		end
	end
	-- One spot after the other: the platform says no to one too far from them.
	for _, spot in free or { false } do
		round.object = leader.source and spawn_car(leader.source, job.car, {
			handoff = true,
			at = spot and { spot[1], spot[2], spot[3] } or nil,
			heading = spot and (spot[4] or 0) or nil,
		}) or nil
		if round.object then
			local at = spot and point(spot) or leader:position()
			round.carAt = at and { x = at.x, y = at.y, z = at.z } or nil
			return nil
		end
	end
	if book then
		give_back(leader, book)
	end
	return "noCar"
end

-- Waits. Off they go; or they are told why not. A crew that waits (`keep`) stays together to try again, and false comes
-- back; else it is dissolved.
function Rounds.begin(round, keep: boolean?): boolean?
	local job, leader = round.job, round.members[round.leader].player
	local at = leader:position()
	if round.started or round.over or not at then
		return
	end
	round.started = true
	round.start = job.start[1] or { at.x, at.y, at.z }
	if job.car ~= "" then
		local word, values = bring_car(round, leader)
		if word and keep and not round.over then
			round.started = false
			tell(round, word, values, "error")
			return false
		elseif word then
			return finish(round, word, values, "error")
		end
	end
	for _, step in job.steps do
		if step.map then
			for _, p in XEL.getPlaces() or {} do
				if table.find(Config.mapTypes, p.type) and not p.data.job and not p.data.gang and XEL.distance(p, point(round.start)) > 60 then
					table.insert(round.mapSpots, { p.x, p.y, p.z, label = p.label, marked = true })
				end
			end
			break
		end
	end
	if round.over then
		return
	end
	round.level = Rounds.level(leader, job)
	round.from = point(round.start)
	round.till = job.minutes > 0 and now() + job.minutes * 60 or nil
	each(round, function(member)
		local look_ = job.outfit[member.player.sex == "f" and "f" or "m"]
		if member.player.source and look_ then
			net.emit(member.player.source, "xel_farm:outfit", look_)
		end
		member.player:notify(Say(round.test and "testStarted" or "started", { job = job.label }), "success", 8000)
	end)
	advance(round)
end

-- For other resources: what someone is doing.
function Rounds.about(citizenid: any)
	local round = type(citizenid) == "string" and Rounds.of[citizenid]
	if not round or not round.from then
		return nil
	end
	local step = round.job.steps[round.step]
	return { job = round.job.id, label = round.job.label, step = round.step, kind = step and step.kind, round = round.loop, crew = #round.order, leader = round.leader, test = round.test }
end

---------------------------------------------------------------------------
-- Coming and going
---------------------------------------------------------------------------

XEL.on("playerLoaded", function(player)
	local round = Rounds.of[player.citizenid]
	if round then
		round.members[player.citizenid].player = player -- the core restarted under us: the round goes on
		return show(round)
	end
	books[player.citizenid] = nil
	give_back(player, Rounds.book(player)) -- left in the middle of a round, or the server went down
end)

-- A job only for some: who is no longer of it, or goes off duty, is out of its round.
XEL.on("jobChanged", function(player, new)
	local round = Rounds.of[player.citizenid]
	if round and round.job.job ~= "" and not round.test and (not Rounds.allowed(player, round.job) or (type(new) == "table" and new.onDuty == false)) then
		Rounds.leave(player, "notYourJob")
	end
end)

XEL.on("playerUnloaded", function(player)
	Rounds.leave(player)
	books[player.citizenid] = nil
end)

-- Their game has the script now, and may have missed the state.
net.on("xel_farm:hello", function(source)
	local player = XEL.getPlayer(source)
	local round = player and Rounds.of[player.citizenid]
	if round and XEL.cooldown(source, "hello", 1) then
		show(round)
	end
end)

-- The deposits are noted with the characters: they come back when this resource starts again.
on("resource_stopping", function()
	for _, round in Rounds.of do
		if round.object then
			remove_object(round.object)
		end
	end
end)

set_interval(600000, function()
	Kinds.forgetSales()
	for key, s in table.clone(stocks) do
		if now() >= s.at then
			stocks[key] = nil
		end
	end
end)
