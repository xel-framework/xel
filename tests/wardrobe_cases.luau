-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Accessories as things in the pockets: the server half of xel_character, with a small stand-in of the core.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 print("ok    wardrobe: " .. name) else failed += 1 print("FAIL  wardrobe: " .. name .. "\n      " .. tostring(why)) end
end
local nothing = function() end
local heard, on_player, uses, defs, timers, sent, said = {}, {}, {}, {}, {}, {}, {}
local clock = 100
now = function() return clock end
local provided, commands = {}, {}
on, emit, provide, set_interval = nothing, nothing, function(name, fn) provided[name] = fn end, nothing
set_timeout = function(_, fn) table.insert(timers, fn) end
store = { get = nothing, set = nothing }
net = { on = function(name, fn) heard[name] = fn end, emit = function(_, name, ...) table.insert(sent, { name, ... }) end }
player = nothing
local meta, box, money, slots = {}, {}, { cash = 0, bank = 0 }, 30
local eve = { source = 7, citizenid = "E1", sex = "m", metadata = meta, job = { onDuty = false, name = "none", grade = { level = 0 } }, items = {}, firstname = "E", lastname = "S", fullname = "E S" }
local function moved() on_player.playerUpdated(eve, "items") end
function eve:getMeta(key) return meta[key] end
function eve:setMeta(key, value) meta[key] = value on_player.playerUpdated(self, "metadata") return true end
function eve:hasItem() return false end
function eve:notify(text) table.insert(said, text) end
local during = nil -- something that happens while an answer is on its way
function eve:getInventory()
	local out = { items = {} }
	for i, item in box do local one = table.clone(item) one.slot = i table.insert(out.items, one) end
	if during then local fn = during during = nil fn() end
	return out
end
function eve:exchange(deal)
	if money[deal.account or "cash"] + (deal.money or 0) < 0 then return nil, "not_enough_money" end
	if #box + #(deal.give or {}) > slots then return nil, "no_room" end
	money[deal.account or "cash"] += deal.money or 0
	for _, item in deal.give or {} do table.insert(box, item) end
	for _, item in deal.take or {} do table.remove(box, item.slot) end
	if #(deal.give or deal.take) > 0 then moved() end
	for key, value in deal.meta or {} do meta[key] = value end
	return true
end
local paid, asked = {}, 0 -- what the core answers for what was paid, one after the other
XEL = { shared = { items = {}, jobs = {}, config = { gameMoney = true } }, wait = nothing, language = function() return "en" end, getPlayers = function() return { eve } end,
	getPlayer = function(id) return id == 7 and eve or nil end, cooldown = function() return true end, thread = function(fn, ...) fn(...) end,
	on = function(name, fn) local before = on_player[name] on_player[name] = before and function(...) before(...) fn(...) end or fn end,
	call = function(method, id, slot, metadata, was)
		if method == "item.paid" then
			assert(id == "E1" and was >= 1 and slot:sub(1, 5) == "wear_")
			asked += 1
			local answer = table.remove(paid, 1) or "not_paid"
			if answer ~= true then return nil, answer end
			table.insert(box, { name = slot, count = 1, metadata = metadata }) moved()
			return true
		end
		assert(method == "inventory.setMetadata" and id == "player:E1")
		local item = box[slot]
		if not item or (item.metadata and item.metadata.armour) ~= was.armour then return nil, "not_enough_items" end
		item.metadata = metadata moved()
		return true
	end,
	registerItem = function(name, def) defs[name] = def end, registerUsableItem = function(name, fn) uses[name] = fn end,
	removeAction = nothing, registerAction = nothing, registerPlaceType = nothing, registerCommand = function(name, _, fn) commands[name] = fn end, cleanText = function(t) return t end }
LOAD()
eve.model = Pieces.model("m")
local function still() while #timers > 0 do table.remove(timers, 1)() end end
local function count(name) local n = 0 for _, m in sent do n += m[1] == name and 1 or 0 end return n end
local function pieces(part) local list = {} for _, o in Looks.m.parts[part] do table.insert(list, Pieces.hash(o)) end return list end
local hats, glasses = pieces("hat"), pieces("glasses")
local function start(look, things, size)
	table.clear(meta) table.clear(box) table.clear(timers) table.clear(sent) table.clear(said)
	money.cash, money.bank, slots, during = 0, 0, size or 30, nil
	meta.look = look and Pieces.first("m") or nil
	for part, piece in look or {} do meta.look[part] = piece end
	for _, thing in things or {} do table.insert(box, thing) end
end
local function use(i) local item = table.clone(box[i]) item.slot = i uses[item.name](eve, item) end
local function shop(prices, change)
	heard["xel_character:hello"](7, true)
	provided.shop(7, prices)
	local look = table.clone(meta.look)
	change(look)
	heard["xel_character:done"](7, look)
end

case("a thing for each accessory, named, weighed, one a slot", function()
	for _, part in Wardrobe.parts do
		local def = defs["wear_" .. part]
		assert(def and def.wear == part and def.weight > 0 and def.stack == false and def.label() ~= part, part)
		assert(Pieces.optional(part), part .. " can't come off")
	end
	assert(Wardrobe.style("m", "hat", hats[3]) == "3" and Wardrobe.style("m", "hat", "deadbeef") == nil)
end)

case("somebody from before gets the things for what they wear, once, and keeps it on", function()
	start({ hat = hats[1], glasses = glasses[1] })
	moved() still()
	assert(#box == 2 and meta.look.hat == hats[1] and meta.look.glasses == glasses[1], `{#box} things`)
	moved() still()
	assert(#box == 2, "given again")
end)

case("full pockets: nothing is given, nothing comes off, and it is made good later", function()
	start({ hat = hats[1], glasses = glasses[1] }, nil, 1)
	moved() still()
	assert(#box == 0 and meta.look.hat == hats[1] and not meta.asItems, "half done")
	slots = 30
	moved() still()
	assert(#box == 2 and meta.look.hat == hats[1])
end)

case("used: off, on again, and another in its place", function()
	start({ hat = hats[1] })
	moved() still()
	use(1) still()
	assert(meta.look.hat == nil and #box == 1 and count("xel_character:wear") == 1, "still on")
	use(1) still()
	assert(meta.look.hat == hats[1])
	table.insert(box, Wardrobe.thing("m", "hat", hats[2]))
	use(2) still()
	assert(meta.look.hat == hats[2] and #box == 2)
end)

case("bought at a rack of the game's: the thing when it is paid, told late or not, and the game's own goes", function()
	start({})
	moved() still()
	heard["xel_character:hello"](7, true)
	assert(sent[#sent][1] == "xel_character:racks" and type(sent[#sent][2]) == "table", "the racks stay hidden")
	local function buy(piece, ...)
		table.clear(sent) table.clear(said)
		paid, asked = { ... }, 0
		heard["xel_character:bought"](7, piece)
		still()
	end
	buy(glasses[2], true)
	assert(#box == 1 and box[1].name == "wear_glasses" and box[1].metadata.piece == glasses[2] and box[1].metadata.style == "2")
	assert(count("xel_character:kept") == 1 and sent[1][2] == glasses[2] and #said == 1 and meta.look.glasses == nil)
	buy(hats[1], "not_paid", true)
	assert(#box == 2 and asked == 2 and count("xel_character:kept") == 1, "the price told late")
	buy(hats[2])
	assert(#box == 2 and asked == 3 and #sent == 0 and #said == 0, "nothing paid")
	buy(hats[2], "no_room")
	assert(#box == 2 and asked == 1 and count("xel_character:kept") == 1 and #said == 1, "no room")
	for _, bad in { "deadbeef", meta.look.top, 12, {}, "" } do buy(bad, true) assert(asked == 0 and #sent == 0, tostring(bad)) end
	buy(nil, true) assert(asked == 0)
	start(nil) buy(hats[1], true) assert(asked == 0, "somebody without a look")
end)

case("on the body they have where their game can; made again when it says it couldn't", function()
	start({ hat = hats[1] })
	heard["xel_character:hello"](7, true, true)
	clock += 60 -- made by now
	moved() still()
	table.clear(sent)
	use(1) still()
	assert(count("xel_character:fit") == 1 and count("xel_character:wear") == 0, "made again for a hat")
	assert(sent[#sent][2] == "m" and sent[#sent][3].hat == nil and sent[#sent][3].shoes)
	heard["xel_character:unfit"](7)
	assert(count("xel_character:wear") == 1 and meta.look.hat == nil)
	use(1) still() -- while they are being made
	assert(count("xel_character:wear") == 2 and count("xel_character:fit") == 1)
	heard["xel_character:hello"](7, true)
end)

case("gone from the pockets, gone from the head; the rest stays", function()
	start({ hat = hats[1], glasses = glasses[1] })
	moved() still()
	for i, item in box do if item.name == "wear_hat" then table.remove(box, i) break end end
	moved() still()
	assert(meta.look.hat == nil and meta.look.glasses == glasses[1])
	-- Of two alike, one may go.
	start({ hat = hats[1] })
	moved() still()
	table.insert(box, Wardrobe.thing("m", "hat", hats[1]))
	table.remove(box, 1)
	moved() still()
	assert(meta.look.hat == hats[1])
end)

case("an answer from before the last change takes nothing off", function()
	start({}, nil)
	moved() still()
	during = function() table.insert(box, Wardrobe.thing("m", "hat", hats[1])) moved() meta.look = table.clone(meta.look) meta.look.hat = hats[1] end
	moved() still()
	assert(meta.look.hat == hats[1], "what came meanwhile was taken off")
end)

case("what can't go on them doesn't: another's piece, an empty thing, nonsense", function()
	start({ hat = hats[1] })
	moved() still()
	for _, data in { { piece = "deadbeef" }, { piece = 12 }, {} } do
		uses.wear_hat(eve, { name = "wear_hat", metadata = data })
		assert(meta.look.hat == hats[1])
	end
	assert(#said == 3, `{#said} answers`)
end)

case("on somebody who is down, their body is left alone until they are up", function()
	start({ hat = hats[1] })
	moved() still()
	meta.isDead = true
	table.clear(box) moved() still()
	assert(meta.look.hat == nil and count("xel_character:wear") == 0, "made again on the ground")
	eve:setMeta("isDead", nil)
	assert(count("xel_character:wear") == 1, "never made")
end)

case("bought: the thing, the money and the look together, or nothing", function()
	start({})
	moved() still()
	money.cash, money.bank = 5, 100
	shop({ hat = 25 }, function(look) look.hat = hats[2] end) still()
	assert(#box == 1 and box[1].metadata.piece == hats[2] and meta.look.hat == hats[2] and money.bank == 75 and money.cash == 5)
	slots = 1
	shop({ hat = 25 }, function(look) look.hat = hats[3] end) still()
	assert(#box == 1 and meta.look.hat == hats[2] and money.bank == 75, "paid with full pockets")
	heard["xel_character:leave"](7)
	slots, money.bank = 30, 3
	shop({ hat = 25 }, function(look) look.hat = hats[3] end) still()
	assert(#box == 1 and meta.look.hat == hats[2] and money.bank == 3, "for nothing")
	heard["xel_character:leave"](7)
end)

case("knocked off in a fight: off, still theirs, and only what they have on", function()
	start({ hat = hats[1], watch = pieces("watch")[1] })
	moved() still()
	local lost = heard["xel_character:lost"]
	lost(7, "hat", hats[2]) lost(7, "watch", meta.look.watch) lost(7, "top", meta.look.top) lost(7, "hat", nil) still()
	assert(meta.look.hat == hats[1] and meta.look.watch and meta.look.top and #said == 0)
	lost(7, "hat", hats[1]) still()
	assert(meta.look.hat == nil and #box == 2 and #said == 1 and said[1]:find("Hat", 1, true), said[1])
	lost(7, "hat", hats[1]) still()
	assert(#said == 1)
end)

case("clothes fold into one thing and swap with it, and nobody is ever without any", function()
	local tops, coats = pieces("top"), pieces("shoes")
	start({ hat = hats[1], top = tops[5], shoes = coats[3] })
	moved() still()
	local first = Pieces.first("m")
	clock += 100
	commands.fold({ player = eve }, { name = "Work" })
	assert(#box == 2 and box[2].name == "outfit" and box[2].metadata.name == "Work" and box[2].metadata.look.top == tops[5])
	assert(meta.look.top == first.top and meta.look.shoes == first.shoes and meta.look.legs, "simple clothes")
	assert(meta.look.hat == hats[1] and box[2].metadata.look.hat == nil and meta.look.face, "only clothes")
	clock += 100
	commands.fold({ player = eve }, {})
	assert(#box == 2, "the simple ones fold too: " .. #box)
	meta.look.top = tops[7]
	clock += 100
	use(2)
	assert(#box == 2 and meta.look.top == tops[5] and meta.look.shoes == coats[3] and meta.outfitName == "Work")
	assert(box[2].metadata.look.top == tops[7] and box[2].metadata.name ~= "Work", box[2].metadata.name)
	clock += 100
	use(2)
	assert(box[2].metadata.name == "Work" and meta.look.top == tops[7], "its name comes back with it")
	clock += 100
	box[2].metadata.sex = "f" use(2)
	assert(#box == 2 and meta.look.top == tops[7], "made for a woman")
	box[2].metadata = nil use(2)
	assert(meta.look.top == tops[7], "an empty one")
end)
case("no room for the folded clothes: they stay on", function()
	local tops = pieces("top")
	start({ hat = hats[1], top = tops[5] }, nil, 1)
	moved() still()
	clock += 100
	commands.fold({ player = eve }, {})
	assert(#box == 1 and meta.look.top == tops[5])
end)

local vest = "bulletproof_vest"
local function wears() return meta.worn and meta.worn.armour end
local function put(i) local item = table.clone(box[i]) item.slot = i uses[vest](eve, item) still() end
local function told() for i = #sent, 1, -1 do if sent[i][1] == "xel_character:armour" then return sent[i][2], sent[i][3] end end return nil, nil end
case("the vest: on over their clothes, off again, and it keeps what it has", function()
	start({ jacket = pieces("jacket")[1] }, { { name = vest } })
	heard["xel_character:hello"](7, true, true) still()
	assert(select(2, told()) == 0, "armour for nothing")
	put(1)
	local id = wears()
	assert(id and box[1].metadata.id == id and box[1].metadata.armour == 50)
	assert(meta.look.jacket and not meta.look.vest, "the look kept has changed")
	local shown = nil
	for _, m in sent do if m[1] == "xel_character:wear" then shown = m[3] end end
	assert(shown.vest == Config.vest.m.plain and not shown.jacket, "not seen")
	local a, b = told()
	assert(a == id and b == 50)
	heard["xel_character:hit"](7, id, 20) still()
	assert(box[1].metadata.armour == 20)
	heard["xel_character:hit"](7, id, 45) still()
	assert(box[1].metadata.armour == 20, "mended")
	put(1)
	assert(not wears() and told() == nil and select(2, told()) == 0)
	put(1)
	assert(wears() == id and select(2, told()) == 20)
	assert(provided.armour(7, 10) == true and sent[#sent][4] == 10)
	heard["xel_character:hit"](7, id, 0) still()
	assert(#box == 0 and not wears() and select(2, told()) == 0, "worn out and still there")
	assert(provided.armour(7, 10) == false)
end)

case("the vest: one at a time, gone with the pockets, and nonsense changes nothing", function()
	start({}, { { name = vest }, { name = vest } })
	heard["xel_character:hello"](7, true, true) still()
	put(1)
	local first = wears()
	put(2)
	assert(wears() and wears() ~= first)
	put(1)
	assert(wears() == first)
	for _, n in { -1, 0 / 0, 2.5, "3" } do heard["xel_character:hit"](7, first, n) still() end
	heard["xel_character:hit"](7, "somebody else's", 1) heard["xel_character:hit"](7, nil, 1) still()
	assert(box[1].metadata.armour == 50)
	table.remove(box, 1) moved() still()
	assert(not wears() and select(2, told()) == 0 and #box == 1)
end)

print(`{passed} passed, {failed} failed`)
