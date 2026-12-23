-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- xel_character with clothes only one of the street people has, before a game that knows them as the real one does:
-- only while that person is there, and refused for good once asked for too early.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    street: " .. name) else failed += 1 HOST.print("FAIL  street: " .. name .. "\n      " .. tostring(why)) end
end

local owner = {} -- hash -> the model that has it
local ruined, never, slow = {}, {}, {} -- pieces refused for good; models that never come; models that take this many seconds
local people, placed_at, most, turned = {}, -9, 0, 0
local function place_of(p) return `{p.model} {p.x} {p.y} {p.z} {p.pieces and table.concat(p.pieces, " ") or ""}` end
local function is_here(p) return p.here == true end
local function fits(list, by)
	for _, piece in list do
		local hash = piece:sub(1, 8)
		if owner[hash] and not ruined[hash] then
			local near = false
			for _, p in by do near = near or p.model == owner[hash] and is_here(p) and now() - p.at > 2.5 end -- there, and for a while
			if not near then ruined[hash] = true end
		end
		if ruined[hash] then return false end
	end
	return true
end
peds.place = function(list)
	assert(#list <= 16, "too many people")
	most = math.max(most, #list)
	local same = #list == #people
	for i, p in list do same = same and people[i] and place_of(p) == people[i].key end
	if same then turned += 1 return true end
	if now() - placed_at < 1 then return false, "changed less than a second ago" end
	placed_at = now()
	local old = {}
	for _, p in people do old[p.key] = p end
	local new = {}
	for i, p in list do
		local key = place_of(p)
		new[i] = old[key] or { key = key, model = p.model, pieces = p.pieces, at = now() + (slow[p.model] or 0.4) }
	end
	people = new
	for _, p in people do
		if p.pieces and not p.here and p.ok == nil then p.ok = fits(p.pieces, people) end
	end
	return true
end
peds.states = function()
	local states, missing = {}, {}
	for i, p in people do
		if p.pieces and not p.ok then
			states[i] = "failed"
		elseif never[p.model] then
			states[i] = "waiting"
		else
			if now() >= p.at then p.here = true end
			states[i] = p.here and "here" or "waiting"
		end
		missing[i] = false
	end
	return states, missing
end
peds.clear = function() people = {} return true end
local made, made_at = nil, -99
skin.make = function(_, list, donors)
	if now() - made_at < 8 then return false, "too soon" end
	assert(donors == nil or #donors >= 1 and #donors <= 4, "the platform takes 1 to 4 of them")
	made_at, made = now(), { ok = fits(list, people), list = list, donors = donors or {} }
	return true
end
skin.made = function() if now() - made_at < 1 then return "making" end return made.ok and "made" or "failed", "pieces" end
ped = { hide = function(v) HOST.hidden_self = v end }
camera = { set = function() end, clear = function() end }

LOAD()

-- Two tops, trousers and a hat, each of somebody else.
local function pick(sex, part, not_of)
	for line in Street[sex][part]:gmatch("[^\n]+") do
		for hash in line:gsub("@%d+", ""):gsub(":%x+", ""):gmatch("%x+") do
			local donor = Pieces.donor(sex, part, hash)
			if donor and not table.find(not_of, donor) then
				table.insert(not_of, donor)
				owner[hash] = donor
				return hash, donor
			end
		end
	end
	error("none")
end
local taken = {}
local top, top_of = pick("m", "top", taken)
local top2, top2_of = pick("m", "top", taken)
local legs, legs_of = pick("m", "legs", taken)
local hat, hat_of = pick("m", "hat", taken)

local function open(look, street)
	HOST.server("xel_character:open", { sex = "m", look = look, words = { away = "away", page = {} }, street = street ~= false })
	HOST.wait(0.1)
end
local function choose(changes, part)
	local look = HOST.look
	for k, v in changes do look[k] = v end
	HOST.route("change", { look = look, part = part })
end
local function wears(hash)
	local p = people[1]
	if not (p and p.here and p.pieces) then return false end
	for _, piece in p.pieces do if piece:sub(1, 8) == hash then return true end end
	return false
end
local function clean() assert(not next(ruined), "asked for before its owner was there: " .. tostring(next(ruined))) end

case("a piece is asked for once who has it is there, and the one shown before stays until then", function()
	HOST.look = Pieces.first("m")
	open(table.clone(HOST.look))
	HOST.wait(3)
	assert(wears(HOST.look.top), "nobody stands there")
	slow[top_of] = 3
	choose({ top = top }, "top")
	HOST.wait(2)
	assert(wears(Pieces.first("m").top), "nobody to see meanwhile")
	HOST.route("turn", { by = 20 }) -- turned while they come: they still come
	HOST.wait(7)
	assert(wears(top), "not worn") clean()
end)

case("choices made quickly, of several people: the last one is worn, and nothing was asked for too early", function()
	choose({ top = top2 }, "top") HOST.wait(0.3)
	choose({ legs = legs }, "legs") HOST.wait(0.3)
	choose({ hat = hat }, "hat") HOST.route("turn", { by = 5 }) HOST.wait(16)
	assert(wears(top2) and wears(legs) and wears(hat), "not all worn") clean()
	assert(most >= 4 and most <= 16, `{most} people`)
	assert(HOST.shown("look").waiting == nil, "the page still waits")
	-- Before, and back.
	HOST.route("before", { on = true }) HOST.wait(3) assert(not wears(top2), "not as before")
	HOST.route("before", { on = false }) HOST.wait(8) assert(wears(top2) and wears(hat), "not back") clean()
end)

case("at the end they are made whole with all of it, and nobody is left behind", function()
	HOST.server("xel_character:close", "m", table.clone(HOST.look)) HOST.wait(6)
	assert(made and made.ok, "not made") clean()
	local list = table.concat(made.list, " ")
	assert(list:find(top2) and list:find(legs) and list:find(hat), "without them")
	-- The platform hears whose they are: the other players' games have to bring them too.
	for _, model in { top2_of, legs_of, hat_of } do assert(table.find(made.donors, model), "not named: " .. model) end
	assert(#people == 0 and HOST.hidden_self == false, "somebody still there")
end)

case("coming in: the core made them without it, their own game brings who has it", function()
	HOST.wait(10)
	HOST.server("xel:client:placed", true) HOST.wait(0.1)
	HOST.server("xel_character:wear", "m", table.clone(HOST.look)) HOST.wait(12)
	assert(table.concat(made.list, " "):find(top2) and made.ok and #people == 0, "not worn") clean()
end)

case("somebody who never comes: the rest is worn, dressed, and their piece isn't asked for", function()
	HOST.wait(10)
	never[top_of] = true
	open(table.clone(HOST.look)) HOST.wait(9)
	assert(wears(top2), "not as they came")
	choose({ top = top }, "top") HOST.wait(20)
	assert(HOST.shown("note").text == "away", "not told")
	assert(wears(top2) and wears(hat), "not as before") clean()
	local back
	for i = #HOST.page, 1, -1 do back = back or HOST.page[i].action == "look" and HOST.page[i].look or nil end
	assert(back.top == top2 and back.legs == legs, "still chosen on the page: they would pay for it")
	HOST.look = table.clone(back)
	choose({ hat = false }, "hat") HOST.wait(4)
	assert(not wears(hat) and wears(legs), "waits for them again")
	-- Theirs already, and nobody comes: kept, and an ordinary one is worn.
	HOST.look.top = top
	HOST.server("xel_character:close", "m", table.clone(HOST.look)) HOST.wait(60)
	assert(made.ok and #people == 0 and table.concat(made.list, " "):find(Pieces.first("m").top), "not made") clean()
	assert(not table.find(made.donors, top_of) and table.find(made.donors, legs_of), "named, and never came")
end)

case("who has what the page shows comes ahead: chosen after that, it is on at once, and again on the way back", function()
	never, slow = {}, { [top_of] = 3 }
	HOST.server("xel_character:close") HOST.wait(1)
	HOST.look = Pieces.first("m")
	open(table.clone(HOST.look)) HOST.wait(3)
	local plain = HOST.look.top
	HOST.route("seen", { part = "top", ids = { top, top2, plain, "nothing", 5 } }) HOST.wait(8)
	assert(wears(plain) and #people == 3, `{#people} people`)
	choose({ top = top }, "top") HOST.wait(1.8)
	assert(wears(top), "still waited for") clean()
	-- Another part of the page: they stay as long as there is room.
	HOST.route("seen", { part = "hat", ids = { hat } }) HOST.wait(6)
	choose({ top = top2 }, "top") HOST.wait(1.8)
	assert(wears(top2), "gone too soon") clean()
	-- A long page: never more than the game takes, and what is worn stays worn.
	local ids = {}
	for line in Street.m.top:gmatch("[^\n]+") do
		table.insert(ids, line:gsub("@%d+ ", ""):sub(1, 8))
	end
	most = 0
	for from = 1, 90, 30 do
		HOST.route("seen", { part = "top", ids = table.move(ids, from, from + 29, 1, {}) }) HOST.wait(1.2)
	end
	HOST.wait(4)
	assert(most == 16 and wears(top2), `{most} people`) clean()
	HOST.route("seen", { part = {}, ids = "x" }) HOST.route("seen", {})
	HOST.server("xel_character:close") HOST.wait(2)
	assert(#people == 0, "somebody still there")
end)

case("the shop has a button to pay; for a uniform the same clothes are kept too, there is nothing to pay", function()
	local function button(work)
		local n = #HOST.page
		HOST.server("xel_character:open", { sex = "m", look = table.clone(HOST.look), words = { away = "away", pay = "Pay {price}", page = {} }, ready = "ready", prices = { top = work and 0 or 35 }, work = work })
		HOST.wait(9)
		for i = n + 1, #HOST.page do
			if HOST.page[i].action == "open" then
				return HOST.page[i].pay, HOST.page[i].ready
			end
		end
		error("not open")
	end
	assert(button(false) == "Pay {price}")
	local pay, ready = button(true)
	assert(pay == nil and ready == "ready", tostring(pay))
end)

HOST.print(`\n{passed} passed, {failed} failed`)
