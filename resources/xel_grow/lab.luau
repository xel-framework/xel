-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Chemistry and mixing. A bench or a stove cooks a recipe out of what the chemist sells, in steps that come due on the
-- server's clock: the batch shows a sign, and the player who reads it right keeps it pure. A mixer stirs an additive into
-- a product: each additive brings an effect, and turns some effects already there into others. A product's effects and
-- its purity make its price. Everything is decided here; the player's game only says which line was chosen.

local say, label_of = Grow.say, Grow.label_of

---------------------------------------------------------------------------
-- Effects
---------------------------------------------------------------------------

local function sorted(set): { string }
	local list = {}
	for key in set do
		table.insert(list, key)
	end
	table.sort(list)
	return list
end

-- A product's effects, as a set, from its item's data; else those its kind starts with.
local function effects_of(name: string, metadata): { [string]: boolean }
	local set = {}
	local mix = type(metadata) == "table" and metadata.mix
	if type(mix) == "string" and mix ~= "" then
		for key in mix:gmatch("[%w_]+") do
			if Config.effects[key] then
				set[key] = true
			end
		end
		return set
	end
	local product = Config.products[name]
	for _, key in product and product.effects or {} do
		set[key] = true
	end
	return set
end

-- One additive stirred in: first what it turns, from what was there before; then what it brings, if there is room.
local function stir(set, additive): { [string]: boolean }
	local out = table.clone(set)
	for _, from in sorted(additive.turns or {}) do
		local to = additive.turns[from]
		if set[from] and not out[to] and Config.effects[to] then
			out[from] = nil
			out[to] = true
		end
	end
	local count = 0
	for _ in out do
		count += 1
	end
	if additive.adds and Config.effects[additive.adds] and not out[additive.adds] and count < Config.mix.most then
		out[additive.adds] = true
	end
	return out
end

local function effect_label(key: string): string
	local names = Grow.texts().effects or {}
	return names[key] or Config.text.en.effects[key] or key
end

-- The item's data for a product: its purity, its effects as keys (the same set gives the same text, so identical
-- products stack) and as words for the inventory.
local function metadata_for(purity: number, set)
	local keys = sorted(set)
	local words = {}
	for _, key in keys do
		table.insert(words, effect_label(key))
	end
	return { purity = purity, mix = table.concat(keys, "+"), effects = table.concat(words, ", ") }
end

-- For use.luau, which comes after this file.
Grow.effects_of, Grow.effect_label = effects_of, effect_label

-- What the buyer multiplies a price by for these effects.
Grow.value = function(name: string, metadata): number
	local sum = 1
	for key in effects_of(name, metadata) do
		sum += Config.effects[key] or 0
	end
	return math.max(Config.mix.floor, sum)
end

---------------------------------------------------------------------------
-- Cooking
---------------------------------------------------------------------------

local function recipe_of(t)
	return t.batch and Config.recipes[t.batch.recipe]
end

-- When step `i` of the batch comes due, in the server's seconds.
local function due(t, i: number): number
	local recipe = recipe_of(t)
	return t.batch.start + math.floor(recipe.minutes * 60 * recipe.steps[i].at)
end

local function window(): number
	return math.floor(Config.lab.window * 60)
end

-- Steps whose time went by untouched: each one costs purity. True when something changed.
local function overdue(t, now: number): boolean
	local recipe = recipe_of(t)
	local changed = false
	while recipe and t.batch.step <= #recipe.steps and now > due(t, t.batch.step) + window() do
		t.batch.purity = math.max(Config.lab.lowest, t.batch.purity - Config.lab.missed)
		t.batch.step += 1
		changed = true
	end
	return changed
end

-- The step to do now, or nil.
local function step_now(t)
	local recipe = recipe_of(t)
	if not recipe or t.batch.step > #recipe.steps or os.time() < due(t, t.batch.step) then
		return nil
	end
	return recipe.steps[t.batch.step]
end

local function cooked(t): boolean
	local recipe = recipe_of(t)
	return recipe ~= nil and t.batch.step > #recipe.steps and os.time() >= t.batch.ready
end

local function needs_text(recipe): string
	local parts = {}
	for _, line in recipe.takes do
		table.insert(parts, `{line[2]} × {label_of(line[1])}`)
	end
	return table.concat(parts, ", ")
end

local function start(player, t)
	local def = Config.stations[t.type]
	local rows = {}
	for _, name in def.recipes do
		local recipe = Config.recipes[name]
		local missing = false
		for _, line in recipe.takes do
			missing = missing or not player:hasItem(line[1], line[2])
		end
		table.insert(rows, {
			label = say("cook", { item = label_of(recipe.gives) }),
			description = say("cookNeeds", { needs = needs_text(recipe), count = recipe.count, minutes = math.ceil(recipe.minutes) }),
			disabled = missing or nil,
			value = name,
			short = `{say("cook", { item = label_of(recipe.gives) })}: {say("cookNeeds", { needs = needs_text(recipe), count = recipe.count, minutes = math.ceil(recipe.minutes) })}`,
		})
	end
	local name = player:menu({ title = Grow.title_of(t), items = rows, game = true })
	local recipe = name and Config.recipes[name]
	if not recipe or not table.find(def.recipes, name) or t.batch or t.claim or not Grow.near(player, t) then
		return
	end
	if not Grow.work(player, t, "starting", Config.ms.load, "station") then
		return
	end
	if t.batch or t.claim then
		return player:notify(say("busy"), "warning")
	end
	local take = {}
	for _, line in recipe.takes do
		table.insert(take, { name = line[1], count = line[2] })
	end
	local now = os.time()
	local batch = { recipe = name, purity = 100, start = now, ready = now + math.floor(recipe.minutes * 60), step = 1 }
	local ok, reason = Grow.commit(player, t, { take = take }, { set = { batch = batch } })
	if not ok then
		return player:notify(Grow.why_not(reason), "error")
	end
	player:notify(say("started", { minutes = math.ceil(recipe.minutes) }), "success")
end

-- The line they chose for the step that is due: the right one keeps it pure.
local function tend(player, t, action: string)
	local step = step_now(t)
	if not step or not Grow.owns(player, t) then
		return player:notify(say("notNow"), "warning")
	end
	local at = t.batch.step
	if not Grow.work(player, t, "tending", Config.lab.ms, "station") then
		return
	end
	overdue(t, os.time())
	if not t.batch or t.batch.step ~= at or t.claim then
		return player:notify(say("tooLate"), "warning")
	end
	local right = step.needs == action
	if not right then
		t.batch.purity = math.max(Config.lab.lowest, t.batch.purity - Config.lab.wrong)
	end
	t.batch.step += 1
	Grow.save(t)
	Grow.show(t)
	player:notify(say(right and "stepRight" or "stepWrong", { purity = t.batch.purity }), right and "success" or "warning")
end

local function take(player, t, done, give, key: string)
	if not done(t) then
		return
	elseif not Grow.owns(player, t) and not Config.steal then
		return player:notify(say("notYours"), "error")
	end
	if not Grow.work(player, t, "collecting", Config.ms.collect, "station") then
		return
	end
	if not done(t) or t.claim then
		return player:notify(say("gone"), "warning")
	end
	local line = give(t)
	local ok, reason = Grow.commit(player, t, { give = { line } }, { clear = { "batch" } })
	if not ok then
		return player:notify(Grow.why_not(reason), "error")
	end
	player:notify(say("collected", { count = line.count, item = label_of(line.name) }), "success")
	if not Grow.owns(player, t) then
		Grow.tell_owner(t, key)
	end
end

local function cooked_line(t)
	local recipe = recipe_of(t)
	return { name = recipe.gives, count = recipe.count, metadata = metadata_for(t.batch.purity, effects_of(recipe.gives, nil)) }
end

local actions = {
	start = start,
	collect = function(player, t) take(player, t, cooked, cooked_line, "stolenLab") end,
}
for _, action in Config.steps do
	actions["do_" .. action] = function(player, t) tend(player, t, action) end
end

Grow.kinds.lab = {
	ready = cooked,
	tick = function(t, _, now)
		return t.batch ~= nil and overdue(t, now)
	end,
	words = function(t, def)
		if cooked(t) then
			return say("promptBatch")
		elseif step_now(t) then
			return say("promptTend")
		end
		return say(t.batch and "promptCooking" or def.prompt or "promptLab")
	end,
	status = function(t, def)
		overdue(t, os.time())
		local recipe = recipe_of(t)
		if not recipe then
			return say("labEmpty")
		elseif cooked(t) then
			return say("batchReady", { count = recipe.count, item = label_of(recipe.gives), purity = t.batch.purity })
		end
		local step = step_now(t)
		local line = say("cooking", { item = label_of(recipe.gives), purity = t.batch.purity, minutes = math.max(0, math.ceil((t.batch.ready - os.time()) / 60)) })
		return step and line .. "\n" .. say("sign_" .. step.needs) or line
	end,
	rows = function(player, t, def, add)
		overdue(t, os.time())
		if cooked(t) and (Grow.owns(player, t) or Config.steal) then
			local recipe = recipe_of(t)
			add("collect", say("collect", { count = recipe.count, item = label_of(recipe.gives) }))
		elseif step_now(t) and Grow.owns(player, t) then
			for _, action in Config.steps do
				add("do_" .. action, say("do_" .. action))
			end
		elseif not t.batch and Grow.owns(player, t) then
			add("start", say("startCook"))
		end
	end,
	actions = actions,
	contents = function(t)
		return cooked(t) and cooked_line(t) or nil
	end,
}

---------------------------------------------------------------------------
-- Mixing
---------------------------------------------------------------------------

local function mixed(t): boolean
	return t.batch ~= nil and t.batch.mix ~= nil and os.time() >= t.batch.ready
end

local function mixed_line(t)
	local set = effects_of(t.batch.name, { mix = t.batch.mix })
	return { name = t.batch.name, count = t.batch.count, metadata = metadata_for(t.batch.purity, set) }
end

local function describe(item): string
	local words = {}
	for _, key in sorted(effects_of(item.name, item.metadata)) do
		table.insert(words, effect_label(key))
	end
	local purity = type(item.metadata) == "table" and XEL.int(item.metadata.purity, 0, 100) or 0
	return say("purityRow", { purity = purity }) .. (#words > 0 and " · " .. table.concat(words, ", ") or "")
end

local function mix(player, t)
	local def = Config.stations[t.type]
	local pockets = player:getInventory()
	local products, additives = {}, {}
	for _, item in pockets and pockets.items or {} do
		if Config.products[item.name] then
			table.insert(products, item)
		elseif Config.additives[item.name] then
			additives[item.name] = (additives[item.name] or 0) + item.count
		end
	end
	if #products == 0 then
		return player:notify(say("noProduct"), "warning")
	elseif next(additives) == nil then
		return player:notify(say("noAdditive"), "warning")
	end
	local rows = {}
	for i, item in products do
		table.insert(rows, { label = `{item.count} × {label_of(item.name)}`, description = describe(item), value = i, short = `{item.count} × {label_of(item.name)}, {describe(item)}` })
	end
	local pick = player:menu({ title = say("mixWhat"), items = rows, game = true })
	local product = pick and products[pick]
	if not product then
		return
	end
	rows = {}
	for _, name in sorted(additives) do
		table.insert(rows, { label = label_of(name), right = `× {additives[name]}`, value = name })
	end
	local additive = player:menu({ title = say("mixWith"), items = rows, game = true })
	if not additive or not additives[additive] then
		return
	end
	local most = math.min(product.count, math.floor(additives[additive] / Config.mix.per), def.most)
	if most < 1 then
		return player:notify(say("noAdditive"), "warning")
	end
	local form = player:input({
		title = label_of(product.name),
		fields = { { name = "count", label = say("howMany"), type = "number", min = 1, max = most, default = most, required = true } },
	})
	local count = form and XEL.int(form.count, 1, most)
	if not count or t.batch or t.claim or not Grow.near(player, t) then
		return
	end
	if not Grow.work(player, t, "mixing", Config.ms.load, "station") then
		return
	end
	if t.batch or t.claim then
		return player:notify(say("busy"), "warning")
	end
	local purity = type(product.metadata) == "table" and XEL.int(product.metadata.purity, 0, 100) or 0
	local set = stir(effects_of(product.name, product.metadata), Config.additives[additive])
	local batch = {
		name = product.name, count = count, purity = purity, mix = table.concat(sorted(set), "+"),
		ready = os.time() + math.floor(def.minutes * 60),
	}
	local ok, reason = Grow.commit(player, t, {
		take = { { name = product.name, count = count, slot = product.slot, metadata = product.metadata or {} }, { name = additive, count = count * Config.mix.per } },
	}, { set = { batch = batch } })
	if not ok then
		return player:notify(Grow.why_not(reason), "error")
	end
	player:notify(say("mixing", { minutes = math.ceil(def.minutes) }), "success")
end

Grow.kinds.mix = {
	ready = mixed,
	words = function(t)
		return say(mixed(t) and "promptMixed" or "promptMixer")
	end,
	status = function(t, def)
		if not t.batch then
			return say("mixerEmpty", { count = def.most })
		elseif mixed(t) then
			local line = mixed_line(t)
			return say("mixReady", { count = line.count, item = label_of(line.name), effects = line.metadata.effects })
		end
		return say("mixingStatus", { count = t.batch.count, item = label_of(t.batch.name), minutes = math.ceil((t.batch.ready - os.time()) / 60) })
	end,
	rows = function(player, t, def, add)
		if mixed(t) and (Grow.owns(player, t) or Config.steal) then
			add("collect", say("collect", { count = t.batch.count, item = label_of(t.batch.name) }))
		elseif not t.batch and Grow.owns(player, t) then
			add("mix", say("mix"))
		end
	end,
	actions = {
		mix = mix,
		collect = function(player, t) take(player, t, mixed, mixed_line, "stolenLab") end,
	},
	contents = function(t)
		return mixed(t) and mixed_line(t) or nil
	end,
}

-- For the tests and other scripts: what an additive does to a product, without anything taken.
provide("mixPreview", function(product: string, effects: string?, additive: string)
	local add = Config.additives[additive]
	if not add or not Config.products[product] then
		return nil
	end
	local set = stir(effects_of(product, effects and { mix = effects } or nil), add)
	return table.concat(sorted(set), "+"), Grow.value(product, { mix = table.concat(sorted(set), "+") })
end)

XEL.registerPlaceType("lab_supplier", {
	label = function() return say("chemist") end,
	prompt = function() return say("supplierPrompt") end,
	blip = false,
	radius = 2,
	group = "grow",
	description = "Chemicals, additives, benches, stoves and mixers",
}, function(player, place)
	Grow.shop(player, place, Config.chemist)
end)
