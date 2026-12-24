-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Where a job begins: what it is, who comes along, and off. And /work, which shows a round and ends it.

-- Staff make and move these places with /farm. Their name is the job's id.
XEL.registerPlaceType("farm", {
	label = function() return Say("place") end,
	prompt = function() return Say("placePrompt") end,
	icon = "blip_ambient_toolbox",
	radius = 2,
	group = "farm",
	need = true,
}, function(player, place)
	Desk.open(player, place)
end)

Desk = {}

local function here(player, place): boolean
	if not Rounds.able(player) then
		player:notify(Say(Rounds.able(player, true) and "getOut" or "unable"), "error")
		return false
	elseif not player:isNear(place, 6) then
		player:notify(Say("walkedAway"), "warning")
		return false
	end
	return true
end

-- About what a round brings to one person at level 1. Nil: it can't be told, it depends on what they sell.
local function estimate(job): number?
	local sum, sales = job.bonus, false
	for _, step in job.steps do
		sales = sales or step.kind == "sell"
		local times = step.count > 0 and step.count or math.max(1, #step.spots)
		sum += (step.pay or 0) * times * (step.kind == "deliver" and step.per or 1)
	end
	return not sales and sum > 0 and sum or nil
end

-- What stands between them and a round of it, as a word and its values.
local function refusal(player, job): (string?, any)
	local wait = Rounds.wait(player, job)
	if not Rounds.allowed(player, job) then
		return "notForYou"
	elseif Rounds.of[player.citizenid] then
		return "busyElsewhere"
	elseif wait > 0 then
		return "waitMore", { minutes = math.ceil(wait / 60) }
	end
	return nil
end

---------------------------------------------------------------------------
-- A crew
---------------------------------------------------------------------------

-- Who has the menu of a job's place open: citizen id -> {job, player, place, stale}. A crew that forms, grows or goes
-- shows it to them again: their menu was made before, and would never have the line to join it.
local viewing = {}

local function show_again(id: string)
	for cid, view in table.clone(viewing) do
		-- A menu left open long ago may be under another one now: not brought up over it.
		if view.job == id and not view.stale and now() - view.at < 120 then
			view.stale = true
			viewing[cid] = nil
			XEL.thread(Desk.open, view.player, view.place, true)
		end
	end
end

-- The key of places, as players see it on their prompt.
local function key_name(): string
	local keys = XEL.shared.config.keys
	return (type(keys) == "table" and type(keys.interact) == "string" and keys.interact ~= "" and keys.interact or "e"):upper()
end

local function clock(seconds: number): string
	seconds = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

local function names_of(round): string
	local names = {}
	for i, cid in round.order do
		names[i] = round.members[cid].player.fullname
	end
	return table.concat(names, ", ")
end

-- The list is shown again each time someone joins: the menu before it then answers nil, and says nothing.
local function lobby(round, place)
	round.view = (round.view or 0) + 1
	local view, leader, job = round.view, round.members[round.leader].player, round.job
	local left = math.max(1, (round.waitTill or now()) - now())
	local items = { {
		label = Say("crewGo"),
		right = Say("crewSize", { count = #round.order, most = job.crew }),
		description = #round.order < 2 and Say("crewGoAlone") or nil,
		icon = "check",
		value = "go",
	} }
	for _, cid in round.order do
		table.insert(items, { label = round.members[cid].player.fullname, icon = "person", disabled = true })
	end
	local choice = leader:menu({
		title = Say("crewTitle", { job = job.label }),
		subtitle = Say("crewHelp", { key = key_name(), job = job.label, name = round.name, time = clock(left) }),
		items = items,
		near = place,
		back = false,
		timeout = left,
	})
	if round.view ~= view or round.over or round.started then
		return
	elseif choice == "go" and here(leader, place) then
		Rounds.begin(round, true)
		if not round.started and not round.over then
			return lobby(round, place) -- they were told why, and may try again
		end
		return show_again(job.id)
	end
	Rounds.dissolve(round)
	show_again(job.id)
end

-- Someone left a crew that waits: the others see who is still in it.
function Desk.crewChanged(round)
	if round.place and not round.started and not round.over then
		XEL.thread(lobby, round, round.place)
		show_again(round.job.id)
	end
end

local function start_crew(player, place, job)
	local round = Rounds.gather(player, job)
	if not round then
		return
	end
	round.waitTill, round.place = now() + Config.crewWait, place
	-- Only those who could join: the others would come for nothing.
	for _, other in XEL.nearbyPlayers(player.source, Config.crewCall) do
		if not Rounds.of[other.citizenid] and Rounds.allowed(other, job) and Rounds.wait(other, job) == 0 then
			other:notify(Say("crewCall", { name = player.fullname, job = job.label, key = key_name(), time = clock(Config.crewWait) }), "info", 15000)
		end
	end
	show_again(job.id)
	lobby(round, place)
end

local function join_crew(player, place, round)
	if not Rounds.join(player, round) then
		return player:notify(Say("crewGone"), "warning")
	end
	round.waitTill = now() + Config.crewWait -- as long again, for the next one
	player:notify(Say("crewIn", { name = round.name, job = round.job.label }), "success", 10000)
	for _, cid in round.order do
		local member = round.members[cid].player
		if member ~= player then
			member:notify(Say("crewJoined", { name = player.fullname, count = #round.order, most = round.job.crew }), "success")
		end
	end
	show_again(round.job.id)
	XEL.thread(lobby, round, place)
end

local function waiting_crews(job)
	local out, seen = {}, {}
	for _, round in Rounds.of do
		if not seen[round] and round.job.id == job.id and not round.started and not round.over and not round.test then
			seen[round] = true
			table.insert(out, round)
		end
	end
	table.sort(out, function(a, b)
		return a.name < b.name
	end)
	return out
end

---------------------------------------------------------------------------
-- The menu
---------------------------------------------------------------------------

local function rows(player, job)
	local items = {}
	-- Those who were called come for this line: first.
	for _, round in job.crew > 1 and waiting_crews(job) or {} do
		local full = #round.order >= job.crew
		table.insert(items, {
			label = Say("joinCrew", { name = round.name }),
			right = Say("crewSize", { count = #round.order, most = job.crew }),
			description = full and Say("crewFull") or Say("joinCrewHelp", { names = names_of(round), time = clock((round.waitTill or now()) - now()) }),
			icon = "people",
			disabled = full,
			value = round,
		})
	end
	local pays, level = estimate(job), Rounds.level(player, job)
	-- The game's list has the rows alone: what one pays, may earn and has learnt goes with the first of them.
	local terms = {}
	if job.car ~= "" and job.deposit > 0 then
		table.insert(terms, Say("startTerm", { price = XEL.money(job.deposit) }))
	end
	if pays then
		table.insert(terms, `{Say("pays")} {Say("paysAbout", { price = XEL.money(pays) })}`)
	end
	if job.levelXp > 0 then
		table.insert(terms, `{Say("level")} {Say("levelOf", { level = level, most = job.levelMax })}`)
	end
	table.insert(items, {
		label = Say("start"),
		short = if #terms > 0 then `{Say("start")} ({table.concat(terms, ", ")})` else nil,
		description = job.car ~= "" and job.deposit > 0 and Say("startHelp", { price = XEL.money(job.deposit) }) or nil,
		icon = "check",
		value = "start",
	})
	if job.crew > 1 then
		table.insert(items, { label = Say("startCrew"), description = Say("startCrewHelp", { count = job.crew }), icon = "people", value = "crew" })
	end
	for i, line in job.shop do
		table.insert(items, { label = Say("buy", { item = ItemLabel(line.name) }), right = XEL.money(line.price), icon = line.name:find("pick") and "pick" or "shop", value = i })
	end
	table.insert(items, { label = Say("pays"), right = pays and Say("paysAbout", { price = XEL.money(pays) }) or Say("paysSales"), icon = "cash", disabled = true })
	if job.levelXp > 0 then
		local xp = Rounds.book(player).xp[job.id] or 0
		table.insert(items, {
			label = Say("level"),
			right = Say("levelOf", { level = level, most = job.levelMax }),
			description = level >= job.levelMax and Say("levelTop") or Say("levelHelp", { xp = level * job.levelXp - xp, percent = job.levelPay }),
			icon = "star",
			disabled = true,
		})
	end
	return items
end

local function purchase(player, job, line)
	for _, account in { "cash", "bank" } do
		local paid, why = player:buy({ { name = line.name, count = 1, price = line.price } }, account, job.label)
		if paid then
			return player:notify(Say("bought", { item = ItemLabel(line.name), price = XEL.money(line.price) }), "success")
		elseif why ~= "not_enough_money" or account == "bank" then
			return player:notify(Why(why), "error")
		end
	end
end

-- `again`: shown again because a crew changed; quiet when they have gone meanwhile.
function Desk.open(player, place, again: boolean?)
	local job = Jobs.all[place.name]
	if again and (not job or not job.live or not player.source or Rounds.of[player.citizenid] or not Rounds.able(player) or not player:isNear(place, 6)) then
		return
	elseif not job or not job.live then
		return player:notify(Say("jobOff"), "warning")
	elseif not here(player, place) then
		return
	end
	local mine = Rounds.of[player.citizenid]
	if mine then
		local other = mine.job.id ~= job.id and Say("otherRound", { job = mine.job.label }) or nil
		if other then
			player:notify(other, "warning", 8000)
		end
		return Desk.round(player, mine, other)
	end
	while true do
		local view = { job = job.id, player = player, place = place, at = now() }
		viewing[player.citizenid] = view
		local choice = player:menu({ title = job.label, subtitle = job.about ~= "" and job.about or nil, items = rows(player, job), game = true })
		if view.stale then
			return -- another one shows it as it is now
		end
		viewing[player.citizenid] = nil
		if not choice or not here(player, place) then
			return
		end
		job = Jobs.all[place.name] -- staff may have changed it while the menu was open
		if not job or not job.live then
			return player:notify(Say("jobOff"), "warning")
		elseif type(choice) == "number" then
			if job.shop[choice] and XEL.cooldown(player.source, "buy", 0.7) then
				purchase(player, job, job.shop[choice])
			end
			continue -- the menu again: with the tool in hand, they start
		end
		local word, values = refusal(player, job)
		if word then
			return player:notify(Say(word, values), "warning")
		elseif choice == "start" then
			local round = Rounds.gather(player, job)
			return round and Rounds.begin(round)
		elseif choice == "crew" then
			return start_crew(player, place, job)
		end
		return join_crew(player, place, choice)
	end
end

---------------------------------------------------------------------------
-- /work
---------------------------------------------------------------------------

function Desk.round(player, round, why: string?)
	local leads = round.leader == player.citizenid
	local names = {}
	for i, cid in round.order do
		names[i] = round.members[cid].player.fullname
	end
	local step = round.job.steps[round.step]
	local items = { { label = leads and Say("stop") or Say("leaveCrew"), description = round.object and leads and Say("stopHelp") or nil, icon = "cross", value = "stop" } }
	if step then
		table.insert(items, 1, { label = Say("nowTo"), description = StepName(step), icon = "pin", disabled = true })
	end
	if #names > 1 then
		table.insert(items, { label = Say("crewIs"), description = table.concat(names, ", "), icon = "people", disabled = true })
	end
	local choice = player:menu({ title = round.job.label, subtitle = why or (not round.started and Say("crewWaiting", { name = round.name }) or nil), items = items, near = false, at = step and 2 or 1 })
	if choice == "stop" and Rounds.of[player.citizenid] == round then
		Rounds.leave(player)
	end
end

XEL.registerCommand("work", { help = function() return Say("workHelp") end, playersOnly = true }, function(ctx)
	local round = Rounds.of[ctx.player.citizenid]
	if not round then
		return ctx.player:notify(Say("noWork"))
	end
	Desk.round(ctx.player, round)
end)
