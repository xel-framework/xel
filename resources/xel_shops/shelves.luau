-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Grocery displays. One small package carries the game's prompt for the products within reach.
if not Config.shelves then
	return
end

local function label(key)
	return Shop.name("shelves", key)
end

-- Keep these registered even on an older platform so things already bought still work.
local extra = {
	crisps = { price = 3, weight = 80, use = { hunger = 10 } },
	chocolate = { price = 1, weight = 50, use = { hunger = 6 } },
	juice = { price = 5, weight = 300, use = { thirst = 25 } },
	milk = { price = 4, weight = 500, use = { thirst = 20 } },
	lager = { price = 5, weight = 350, use = { thirst = 10, anim = "can" } },
	ale = { price = 6, weight = 350, use = { thirst = 10, anim = "can" } },
}
local lines = {}
local stock = Config.stock.general
if not stock then
	return
end
for _, line in stock.items do
	lines[line.name] = line
end
for key, def in extra do
	local name = "grocery_" .. key
	XEL.registerItem(name, {
		label = function() return label(key) end,
		weight = def.weight,
		use = def.use,
	})
	lines[name] = { name = name, price = def.price }
end

-- Sections sharing a door get a single prompt. The first section names the display.
local sections = {
	food = { "bread", "sandwich", "burger", "orange" },
	chilled = { "grocery_juice", "grocery_milk" },
	drinks = { "water", "cola", "coffee" },
	beer = { "grocery_lager", "grocery_ale" },
	snacks = { "grocery_crisps" },
	sweets = { "grocery_chocolate" },
	counter = { "sandwich", "bread", "coffee", "cola", "water", "grocery_crisps", "grocery_chocolate" },
}
local together = {
	lunch = { "food", "chilled", "snacks" },
	cooler = { "beer", "drinks" },
	mixed = { "chilled", "drinks", "beer" },
}
local titles = { chilled = "drinks" }

-- Section, model, x, y, z. Use measured positions so a visitor can't move a shelf for everyone.
local displays = {
	-- Store 1
	{ "beer", "0xc50a202337fea18a", -792.65, -280.41, 3.55 },
	{ "beer", "0x278b7513e57e8ed7", -796.95, -275.38, 2.64 },
	{ "beer", "0xc50a202337fea18a", -787.23, -279.84, 3.58 },
	{ "beer", "0x892974758caafce6", -787.75, -275.85, 2.64 },
	{ "beer", "0x929978cd7237889f", -789.55, -276.89, 2.78 },
	{ "drinks", "0x4e07b2b051c6450b", -795.14, -275.73, 3.52 },
	{ "drinks", "0x66f1952addf795c5", -796.03, -277.70, 3.13 },
	{ "drinks", "0x84a9f8e70e6a9462", -789.42, -275.66, 3.57 },
	{ "drinks", "0xe1e49a4f9f0b45d8", -796.30, -279.92, 2.87 },
	{ "drinks", "0x84a9f8e70e6a9462", -794.77, -280.02, 3.32 },
	{ "food", "0x4f341e90bf8cbb20", -793.11, -276.10, 3.37 },
	{ "snacks", "0x5607e22c32cebcf4", -794.82, -277.47, 3.25 },
	{ "snacks", "0x0bcc206fdfa612a3", -797.61, -278.54, 3.79 },
	{ "sweets", "0x684b658dcfe68cd5", -792.04, -276.79, 2.68 },
	{ "counter", "0x3d31aa2fe8919ca0", -792.27, -277.99, 3.13 },
	-- Store 2
	{ "counter", "0x3d31aa2fe8919ca0", -1049.02, 217.99, 3.33 },
	{ "lunch", "0x4f341e90bf8cbb20", -1050.79, 215.89, 2.91 },
	{ "sweets", "0x684b658dcfe68cd5", -1052.78, 218.79, 2.68 },
	{ "cooler", "0xc50a202337fea18a", -1061.33, 216.96, 2.71 },
	{ "chilled", "0x9d15c310f55891cf", -1055.51, 213.98, 2.85 },
	{ "drinks", "0x4e07b2b051c6450b", -1049.23, 215.70, 3.20 },
	{ "food", "0x4f341e90bf8cbb20", -1063.56, 220.37, 3.25 },
	{ "sweets", "0x684b658dcfe68cd5", -1050.23, 218.08, 3.39 },
	{ "beer", "0xc50a202337fea18a", -1044.43, 221.95, 2.71 },
	{ "mixed", "0x9d15c310f55891cf", -1059.02, 214.02, 3.62 },
	{ "drinks", "0x4e07b2b051c6450b", -1059.52, 216.99, 2.63 },
	{ "mixed", "0xc50a202337fea18a", -1045.31, 219.78, 2.63 },
	{ "drinks", "0x4e07b2b051c6450b", -1045.35, 221.17, 4.08 },
	{ "beer", "0xc50a202337fea18a", -1060.24, 219.03, 3.26 },
}

if type(prop) ~= "table" or type(prop.place) ~= "function" then
	return
end

local reach = 2
local byId = {}
XEL.on("ready", function()
	if next(byId) then
		return
	end
	for _, row in displays do
		local groups = together[row[1]] or { row[1] }
		local title = label(titles[groups[1]] or groups[1])
		local ok, id = pcall(prop.place, {
			model = row[2], x = row[3], y = row[4], z = row[5],
			solid = false, frozen = true, distance = 32, zone = 0, interact = title,
		})
		if ok and type(id) == "number" and id > 0 then
			byId[id] = { groups = groups, title = title, x = row[3], y = row[4], z = row[5] }
		else
			print("Could not place grocery display", row[2], row[3], row[4])
		end
	end
end)

local function browse(p, at)
	local function here()
		local r = p:isStillHere() and player(p.source)
		return r and (r.zone or 0) == 0 and type(r.car) ~= "table" and not p.metadata.isDead
			and not p.metadata.cuffed and p:isNear(at, reach)
	end
	if not here() or not XEL.cooldown(p.source, "shelf", 0.5) then
		return
	end
	local items, offered = {}, {}
	for _, group in at.groups do
		for _, name in sections[group] do
			local line, item = lines[name], XEL.shared.items[name]
			if line and item and not item.soon and not offered[name] then
				local locked = Shop.missingLicence(p, stock, line) ~= nil
				table.insert(items, { label = item.label, right = XEL.money(line.price), disabled = locked, value = name })
				if not locked then
					offered[name] = line
				end
			end
		end
	end
	if #items == 0 then
		return
	end
	local choice = p:menu({ title = at.title, items = items, near = at, reach = reach, game = true })
	local line = offered[choice]
	if not line or not here() then
		return
	end
	if Shop.buy(p, at, stock, at.title, line, XEL.shared.items[choice].label, here) and here() then
		net.emit(p.source, "xel_shops:take")
	end
end

on("prop_interact", function(source, id)
	local at = byId[id]
	local p = at and XEL.getPlayer(source)
	if p then
		XEL.thread(function()
			XEL.once("shelf:" .. p.citizenid, function() browse(p, at) end)
		end)
	end
end)
