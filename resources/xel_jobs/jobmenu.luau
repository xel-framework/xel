-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The actions of this resource: in the job menu (the key of xel_core's Config.keys.jobmenu), done to the nearest
-- person, and on the game's own targeting where xel_core's Config.interaction allows it, done to the one looked at.
-- Each runs what its command runs: every check stays in the command's function.

local say = Jobs.say
local LAW, MEDICAL = { "law" }, { "medical" }

local function line(key: string)
	return function()
		return say(key)
	end
end

-- The lowest grade any licence needs: the line shows from there, and each one checks its own.
local function licence_grade(): number
	local least = math.huge
	for _, rule in Config.licences do
		least = math.min(least, rule.grade or 0)
	end
	return least == math.huge and 0 or least
end

XEL.registerAction("cuff", {
	label = line("menuCuff"), icon = "cuffs", types = LAW, grade = Config.cuffs.grade, target = "player", when = { "free" }, reach = Config.reach, order = 10,
}, function(officer, target)
	Jobs.setCuffs(officer, target, true)
end)

XEL.registerAction("uncuff", {
	label = line("menuUncuff"), icon = "cuffs", types = LAW, grade = Config.cuffs.grade, target = "player", when = { "cuffed" }, reach = Config.reach, order = 11,
}, function(officer, target)
	Jobs.setCuffs(officer, target, false)
end)

XEL.registerAction("search", {
	label = line("menuSearch"), icon = "bag", types = LAW, grade = Config.search.grade, target = "player", reach = Config.reach, order = 20,
}, function(officer, target)
	Jobs.search(officer, target)
end)

XEL.registerAction("fine", {
	label = line("menuFine"), icon = "paper", types = LAW, grade = Config.fine.grade, target = "player", reach = Config.reach, order = 30,
}, function(officer, target)
	-- Asked of the officer before the form: the form would be for nothing.
	if target == officer or not Jobs.can(officer, LAW[1], Config.fine.grade, target) then
		return
	end
	local form = officer:input({
		title = say("menuFine"),
		text = target.fullname,
		fields = {
			{ name = "amount", label = say("fineAmount"), type = "number", min = 1, max = Config.fine.max, required = true },
			{ name = "reason", label = say("fineWhy"), type = "text", max = 40 },
		},
	})
	if form then
		Jobs.fine(officer, target, form.amount, form.reason)
	end
end)

XEL.registerAction("licence", {
	label = line("menuLicence"), icon = "id", types = LAW, grade = licence_grade(), target = "player", reach = Config.reach, order = 40,
}, function(officer, target)
	if target == officer or not Jobs.can(officer, LAW[1], licence_grade()) then
		return
	end
	local held = target:getMeta("licences")
	held = type(held) == "table" and held or {}
	local items = {}
	for kind, rule in Config.licences do
		local has = held[kind] == true
		table.insert(items, {
			label = Jobs.name("licences", kind),
			right = say(has and "licenceRemove" or "licenceGive"),
			icon = has and "cross" or "plus",
			disabled = officer.job.grade.level < (rule.grade or 0),
			value = kind,
		})
	end
	table.sort(items, function(a, b)
		return a.value < b.value
	end)
	local kind = officer:menu({ title = say("menuLicence"), subtitle = target.fullname, items = items, game = true })
	if kind then
		-- Read again: another officer may have changed it meanwhile.
		local now_held = target:getMeta("licences")
		local has = type(now_held) == "table" and now_held[kind] == true
		Jobs.licence(officer, target, has and "remove" or "give", kind)
	end
end)

-- These choose for themselves in the job menu (nearest = false): the nearest person they can be done to (in handcuffs
-- or down and on foot; in a vehicle), not whoever stands nearest. On the game's targeting, the one looked at.
XEL.registerAction("putin", {
	label = line("menuPutIn"), icon = "car", types = { "law", "medical" }, grade = Config.seat.grade, target = "player", when = { "afoot" },
	nearest = false, reach = Config.seat.reach, order = 50,
}, function(officer, target)
	if target then
		Jobs.putIn(officer, target)
	else
		Jobs.putInNearest(officer)
	end
end)

XEL.registerAction("takeout", {
	label = line("menuTakeOut"), icon = "car", types = { "law", "medical" }, grade = Config.seat.grade, target = "player", when = { "riding" },
	nearest = false, reach = Config.seat.reach, order = 51,
}, function(officer, target)
	if target then
		Jobs.takeOut(officer, target)
	else
		Jobs.takeOutNearest(officer)
	end
end)

-- The nearest one in handcuffs, on foot, and letting go: the server checks it twice a second.
XEL.registerAction("escort", {
	label = line("menuEscort"), icon = "cuffs", types = LAW, grade = Config.escort.grade, target = "player", when = { "cuffed", "up", "afoot", "loose" },
	nearest = false, reach = Config.reach, order = 45,
}, function(officer, target)
	if target then
		Jobs.escort(officer, target)
	else
		Jobs.escortNearest(officer)
	end
end)

XEL.registerAction("unescort", {
	label = line("menuUnescort"), icon = "cuffs", types = LAW, grade = Config.escort.grade, target = "player", when = "led",
	nearest = false, reach = Config.reach, order = 46,
}, function(officer)
	Jobs.stopEscort(officer)
end)

-- Nobody chosen: the nearest person who is down, as /rescue alone does.
XEL.registerAction("rescue", {
	label = line("menuRescue"), icon = "heart", types = MEDICAL, grade = Config.rescue.grade, target = "player", when = { "down" },
	nearest = false, reach = Config.reach, order = 10,
}, function(medic, target)
	Jobs.rescue(medic, target)
end)

XEL.registerAction("treat", {
	label = line("menuTreat"), icon = "bandage", types = MEDICAL, grade = Config.treat.grade, target = "player", when = { "up" }, reach = Config.reach,
	order = 20,
}, function(medic, target)
	Jobs.care(medic, target, Config.treat, false)
end)
