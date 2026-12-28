-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Teeth, vests, belts, badges and bags of xel_character, and who may choose what the police wear. The server half is the
-- real one, with a small stand-in of the core. SERVER(change) starts it, as a restart of the resource does.
local real_print = print
print = function() end
local passed, failed = 0, 0
local function test(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 else failed += 1 end
	real_print((ok and "ok    " or "FAIL  ") .. "gear: " .. name .. (ok and "" or "\n      " .. tostring(why)))
end
local function eq(a, b, what) if a ~= b then error(`{what}: {tostring(a)}, not {tostring(b)}`, 2) end end

local kept, heard, sent, commands, listeners, provided = {}, {}, {}, {}, {}, {}
store = { get = function(k) return kept[k] end, set = function(k, v) kept[k] = v end }
net = { on = function(n, f) heard[n] = f end, emit = function(to, n, ...) sent[n] = { to = to, ... } end }
on = function() end
now = os.clock
set_timeout = function() end
provide = function(n, f) provided[n] = f end
local people = {}
XEL = {
	language = function() return "en" end,
	getPlayer = function(source) return people[source] end,
	getPlayers = function() return people end,
	on = function(n, f) listeners[n] = f end,
	thread = function(f, ...) f(...) end,
	cooldown = function() return true end,
	registerCommand = function(n, _, f) commands[n] = f end,
	registerItem = function() end, registerUsableItem = function() end, registerAction = function() end, removeAction = function() end, registerPlaceType = function() end,
	shared = { config = {}, jobs = { police = { grades = { { level = 0 } } }, unemployed = { grades = { { level = 0 } } } } },
}
local function person(source, sex, job)
	local meta = {}
	local p = { source = source, sex = sex, citizenid = "C" .. source, firstname = "A", lastname = "B", fullname = "A B", model = Pieces.model(sex), money = 1000, told = nil,
		job = { name = job, onDuty = job == "police", grade = { level = 0 } } }
	function p:getMeta(k) return meta[k] end
	function p:setMeta(k, v) meta[k] = v return true end
	function p:setModel(m) self.model = m return true end
	function p:removeMoney(_, n) if self.money < n then return false end self.money -= n return true end
	function p:addMoney(_, n) self.money += n return true end
	function p:notify(text) self.told = text end
	function p:getInventory() return { items = {} } end
	function p:exchange(deal)
		if self.money + (deal.money or 0) < 0 then return nil, "not_enough_money" end
		self.money += deal.money or 0
		for k, v in deal.meta do meta[k] = v end
		return true
	end
	people[source] = p
	return p
end
-- The table is written again after each trial in the game: a part may have lost everything, and is then left out here.
local function hash_in(sex, part) -- the first there is: everybody's, or a street person's
	local list = Gear[sex].parts[part]
	return list and (list[1] and Pieces.hash(list[1]) or Gear[sex].street[part]:gsub("@%d+ ", ""):match("%x%x%x%x%x%x%x%x"))
end
local function police_in(sex, part)
	for hash in Pieces.police do
		if Gear[sex].parts[part] and (table.concat(Gear[sex].parts[part], " ") .. (Gear[sex].street[part] or "")):find(hash, 1, true) then return hash end
	end
end
local function plain_vest(sex)
	for _, option in Gear[sex].parts.vest or {} do
		if not Pieces.police[option:sub(1, 8)] then return option:sub(1, 8) end
	end
end
local PARTS = { "teeth", "grillz", "vest", "belt", "badge", "bag" }

SERVER(function() Config.street = true end)

test("every piece is written once in a part, and those of a street person have them named", function()
	for _, sex in { "m", "f" } do
		local seen = {}
		for _, part in PARTS do
			local texts = { Gear[sex].street[part] or "" }
			for _, option in Gear[sex].parts[part] or {} do table.insert(texts, option) end
			for i, text in texts do
				for hash in text:gsub("@%d+ ", ""):gsub(":%x+", ""):gmatch("%x+") do
					assert(#hash == 8 and not seen[hash], `{sex} {part} {hash}: twice, or not a piece`)
					seen[hash] = true
					local donor = Pieces.donor(sex, part, hash)
					assert((i == 1) == (donor ~= nil) and (not donor or #donor == 16), `{sex} {part} {hash}: who has it? {donor}`)
				end
			end
		end
		assert(next(seen), sex .. ": nothing")
	end
end)

test("each part can be worn, is among the pieces the person is made of, and comes off", function()
	for _, sex in { "m", "f" } do
		for _, part in PARTS do
			local look, hash = Pieces.first(sex), hash_in(sex, part)
			if hash then
				look[part] = hash
				local worn = Pieces.checked(sex, look)
				eq(worn[part], hash, `{sex} {part}`)
				assert(table.find(Pieces.list(sex, worn), hash), `{sex} {part}: not in the list`)
				look[part] = nil
				eq(Pieces.checked(sex, look)[part], nil, `{sex} {part} taken off`)
				look[part] = "00000001"
				eq(Pieces.checked(sex, look)[part], nil, `{sex} {part} that there isn't`)
			end
		end
	end
end)

test("the teeth go over those of the face, which stay", function()
	local look = Pieces.first("m")
	look.teeth = hash_in("m", "teeth")
	if not look.teeth then return end
	local list = Pieces.list("m", Pieces.checked("m", look))
	assert(table.find(list, Looks.m.faces[1][3]) and table.find(list, look.teeth), "one of the two is missing")
end)

test("a street person's piece is not asked for without them, and only offered with the setting", function()
	local look = Pieces.first("m")
	look.belt = (Gear.m.street.belt or ""):match("@%d+ (%x+)")
	if not look.belt then return end
	local donor = Pieces.donor("m", "belt", look.belt)
	assert(table.find(Pieces.donors("m", look), donor), "nobody is brought")
	eq(Pieces.without("m", look).belt, nil, "worn without them")
	Pieces.street = false
	eq(Pieces.checked("m", look).belt, nil, "with the setting off")
	local texts = Pieces.stock("m", { "belt" })
	assert(not (texts[1] and texts[1].belt or ""):find(look.belt, 1, true), "offered with the setting off")
	Pieces.street = true
	assert(Pieces.stock("m", { "belt" })[1].belt:find(look.belt, 1, true), "not offered")
end)

test("a jacket and a vest are never both worn, be it a vest for the game or not: the last one stays", function()
	for _, sex in { "m", "f" } do
		local look, jacket = Pieces.first(sex), nil
		for hash in Gear.vests:gmatch("%x+") do
			jacket = jacket or Pieces.donor(sex, "jacket", hash) and hash
		end
		assert(jacket, "no such jacket")
		look.jacket, look.vest = jacket, plain_vest(sex)
		local one, other = Pieces.checked(sex, look, nil, "vest"), Pieces.checked(sex, look, nil, "jacket")
		assert(not look.vest or one.vest and not one.jacket and other.jacket and not other.vest, `{sex}: both, or neither`)
		look.jacket = Pieces.hash(Looks[sex].parts.jacket[1])
		one, other = Pieces.checked(sex, look, nil, "vest"), Pieces.checked(sex, look)
		assert(one.vest and not one.jacket and other.jacket and not other.vest, `{sex}: an ordinary jacket`)
	end
end)

test("nothing of it hides the body while it is chosen", function()
	local look = Pieces.first("m")
	for _, part in PARTS do look[part] = hash_in("m", part) end
	local light = Pieces.light("m", look)
	assert(not light.vest and not light.belt and not light.badge and not light.bag and light.teeth == look.teeth, "still there")
end)

test("nobody chooses what the police wear for themselves", function()
	-- A vest with POLICE written on it, and a duty belt with handcuffs: their type doesn't tell.
	assert(Pieces.police["32e13df1"] and Pieces.police["1cd3b40f"], "two that are the police's are for everybody")
	local p = person(1, "m", "unemployed")
	heard["xel_character:hello"](1, true) -- a new character: the screen
	local open = sent["xel_character:open"][1]
	local offered, look = {}, table.clone(open.look)
	for _, parts in Pieces.stock("m", { "vest", "belt", "badge" }, open.drop) do for _, text in parts do table.insert(offered, text) end end
	for _, part in { "vest", "belt", "badge" } do
		look[part] = police_in("m", part)
		assert(not look[part] or open.drop[look[part]], "the page isn't told")
		assert(not look[part] or not table.concat(offered, "|"):find(look[part], 1, true), "the page offers it")
	end
	look.teeth = hash_in("m", "teeth")
	heard["xel_character:done"](1, look)
	local now_ = p:getMeta("look")
	assert(now_ and now_.vest == nil and now_.belt == nil and now_.badge == nil, "a game that sends it anyway gets it")
	eq(now_.teeth, look.teeth, "the teeth")
end)

test("a uniform has it: put together, worn on duty, off with it, and after a restart", function()
	local boss = person(2, "m", "police")
	local own = Pieces.first("m")
	own.bag = hash_in("m", "bag")
	boss:setMeta("look", own)
	heard["xel_character:hello"](2, true)
	local said
	commands.uniform({ player = boss, reply = function(t) said = t end }, { job = "police" })
	eq(said, nil, "the command")
	local open = sent["xel_character:open"][1]
	local badge, vest = police_in("m", "badge"), police_in("m", "vest")
	assert(not open.drop[badge or vest or ""] and open.prices.badge == 0 and open.prices.vest == 0 and open.prices.teeth == nil, "not offered for a uniform")
	local look = table.clone(open.look)
	look.badge, look.vest, look.bag = badge, vest, nil
	heard["xel_character:done"](2, look)
	eq(boss.told, "The uniform is kept. Everyone in that job wears it on duty.", "said")
	eq(boss:getMeta("look").badge, nil, "in their own clothes")
	local function wears(source) heard["xel_character:hello"](source, true) return sent["xel_character:wear"][2] end
	local on_duty = wears(2)
	assert(on_duty.badge == badge and on_duty.vest == vest and on_duty.bag == nil, "not in uniform")
	boss.job.onDuty = false
	listeners.jobChanged(boss)
	local off = sent["xel_character:wear"][2]
	assert(off.badge == nil and off.vest == nil and off.bag == own.bag, "off duty, not their own clothes")
	boss.job.onDuty = true
	SERVER(function() Config.street = true end)
	on_duty = wears(2)
	assert(on_duty.badge == badge and on_duty.vest == vest, "gone after a restart")
end)

test("with the setting on, anyone may", function()
	SERVER(function() Config.street, Config.police = true, true end)
	local p = person(3, "f", "unemployed")
	heard["xel_character:hello"](3, true)
	local look = sent["xel_character:open"][1].look
	look.badge, look.vest = police_in("f", "badge"), police_in("f", "vest")
	heard["xel_character:done"](3, look)
	eq(p:getMeta("look").badge, look.badge, "the badge") eq(p:getMeta("look").vest, look.vest, "the vest")
end)

test("a clothes shop sells it at its price, and `drop` still counts for a uniform", function()
	local gone = plain_vest("m")
	SERVER(function() Config.drop = { [gone or ""] = true } end)
	local p = person(4, "m", "unemployed")
	p:setMeta("look", Pieces.first("m"))
	heard["xel_character:hello"](4, true)
	eq(provided.shop(4, { vest = 140, bag = 70 }), true, "the shop")
	local look = table.clone(sent["xel_character:open"][1].look)
	look.bag, look.vest, look.teeth = hash_in("m", "bag"), gone, hash_in("m", "teeth")
	heard["xel_character:done"](4, look)
	eq(p.money, look.bag and Pieces.checked("m", look).bag and 930 or 1000, "the money") eq(p:getMeta("look").bag, Pieces.checked("m", look).bag, "the bag")
	eq(p:getMeta("look").vest, nil, "a dropped vest") eq(p:getMeta("look").teeth, nil, "teeth this shop doesn't sell")
	local boss = person(5, "m", "police")
	boss:setMeta("look", Pieces.first("m"))
	heard["xel_character:hello"](5, true)
	commands.uniform({ player = boss, reply = function() end }, { job = "police" })
	look = table.clone(sent["xel_character:open"][1].look)
	look.vest = gone
	heard["xel_character:done"](5, look)
	eq(kept.uniforms.police.m[1].parts.vest, nil, "in a uniform")
end)

test("every part and tab has its name in both languages", function()
	for _, lang in { "en", "fr" } do
		for _, tab in Pieces.tabs do
			assert(Config.text[lang][tab.id], `{lang}: {tab.id}`)
			for _, part in tab.parts do assert(Config.text[lang][part], `{lang}: {part}`) end
		end
	end
end)

real_print(`\n{passed} passed, {failed} failed`)
