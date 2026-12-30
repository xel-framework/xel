-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- What the files of the phone's server side share: its database, the texts, rates, and the way a game's questions come in.
--
-- The database is what counts: nothing said to have been saved is only in memory. What somebody carries (their phone,
-- their SIM) is looked up in their pockets each time, never believed from an earlier look.

Phone = { ready = false }

local words = XEL.texts(Config.serverText, Config.locale)
Phone.say = words.say

function Phone.why(reason: string): string
	local text = words.get("reasons", reason) or words.get("reasons", "failed")
	return (text:gsub("{example}", Phone.example or ""))
end

-- Every reason in the server's language: the screens show them.
function Phone.reasons()
	local out = {}
	for reason in Config.serverText.en.reasons do
		out[reason] = Phone.why(reason)
	end
	return out
end

---------------------------------------------------------------------------
-- The database
---------------------------------------------------------------------------

-- The platform takes 64 jobs of a resource at once and refuses the next: a notice to everybody is more than that.
local MOST = 40
local jobs, first, running = {}, 1, 0

local function pump()
	while running < MOST and jobs[first] do
		local job = jobs[first]
		jobs[first] = nil
		first += 1
		running += 1
		job(function()
			running -= 1
			pump()
		end)
	end
	if not jobs[first] then
		first = 1
	end
end

-- Waits. The answer, or nil and why.
local function ask(kind: string, what, values)
	return XEL.await(function(resolve)
		local at = first
		while jobs[at] do
			at += 1
		end
		jobs[at] = function(done)
			local function answer(result, problem)
				done()
				if problem then
					print(`database: {problem}`)
					return resolve(nil, "database")
				end
				resolve(result)
			end
			if kind == "transaction" then
				db.transaction(what, answer)
			else
				db[kind](what, values or {}, answer)
			end
		end
		pump()
	end)
end

local function plain(row)
	for k, v in row do
		if v == db.NULL then
			row[k] = nil
		end
	end
	return row
end

local Store = {}
Phone.store = Store

function Store.run(sql: string, values): boolean
	local _, why = ask("run", sql, values)
	return why == nil
end

-- All of them or none. list = {{sql, values}, ...}
function Store.together(list): boolean
	local statements = {}
	for i, one in list do
		statements[i] = { query = one[1], values = one[2] or {} }
	end
	return ask("transaction", statements) == true
end

function Store.all(sql: string, values)
	local rows, why = ask("all", sql, values)
	if not rows then
		return nil, why
	end
	for _, row in rows do
		plain(row)
	end
	return rows
end

-- nil and nothing else: there is no such row.
function Store.one(sql: string, values)
	local rows, why = Store.all(sql, values)
	return rows and rows[1], why
end

-- The statement that takes away the oldest rows of a kind when there are more than `most`. `where` says which kind, with
-- `values`. slowly: two at a time, so that a limit that was made smaller doesn't empty what was there at a stroke.
function Store.last(from: string, where: string, values, most: number, slowly: boolean?)
	local all = {}
	for _ = 1, if slowly then 3 else 2 do
		for _, value in values do
			table.insert(all, value)
		end
	end
	if slowly then
		return {
			`DELETE FROM {from} WHERE {where} AND at IN (SELECT at FROM {from} WHERE {where} ORDER BY at LIMIT (SELECT CASE `
				.. `WHEN COUNT(*) > {most + 1} THEN 2 WHEN COUNT(*) > {most} THEN 1 ELSE 0 END FROM {from} WHERE {where}))`,
			all,
		}
	end
	return { `DELETE FROM {from} WHERE {where} AND at <= (SELECT at FROM {from} WHERE {where} ORDER BY at DESC LIMIT 1 OFFSET {most})`, all }
end

-- For a value that may be missing.
function Store.maybe(value)
	return if value == nil then db.NULL else value
end

-- The phone's lists are read a page at a time: its screen takes 24 rows, and two are for going on and back.
Store.PAGE = 22
Store.LAST = 9007199254740991 -- later than anything

-- Rows asked for with one more than a page holds: those of the page, and whether there are others.
function Store.page(rows, most: number, shown)
	local out = {}
	for i = 1, math.min(#rows, most) do
		out[i] = shown(rows[i])
	end
	return out, #rows > most
end

---------------------------------------------------------------------------
-- Small things
---------------------------------------------------------------------------

-- When something was written, in milliseconds. Never the same twice, so it is its name too.
local last = 0
function Phone.stamp(): number
	last = math.max(last + 1, os.time() * 1000)
	return last
end

local LETTERS = "abcdefghijklmnopqrstuvwxyz0123456789"
function Phone.id(): string
	local out = {}
	for i = 1, 16 do
		local at = math.random(1, #LETTERS)
		out[i] = LETTERS:sub(at, at)
	end
	return table.concat(out)
end

function Phone.isId(value: any): boolean
	return type(value) == "string" and #value == 16 and value:match("^[a-z0-9]+$") ~= nil
end

function Phone.isStamp(value: any): boolean
	return type(value) == "number" and XEL.int(value, 1) ~= nil
end

-- Letters nobody sees, or that turn the line around.
local HIDDEN = {
	{ 0x7F, 0x9F }, { 0xAD, 0xAD }, { 0x034F, 0x034F }, { 0x061C, 0x061C }, { 0x115F, 0x1160 }, { 0x17B4, 0x17B5 },
	{ 0x180B, 0x180F }, { 0x200B, 0x200C }, { 0x200E, 0x200F }, { 0x2028, 0x202E }, { 0x2060, 0x206F }, { 0x2800, 0x2800 },
	{ 0x3164, 0x3164 }, { 0xFEFF, 0xFEFF }, { 0xFFA0, 0xFFA0 }, { 0xFFF0, 0xFFFB }, { 0xE0000, 0xE0FFF },
}

-- What a player typed, fit to keep: the text ("" for nothing), or nil and why.
function Phone.text(value: any, most: number): (string?, string?)
	if value == nil then
		return ""
	elseif type(value) ~= "string" then
		return nil, "invalid"
	elseif #value > most * 4 then
		return nil, "too_long" -- before anything walks it
	elseif not utf8.len(value) then
		return nil, "invalid"
	end
	local out = {}
	for _, code in utf8.codes(value) do
		local hidden = false
		for _, r in HIDDEN do
			if code >= r[1] and code <= r[2] then
				hidden = true
				break
			end
		end
		if not hidden then
			table.insert(out, if code < 32 then " " else utf8.char(code))
		end
	end
	local text = XEL.trim(table.concat(out))
	if utf8.len(text) > most then
		return nil, "too_long"
	end
	return text
end

-- A name as it is sorted and looked for: small letters without their accents, the same in every database.
local PLAIN = {}
for base, letters in {
	a = "àáâãäåāăąÀÁÂÃÄÅĀĂĄ", c = "çćčÇĆČ", d = "ďđðĎĐÐ", e = "èéêëēėęěÈÉÊËĒĖĘĚ", g = "ğĞ", i = "ìíîïīįıÌÍÎÏĪĮİ", l = "łľŁĽ", n = "ñńňÑŃŇ",
	o = "òóôõöøōőÒÓÔÕÖØŌŐ", r = "řŕŘŔ", s = "śšşșŚŠŞȘ", t = "ťţțŤŢȚ", u = "ùúûüūůűųÙÚÛÜŪŮŰŲ", y = "ýÿÝŸ", z = "źžżŹŽŻ", ae = "æÆ", oe = "œŒ", ss = "ß",
} do
	for _, code in utf8.codes(letters) do
		PLAIN[code] = base
	end
end
function Phone.plain(text: string): string
	local out = {}
	for _, code in utf8.codes(text) do
		if code < 0x0300 or code > 0x036F then -- an accent written apart
			table.insert(out, PLAIN[code] or utf8.char(code))
		end
	end
	return table.concat(out):lower()
end

-- Whether they may once more. By character, not by player number: leaving and coming back changes nothing.
local used = {} -- "key:citizen id" -> when, oldest first
function Phone.allow(who: string, key: string, rate): boolean
	local name, t = `{key}:{who}`, now()
	local list = used[name]
	if not list then
		list = {}
		used[name] = list
	end
	list.span = rate[2]
	while list[1] and list[1] + rate[2] <= t do
		table.remove(list, 1)
	end
	if #list >= rate[1] then
		return false
	end
	table.insert(list, t)
	return true
end
set_interval(60000, function()
	local t = now()
	for name, list in used do
		if not list[1] or list[#list] + list.span <= t then
			used[name] = nil
		end
	end
end)

-- Waits. Runs `fn` when nothing else with that key is under way: a count, then what it allows, with nobody in between.
local turns = {}
function Phone.inTurn(key: string, fn)
	while turns[key] do
		XEL.wait(20)
	end
	turns[key] = true
	local ok, problem = pcall(fn)
	turns[key] = nil
	if not ok then
		error(problem, 0)
	end
end

function Phone.push(player, event: string, ...)
	if player and player.source then
		net.emit(player.source, "xel_phone:" .. event, ...)
	end
end

-- Whether their hands are free for a phone.
function Phone.able(player): boolean
	return player:isStillHere() and not player.metadata.isDead and not player.metadata.cuffed
end

---------------------------------------------------------------------------
-- A question from a game
---------------------------------------------------------------------------

-- fn(player, line, ...): `line` is what they carry now (Phone.look). Everything after it comes from a player's game.
-- rule: rate = {count, seconds}; sim: it needs a number. "write": and the line has to be in their name, for anything that changes or
-- uses it. "read": whoever carries the card may, so it changes nothing at all. true: nothing of the card's is touched.
function Phone.answer(name: string, rule, fn)
	XEL.registerCallback(name, function(player, ...)
		if not Phone.ready then
			return nil, "not_ready"
		elseif not Phone.able(player) then
			return nil, "unable"
		elseif not Phone.allow(player.citizenid, if rule.rate then name else "read", rule.rate or Config.reads) then
			return nil, "slow_down"
		end
		local line, why = Phone.look(player)
		if not line then
			return nil, why
		elseif not line.item then
			return nil, "no_phone"
		elseif rule.sim and not line.number then
			return nil, Phone.whyNoNumber(line)
		elseif rule.sim == "write" and not line.mine then
			return nil, "not_yours"
		end
		return fn(player, line, ...)
	end)
end
