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
local provided = {}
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
	local out = { items = table.clone(box) }
	if during then local fn = during during = nil fn() end
	return out
end
function eve:exchange(deal)
	if money[deal.account or "cash"] + (deal.money or 0) < 0 then return nil, "not_enough_money" end
	if #box + #deal.give > slots then return nil, "no_room" end
	money[deal.account or "cash"] += deal.money or 0
	for _, item in deal.give do table.insert(box, item) end
	if #deal.give > 0 then moved() end
	for key, value in deal.meta do meta[key] = value end
	return true
end
XEL = { shared = { items = {}, jobs = {} }, language = function() return "en" end, getPlayers = function() return { eve } end,
	getPlayer = function(id) return id == 7 and eve or nil end, cooldown = function() return true end, thread = function(fn, ...) fn(...) end,
	on = function(name, fn) local before = on_player[name] on_player[name] = before and function(...) before(...) fn(...) end or fn end,
	registerItem = function(name, def) defs[name] = def end, registerUsableItem = function(name, fn) uses[name] = fn end,
	removeAction = nothing, registerAction = nothing, registerPlaceType = nothing, registerCommand = nothing }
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
local function use(i) uses[box[i].name](eve, box[i]) end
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

print(`{passed} passed, {failed} failed`)
