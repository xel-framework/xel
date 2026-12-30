-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Bills. Unpaid ones are in this resource's own database and all in memory; one that is
-- paid or cancelled is gone from both, and the journals of the core keep the payment.
--
-- The money moves in the core's database and the bill in ours, so a server killed in
-- between could ask for it twice. A bill is therefore marked before its money moves, and
-- one still marked afterwards is looked up in the person's journal, where its number is.

local english = Config.text.en

local function texts()
	return Config.text[XEL.language(Config.locale)] or english
end

local function say(key: string, values): string
	return ((texts()[key] or english[key]):gsub("{(%w+)}", values or {}))
end

-- The core's short reason, in words.
local function why(reason): string
	local list = texts().reasons or english.reasons
	return list[tostring(reason)] or english.reasons[tostring(reason)] or list.other
end

-- id -> {id, citizenid, name, job, writer, writerName, amount, what, at, busy?, unsure?}
-- busy: being paid or cancelled, nobody else touches it. unsure: the core gave no answer.
local bills = {}
local loaded = false

local function company(job: string): string
	local def = XEL.shared.jobs[job]
	return def and def.label or job
end

---------------------------------------------------------------------------
-- The database
---------------------------------------------------------------------------

-- Waits. Whether it was written.
local function write(sql: string, values): boolean
	local ok, problem = XEL.await(function(resolve)
		db.run(sql, values, function(_, problem)
			resolve(problem == nil, problem)
		end)
	end)
	if not ok then
		print(`database: {problem}`)
	end
	return ok == true
end

XEL.thread(function()
	local made = write([[CREATE TABLE IF NOT EXISTS xel_bills(id TEXT PRIMARY KEY, citizenid TEXT NOT NULL, name TEXT NOT NULL,
		job TEXT NOT NULL, writer TEXT NOT NULL, writer_name TEXT NOT NULL, amount BIGINT NOT NULL, what TEXT NOT NULL,
		at BIGINT NOT NULL, paying INTEGER NOT NULL)]], {})
	if made then
		write("UPDATE xel_bills SET job = 'cardealer' WHERE job = 'dealer'", {}) -- the job's old name
	end
	if made and Config.keepDays > 0 then
		write("DELETE FROM xel_bills WHERE paying = 0 AND at < ?", { os.time() - Config.keepDays * 86400 })
	end
	local rows, problem = XEL.await(function(resolve)
		db.all("SELECT * FROM xel_bills", {}, resolve)
	end)
	if not made or not rows then
		return print(`no bills until a restart: the database can't be read ({problem})`)
	end
	for _, row in rows do
		local unsure = tonumber(row.paying) == 1 or nil
		bills[row.id] = {
			id = row.id,
			citizenid = row.citizenid,
			name = row.name,
			job = row.job,
			writer = row.writer,
			writerName = row.writer_name,
			amount = tonumber(row.amount),
			what = row.what,
			at = tonumber(row.at),
			busy = unsure,
			unsure = unsure,
		}
	end
	loaded = true
end)

local LETTERS = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
local function new_id(): string
	local id
	repeat
		id = ""
		for _ = 1, 8 do
			local i = math.random(1, #LETTERS)
			id ..= LETTERS:sub(i, i)
		end
	until not bills[id]
	return id
end

-- The app in their phone (phone.luau) asks for the bills again.
local function changed(bill)
	for _, citizenid in { bill.citizenid, bill.writer } do
		local live = Config.phoneApp and XEL.getPlayerByCitizenId(citizenid)
		if live and live.source then
			net.emit(live.source, "xel_bills:changed")
		end
	end
end

-- Waits. A bill that counts from now on, or nil.
local function keep(bill)
	bills[bill.id] = bill
	local ok = write(
		"INSERT INTO xel_bills(id, citizenid, name, job, writer, writer_name, amount, what, at, paying) VALUES(?, ?, ?, ?, ?, ?, ?, ?, ?, 0)",
		{ bill.id, bill.citizenid, bill.name, bill.job, bill.writer, bill.writerName, bill.amount, bill.what, bill.at }
	)
	if not ok then
		bills[bill.id] = nil
		return nil
	end
	changed(bill)
	return bill
end

-- Oldest first.
local function list(check)
	local out = {}
	for _, bill in bills do
		if check(bill) then
			table.insert(out, bill)
		end
	end
	table.sort(out, function(a, b)
		return if a.at ~= b.at then a.at < b.at else a.id < b.id
	end)
	return out
end

local function tell(citizenid: string, text: string, kind: string?)
	local live = XEL.getPlayerByCitizenId(citizenid)
	if live then
		live:notify(text, kind, 8000)
	end
end

---------------------------------------------------------------------------
-- Paying
---------------------------------------------------------------------------

-- Waits. The part of who wrote it, out of what the company has just got.
local function give_share(bill)
	local rule = Config.jobs[bill.job]
	local part = math.floor(bill.amount * math.clamp(rule and rule.share or 0, 0, 100) / 100)
	if part <= 0 then
		return
	end
	local writer, reason = XEL.getCharacter(bill.writer) -- also when they are away
	local ok = false
	if writer then
		ok, reason = XEL.society.withdraw(bill.job, writer, Config.shareAccount, part, say("shareReason", { id = bill.id }))
	end
	if ok then
		tell(bill.writer, say("earned", { amount = XEL.money(part) }), "success")
	else
		print(`owed: {part} by the company {bill.job} to {bill.writerName} {bill.writer}, share of bill {bill.id}: {reason}`)
	end
end

-- Waits. The money is with the company: the bill goes.
local function close_paid(bill, shared: boolean?)
	bills[bill.id] = nil
	write("DELETE FROM xel_bills WHERE id = ?", { bill.id })
	changed(bill)
	local amount = XEL.money(bill.amount)
	tell(bill.citizenid, say("youPaid", { amount = amount, company = company(bill.job) }), "success")
	tell(bill.writer, say("paid", { name = bill.name, amount = amount }), "success")
	if not shared then
		give_share(bill)
	end
end

local function pay(player, bill, account: string)
	if bills[bill.id] ~= bill then
		return player:notify(say("gone"), "warning")
	elseif bill.busy then
		return player:notify(say("slowDown"), "warning")
	end
	bill.busy = true
	if not write("UPDATE xel_bills SET paying = 1 WHERE id = ?", { bill.id }) then
		bill.busy = nil
		return player:notify(say("notReady"), "error")
	end
	local ok, reason = XEL.society.deposit(bill.job, player, account, bill.amount, say("payReason", { id = bill.id, what = bill.what }))
	if ok then
		return close_paid(bill)
	elseif reason == "timeout" then
		bill.unsure = true
		return player:notify(say("unsure"), "warning")
	end
	write("UPDATE xel_bills SET paying = 0 WHERE id = ?", { bill.id })
	bill.busy = nil
	player:notify(why(reason), "error")
end

-- Waits. Whether this bill is in someone's journal; nil: not known.
local function in_journal(citizenid: string, id: string): boolean?
	local who, reason = XEL.getCharacter(citizenid)
	if not who then
		return if reason == "not_found" then false else nil
	end
	local moves = who:getTransactions(nil, 200)
	if not moves then
		return nil
	end
	for _, m in moves do
		if type(m.reason) == "string" and m.reason:find(id, 1, true) then
			return true
		end
	end
	return false
end

local function settle(bill)
	bill.unsure = nil -- one look at a time
	local paid = in_journal(bill.citizenid, bill.id)
	if paid then
		local shared = in_journal(bill.writer, bill.id)
		if shared ~= nil then
			print(`bill {bill.id} of {bill.name} was paid: settled`)
			return close_paid(bill, shared)
		end
	elseif paid == false and write("UPDATE xel_bills SET paying = 0 WHERE id = ?", { bill.id }) then
		bill.busy = nil
		return
	end
	bill.unsure = true
end

set_interval(15000, function()
	for _, bill in list(function(b) return b.unsure end) do
		if XEL.isReady then
			XEL.thread(settle, bill)
		end
	end
end)

-- The accounts, as rows of a menu. Too little on one: greyed.
local function ways(player, bill)
	local items = {}
	for _, account in Config.accounts do
		local have = player:getMoney(account)
		table.insert(items, {
			label = (texts().payWith or english.payWith)[account] or account,
			right = XEL.money(have),
			icon = account,
			disabled = have < bill.amount,
			value = account,
			short = `{(texts().payWith or english.payWith)[account] or account} ({XEL.money(bill.amount)})`,
		})
	end
	return items
end

local function headline(bill): (string, string)
	return say("billTitle", { amount = XEL.money(bill.amount) }),
		say("billFrom", { what = bill.what, name = bill.writerName, company = company(bill.job) })
end

---------------------------------------------------------------------------
-- /bill
---------------------------------------------------------------------------

local asking = {} -- citizen id -> true: a bill is in front of them
local refusals = {} -- "writer>person" -> until when

-- Whether they may write a bill now, and to `target`; else they are told. Asked before each
-- wait and after it.
local function may(player, target): boolean
	if not player.source or XEL.getPlayer(player.source) ~= player then
		return false
	end
	local job = player.job
	local rule = Config.jobs[job.name]
	local def = XEL.shared.jobs[job.name]
	local no, values = nil, nil
	if not loaded then
		no = "notReady"
	elseif not rule then
		no = "notYourJob"
	elseif not job.onDuty then
		no = "offDuty"
	elseif job.grade.level < (rule.grade or 0) then
		no = "lowGrade"
	elseif not def or not def.society then
		no = "noCompany"
	elseif player.metadata.isDead or player.metadata.cuffed then
		no = "unable"
	elseif #list(function(b) return b.writer == player.citizenid end) >= Config.written then
		no, values = "youTooMany", { count = Config.written }
	elseif target then
		values = { name = target.fullname, count = Config.open }
		if not table.find(XEL.nearbyPlayers(player.source, Config.reach), target) then
			no = "tooFar"
		elseif target.metadata.isDead then
			no = "isDown"
		elseif asking[target.citizenid] then
			no = "busy"
		elseif (refusals[`{player.citizenid}>{target.citizenid}`] or 0) > now() then
			no = "saidNo"
		elseif #list(function(b) return b.citizenid == target.citizenid and b.job == job.name end) >= Config.open then
			no = "tooMany"
		end
	end
	if no then
		player:notify(say(no, values), "error")
	end
	return no == nil
end

-- What someone owes a job's company without having been asked here: a fine they wouldn't pay (xel_jobs). It is in their
-- bills from now on. Whether it could be taken.
provide("owe", function(writer, target, amount, what)
	local from, to = XEL.getPlayer(writer), XEL.getPlayer(target)
	local job = from and from.job.name
	local def = job and XEL.shared.jobs[job]
	if not loaded or not from or not to or not def or not def.society then
		return false
	elseif type(amount) ~= "number" or amount % 1 ~= 0 or amount < 1 or amount > 1e9 or type(what) ~= "string" then
		return false
	end
	local bill = {
		id = new_id(), citizenid = to.citizenid, name = to.fullname, job = job, writer = from.citizenid,
		writerName = from.fullname, amount = amount, what = what, at = os.time(),
	}
	bills[bill.id] = bill -- before the wait: its number is taken
	XEL.thread(keep, bill)
	return true
end)

-- Waits for what they do with it. `must`: it counts already, and there is no way to say no.
local function present(player, target, bill, must: boolean)
	local items = ways(target, bill)
	table.insert(items, { label = say("later"), description = say("laterHelp"), icon = "clock", value = "later" })
	if not must then
		table.insert(items, { label = say("refuse"), icon = "cross", value = "refuse" })
	end
	local title, from = headline(bill)
	player:notify(say("asked", { name = bill.name }))
	target:notify(`{title}: {from}`, "info", 10000) -- the game's list has no title: what for, and whose
	local choice = target:menu({ title = title, subtitle = from, items = items, timeout = Config.wait, game = true })
	if not must then
		if not choice or choice == "refuse" then
			refusals[`{bill.writer}>{bill.citizenid}`] = now() + Config.refusedPause
			player:notify(say("refused", { name = bill.name }), "warning")
			return target:notify(say("youRefused"))
		elseif not keep(bill) then
			player:notify(say("notReady"), "error")
			return target:notify(say("notReady"), "error")
		end
	end
	if choice and choice ~= "later" then
		pay(target, bill, choice)
	end
	-- Later, no money after all, or no answer to one they can't refuse.
	if bills[bill.id] == bill and not bill.busy then
		target:notify(say("youKept"))
		player:notify(say("kept", { name = bill.name }))
	end
end

-- `to`: who it is for, already chosen (the job menu: the nearest). Without it the form asks, among those near.
local function write_bill(player, to)
	if not may(player, to) then
		return
	end
	local people = {}
	if not to then
		for _, p in XEL.nearbyPlayers(player.source, Config.reach) do
			table.insert(people, { value = p.citizenid, label = `{p.fullname} (#{p.source})` })
		end
		if #people == 0 then
			return player:notify(say("nobodyNear"), "warning")
		end
	end
	local job = player.job.name
	local fields = {
		{ name = "amount", label = say("amount"), type = "number", min = Config.min, max = Config.jobs[job].max, required = true },
		{ name = "what", label = say("what"), type = "text", min = 1, max = Config.length, required = true },
	}
	if not to then
		table.insert(fields, 1, { name = "who", label = say("who"), type = "select", options = people, default = people[1].value, required = true })
	end
	local form = player:input({ title = say("form"), text = to and `{company(job)}: {to.fullname}` or company(job), fields = fields })
	if not form or not player.source then
		return
	end
	local target = if to then (to.source and XEL.getPlayer(to.source) == to and to or nil) else XEL.getPlayerByCitizenId(form.who)
	local what = XEL.trim(form.what)
	if not target then
		return player:notify(say("nobodyNear"), "warning")
	elseif what == "" then
		return player:notify(say("noReason"), "error")
	elseif player.job.name ~= job then
		return player:notify(say("notYourJob"), "error") -- the limits were another company's
	elseif not may(player, target) then
		return
	elseif not XEL.cooldown(player.source, "bill", Config.pause) then
		return player:notify(say("slowDown"), "warning")
	end

	local bill = {
		id = new_id(),
		citizenid = target.citizenid,
		name = target.fullname,
		job = job,
		writer = player.citizenid,
		writerName = player.fullname,
		amount = form.amount,
		what = what,
		at = os.time(),
	}
	asking[bill.citizenid] = true
	local ok, problem = pcall(function()
		local must = Config.jobs[job].refuse == false
		-- Kept before they see it: leaving the server is no way out.
		if must and not keep(bill) then
			return player:notify(say("notReady"), "error")
		end
		present(player, target, bill, must)
	end)
	asking[bill.citizenid] = nil
	if not ok then
		error(problem, 0)
	end
end

XEL.registerCommand("bill", { help = function() return say("helpBill") end, playersOnly = true }, function(ctx)
	write_bill(ctx.player, nil)
end)

-- In the job menu of every job that writes bills and doesn't say `menu = false`, for the nearest person.
local billing = {}
for job, rule in Config.jobs do
	if rule.menu ~= false then
		table.insert(billing, job)
	end
end
table.sort(billing)
if #billing > 0 then
	XEL.registerAction("bill", {
		label = function() return say("menuBill") end,
		description = function() return say("helpBill") end,
		icon = "paper",
		jobs = billing,
		target = "player",
		reach = Config.reach,
		order = 90,
	}, write_bill)
end

set_interval(600000, function()
	for pair, till in table.clone(refusals) do
		if till <= now() then
			refusals[pair] = nil
		end
	end
end)

---------------------------------------------------------------------------
-- /bills
---------------------------------------------------------------------------

local function age(bill): string
	local days = math.max(0, (os.time() - bill.at) // 86400)
	return days == 0 and say("today") or say("days", { count = days })
end

local function total(some): string
	local sum = 0
	for _, bill in some do
		sum += bill.amount
	end
	return XEL.money(sum)
end

local function rows(some, describe)
	local items = {}
	for _, bill in some do
		table.insert(items, {
			label = describe(bill),
			description = `{bill.what}, {age(bill)}`,
			right = bill.busy and say("being") or XEL.money(bill.amount),
			icon = "paper",
			disabled = bill.busy,
			value = bill,
		})
	end
	return items
end

-- Those they may look at and cancel: the company's for its boss, else their own.
local function written(player)
	local job = player.job
	return list(function(b)
		return b.job == job.name and (job.grade.isBoss == true or b.writer == player.citizenid)
	end)
end

-- The bill they want to cancel, or nil when they step back.
local function to_cancel(player)
	local some = written(player)
	local bill = player:menu({
		title = say(player.job.grade.isBoss and "owedCompany" or "owedYou"),
		subtitle = total(some),
		items = rows(some, function(b)
			return player.job.grade.isBoss and `{b.name} ({b.writerName})` or b.name
		end),
	})
	if not bill then
		return nil
	end
	local title, from = headline(bill)
	local choice = player:menu({
		title = title,
		subtitle = from,
		items = { { label = say("cancel"), description = say("cancelHelp", { name = bill.name }), icon = "cross", value = true } },
	})
	return if choice then bill else to_cancel(player)
end

local function cancel(player, bill)
	if not player.source then
		return
	elseif bills[bill.id] ~= bill or bill.busy or not table.find(written(player), bill) then
		return player:notify(say("gone"), "warning")
	end
	bill.busy = true
	if not write("DELETE FROM xel_bills WHERE id = ?", { bill.id }) then
		bill.busy = nil
		return player:notify(say("notReady"), "error")
	end
	bills[bill.id] = nil
	changed(bill)
	print(`bill {bill.id} of {bill.name}, {bill.amount} to {bill.job}, cancelled by {player.fullname} {player.citizenid}`)
	player:notify(say("cancelled"), "success")
	tell(bill.citizenid, say("youCancelled", { company = company(bill.job), amount = XEL.money(bill.amount), what = bill.what }))
end

-- False when they step back.
local function owed(player): boolean
	local bill = to_cancel(player)
	if not bill then
		return false
	end
	cancel(player, bill)
	return true
end

local function debts_of(citizenid: string)
	return list(function(b)
		return b.citizenid == citizenid
	end)
end

XEL.registerCommand("bills", { help = function() return say("helpBills") end, playersOnly = true }, function(ctx)
	local player = ctx.player
	if not loaded then
		return player:notify(say("notReady"), "error")
	end
	while player.source do
		local mine, theirs = debts_of(player.citizenid), written(player)
		if #mine == 0 and #theirs == 0 then
			return player:notify(say("nothing"))
		end
		local items = rows(mine, function(b)
			return company(b.job)
		end)
		if #theirs > 0 then
			table.insert(items, 1, {
				label = say(player.job.grade.isBoss and "owedCompany" or "owedYou"),
				right = total(theirs),
				icon = "people",
				value = "owed",
			})
		end
		local choice = player:menu({ title = say("title"), subtitle = say("toPay", { amount = total(mine) }), items = items })
		if not choice then
			return
		elseif choice == "owed" then
			if owed(player) then
				return
			end
		else
			local title, from = headline(choice)
			local account = player:menu({ title = title, subtitle = from, items = ways(player, choice) })
			if account then
				return player.source and pay(player, choice, account)
			end
		end
	end
end)

XEL.on("playerLoaded", function(player)
	local mine = debts_of(player.citizenid)
	if #mine > 0 and XEL.cooldown(player.source, "waiting", 60) then
		player:notify(say("waiting", { count = #mine, amount = total(mine) }), "warning", 10000)
	end
end)

---------------------------------------------------------------------------
-- The app in the game's phone (phone.luau). What it sends is a wish: the same checks as for /bill and /bills.
---------------------------------------------------------------------------

-- What the app shows: only their own to pay, and those they may cancel.
local function phone_list(player)
	local function short(some)
		local out = {}
		for _, bill in some do
			table.insert(out, {
				id = bill.id,
				from = company(bill.job),
				to = bill.name,
				what = bill.what,
				amount = bill.amount,
				age = age(bill),
				busy = bill.busy,
			})
		end
		return out
	end
	return { owe = short(debts_of(player.citizenid)), wrote = short(written(player)), boss = player.job.grade.isBoss == true }
end

if Config.phoneApp then
	XEL.registerCallback("bills", function(player)
		return if loaded and XEL.cooldown(player.source, "phone", 0.5) then phone_list(player) else nil
	end)

	XEL.registerCallback("pay", function(player, id, account)
		local bill = type(id) == "string" and bills[id]
		if not loaded or not table.find(Config.accounts, account) then
			return nil
		elseif not XEL.cooldown(player.source, "phoneDo", 0.5) then
			player:notify(say("slowDown"), "warning")
		elseif not bill or bill.citizenid ~= player.citizenid then
			player:notify(say("gone"), "warning")
		else
			pay(player, bill, account)
		end
		return if player.source then phone_list(player) else nil
	end)

	XEL.registerCallback("cancel", function(player, id)
		if not loaded or type(id) ~= "string" then
			return nil
		elseif not XEL.cooldown(player.source, "phoneDo", 0.5) then
			player:notify(say("slowDown"), "warning")
		else
			cancel(player, bills[id] or {})
		end
		return if player.source then phone_list(player) else nil
	end)

	net.on("xel_bills:write", function(source)
		local player = XEL.getPlayer(source)
		if player and XEL.cooldown(source, "phoneDo", 0.5) then
			XEL.thread(write_bill, player, nil)
		end
	end)
end
