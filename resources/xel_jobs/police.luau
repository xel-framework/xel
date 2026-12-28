-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Police work. Each action: may they, the wait, may they still, then the one change.

local say = Jobs.say
local LAW = "law" -- job type

local function can(officer, rule, target): boolean
	if target == officer then
		officer:notify(say("notYourself"), "error")
		return false
	end
	return Jobs.can(officer, LAW, rule.grade, target)
end

---------------------------------------------------------------------------
-- Handcuffs: the `cuffed` metadata, for every script to read. `true` in handcuffs, "rope"
-- when xel_rope tied them: handcuffs may go over a rope, and /uncuff undoes both.
---------------------------------------------------------------------------

local function set_cuffs(officer, target, on: boolean)
	local rule = Config.cuffs
	local name = target.fullname
	local function allowed(): boolean
		if not can(officer, rule, target) then
			return false
		end
		local state = target.metadata.cuffed
		if (on and state == true) or (not on and not state) then
			officer:notify(say(on and "alreadyCuffed" or "notCuffed", { name = name }), "warning")
			return false
		end
		if on and not officer:hasItem(rule.item) then
			officer:notify(say("needItem", { items = Jobs.item(rule.item) }), "error")
			return false
		end
		return true
	end
	if not allowed() then
		return
	end
	local alone = Jobs.once("cuffs:" .. target.citizenid, function()
		Jobs.gesture(officer, on and "cuff" or "uncuff")
		-- Instant by default: no bar, no wait, nothing to check twice.
		if (rule.ms or 0) > 0 then
			if not officer:progress({ label = say(on and "cuffing" or "uncuffing", { name = name }), ms = rule.ms }) then
				return officer:notify(say("stopped"), "warning")
			end
			if not allowed() then
				return
			end
		end
		local rope = target.metadata.cuffed == "rope"
		local ok, reason = target:setMeta("cuffed", on)
		if not ok then
			return officer:notify(Jobs.why(reason), "error")
		end
		officer:notify(say(on and "cuffed" or "uncuffed", { name = name }), "success")
		target:notify(say(on and "youCuffed" or rope and "youUntied" or "youUncuffed", { name = officer.fullname }), on and "warning" or "info")
	end)
	if not alone then
		officer:notify(say("somebodyElse"), "warning")
	end
end
Jobs.setCuffs = set_cuffs

-- Staff take handcuffs (or a rope) off anyone, from anywhere: for someone stuck in them.
local function staff_uncuff(staff, target)
	if not target.metadata.cuffed then
		return staff:notify(say("notCuffed", { name = target.fullname }), "warning")
	end
	local ok, reason = target:setMeta("cuffed", false)
	if not ok then
		return staff:notify(Jobs.why(reason), "error")
	end
	print(`staff: {staff.fullname} ({staff.citizenid}) took the handcuffs off {target.fullname} ({target.citizenid})`)
	staff:notify(say("uncuffed", { name = target.fullname }), "success")
	target:notify(say("youUncuffed", { name = staff.fullname }), "info")
end

-- Left in handcuffs with no police around: the officer went off duty, crashed or walked away for good.
local alone_since = {} -- citizen id -> now()
set_interval(5000, function()
	local rule = Config.cuffs.alone or { minutes = 10, metres = 60 }
	local after = (tonumber(rule.minutes) or 0) * 60
	local kept = {}
	if after > 0 then
		local all = XEL.getPlayers()
		for _, p in all do
			if p.metadata.cuffed ~= true then
				continue
			end
			local watched = false
			for _, other in all do
				if other ~= p and other.job.type == LAW and other.job.onDuty and other:isNear(p, tonumber(rule.metres) or 60) then
					watched = true
					break
				end
			end
			if not watched then
				kept[p.citizenid] = alone_since[p.citizenid] or now()
				if now() - kept[p.citizenid] >= after then
					kept[p.citizenid] = nil
					XEL.thread(function()
						if p:setMeta("cuffed", false) then
							p:notify(say("cuffsLoose"), "info")
						end
					end)
				end
			end
		end
	end
	alone_since = kept
end)

-- The game's own handcuffs, put on from the server where the platform has it (`cuff`): the platform keeps them on through a
-- walk, a vehicle and a respawn, nothing of ours in the player's game has a say in it, and any resource can ask who is in
-- them (`cuffed`). They follow the mark, whoever changed it: the police, a rope, the jail, the staff, another character.
-- Without it, their own game puts them on (client.luau); never both.
if type(cuff) == "function" and Jobs.cuffSettings().game then
	local worn = {} -- player number -> true: in the platform's handcuffs, by us
	local said = false

	local function wear(source: number, on_: boolean)
		if (worn[source] == true) == on_ then
			return
		end
		-- False alone: it was so already. False and why: another resource has them in handcuffs, or they left.
		local called, result, why = pcall(cuff, source, on_)
		why = if called then why else tostring(result)
		worn[source] = on_ and why == nil or nil
		if why ~= nil and why ~= "no such player" and not said then
			said = true
			print(`handcuffs: the platform didn't put them on or take them off: {why}`)
		end
	end

	local function follow(player)
		if player.source then
			wear(player.source, player.metadata.cuffed and true or false)
		end
	end
	XEL.on("playerLoaded", follow)
	XEL.on("playerUpdated", function(player, key)
		if key == "metadata" then
			follow(player)
		end
	end)
	XEL.on("playerUnloaded", function(_, _, source)
		wear(source, false)
	end)
	-- Another resource let them go: ours go on now, if they should be.
	on("player_cuffed", function(id, on_)
		local player = not on_ and XEL.getPlayer(id)
		if player then
			follow(player)
		end
	end)
	on("player_left", function(p)
		worn[p.id] = nil
	end)
end

-- Their game asks when this resource starts there, and is told again with each character: a restart of either side
-- finds the other ready. The answer is the same for everyone.
net.on("xel_jobs:cuffsAsk", function(source)
	net.emit(source, "xel_jobs:cuffs", Jobs.cuffSettings())
end)
XEL.on("playerLoaded", function(player)
	net.emit(player.source, "xel_jobs:cuffs", Jobs.cuffSettings())
end)

XEL.registerCommand("cuff", {
	help = function() return say("helpCuff") end,
	playersOnly = true,
	args = { { name = "player", type = "player" } },
}, function(ctx, args)
	set_cuffs(ctx.player, args.player, true)
end)

XEL.registerCommand("uncuff", {
	help = function() return say("helpUncuff") end,
	playersOnly = true,
	args = { { name = "player", type = "player" } },
}, function(ctx, args)
	local by = ctx.player
	-- Police on duty do it as police do; staff who aren't, as staff.
	if by:can("command.uncuff") and not (by.job.type == LAW and by.job.onDuty) then
		return staff_uncuff(by, args.player)
	end
	set_cuffs(by, args.player, false)
end)

---------------------------------------------------------------------------
-- Searching: someone in handcuffs, tied up or on the ground has no say in it. Anyone else is asked first.
---------------------------------------------------------------------------

local function has_a_say(target): boolean
	return Config.search.consent ~= false and not target.metadata.cuffed and not target.metadata.isDead
end

-- Asks `target`; true for yes.
local function agrees(officer, target): boolean
	local name = target.fullname
	if not XEL.cooldown(officer.source, "search", Config.search.pause or 10) then
		officer:notify(say("slowDown"), "warning")
		return false
	end
	local yes = false
	local alone = Jobs.once("search:" .. target.citizenid, function()
		officer:notify(say("searchAsked", { name = name }), "info")
		yes = target:confirm(say("searchTitle"), say("searchText", { name = officer.fullname }))
		-- Put in handcuffs instead of answering: the officer is past asking.
		if not yes and has_a_say(target) then
			officer:notify(say("searchRefused", { name = name }), "warning")
		end
	end)
	if not alone then
		officer:notify(say("somebodyElse"), "warning")
	end
	return yes
end

function Jobs.search(officer, target)
	local rule = Config.search
	if not can(officer, rule, target) then
		return
	end
	local agreed = false
	if has_a_say(target) then
		agreed = agrees(officer, target)
		if not agreed or not can(officer, rule, target) then
			return
		end
	end
	target:notify(say("youSearched", { name = officer.fullname }), "warning")
	if not officer:progress({ label = say("searching", { name = target.fullname }), ms = rule.ms }) then
		return officer:notify(say("stopped"), "warning")
	end
	if not can(officer, rule, target) then
		return
	end
	if not agreed and has_a_say(target) then -- out of the handcuffs, or up again, during the bar
		return officer:notify(say("stopped"), "warning")
	end
	-- Their real pockets: what the officer takes is gone from them. The core refuses
	-- moves once the two have walked apart.
	local ok, reason = officer:openStash("player:" .. target.citizenid, { label = target.fullname })
	if not ok then
		officer:notify(Jobs.why(reason), "error")
	end
end

XEL.registerCommand("search", {
	help = function() return say("helpSearch") end,
	playersOnly = true,
	args = { { name = "player", type = "player" } },
}, function(ctx, args)
	Jobs.search(ctx.player, args.player)
end)

---------------------------------------------------------------------------
-- Fines
---------------------------------------------------------------------------

local REASON = 40 -- characters: the core's journal keeps 60 of "Fine: ..."

-- From one of their accounts to the police's: both, or neither.
local function collect(society: string, target, amount: number, text: string)
	local ok, reason
	for _, account in Config.fine.accounts do
		ok, reason = XEL.society.deposit(society, target, account, amount, text)
		if ok or reason ~= "not_enough_money" then
			break
		end
	end
	return ok, reason
end

-- `amount` was checked by the command or the form: a whole number from 1 to Config.fine.max.
function Jobs.fine(officer, target, amount_: number, reason_: string?)
	local rule = Config.fine
	local why = reason_ and XEL.trim((reason_:gsub("%c", " "))) or ""
	if (utf8.len(why) or math.huge) > REASON then
		return officer:notify(say("tooLong", { max = REASON }), "error")
	end
	if not can(officer, rule, target) then
		return
	end
	if not XEL.cooldown(officer.source, "fine", rule.pause) then
		return officer:notify(say("slowDown"), "warning")
	end

	local name, amount = target.fullname, XEL.money(amount_)
	local alone = Jobs.once("fine:" .. target.citizenid, function()
		officer:notify(say("fineAsked", { name = name }), "info")
		local yes = target:confirm(
			say("fineTitle", { amount = amount }),
			say(why ~= "" and "fineTextWhy" or "fineText", { name = officer.fullname, amount = amount, reason = why })
		)
		if not yes then
			-- Then they owe it, in their bills (xel_bills), if they are still there to be told.
			local text = say(why ~= "" and "fineReasonWhy" or "fineReason", { reason = why })
			local called, owed = false, false
			if officer.source and target.source then
				called, owed = pcall(call, "xel_bills", "owe", officer.source, target.source, amount_, text)
			end
			if called and owed == true then
				target:notify(say("fineYouOwe", { amount = amount }), "warning", 8000)
				return officer:notify(say("fineOwed", { name = name, amount = amount }), "info")
			end
			return officer:notify(say("fineRefused", { name = name }), "warning")
		end
		if not can(officer, rule, target) then
			return
		end
		local text = say(why ~= "" and "fineReasonWhy" or "fineReason", { reason = why })
		local ok, reason = collect(officer.job.name, target, amount_, text)
		if not ok then
			return officer:notify(Jobs.why(reason), "error")
		end
		officer:notify(say("finePaid", { name = name, amount = amount }), "success")
		target:notify(say("youPaid", { amount = amount }), "info")
	end)
	if not alone then
		officer:notify(say("somebodyElse"), "warning")
	end
end

XEL.registerCommand("fine", {
	help = function() return say("helpFine") end,
	playersOnly = true,
	args = {
		{ name = "player", type = "player" },
		{ name = "amount", type = "int", min = 1, max = Config.fine.max },
		{ name = "reason", type = "text", optional = true },
	},
}, function(ctx, args)
	Jobs.fine(ctx.player, args.player, args.amount, args.reason)
end)

---------------------------------------------------------------------------
-- Licences: the `licences` metadata, {weapon = true}
---------------------------------------------------------------------------

local function licence_list(): string
	local list = {}
	for id in Config.licences do
		table.insert(list, id)
	end
	table.sort(list)
	return table.concat(list, ", ")
end

-- action: "give" or "remove"; kind: one of Config.licences. Both as typed: checked here.
function Jobs.licence(officer, target, action_: string, kind_: string)
	local action, kind = action_:lower(), kind_:lower()
	if action ~= "give" and action ~= "remove" then
		return officer:notify(say("licenceHow"), "error")
	end
	local rule = Config.licences[kind]
	if not rule then
		return officer:notify(say("licenceUnknown", { list = licence_list() }), "error")
	end
	-- Staff who may, to anybody and to themselves, whatever their job. The police to others: it is paperwork, so they
	-- needn't stand next to each other.
	if not officer:can("command.licence") then
		if target == officer then
			return officer:notify(say("notYourself"), "error")
		elseif not Jobs.can(officer, LAW, rule.grade) then
			return
		end
	end

	local old = target:getMeta("licences")
	-- A copy: what we keep of them changes only when the core says so.
	local held = type(old) == "table" and table.clone(old) or {}
	local give = action == "give"
	if (held[kind] == true) == give then
		return officer:notify(say("licenceSame"), "warning")
	end
	held[kind] = give or nil
	local ok, reason = target:setMeta("licences", held)
	if not ok then
		return officer:notify(Jobs.why(reason), "error")
	end
	local licence = Jobs.name("licences", kind)
	officer:notify(
		say(give and "licenceGiven" or "licenceTaken", { name = target.fullname, licence = licence }),
		"success"
	)
	target:notify(say(give and "youGotLicence" or "youLostLicence", { licence = licence }), give and "success" or "warning")
end

XEL.registerCommand("licence", {
	help = function() return say("helpLicence") end,
	playersOnly = true,
	args = {
		{ name = "action", type = "string", help = "give or remove" },
		{ name = "player", type = "player" },
		{ name = "type", type = "string", help = licence_list() },
	},
}, function(ctx, args)
	Jobs.licence(ctx.player, args.player, args.action, args.type)
end)
