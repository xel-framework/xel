-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Which phone somebody takes out, and which number is theirs. A number is written on a SIM card, an item: it goes where the
-- card goes. Contacts, messages and the calls list belong to the number, so they go with it; photos, notices and the
-- account on the network belong to the character.

local Store, say = Phone.store, Phone.say

Phone.tables = { -- made in this order when the resource starts
	-- Every number ever given: a row is never taken away, so none is given twice.
	"CREATE TABLE IF NOT EXISTS xel_phone_numbers(digits TEXT PRIMARY KEY, number TEXT NOT NULL, at BIGINT NOT NULL)",
	[[CREATE TABLE IF NOT EXISTS xel_phone_people(citizenid TEXT PRIMARY KEY, item TEXT, number TEXT, off INTEGER NOT NULL,
		wallpaper TEXT, had_sim INTEGER NOT NULL)]],
}

---------------------------------------------------------------------------
-- Numbers
---------------------------------------------------------------------------

local FORMAT = Config.numberFormat
do
	local _, places = tostring(FORMAT):gsub("#", "")
	if type(FORMAT) ~= "string" or places < 4 or #FORMAT > 20 then
		print(`Config.numberFormat "{FORMAT}" needs at least 4 # and 20 characters at most: "5##-####" is used`)
		FORMAT = "5##-####"
	end
end

local function digits_of(text: string): string
	return (text:gsub("%D", ""))
end

local known = {} -- digits -> the number as it is shown

-- As the format writes them; nil when they aren't a number of that kind.
local function written(digits: string): string?
	local at, fits = 0, true
	local number = FORMAT:gsub("[#%d]", function(sign)
		at += 1
		local digit = digits:sub(at, at)
		fits = fits and digit ~= "" and (sign == "#" or sign == digit)
		return digit
	end)
	return if fits and at == #digits then number else nil
end

-- A number, to show what one looks like.
do
	local next_ = 0
	Phone.example = FORMAT:gsub("#", function()
		next_ = next_ % 9 + 1
		return tostring(next_)
	end)
end

-- Waits. The number a player means by what they typed or sent, or nil and why. One nobody has is a number like any other: were it
-- said, trying them all would tell who has a phone.
function Phone.number(value: any): (string?, string?)
	if type(value) ~= "string" or #value > 40 then
		return nil, "invalid"
	end
	local digits = digits_of(value)
	if digits == "" then
		return nil, "invalid"
	elseif known[digits] then
		return known[digits]
	end
	local row, why = Store.one("SELECT number FROM xel_phone_numbers WHERE digits = ?", { digits })
	if not row then
		local number = if why then nil else written(digits)
		return number, if number then nil else why or "unknown_number"
	end
	known[digits] = row.number
	return row.number
end

-- Waits. Whether a number was ever given to somebody; nil and why when it can't be known. Never told to a game.
function Phone.given(number: string): (boolean?, string?)
	local digits = digits_of(number)
	if known[digits] then
		return true
	end
	local row, why = Store.one("SELECT number FROM xel_phone_numbers WHERE digits = ?", { digits })
	if why then
		return nil, why
	end
	return row ~= nil
end

function Phone.keepNumber(number: string): boolean
	if Store.run("INSERT INTO xel_phone_numbers(digits, number, at) VALUES(?, ?, ?)", { digits_of(number), number, Phone.stamp() }) then
		known[digits_of(number)] = number
		return true
	end
	return false
end

-- Waits. One nobody has ever had, already written down as given; nil when the database can't, or none is left.
local function new_number(): string?
	for _ = 1, 40 do
		local leading = true
		local number = FORMAT:gsub("#", function()
			local digit = math.random(if leading then 1 else 0, 9)
			leading = false
			return tostring(digit)
		end)
		local taken = Phone.given(number)
		if taken == nil then
			return nil
		elseif not taken and Phone.keepNumber(number) then
			return number
		end
	end
	print(`no free number found for the format "{FORMAT}": give Config.numberFormat more #`)
	return nil
end

---------------------------------------------------------------------------
-- What somebody chose
---------------------------------------------------------------------------

local people = {} -- citizen id -> {item?, number?, off, wallpaper?, hadSim}

-- Waits the first time.
local function person(citizenid: string)
	local p = people[citizenid]
	if p then
		return p
	end
	local row, why = Store.one("SELECT * FROM xel_phone_people WHERE citizenid = ?", { citizenid })
	if why then
		return nil
	end
	p = people[citizenid] -- another question may have brought it meanwhile
	if not p then
		row = row or {}
		p = { item = row.item, number = row.number, off = tonumber(row.off) == 1, wallpaper = row.wallpaper, hadSim = tonumber(row.had_sim) == 1 }
		people[citizenid] = p
	end
	return p
end

local function save(citizenid: string, p): boolean
	return Store.run(
		[[INSERT INTO xel_phone_people(citizenid, item, number, off, wallpaper, had_sim) VALUES(?, ?, ?, ?, ?, ?)
		ON CONFLICT(citizenid) DO UPDATE SET item = excluded.item, number = excluded.number, off = excluded.off,
		wallpaper = excluded.wallpaper, had_sim = excluded.had_sim]],
		{ citizenid, Store.maybe(p.item), Store.maybe(p.number), p.off and 1 or 0, Store.maybe(p.wallpaper), p.hadSim and 1 or 0 }
	)
end

---------------------------------------------------------------------------
-- What somebody carries
---------------------------------------------------------------------------

-- A colour of the game's phones: a whole number from 0 to 23, or nil.
local function good_tint(value: any): number?
	return if type(value) == "number" and value >= 0 and value <= 23 and value % 1 == 0 then value else nil
end

for name, look in Config.looks do
	if not good_tint(look.tint) then
		print(`Config.looks.{name}: tint has to be a whole number from 0 to 23. 0 is used`)
		look.tint = 0
	end
end

-- The look, model and tint of a phone, by its name and its data: always the same for the same item.
local function look_of(name: string, data): (string?, string?, number?)
	local look = if type(data.look) == "string" and Config.looks[data.look] then data.look else Config.phones[name]
	local shape = Config.looks[look]
	if not shape then
		return look, nil, nil
	end
	return look, shape.model, good_tint(data.tint) or shape.tint
end

-- What is remembered of the phone somebody chose: two of one item can be of two colours.
local function key_of(name: string, data): string
	local look, _, tint = look_of(name, data)
	return `{name} {look} {tint}`
end

local lines = {} -- player number -> what they carried when last looked at: only to know whom to ask first

-- Why there is no number.
function Phone.whyNoNumber(line): string
	return if line.blocked > 0 then "sim_blocked" else "no_sim"
end

-- Waits. {item?, look?, model?, tint?, number?, mine, sims, blocked, off} of what is in their pockets and the bag they carry now, or nil and why. mine: the line of that
-- number is in their name; if not, they may only read what is on it. A card from a shop
-- or a command has no number yet: it gets one here.
function Phone.look(player)
	local p = person(player.citizenid)
	if not p then
		return nil, "database"
	end
	for _ = 1, 8 do
		local carried = player:isStillHere() and player:getItems() -- the pockets first, then the bag
		if not carried then
			return nil, "failed"
		end
		local line, blank, chosen = { sims = {}, blocked = 0, off = p.off }, nil, false
		for _, item in carried do
			local data = type(item.metadata) == "table" and item.metadata or {}
			if Config.phones[item.name] and (not line.item or (not chosen and key_of(item.name, data) == p.item)) then
				line.item = item.name
				line.look, line.model, line.tint = look_of(item.name, data)
				chosen = key_of(item.name, data) == p.item
			elseif item.name == Config.sim.item then
				if data.blocked then
					line.blocked += 1
				elseif type(data.number) == "string" then
					-- The number alone says nothing: only the line's present card has it (server/sim.luau).
					local works, why = Phone.cardWorks(player, item)
					if why then
						return nil, why
					elseif not works then
						line.blocked += 1
					elseif not table.find(line.sims, data.number) then
						table.insert(line.sims, data.number)
					end
				else
					blank = blank or item
				end
			end
		end
		if not blank then
			line.number = if table.find(line.sims, p.number) then p.number else nil
			for _, number in line.sims do -- one of their own before somebody else's
				line.number = line.number or (Phone.holds(player.citizenid, number) and number or nil)
			end
			line.number = line.number or line.sims[1]
			line.mine = line.number ~= nil and Phone.holds(player.citizenid, line.number)
			if player.source then
				lines[player.source] = line
			end
			return line
		end
		local number = new_number()
		local data = number and Phone.newLine(number, player.citizenid)
		if not data then
			return nil, "database"
		end
		-- Only on the card that was there: if it moved meanwhile, look again.
		if not XEL.call("inventory.setMetadata", "player:" .. player.citizenid, blank.slot, data, blank.metadata or {}, blank.inBag) then
			Phone.dropLine(number)
		end
	end
	return nil, "failed"
end

-- Waits. The player who can be reached at a number now, and what they carry; nil: nobody, or their phone is off.
function Phone.holder(number: string)
	for source, before in table.clone(lines) do
		if before.number == number then
			local player = XEL.getPlayer(source)
			local line = player and Phone.look(player)
			if line and line.item and line.number == number and not line.off and player:isStillHere() then
				return player, line
			end
		end
	end
	return nil
end

---------------------------------------------------------------------------
-- What their game is told
---------------------------------------------------------------------------

local function count(sql: string, value): number
	local row = Store.one(sql, { value })
	return row and tonumber(row.n) or 0
end

local function state_of(player, line)
	local p = person(player.citizenid) or {}
	local account = Config.social.enabled and Phone.account and Phone.account(player.citizenid)
	return {
		phone = line.item ~= nil,
		network = Config.social.enabled,
		item = line.item,
		look = line.look,
		model = line.model,
		tint = line.tint,
		number = line.number,
		sims = line.sims,
		blocked = line.blocked,
		holder = line.mine,
		off = p.off == true,
		wallpaper = p.wallpaper,
		unread = {
			messages = line.number and count("SELECT SUM(unread) AS n FROM xel_phone_threads WHERE number = ? AND unread > 0", line.number) or 0,
			calls = line.number and count("SELECT COUNT(*) AS n FROM xel_phone_calls WHERE number = ? AND missed = 1", line.number) or 0,
			notices = count("SELECT COUNT(*) AS n FROM xel_phone_notices WHERE citizenid = ?", player.citizenid),
		},
		handle = account and account.handle or nil,
		words = Phone.reasons(),
		limits = {
			message = Config.messages.length,
			name = Config.contacts.name,
			photoWidth = Config.photos.width,
			photoBytes = Config.photos.bytes,
			part = Phone.PART,
			post = Config.social.length,
			comment = Config.social.comment,
			bio = Config.social.bio,
		},
	}
end

local RETRY = 2000 -- milliseconds
local sending = {}
-- Soon, and once for all that changes together. Until it is said: a game that heard nothing goes on with the phone it had.
function Phone.sendState(player)
	local source = player.source
	if not source or sending[source] or not Phone.ready then
		return
	end
	sending[source] = true
	set_timeout(150, function()
		sending[source] = nil
		XEL.thread(function()
			local line = player:isStillHere() and Phone.look(player)
			local state = line and state_of(player, line)
			if not player:isStillHere() or player.source ~= source then
				return
			elseif not state then
				return set_timeout(RETRY, function() Phone.sendState(player) end)
			end
			-- Every game shows the same phone in this hand. The model stays a text of its own, for a game that knows no
			-- tint; the tint goes first, so that it is there when the model comes.
			if type(player_data) == "table" and type(player_data.set) == "function" then
				pcall(player_data.set, player.source, "xel_phone:tint", line.tint)
				pcall(player_data.set, player.source, "xel_phone:model", line.model)
			end
			Phone.push(player, "state", state)
		end)
	end)
end

function Phone.changed(player, what: string)
	Phone.push(player, "changed", what)
	Phone.sendState(player)
end

XEL.registerCallback("state", function(player)
	if not Phone.ready then
		return nil, "not_ready"
	elseif not Phone.allow(player.citizenid, "read", Config.reads) then
		return nil, "slow_down"
	end
	local line, why = Phone.look(player)
	if not line then
		return nil, why
	end
	return state_of(player, line)
end)

---------------------------------------------------------------------------
-- When it changes
---------------------------------------------------------------------------

-- Waits. The card everyone gets once.
local function first_card(player)
	XEL.once("first:" .. player.citizenid, function()
		local p = person(player.citizenid)
		if not p or p.hadSim or not player:canCarry(Config.sim.item, 1) then
			return
		end
		local number = new_number()
		local data = number and Phone.newLine(number, player.citizenid)
		if not data then
			return
		elseif player:isStillHere() and player:addItem(Config.sim.item, 1, data) then
			p.hadSim = true
			save(player.citizenid, p)
			player:notify(say("simFirst", { number = number }))
		else
			Phone.dropLine(number)
		end
	end)
end

local function same(a, b): boolean
	return a ~= nil and b ~= nil and a.item == b.item and a.look == b.look and a.tint == b.tint and a.number == b.number and a.mine == b.mine and a.blocked == b.blocked
		and table.concat(a.sims, " ") == table.concat(b.sims, " ")
end

local waiting = {}
local told = {} -- player number -> what they carried when it was last found to change
local refresh
function refresh(player)
	local source = player.source
	if not source or waiting[source] or not Phone.ready then
		return
	end
	waiting[source] = true
	set_timeout(80, function()
		waiting[source] = nil
		XEL.thread(function()
			local line = player:isStillHere() and Phone.look(player)
			if not player:isStillHere() or player.source ~= source then
				return
			elseif not line then
				return set_timeout(RETRY, function() refresh(player) end) -- the database was busy
			end
			local before = told[source]
			told[source] = line
			if Config.sim.first and line.item then
				first_card(player)
			end
			if line.item and line.number and not line.mine and not (before and before.item and before.number == line.number) then
				player:notify(Phone.why("not_yours"), "warning")
			end
			if not same(before, line) then
				Phone.sendState(player)
				Phone.checkCall(player, line)
			end
		end)
	end)
end

-- The card of a line isn't the same any more: whoever carries one of that number is looked at again.
function Phone.recheck(number: string)
	for source, line in table.clone(lines) do
		local player = table.find(line.sims, number) and XEL.getPlayer(source)
		if player then
			refresh(player)
		end
	end
end

-- On the ground or in cuffs, what their phone asks for is refused, and it doesn't ask twice: who arrives like that would have no
-- photos, network nor notices once up. So the phone is told again.
local unable = {} -- player number -> true
local function hands(player)
	local source, able = player.source, Phone.able(player)
	if source then
		if able and unable[source] then
			Phone.sendState(player)
		end
		unable[source] = not able or nil
	end
end

XEL.on("playerLoaded", function(player)
	refresh(player)
	hands(player)
end)
XEL.on("playerUpdated", function(player, key)
	if key == "items" then
		refresh(player)
	elseif key == "metadata" then
		hands(player)
	end
end)
XEL.on("playerUnloaded", function(player, _, source)
	lines[source], told[source], waiting[source], sending[source], unable[source] = nil, nil, nil, nil, nil
	people[player.citizenid] = nil
end)

---------------------------------------------------------------------------
-- Choosing
---------------------------------------------------------------------------

XEL.registerItem(Config.sim.item, {
	label = function() return say("simItem") end,
	description = function() return say("simAbout") end,
	weight = Config.sim.weight,
	stack = false,
})

local function choose(player, key: string, value): boolean
	local p = person(player.citizenid)
	if not p then
		return false
	end
	local before = p[key]
	p[key] = value
	if not save(player.citizenid, p) then
		p[key] = before
		return false
	end
	Phone.sendState(player)
	return true
end

XEL.registerUsableItem(Config.sim.item, function(player, item)
	if not Phone.ready or not Phone.look(player) then -- a new card has its number after this
		return player:notify(Phone.why("not_ready"), "error")
	end
	for _, now_ in (player:getInventory() or { items = {} }).items do
		if now_.slot == item.slot and now_.name == item.name and now_.metadata and now_.metadata.blocked then
			return player:notify(say("simBlocked"), "error")
		elseif now_.slot == item.slot and now_.name == item.name and now_.metadata and now_.metadata.number and choose(player, "number", now_.metadata.number) then
			local line = Phone.look(player)
			if line then
				Phone.checkCall(player, line)
			end
			return player:notify(say("simUsed", { number = now_.metadata.number }), "success")
		end
	end
	player:notify(Phone.why("failed"), "error")
end)

for name in Config.phones do
	XEL.registerUsableItem(name, function(player, item)
		if not Phone.ready then
			return
		end
		for _, now_ in (player:getInventory() or { items = {} }).items do
			if now_.slot == item.slot and now_.name == name then
				if choose(player, "item", key_of(name, type(now_.metadata) == "table" and now_.metadata or {})) then
					player:notify(say("phoneUsed"), "success")
				end
				return
			end
		end
	end)
end

Phone.answer("sim.use", { sim = "read" }, function(player, line, number)
	if type(number) ~= "string" or not table.find(line.sims, number) then
		return nil, "not_found"
	elseif not choose(player, "number", number) then
		return nil, "database"
	end
	local after, why = Phone.look(player)
	if not after then
		return nil, why
	end
	Phone.checkCall(player, after)
	return state_of(player, after)
end)

Phone.answer("settings.set", {}, function(player, _, form)
	local p = type(form) == "table" and person(player.citizenid)
	if not p then
		return nil, "invalid"
	end
	if form.off ~= nil and type(form.off) ~= "boolean" then
		return nil, "invalid"
	end
	local paper = form.wallpaper
	if paper ~= nil and paper ~= false and (type(paper) ~= "string" or #paper > 64 or not paper:match("^[%w_:%-%.]+$")) then
		return nil, "invalid"
	end
	local old_off, old_paper = p.off, p.wallpaper
	if form.off ~= nil then
		p.off = form.off
	end
	if paper ~= nil then
		p.wallpaper = paper or nil
	end
	if not save(player.citizenid, p) then
		p.off, p.wallpaper = old_off, old_paper
		return nil, "database"
	end
	local line, why = Phone.look(player)
	if not line then
		return nil, why
	end
	Phone.checkCall(player, line)
	return state_of(player, line)
end)

-- The tables are there (server/main.luau): for whoever plays already, too.
function Phone.open()
	Phone.ready = true
	for _, player in XEL.getPlayers() do
		refresh(player)
	end
end
