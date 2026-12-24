-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Public jobs are taken here. A job someone runs is applied for, and its boss answers from a menu.
-- A menu can stay open for minutes: what it showed is asked again before anything changes.

local english = Config.text.en
local function words()
	return Config.text[XEL.language(Config.locale)] or english
end
local function say(key: string, values): string
	return (((words()[key] or english[key]):gsub("{(%w+)}", values or {})))
end

local listed = {} -- job -> its line of Config.jobs
for _, line in Config.jobs do
	listed[line.name] = line
end

---------------------------------------------------------------------------
-- What is kept: who applied where, and what a company says of itself
---------------------------------------------------------------------------

-- {applications = { {job, citizenid, name, text, at, accepted?} }, companies = {[job] = {hiring?, line?}}}
local kept = store.get("jobcenter")
if type(kept) ~= "table" or type(kept.applications) ~= "table" or type(kept.companies) ~= "table" then
	kept = { applications = {}, companies = {} }
end
-- The job "dealer" is now "cardealer".
for _, a in kept.applications do
	if a.job == "dealer" then
		a.job = "cardealer"
	end
end
if kept.companies.dealer ~= nil and kept.companies.cardealer == nil then
	kept.companies.cardealer, kept.companies.dealer = kept.companies.dealer, nil
end

local function save()
	local ok, why = pcall(store.set, "jobcenter", kept)
	if not ok then
		print(`not saved: {why}`)
	end
end

local function forget_old()
	local till, changed = os.time() - Config.days * 86400, false
	for i = #kept.applications, 1, -1 do
		local a = kept.applications[i]
		if a.at < till or not XEL.shared.jobs[a.job] then
			table.remove(kept.applications, i)
			changed = true
		end
	end
	if changed then
		save()
	end
end
XEL.on("ready", forget_old)
set_interval(3600000, function()
	if XEL.isReady then
		forget_old()
	end
end)

local function application(job: string, citizenid: string)
	for i, a in kept.applications do
		if a.job == job and a.citizenid == citizenid then
			return a, i
		end
	end
	return nil
end

local function drop(a): boolean
	local i = table.find(kept.applications, a)
	if i then
		table.remove(kept.applications, i)
		save()
	end
	return i ~= nil
end

---------------------------------------------------------------------------
-- Who runs what
---------------------------------------------------------------------------

-- Waits. Whether someone, here or not, has a grade with `isBoss` in this job. Nil: not known now.
local function has_boss(job: string): boolean?
	local def = XEL.shared.jobs[job]
	local members = def and XEL.society.members(job)
	if not members then
		return nil
	end
	for _, m in members do
		local grade = def.grades[m.grade + 1]
		if grade and grade.isBoss then
			return true
		end
	end
	return false
end

-- Waits. "public": take it. "hiring", "closed": someone runs it. "nobody": not public, and no boss yet.
local function state_of(job: string): string?
	local boss = has_boss(job)
	if boss == nil then
		return nil
	elseif boss then
		local company = kept.companies[job]
		return company and company.hiring == false and "closed" or "hiring"
	end
	return listed[job].open and "public" or "nobody"
end

local function starting_grade(job: string)
	local def = XEL.shared.jobs[job]
	local level = listed[job] and listed[job].grade or 0
	local grade = def and def.grades[level + 1]
	-- Nobody becomes a boss by taking a job.
	return grade and not grade.isBoss and grade or nil, level
end

---------------------------------------------------------------------------
-- Someone who looks for work
---------------------------------------------------------------------------

local changed_at = {} -- citizen id -> when they last took a job here

local function still(player, place): boolean
	if not player.source or XEL.getPlayer(player.source) ~= player then
		return false
	elseif place and not player:isNear(place, math.max(Config.reach, (tonumber(place.data.radius) or 0) + 3)) then
		player:notify(say("walkedAway"), "warning")
		return false
	end
	return true
end

local function slowed(player): boolean
	local at = changed_at[player.citizenid]
	if at and now() - at < Config.pause then
		player:notify(say("slowDown", { minutes = math.ceil((Config.pause - (now() - at)) / 60) }), "warning")
		return true
	end
	return false
end

local function has_job(player): boolean
	return player.job.name ~= Config.jobless.name
end

-- `fits()` is asked right before the change: the job may have got a boss, or the offer be gone.
local function start(player, place, job: string, fits)
	local grade, level = starting_grade(job)
	if not grade then
		print(`{job}: no grade {level} one may start at (Config.jobs)`)
		return player:notify(say("failed"), "error")
	elseif slowed(player) then
		return
	elseif has_job(player) and not player:confirm(say("take"), say("takeConfirm", { job = player.job.label })) then
		return
	end
	if not fits() or not still(player, place) or slowed(player) then
		return
	end
	local before = changed_at[player.citizenid]
	changed_at[player.citizenid] = now() -- before the wait: two at once would both pass
	local ok = player:setJob(job, level)
	if not ok then
		changed_at[player.citizenid] = before
		return player:notify(say("failed"), "error")
	end
	local a = application(job, player.citizenid)
	if a then
		drop(a)
	end
	local def = XEL.shared.jobs[job]
	player:notify(say(def.duty == false and "takenNoDuty" or "taken", { job = def.label }), "success", 8000)
end

-- What they wrote, ready to keep. `false` when there is too much of it.
local function clean(player, text: string)
	local length = #text <= Config.length * 4 and utf8.len(text)
	if not length or length > Config.length then
		player:notify(say("tooLong", { max = Config.length }), "error")
		return false
	end
	return XEL.trim((text:gsub("%c", " ")))
end

-- The bosses of a job who are here.
local function tell_bosses(job: string, text: string)
	for _, p in XEL.getPlayersByJob(job) do
		if p.job.grade.isBoss then
			p:notify(text, "info", 8000)
		end
	end
end

local function apply(player, place, job: string)
	local form = player:input({
		title = XEL.shared.jobs[job].label,
		text = say("applyText"),
		fields = { { name = "text", label = say("apply"), type = "text", min = 1, max = Config.length, required = true } },
	})
	if not form or not still(player, place) then
		return
	end
	local text = clean(player, form.text)
	if not text or text == "" or application(job, player.citizenid) then
		return
	end
	local mine, theirs = 0, 0
	for _, a in kept.applications do
		mine += a.citizenid == player.citizenid and 1 or 0
		theirs += a.job == job and 1 or 0
	end
	if mine >= Config.applications then
		return player:notify(say("tooMany", { count = mine }), "warning")
	elseif theirs >= Config.perCompany then
		return player:notify(say("full"), "warning")
	end
	table.insert(kept.applications, { job = job, citizenid = player.citizenid, name = player.fullname, text = text, at = os.time() })
	save()
	player:notify(say("applied", { job = XEL.shared.jobs[job].label }), "success", 8000)
	tell_bosses(job, say("newOne", { name = player.fullname }))
end

local function about(job: string): string?
	local company, line = kept.companies[job], listed[job]
	if company and company.line and company.line ~= "" then
		return company.line
	end
	local text = line and line.about
	if type(text) == "table" then
		return text[XEL.language(Config.locale)] or text.en
	end
	return text
end

-- One job: what it is, and the one thing they can do about it.
local function one_job(player, place, job: string)
	local state = state_of(job)
	if not state then
		return player:notify(say("failed"), "error")
	end
	local def, a = XEL.shared.jobs[job], application(job, player.citizenid)
	local grade = starting_grade(job)
	local items = {}
	if about(job) then
		table.insert(items, { label = about(job), disabled = true })
	end
	if player.job.name == job then
		table.insert(items, { label = say("mine"), icon = "check", disabled = true })
	elseif state == "public" then
		table.insert(items, { label = say("take"), icon = "check", value = "take", short = about(job) and `{say("take")}: {about(job)}` or nil })
	elseif a and a.accepted then
		table.insert(items, { label = say("accepted"), icon = "check", value = "accepted" })
	elseif a then
		table.insert(items, { label = say("waiting"), icon = "clock", disabled = true })
	elseif state == "hiring" then
		table.insert(items, { label = say("apply"), icon = "send", value = "apply" })
	else
		table.insert(items, { label = say(state == "closed" and "closed" or "noBoss"), disabled = true })
	end
	if a and player.job.name ~= job then
		table.insert(items, { label = say("withdraw"), icon = "cross", value = "withdraw" })
	end
	local choice = player:menu({ title = def.label, subtitle = grade and say("pay", { amount = XEL.money(grade.salary or 0) }) or nil, items = items, game = state == "public" or nil })
	if not choice or not still(player, place) then
		return
	elseif choice == "take" then
		start(player, place, job, function() return state_of(job) == "public" end)
	elseif choice == "accepted" then
		start(player, place, job, function()
			local offer = application(job, player.citizenid)
			return offer ~= nil and offer.accepted == true
		end)
	elseif choice == "apply" then
		apply(player, place, job)
	elseif choice == "withdraw" and a and drop(a) then
		player:notify(say("withdrawn", { job = def.label }))
	end
end

local function resign(player, place)
	local job = player.job
	if not player:confirm(say("resign"), say("resignConfirm", { job = job.label })) or not still(player, place) then
		return
	elseif player.job.name ~= job.name then
		return -- another one meanwhile
	end
	local ok = player:setJob(Config.jobless.name, Config.jobless.grade)
	player:notify(say(ok and "resigned" or "failed"), ok and "success" or "error")
end

---------------------------------------------------------------------------
-- A boss
---------------------------------------------------------------------------

local function runs(player, job: string): boolean
	return player.source ~= nil and XEL.getPlayer(player.source) == player and player.job.name == job and player.job.grade.isBoss == true
end

local function tell(citizenid: string, text: string)
	local live = XEL.getPlayerByCitizenId(citizenid)
	if live then
		live:notify(text, "info", 10000)
	end
end

local function answer(player, job: string, a)
	local grade = starting_grade(job)
	local items = { { label = a.text, disabled = true } }
	if a.accepted then
		table.insert(items, { label = say("offered"), icon = "clock", disabled = true })
	elseif grade then
		table.insert(items, { label = say("accept", { grade = grade.label }), icon = "check", value = "accept" })
	end
	table.insert(items, { label = say("refuse"), icon = "cross", value = "refuse" })
	local choice = player:menu({ title = a.name, subtitle = XEL.shared.jobs[job].label, items = items })
	if not choice then
		return
	elseif not runs(player, job) then
		return player:notify(say("notBoss"), "error")
	elseif not table.find(kept.applications, a) then
		return player:notify(say("gone"), "warning")
	end
	local label = XEL.shared.jobs[job].label
	if choice == "accept" then
		a.accepted, a.at = true, os.time() -- the days an offer lasts begin now
		save()
		tell(a.citizenid, say("acceptedNews", { job = label }))
		player:notify(say("hired", { name = a.name }), "success", 8000)
	else
		drop(a)
		tell(a.citizenid, say("refusedNews", { job = label }))
		player:notify(say("refused", { name = a.name }))
	end
end

local function company(player)
	local job = player.job.name
	while runs(player, job) do
		local mine = kept.companies[job] or {}
		local items = {
			{ label = say(mine.hiring == false and "notHiring" or "hiring"), icon = mine.hiring == false and "cross" or "check", value = "hiring" },
			{ label = say("line"), description = about(job), icon = "send", value = "line" },
		}
		local count = 0
		for _, a in kept.applications do
			if a.job == job then
				count += 1
				table.insert(items, { label = a.name, right = a.accepted and say("offered") or nil, description = a.text, icon = "person", value = a })
			end
		end
		local choice = player:menu({ title = say("company", { job = XEL.shared.jobs[job].label }), subtitle = count > 0 and `{say("applicants")}: {count}` or say("none"), items = items })
		if not choice or not runs(player, job) then
			return
		elseif choice == "hiring" then
			mine.hiring = mine.hiring == false
			kept.companies[job] = mine
			save()
		elseif choice == "line" then
			local form = player:input({
				title = say("line"),
				fields = { { name = "text", label = say("line"), type = "text", max = Config.length, default = about(job) } },
			})
			local text = form and runs(player, job) and clean(player, form.text or "")
			if text then
				mine.line = text
				kept.companies[job] = mine
				save()
				player:notify(say("lineSaved"), "success")
			end
		else
			answer(player, job, choice)
		end
	end
end

---------------------------------------------------------------------------
-- The place, the command, and the news when someone arrives
---------------------------------------------------------------------------

local function open(player, place)
	while still(player, place) do
		local items = {}
		local private = {}
		for _, line in Config.jobs do
			local def = XEL.shared.jobs[line.name]
			local state = def and state_of(line.name)
			if state then
				local a, grade = application(line.name, player.citizenid), starting_grade(line.name)
				local item = {
					label = def.label,
					description = about(line.name),
					right = player.job.name == line.name and say("mine") or a and say(a.accepted and "accepted" or "waiting") or grade and XEL.money(grade.salary or 0) or nil,
					icon = a and a.accepted and "check" or nil,
					value = line.name,
				}
				table.insert(state == "public" and items or private, item)
			end
		end
		if #items > 0 then
			table.insert(items, 1, { label = say("public"), disabled = true })
		end
		if #private > 0 then
			table.insert(items, { label = say("private"), disabled = true })
			table.move(private, 1, #private, #items + 1, items)
		end
		if player.job.grade.isBoss then
			table.insert(items, { label = say("company", { job = player.job.label }), icon = "person", value = "company" })
		end
		if has_job(player) then
			table.insert(items, { label = say("resign"), icon = "cross", value = "resign" })
		end
		local choice = player:menu({ title = say("center"), subtitle = say("now", { job = player.job.label }), items = items, game = true })
		if not choice or not still(player, place) then
			return
		elseif choice == "company" then
			company(player)
		elseif choice == "resign" then
			resign(player, place)
		else
			one_job(player, place, choice)
		end
	end
end

XEL.registerPlaceType("jobcenter", {
	label = function() return say("center") end,
	prompt = function() return say("centerPrompt") end,
	radius = 2,
	group = "jobcenter",
	need = true,
}, open)

if Config.command then
	XEL.registerCommand(Config.command, { help = function() return say("commandHelp") end, playersOnly = true }, function(ctx)
		if not ctx.player.job.grade.isBoss then
			return ctx.player:notify(say("notBoss"), "error")
		end
		company(ctx.player)
	end)
end

XEL.on("playerLoaded", function(player)
	local count = 0
	for _, a in kept.applications do
		if a.citizenid == player.citizenid and a.accepted and XEL.shared.jobs[a.job] then
			player:notify(say("acceptedNews", { job = XEL.shared.jobs[a.job].label }), "info", 10000)
		elseif a.job == player.job.name and not a.accepted then
			count += 1
		end
	end
	if count > 0 and player.job.grade.isBoss then
		player:notify(say("pending", { count = count, command = Config.command or "" }), "info", 10000)
	end
end)
