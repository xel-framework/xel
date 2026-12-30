-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- An app in the game's own phone (Config.phoneApp): what they have to pay, paid from there, and the bills they wrote.
-- It is one of the phone's stock screens with our words in it (the platform's `phone`), not a page. The server says which
-- bills there are, and checks everything that is asked from here.

if not Config.phoneApp or type(phone) ~= "table" or type(phone.app_add) ~= "function" then
	return
end

local APP = "bills"
local SCREEN = "a4feb6f7" -- the stock screen it borrows: a head of two lines, two rows, and the list its second row opens
local HEAD, UNDER, FIRST, SECOND = "0C7108C0", "8C61189D", "BF03BCA5", "26806143" -- its words, by the game's labels
local ROWS = 11 -- of the list, no more
local LONGEST = 24 -- letters of a name or a reason in a row
local AGAIN = 3 -- seconds before the bills are asked for again

local id = nil -- the tile's, once it is there
local ICON = 10 -- times our icon is asked for at once; then one time in ICON
local picture, bare = nil, nil -- our icon's key; how often it was asked for, until the tile has it
local asked = -math.huge
local shown = nil -- the words the screen has: only what changed goes to the phone
local bills = { owe = {}, wrote = {} } -- what the server said last
local page = {} -- the list as it is: {its words, what choosing it does?}
local deep = false -- the list shows one bill, or those they wrote: it stays until they go back
local waiting = false -- for the server, after something was chosen

local function say(key: string, values): string
	local ok, lang = pcall(XEL.language, Config.locale)
	local words = ok and Config.text[lang] or Config.text.en
	return ((words[key] or Config.text.en[key]):gsub("{(%w+)}", values or {}))
end

-- Cut between two letters, never inside one.
local function cut(text): string
	text = tostring(text)
	local stop = utf8.len(text) and utf8.len(text) > LONGEST and utf8.offset(text, LONGEST) or nil
	return if stop then text:sub(1, stop - 1) .. "..." else text
end

local function total(some): number
	local sum = 0
	for _, bill in some do
		sum += bill.amount
	end
	return sum
end

-- Whether their job writes bills, for the words only: the server asks again.
local function writes(): boolean
	local job = XEL.player and XEL.player.job
	local rule = job and Config.jobs[job.name]
	return rule ~= nil and job.onDuty == true and (job.grade and job.grade.level or 0) >= (rule.grade or 0)
end

local function show(rows, from: number?)
	local first = from or 1
	local more = #rows - first + 1 > ROWS
	page = table.move(rows, first, math.min(#rows, first + ROWS - (more and 2 or 1)), 1, {})
	if more then
		table.insert(page, { say("phoneMore"), function() show(rows, first + ROWS - 1) end })
	end
	local words = {}
	for i, row in page do
		words[i] = row[1]
	end
	pcall(phone.screen_list, APP, words)
end

local root -- the first rows of the list, below

-- The screen reads its words when it opens: they are ready before.
local function head()
	if not id or not XEL.player then
		return
	end
	local owe = bills.owe
	local first = if writes() then say("phoneWrite") elseif owe[1] then say("phoneOldest", { from = cut(owe[1].from), amount = XEL.money(owe[1].amount) }) else say("phoneNone")
	local lines = {
		[HEAD] = XEL.money(total(owe)),
		[UNDER] = if #owe == 0 then say("phoneNone") else say("phoneCount", { count = #owe }),
		[FIRST] = first,
		[SECOND] = say("phoneList"),
	}
	local key = `{lines[HEAD]}\n{lines[UNDER]}\n{first}`
	if key ~= shown and pcall(phone.screen_texts, APP, lines) then
		shown = key
	end
end

local function take(new)
	if id and type(new) == "table" and type(new.owe) == "table" and type(new.wrote) == "table" then
		bills = new
		head()
		if not deep then
			root()
		end
	end
end

-- Something chosen: what it became comes back with the bills as they are now.
local function send(name: string, bill: string, account: string?)
	if waiting then
		return
	end
	waiting = true
	show({ { say("slowDown") } })
	local function done(new)
		waiting, deep = false, false
		take(new or bills)
	end
	if account then
		XEL.callback(name, bill, account, done)
	else
		XEL.callback(name, bill, done)
	end
end

local function lines_of(bill, other: string)
	return { { `{XEL.money(bill.amount)}  {bill.what}` }, { `{other}, {bill.age}` } }
end

local function open_owed(bill)
	deep = true
	local rows = lines_of(bill, bill.from)
	for _, account in Config.accounts do
		local have = XEL.player and XEL.player.money and XEL.player.money[account] or 0
		local words = (Config.text[XEL.language(Config.locale)] or Config.text.en).payWith or Config.text.en.payWith
		local label = `{words[account] or account} ({XEL.money(have)})`
		if have >= bill.amount then
			table.insert(rows, { label, function() send("pay", bill.id, account) end })
		else
			table.insert(rows, { `{label}: {say("phoneShort")}` })
		end
	end
	table.insert(rows, { say("phoneBack"), function() root() end })
	show(rows)
end

local function open_written(bill)
	deep = true
	local rows = lines_of(bill, bill.to)
	table.insert(rows, { say("cancel"), function() send("cancel", bill.id) end })
	table.insert(rows, { say("phoneBack"), function() root() end })
	show(rows)
end

local function row_of(bill, who: string, open)
	return if bill.busy then { `{cut(who)}: {say("being")}` } else { `{XEL.money(bill.amount)}  {cut(who)}: {cut(bill.what)}`, function() open(bill) end }
end

function root()
	deep = false
	local rows = {}
	if #bills.wrote > 0 then
		table.insert(rows, { `{say(bills.boss and "owedCompany" or "owedYou")}: {XEL.money(total(bills.wrote))} »`, function()
			deep = true
			local theirs = {}
			for _, bill in bills.wrote do
				table.insert(theirs, row_of(bill, bill.to, open_written))
			end
			table.insert(theirs, { say("phoneBack"), function() root() end })
			show(theirs)
		end })
	end
	for _, bill in bills.owe do
		table.insert(rows, row_of(bill, bill.from, open_owed))
	end
	if #bills.owe == 0 then
		table.insert(rows, { say("phoneNone") })
	end
	show(rows)
end

local function ask()
	if now() - asked < AGAIN or waiting then
		return
	end
	asked = now()
	XEL.callback("bills", function(new)
		if not waiting then
			take(new) -- nothing: what is there stays
		end
	end)
end

-- After a restart or a cut the last one's picture may not be gone yet: asked again until the game takes ours.
local function dress()
	bare += 1
	if bare > ICON and bare % ICON ~= 0 then
		return
	end
	if not picture then
		local made, key = pcall(phone.picture, "bills", PHONE_ICON)
		picture = made and type(key) == "string" and key or nil
	end
	if picture then
		bare = nil
		pcall(phone.app_icon, APP, picture)
	end
end

local function add()
	if id and bare then
		dress()
	end
	local ok, there = pcall(phone.available)
	if id or not ok or not there or not XEL.isLoaded() then
		return
	end
	local fine, tile = pcall(phone.app_add, APP, say("title"), SCREEN, SCREEN, 1001) -- its icon too, until ours is in; after xel_banking's
	if not fine or type(tile) ~= "string" then
		return
	end
	id, shown = tile, nil
	bare = 0
	dress()
	pcall(phone.capture, id) -- a row chosen is ours, never the stock screen's
	pcall(phone.screen_rows, APP, 0)
	take({ owe = {}, wrote = {} })
	ask()
end

-- Another character: nothing of the last one's stays in the phone.
local function remove()
	if id then
		id, waiting, deep, asked = nil, false, false, -math.huge
		bare = nil
		pcall(phone.app_remove, APP)
	end
end

XEL.on("playerLoaded", add)
XEL.on("playerUnloaded", remove)
XEL.on("jobChanged", function()
	head()
	asked = -math.huge -- the bills of another company
	if id then
		ask()
	end
end)
set_interval(2000, add) -- the phone's own screens may not be there yet when they arrive

-- A bill came, was paid or cancelled.
net.on("xel_bills:changed", function()
	asked = -math.huge
	if id then
		ask()
	end
end)

on("tick", function()
	if not id then
		return
	end
	local ok, events = pcall(phone.events)
	for _, e in ok and type(events) == "table" and events or {} do
		if e.app ~= id then
			continue
		elseif e.kind == "focus" or e.kind == "launch" then
			ask() -- as soon as they are on the tile: there when the list opens
		elseif e.kind == "back" or e.kind == "exit" then
			if not waiting then
				root()
			end
		elseif e.kind == "select" and e.list then
			local row = page[(tonumber(e.index) or -1) + 1]
			if row and row[2] and not waiting then
				row[2]()
			end
		elseif e.kind == "select" and e.index == 0 and writes() then
			net.emit("xel_bills:write")
		end
	end
end)
