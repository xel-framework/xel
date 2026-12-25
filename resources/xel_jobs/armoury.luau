-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Equipment for people on duty. It is free, so what one may carry is limited, and so is what one gets in some hours:
-- else they could take, put it away and take again for ever. Everything handed out is a line in the console.

local say = Jobs.say
local REACH = 5 -- metres from the counter

---------------------------------------------------------------------------
-- What each character was handed, in our own database: leaving, a restart or a new job don't start it again
---------------------------------------------------------------------------

local handed = {} -- citizen id -> item -> {since, count}
local loaded = false

-- The limit of a list: hours and times, or nil for none.
local function limit_of(stock): (number?, number?)
	local rule = stock.limit
	if rule == nil then -- a config from before 1.1.1
		local job = XEL.shared.jobs[stock.job]
		rule = job and job.type == "law" and { hours = 12, times = 3 } or false
	end
	if type(rule) ~= "table" then
		return nil
	end
	local hours, times = tonumber(rule.hours) or 12, tonumber(rule.times) or 3
	if hours <= 0 or times <= 0 then
		return nil
	end
	return hours, times
end

local function write(sql: string, values): boolean
	local ok, problem = XEL.await(function(resolve)
		db.run(sql, values, function(_, problem)
			resolve(problem == nil, problem)
		end)
	end)
	if not ok then
		print(`armoury: database: {problem}`)
	end
	return ok == true
end

XEL.thread(function()
	if write("CREATE TABLE IF NOT EXISTS xel_jobs_armoury(citizen TEXT NOT NULL, item TEXT NOT NULL, since_at BIGINT NOT NULL, amount BIGINT NOT NULL, PRIMARY KEY(citizen, item))", {}) then
		local longest = 0
		for _, stock in Config.armouries do
			longest = math.max(longest, (limit_of(stock)) or 0)
		end
		write("DELETE FROM xel_jobs_armoury WHERE since_at < ?", { os.time() - math.ceil(longest * 3600) })
		for _, row in XEL.await(function(resolve)
			db.all("SELECT citizen, item, since_at, amount FROM xel_jobs_armoury", {}, resolve)
		end) or {} do
			handed[row.citizen] = handed[row.citizen] or {}
			handed[row.citizen][row.item] = { since = tonumber(row.since_at), count = tonumber(row.amount) }
		end
	end
	loaded = true -- a database that can't be read limits nobody to nothing: it is counted from here
end)

-- Seconds until this character gets more of it, 0 when they may have some now.
local function wait_for(player, stock, line): number
	local hours, times = limit_of(stock)
	if not hours then
		return 0
	end
	local mine = handed[player.citizenid]
	local had = mine and mine[line.name]
	local left = had and had.since + hours * 3600 - os.time() or 0
	if left <= 0 then
		return 0
	end
	local most = tonumber(line.limit) or line.max * times
	return had.count + (line.count or 1) > most and math.ceil(left) or 0
end

local function used_up(seconds: number): string
	local minutes = math.ceil(seconds / 60)
	return say("armouryUsed", { hours = minutes // 60, minutes = minutes % 60 })
end

-- Counts what is handed out; a negative `count` takes it back.
local function count_handed(player, stock, line, count: number)
	local hours = limit_of(stock)
	if not hours then
		return
	end
	local mine = handed[player.citizenid] or {}
	handed[player.citizenid] = mine
	local had = mine[line.name]
	if not had or os.time() - had.since >= hours * 3600 then
		had = { since = os.time(), count = 0 }
		mine[line.name] = had
	end
	had.count = math.max(0, had.count + count)
	XEL.thread(write, "INSERT INTO xel_jobs_armoury(citizen, item, since_at, amount) VALUES(?, ?, ?, ?) ON CONFLICT(citizen, item) DO UPDATE SET since_at = excluded.since_at, amount = excluded.amount",
		{ player.citizenid, line.name, had.since, had.count })
end

---------------------------------------------------------------------------
-- The counter
---------------------------------------------------------------------------

local function objection(player, place, stock): string?
	if player.job.name ~= stock.job then
		return "notYourJob"
	elseif not player.job.onDuty then
		return "offDuty"
	elseif player.metadata.cuffed then
		return "unable"
	elseif not player:isNear(place, math.max(REACH, (tonumber(place.data.radius) or 0) + 3)) then
		return "walkedAway"
	end
	return nil
end

local function allowed(player, place, stock): boolean
	if not Jobs.here(player) then
		return false
	end
	local no = objection(player, place, stock)
	if no then
		player:notify(say(no), "error")
	end
	return no == nil
end

local function full(player, line): boolean
	return player:itemCount(line.name) + (line.count or 1) > line.max
end

local function take(player, stock, line)
	if player.job.grade.level < line.grade then
		return player:notify(say("lowGrade"), "error")
	end
	if full(player, line) then
		return player:notify(say("carryEnough"), "warning")
	end
	local wait = wait_for(player, stock, line)
	if wait > 0 then
		return player:notify(used_up(wait), "warning")
	end
	if not loaded or not XEL.cooldown(player.source, "armoury", 1) then
		return player:notify(say("slowDown"), "warning")
	end
	local count = line.count or 1
	count_handed(player, stock, line, count) -- before the wait below: two at once can't both be under the limit
	local ok, reason = player:addItem(line.name, count)
	if not ok then
		count_handed(player, stock, line, -count)
		return player:notify(Jobs.why(reason), "error")
	end
	print(`armoury: {player.fullname} {player.citizenid} ({player.job.name}) took {count} x {line.name}`)
	player:notify(say("took", { count = count, item = Jobs.item(line.name) }), "success")
end

local function open(player, place)
	local name = place.data.stock or player.job.name
	local stock = Config.armouries[name]
	if not stock then
		return player:notify(say("armouryEmpty"), "warning")
	end
	local job = XEL.shared.jobs[stock.job]
	-- What can be handed out, and its sorts: with many things, first which sort, then which one.
	local lines, counts, groups = {}, {}, {}
	for _, line in stock.items do
		local item = XEL.shared.items[line.name]
		if item and not item.soon then
			local g = line.group or "other"
			table.insert(lines, line)
			if not counts[g] then
				table.insert(groups, g)
			end
			counts[g] = (counts[g] or 0) + 1
		end
	end
	local sorted = #lines > 12 and #groups > 1 -- the game's own list takes 12
	local group = nil
	while allowed(player, place, stock) do
		if sorted and not group then
			local sorts = {}
			for _, g in groups do
				local label = Jobs.name("armouryGroups", g)
				-- `short`: no number in the game's own list, which leaves out what they carry enough of.
				table.insert(sorts, { label = label, short = label, right = tostring(counts[g]), value = g })
			end
			group = player:menu({ title = place.label, subtitle = say("armouryHelp"), items = sorts, game = true })
			if not group or not allowed(player, place, stock) then
				return
			end
		end
		local items = {}
		for _, line in lines do
			if not sorted or (line.group or "other") == group then
				local low = player.job.grade.level < line.grade
				local from = job and job.grades[line.grade + 1] -- grades count from 0
				local wait = low and 0 or wait_for(player, stock, line)
				table.insert(items, {
					label = Jobs.item(line.name),
					description = low and say("fromGrade", { grade = from and from.label or line.grade }) or wait > 0 and used_up(wait) or nil,
					right = `{player:itemCount(line.name)} / {line.max}`,
					short = Jobs.item(line.name),
					disabled = low or wait > 0 or full(player, line),
					value = line,
				})
			end
		end
		local line = player:menu({
			title = if sorted then Jobs.name("armouryGroups", group) else place.label,
			subtitle = say("armouryHelp"),
			items = items,
			back = sorted or nil,
			game = true,
		})
		if line then
			if not allowed(player, place, stock) then
				return
			end
			take(player, stock, line)
		elseif sorted and player.source then
			group = nil -- one step back, to the sorts
		else
			return
		end
	end
end

-- The jobs that have a list: /place shows each of them still without an armoury.
local armoury_jobs = {}
for _, list in Config.armouries do
	if type(list.job) == "string" and not table.find(armoury_jobs, list.job) then
		table.insert(armoury_jobs, list.job)
	end
end

XEL.registerPlaceType("armoury", {
	label = function() return say("armoury") end,
	prompt = function() return say("armouryPrompt") end,
	radius = 2,
	jobs = armoury_jobs, -- each job that has a list below needs one
	fields = {
		job = "only people with this job see it",
		stock = "which list of config.luau it hands out (else the one of the player's job)",
	},
}, open)
