-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Settings of xel_grow. `restart xel_grow` after a change. Plants and stations already in the world stay, and follow
-- the new numbers from then on.

Config = {
	locale = nil, -- nil: the language of xel_core. Or a table of Config.text below: "en", "fr"

	reach = 2, -- metres from a plant or a station to use it
	pause = 1, -- seconds between two actions of the same player
	tick = 15, -- seconds between two looks at every plant: their stage, their prompt
	ahead = 0.7, -- metres in front of the player where a plant or a station is put
	down = 0.92, -- metres from where the server measures a player (the waist) to the ground, when their game can't say how high it is

	-- Limits. A character may own this many plants and this many stations; no more than `area.most` plants within
	-- `area.radius` metres of a new one, whoever owns them; nothing closer than `spacing` to another (the platform mixes up
	-- two objects of one model nearer than 2 m); and no more than `most` plants and stations on the whole server.
	perPlayer = { plants = 6, stations = 4 },
	area = { radius = 25, most = 15 },
	spacing = 2,
	most = 400,

	-- Who else may harvest a ripe plant or take what a station has made: true, anyone (the owner is told); false, only
	-- the owner.
	steal = true,

	-- The police, and other jobs of these types, seize plants and stations: on their job menu, and in the menu of the
	-- object itself. With `keep`, what was ripe or ready goes into their pockets, as evidence.
	police = { types = { "law" }, grade = 0, ms = 5000, keep = true },

	-- Where the money of a sale goes: "cash", "bank" or "dirty".
	account = "dirty",
	-- What sales take off a price, for everyone, in percent of it, each one sold; how low it can go, in percent; and how
	-- many sold are forgotten each minute.
	market = { drop = 1, lowest = 50, back = 3 },
}

-- What grows. Times are on the server's clock: a plant grows while nobody is near, and while the server is off it
-- doesn't. `minutes` from seed to harvest with water all along; water and feed go down by so much an hour; without
-- water it doesn't grow, and loses `dry` health an hour (it dies at 0); with water it gets back `heal` an hour.
-- Feed makes it grow `boost` times faster. Ripe, it waits `ripeHours` for the harvest, then withers.
-- `yield`: how many come of a plant, from the worst care to the best; `purity` likewise, in percent.
-- `stages`: from which share of its growth it shows which model. Model numbers are 16 hex digits.
Config.plants = {
	weed = {
		seed = "weed_seed", -- the item one plants
		pot = "grow_pot", -- also used up when planting. nil: straight in the ground
		gives = "weed_bud", -- what the harvest is
		minutes = 90,
		water = 50, -- an hour
		feed = 25,
		dry = 30,
		heal = 10,
		boost = 1.25,
		ripeHours = 24,
		yield = { 4, 10 },
		purity = { 30, 95 },
		-- Names from the game's files, hashed; each one seen in the game.
		stages = {
			{ at = 0, model = "78dfdc93e45edef1" }, -- prop_am_pot_roman_02a: an empty terracotta pot
			{ at = 0.2, model = "8d447cdc266049c5" }, -- veg_pot_cannabis_int_02: a small plant in a pot
			{ at = 0.55, model = "48e87822aba27a82" }, -- veg_pot_cannabis_int_01: a tall green plant
			{ at = 1, model = "290fe13d5d3a90a4" }, -- veg_pot_cannabis_sml_01: in flower, with buds: ripe
		},
		dead = "038649e16d674e41", -- prop_am_weed_branch_01a: a cut branch on the ground
	},
}

-- What one gives a plant: the item, and how much of the need it fills.
Config.care = {
	water = { item = "grow_water", amount = 100, ms = 3000 },
	feed = { item = "grow_fertiliser", amount = 100, ms = 3000 },
}

-- Stations: an item that is put down where the player stands. `kind`:
--   "dry" (the default): `takes` one of an item for `per` of `gives`, up to `most` at once, in `minutes`. The purity of
--        what comes out is that of what went in.
--   "lab": cooks one of its `recipes` (Config.recipes), in steps.
--   "mix": stirs an additive into a product (Config.additives), up to `most` at once, in `minutes`.
-- `label`: its name, a key of Config.text. `model`: as above (all four seen in the game). A "lab" station's `prompt`:
-- the key of Config.text its prompt says while nothing cooks (default "promptLab"). `gamePrompt = false`: XEL's
-- prompt and key near it instead of the game's own on the object, for a model too small for the game's (the stove:
-- seen in the game, its prompt showed only with the camera close and its key did nothing).
Config.stations = {
	rack = {
		item = "grow_rack",
		takes = "weed_bud",
		gives = "weed",
		per = 2, -- of `gives` for each one of `takes`
		most = 40,
		minutes = 30,
		model = "2466f99dc4a79874", -- prop_am_workbench_wood_01a
	},
	bench = {
		kind = "lab",
		item = "lab_bench",
		label = "bench",
		prompt = "promptLab",
		recipes = { "coke", "ecstasy" },
		model = "40764742e8a06839", -- prop_am_workbench_metal_01a
	},
	stove = {
		kind = "lab",
		item = "lab_stove",
		label = "stove",
		prompt = "promptStove",
		gamePrompt = false,
		recipes = { "meth" },
		model = "96fa964e5eb477be", -- prop_am_camping_stove_01a
	},
	mixer = {
		kind = "mix",
		item = "lab_mixer",
		label = "mixer",
		most = 20,
		minutes = 2,
		model = "6f4afdb4dd8a598a", -- prop_am_mixer_drugs_01a
	},
}

-- What a bench or a stove cooks: what it `takes` ({item, count}), what it `gives` and how many, in `minutes`. While it
-- cooks, each of its `steps` comes due at a share of that time (`at`) and shows its sign: the player who does what it
-- `needs` (one of Config.steps) keeps the batch pure. A batch starts at 100 % purity.
Config.recipes = {
	coke = {
		takes = { { "coca_paste", 2 }, { "chem_solvent", 1 } },
		gives = "coke",
		count = 10,
		minutes = 12,
		steps = { { at = 0.2, needs = "stir" }, { at = 0.5, needs = "heat" }, { at = 0.8, needs = "filter" } },
	},
	meth = {
		takes = { { "chem_base", 2 }, { "chem_catalyst", 1 }, { "chem_solvent", 1 } },
		gives = "meth",
		count = 8,
		minutes = 15,
		steps = { { at = 0.15, needs = "heat" }, { at = 0.4, needs = "stir" }, { at = 0.65, needs = "cool" }, { at = 0.9, needs = "filter" } },
	},
	ecstasy = {
		takes = { { "chem_base", 1 }, { "chem_binder", 2 } },
		gives = "ecstasy",
		count = 12,
		minutes = 10,
		steps = { { at = 0.3, needs = "stir" }, { at = 0.7, needs = "press" } },
	},
}

-- The lines of a step, in this order. Each has its words (do_<name>) and the sign that asks for it (sign_<name>).
Config.steps = { "stir", "heat", "cool", "filter", "press" }

-- A step stays open `window` minutes. A wrong line takes `wrong` off the purity, a step let go by `missed`; never
-- below `lowest`. `ms`: the bar of a step.
Config.lab = { window = 3, wrong = 20, missed = 25, lowest = 5, ms = 2500 }

-- Effects a product can have, and what each adds to its price: 0.25 is a quarter more. Their names are in Config.text.
Config.effects = {
	mellow = 0.10,
	bright = 0.15,
	chatty = 0.18,
	giggly = 0.22,
	warm = 0.12,
	icy = 0.20,
	sharp = 0.25,
	numb = 0.28,
	clear = 0.35,
	dreamy = 0.30,
	glowing = 0.45,
	floaty = 0.40,
	peckish = 0.05,
	heavy = -0.05,
	drowsy = -0.10,
	jittery = -0.15,
	bitter = -0.20,
}

-- The products, and the effects each one has before anything is mixed in.
Config.products = {
	weed = { effects = { "mellow" } },
	coke = { effects = { "sharp" } },
	meth = { effects = { "jittery" } },
	ecstasy = { effects = { "giggly" } },
}

-- What a mixer stirs in. Each additive first `turns` an effect that is there into another (unless that one is there
-- already), then `adds` its own if the product has fewer than `Config.mix.most`. Items of xel_core work too.
Config.additives = {
	orange = { adds = "bright", turns = { drowsy = "clear", heavy = "warm" } },
	coffee = { adds = "jittery", turns = { drowsy = "sharp", mellow = "chatty" } },
	cola = { adds = "chatty", turns = { bitter = "bright", icy = "giggly" } },
	mint_leaves = { adds = "icy", turns = { warm = "clear", jittery = "mellow" } },
	chili = { adds = "warm", turns = { icy = "numb", chatty = "jittery" } },
	honey = { adds = "drowsy", turns = { jittery = "dreamy", bitter = "mellow" } },
	ginger = { adds = "sharp", turns = { heavy = "bright", dreamy = "glowing" } },
	charcoal = { adds = "heavy", turns = { bright = "bitter", giggly = "numb" } },
	sugar_cubes = { adds = "giggly", turns = { sharp = "dreamy", numb = "floaty" } },
	vanilla = { adds = "dreamy", turns = { peckish = "warm", clear = "glowing" } },
	sea_salt = { adds = "peckish", turns = { sharp = "bitter", warm = "floaty" } },
}

-- At most this many effects on one product; `per` additives for each one mixed; the price never falls below `floor`
-- times the product's own, however bad its effects.
Config.mix = { most = 6, per = 1, floor = 0.3 }

-- How long the bars are, in thousandths of a second.
Config.ms = { plant = 4000, harvest = 5000, pull = 3000, place = 3000, load = 3000, collect = 3000 }

-- The game's own gestures meanwhile: {dictionary, clip}. nil: none.
Config.gestures = {
	plant = { "ambient@scenarios@kneel@hammer@ground@male_a@average@base", "base" },
	water = { "ambient@scenarios@stand@hose@driveway@male_a@average@base", "base" },
	harvest = { "ambient@scenarios@kneel@hammer@ground@male_a@average@base", "base" },
	station = { "ambient@scenarios@stand@clean@table@male_a@average@base", "base" },
	-- While a product is taken (Config.doses). From xel_emotes' list; not seen with a dose in the game yet.
	smoke = { "ambient@scenarios@stand@cheer@smoke@male_b@average@base", "base" },
	swallow = { "ambient@scenarios@stand@cheer@drink@male_b@average@base", "base" },
}

-- Who sells what players need. Each line is a type of place, under its name in /place: change one, take one out, add your
-- own, or move items from one to another. A seller taken out is off the map once the server (or xel_core) restarts; its
-- places come back with it.
--   label    its name: a key of Config.text, or the name itself. prompt: the same, for its key
--   items    what it sells, {name, price}, in this order: items of this resource or any other's
--   account  what it takes: "cash" (the default), "bank" or "dirty"
--   blip     false: not on the map. icon: its icon there
--   ped      who stands there: a name of xel_core/config/peds.luau, or "random". nil: nobody
--   stores   also on this shelf of xel_shops ("general": the stores), while both resources run
--   sort     what its things come under on that shelf, when it is a long one: a key of Config.text, or the name itself.
--            Without it: its label
--   retired  true: the menu of /place doesn't offer one, unless the server has some already
-- "The city's shops" in /place puts the first four down at once, where xel_core/config/cityshops.luau says.
Config.sellers = {
	grow_garden = {
		label = "garden",
		icon = "blip_store_flower",
		ped = "a_f_x_kl_genshopkeeper_00",
		items = {
			{ name = "grow_pot", price = 15 },
			{ name = "grow_water", price = 4 },
			{ name = "grow_fertiliser", price = 12 },
		},
	},
	grow_seeds = {
		label = "seeds",
		prompt = "seedsPrompt",
		blip = false,
		ped = "a_m_x_aa_hiphop_casual_mixed_mid_00",
		items = {
			{ name = "weed_seed", price = 40 },
		},
	},
	grow_hardware = {
		label = "hardware",
		icon = "blip_store_paint",
		ped = "a_m_x_kl_genshopkeeper_00",
		stores = "hardware",
		items = {
			{ name = "grow_rack", price = 450 },
			{ name = "lab_bench", price = 1200 },
			{ name = "lab_stove", price = 800 },
			{ name = "lab_mixer", price = 600 },
		},
	},
	grow_chemist = {
		label = "chemist",
		blip = false,
		ped = "a_m_x_aa_genpopshabby_casual_mixed_low_00",
		items = {
			{ name = "coca_paste", price = 60 },
			{ name = "chem_solvent", price = 35 },
			{ name = "chem_base", price = 50 },
			{ name = "chem_catalyst", price = 70 },
			{ name = "chem_binder", price = 25 },
		},
	},
	-- What a mixer stirs in. The stores of xel_shops have it: a place of its own is for a server without them.
	grow_grocer = {
		label = "grocer",
		icon = "blip_store_convenience",
		ped = "s_f_x_aa_shopkeeperbodega_00",
		stores = "general",
		sort = "stores",
		items = {
			{ name = "mint_leaves", price = 6 },
			{ name = "chili", price = 6 },
			{ name = "honey", price = 8 },
			{ name = "ginger", price = 7 },
			{ name = "charcoal", price = 5 },
			{ name = "sugar_cubes", price = 4 },
			{ name = "vanilla", price = 12 },
			{ name = "sea_salt", price = 3 },
		},
	},

	-- The two that sold everything before there were others. Places of these types go on as they were, with prices of their
	-- own. New ones aren't offered: a small server that wants only these two takes `retired` out.
	grow_supplier = {
		label = "supplier",
		retired = true,
		icon = "blip_store_flower",
		items = {
			{ name = "weed_seed", price = 40 },
			{ name = "grow_pot", price = 15 },
			{ name = "grow_water", price = 4 },
			{ name = "grow_fertiliser", price = 12 },
			{ name = "grow_rack", price = 450 },
		},
	},
	lab_supplier = {
		label = "chemist",
		retired = true,
		blip = false,
		items = {
			{ name = "coca_paste", price = 60 },
			{ name = "chem_solvent", price = 35 },
			{ name = "chem_base", price = 50 },
			{ name = "chem_catalyst", price = 70 },
			{ name = "chem_binder", price = 25 },
			{ name = "mint_leaves", price = 6 },
			{ name = "chili", price = 6 },
			{ name = "honey", price = 8 },
			{ name = "ginger", price = 7 },
			{ name = "charcoal", price = 5 },
			{ name = "sugar_cubes", price = 4 },
			{ name = "vanilla", price = 12 },
			{ name = "sea_salt", price = 3 },
			{ name = "lab_bench", price = 1200 },
			{ name = "lab_stove", price = 800 },
			{ name = "lab_mixer", price = 600 },
		},
	},
}

-- What the buyer pays (place type grow_buyer) for one, at 100 % purity and without effects. Each effect adds its part
-- (Config.effects). Less pure, less: at 0 % it pays `floor` percent of the price.
Config.buyer = {
	floor = 30,
	prices = { weed = 30, coke = 90, meth = 70, ecstasy = 50 },
}

-- Selling to the game's own people in the street: aim at one with empty hands and a product in the pockets or the bag, and
-- "Sell" is beside the game's own buttons. Needs a platform with `peds.focus` and `ui.aim_prompt`; elsewhere nothing shows. The price is the
-- buyer's (above), times `price`. The server can't see these people, who are each game's own: what bounds the sales is
-- counted on the character and on the place.
Config.street = {
	on = true,
	price = 1.2, -- times what the buyer pays: one at a time in the open is more work
	most = 3, -- how many one of them takes, at most
	refuse = 30, -- percent of them who want none
	call = 40, -- percent of those who refuse, who call the police (needs xel_jobs, and somebody on duty)
	ms = 2500, -- the bar
	reach = 3, -- metres
	perHour = 30, -- people one character may ask in an hour, whatever they answer; kept through restarts
	-- No more than `most` sales within `radius` metres in `minutes`, whoever sells: then one has to move on.
	area = { radius = 40, most = 6, minutes = 10 },
	alert = { radius = 60, seconds = 180, icon = "blip_wanted_star_fill", colour = "red", jobs = { "law" } },
}

-- Taking the products, from the inventory. The use and the effects come from #46 by BlackPhantomm (xel_drugs).
-- A dose fills a bar, then the item is gone and it acts for a while: health and armour at once, health back each
-- second, the screen's colour, stamina and walking pace; some end with a crash. Every dose leaves toxicity, which goes
-- down with time; too much at once is an overdose, and they go down as from any death. Going down clears it.
-- Purity: heal, armour and regen go with it (60 % does 60 %); the time and the screen go from `lowest` of the numbers
-- at 0 % to all of them at 100 %; and less pure leaves more toxicity, up to 1 + `dirty` times as much at 0 %.
Config.use = {
	seconds = 3, -- the bar. They can stop it
	pause = 1, -- seconds between two doses
	purity = 60, -- a product without a purity (from elsewhere, or given by staff) counts as this
	lowest = 0.5,
	dirty = 0.5,
	maxArmour = 50, -- doses never take armour above this, in the game's points
	body = true, -- false: no health, armour, screen, stamina or pace; doses only leave toxicity
	-- Each dose adds its `tox`; another product within `mixSeconds` of the last adds `mix` times as much. It goes down
	-- by `decay` a minute, also while they are away. At `warn` they are told; from `drain` they lose `drainPerSecond`
	-- health a second; at `lethal`, an overdose.
	toxicity = { decay = 2, mixSeconds = 300, mix = 1.5, warn = 60, drain = 80, drainPerSecond = 1, lethal = 100 },
}

-- What a dose of each product does, at 100 % purity. Take one out and it can't be taken.
--   heal, armour  health and armour at once, in the game's points
--   tox           toxicity one dose leaves
--   seconds       how long it acts; regen: health back each second meanwhile
--   crash         {seconds, drain}: after it, how long they lose `drain` health a second. nil: none
--   filter        the screen's colour meanwhile: POSTFX_DRUG_cokeGOOD, MKU_drugtrip_intro or Drug_Mandy_Spangled (the
--                 ones the platform takes), at `strength`, 0 to 1. nil: none
--   stamina       how fast they tire meanwhile: 0.5 is half as fast. nil: as always
--   gesture       a key of Config.gestures, played during the bar. nil: none
-- The feeling each one gives is `feelings` in Config.text.
Config.doses = {
	weed = { heal = 10, armour = 10, tox = 5, seconds = 120, regen = 0.2, filter = "MKU_drugtrip_intro", strength = 0.3, gesture = "smoke" },
	coke = { tox = 18, seconds = 90, regen = 0.5, filter = "POSTFX_DRUG_cokeGOOD", strength = 0.5, stamina = 0.5 },
	meth = { tox = 30, seconds = 120, regen = 0.8, crash = { 60, 0.5 }, filter = "Drug_Mandy_Spangled", strength = 0.5, stamina = 0.3, gesture = "smoke" },
	ecstasy = { heal = 15, tox = 8, seconds = 60, regen = 0.1, gesture = "swallow" },
}

-- What each effect of a product (Config.effects) adds to a dose, on top of the product's own. All optional:
--   filter, strength  the screen's colour: the strongest of the product's and its effects' shows
--   stamina, pace     multiply how fast they tire, and their walking pace (kept between 0.5 and 1.15)
--   longer            a share more time: 0.25 is a quarter longer
--   heal, armour, tox added to the product's
Config.felt = {
	mellow = { heal = 5 },
	bright = { pace = 1.05 },
	chatty = { longer = 0.1 },
	giggly = { filter = "MKU_drugtrip_intro", strength = 0.35 },
	warm = { heal = 5 },
	icy = { stamina = 0.85 },
	sharp = { stamina = 0.8, pace = 1.05 },
	numb = { armour = 10 },
	clear = { tox = -3 },
	dreamy = { filter = "MKU_drugtrip_intro", strength = 0.6, longer = 0.25 },
	glowing = { filter = "Drug_Mandy_Spangled", strength = 0.8, longer = 0.25 },
	floaty = { filter = "MKU_drugtrip_intro", strength = 0.5, pace = 0.9 },
	peckish = { longer = -0.1 },
	heavy = { pace = 0.9, stamina = 1.2 },
	drowsy = { pace = 0.85, longer = 0.15 },
	jittery = { stamina = 0.8, tox = 3 },
	bitter = { tox = 3 },
}

-- The items this resource makes, with their weight in grams. Their names are in Config.text.
Config.items = {
	weed_seed = { weight = 5 },
	grow_pot = { weight = 1200 },
	grow_water = { weight = 1000 },
	grow_fertiliser = { weight = 500 },
	weed_bud = { weight = 20 },
	grow_rack = { weight = 2500, stack = false },
	coca_paste = { weight = 250 },
	chem_solvent = { weight = 1000 },
	chem_base = { weight = 500 },
	chem_catalyst = { weight = 200 },
	chem_binder = { weight = 300 },
	mint_leaves = { weight = 30 },
	chili = { weight = 30 },
	honey = { weight = 250 },
	ginger = { weight = 80 },
	charcoal = { weight = 150 },
	sugar_cubes = { weight = 100 },
	vanilla = { weight = 20 },
	sea_salt = { weight = 100 },
	meth = { weight = 5 },
	ecstasy = { weight = 2 },
	lab_bench = { weight = 3000, stack = false },
	lab_stove = { weight = 3000, stack = false },
	lab_mixer = { weight = 3000, stack = false },
}

-- What players read. {words in braces} are filled in: keep them as they are.
Config.text = {
	en = {
		-- Prompts on the objects, and their names
		plant = "Cannabis plant",
		rack = "Drying table",
		promptLook = "Look at the plant",
		promptWater = "Water the plant",
		promptHarvest = "Harvest the plant",
		promptDead = "Clear the dead plant",
		promptStation = "Use the drying table",
		promptReady = "Take the dried weed",
		-- The menu of a plant
		status = "Grown {growth}% · Water {water}% · Feed {feed}% · Health {health}%",
		ripe = "Ripe: about {count} to harvest.",
		deadStatus = "Dead.",
		owner = "Yours.",
		notOwner = "Somebody else's.",
		water = "Water it",
		feed = "Feed it",
		harvest = "Harvest it",
		pull = "Pull it out",
		seize = "Seize it",
		remove = "Remove it (staff)",
		needItem = "You need: {item}",
		-- Bars
		planting = "Planting",
		watering = "Watering",
		feeding = "Feeding",
		harvesting = "Harvesting",
		pulling = "Pulling it out",
		seizing = "Seizing",
		setting = "Setting it up",
		loading = "Laying it out",
		collecting = "Taking it",
		packing = "Packing it up",
		-- What they are told
		planted = "Planted. Water it now and then.",
		placed = "Set up.",
		watered = "Watered.",
		fed = "Fed.",
		harvested = "You harvest {count} × {item}.",
		pulled = "Gone.",
		seized = "Seized.",
		seizedGot = "Seized. {count} × {item} as evidence.",
		removed = "Removed.",
		stolen = "Somebody harvested one of your plants.",
		stolenStation = "Somebody emptied one of your drying tables.",
		seizedYours = "The police took one of your plants or tables.",
		notRipe = "It isn't ripe yet.",
		notYours = "That isn't yours.",
		tooMany = "You have {count} already. That's as many as you may have.",
		crowded = "There are too many plants around here.",
		tooClose = "Too close to something else. Move a little.",
		full = "There is no room for more on this server.",
		cantHere = "You can't do that here.",
		unable = "You can't do that like this.",
		busy = "Someone is busy with it.",
		slowDown = "One moment.",
		walkedAway = "You walked away.",
		stopped = "You stopped.",
		pocketsFull = "Your pockets are full. Make room, or carry a bag: a duffel bag takes a lot more.",
		gone = "It isn't there any more.",
		failed = "That didn't work. Look before trying again.",
		noProps = "It's there, but this server can't show it yet.",
		-- Stations
		stationStatus = "{count} × {item} drying: ready in {minutes} min.",
		stationReadyStatus = "Ready: {count} × {item}.",
		stationEmpty = "Empty. It takes {item}: {count} at most, for {minutes} min.",
		load = "Lay out {item}",
		loadPick = "Which {item}?",
		purityRow = "Purity {purity}%",
		howMany = "How many",
		collect = "Take {count} × {item}",
		pack = "Pack it up",
		loaded = "Laid out. Ready in {minutes} min.",
		collected = "You take {count} × {item}.",
		packed = "Packed up.",
		notEmpty = "Empty it first.",
		nothingToLoad = "You have no {item}.",
		-- Shops
		supplier = "Garden supplies",
		supplierPrompt = "Buy supplies",
		garden = "Garden shop",
		seeds = "Seed dealer",
		seedsPrompt = "See what they have",
		hardware = "Hardware shop",
		grocer = "Grocer",
		stores = "Herbs and spices", -- the sort these come under in the stores
		noMoney = "You don't have enough money.",
		notForSale = "Nothing for sale here for now.",
		buyer = "Buyer",
		buyerPrompt = "Sell",
		bought = "Bought for {price}.",
		cantBuy = "Not bought: {reason}",
		sellAll = "Sell everything",
		each = "{price} each",
		sold = "Sold for {price}.",
		nothing = "Come back with something to sell.",
		lower = "The price has just gone down. Look again.",
		saleReason = "A sale",
		-- To passers-by
		streetSell = "Sell",
		streetOffer = "Making an offer",
		streetSold = "{count} × {item} sold for {price}.",
		streetNo = "Not interested.",
		streetCalls = "Not interested. They are taking out their phone...",
		streetTired = "Too many deals around here. Move on.",
		streetHour = "That's enough for now. Lie low for a while.",
		streetGone = "They have walked away.",
		streetPlace = "a street deal",
		streetAlert = "Someone called: drugs are being sold, near the place marked on your map.",
		streetLabel = "Drug deal",
		-- /grow
		mine = "Your plants and tables",
		none = "You have none.",
		away = "{distance} m away",
		bench = "Chemistry bench",
		stove = "Camping stove",
		mixer = "Mixer",
		chemist = "Chemist",
		promptLab = "Use the bench",
		promptStove = "Use the stove",
		promptCooking = "Look at the batch",
		promptTend = "Tend the batch",
		promptBatch = "Take the batch",
		promptMixer = "Use the mixer",
		promptMixed = "Take the mix",
		labEmpty = "Nothing on it.",
		startCook = "Start a batch",
		cook = "Cook {item}",
		cookNeeds = "{needs}: {count}, in {minutes} min",
		starting = "Setting up",
		tending = "Working",
		started = "It's going. Ready in {minutes} min: stay close, it will need you.",
		cooking = "{item} on the way: purity {purity}%, about {minutes} min left.",
		batchReady = "Ready: {count} × {item}, purity {purity}%.",
		notNow = "Nothing to do now.",
		tooLate = "Too late for that.",
		stepRight = "Done right. Purity {purity}%.",
		stepWrong = "That wasn't it. Purity {purity}%.",
		stolenLab = "Somebody emptied one of your stations.",
		do_stir = "Stir it",
		do_heat = "Turn the heat up",
		do_cool = "Let it cool",
		do_filter = "Filter it",
		do_press = "Press it",
		sign_stir = "It is settling in lumps at the bottom.",
		sign_heat = "It has gone cold and thick.",
		sign_cool = "It is bubbling hard, and smells burnt.",
		sign_filter = "Bits float on the top.",
		sign_press = "It has set into a soft paste.",
		mix = "Mix something in",
		mixWhat = "Mix what?",
		mixWith = "With what?",
		noProduct = "You have nothing to mix.",
		noAdditive = "You have nothing to mix in.",
		mixing = "Mixing. Ready in {minutes} min.",
		mixerEmpty = "Empty. Up to {count} at once.",
		mixingStatus = "{count} × {item} mixing: ready in {minutes} min.",
		mixReady = "Ready: {count} × {item}. {effects}",
		effects = {
			mellow = "Mellow", bright = "Bright", chatty = "Chatty", giggly = "Giggly", warm = "Warm", icy = "Icy",
			sharp = "Sharp", numb = "Numb", clear = "Clear-headed", dreamy = "Dreamy", glowing = "Glowing", floaty = "Floaty",
			peckish = "Peckish", heavy = "Heavy", drowsy = "Drowsy", jittery = "Jittery", bitter = "Bitter",
		},
		-- Taking a product
		taking = "Taking {item}",
		putAway = "You put it away.",
		feel = "{feeling}. {effects}({purity}% pure)",
		warn = "You don't feel well. Slow down.",
		overdose = "Your heart is racing out of control...",
		feelings = { weed = "Relaxed", coke = "Wired", meth = "Tweaking", ecstasy = "Loose" },
		-- The police
		seizeAction = "Seize a plant or a table",
		useAction = "The plant or station here",
		nothingHere = "No plant or station here.",
		nothingNear = "Nothing to seize here.",
		items = {
			weed_seed = { "Cannabis seed", "Plant it, in a pot." },
			grow_pot = { "Plant pot", "With its earth." },
			grow_water = { "Water jug", "Five litres, for plants." },
			grow_fertiliser = { "Fertiliser", "Plants grow faster with it." },
			weed_bud = { "Cannabis buds", "Fresh. Dry them first." },
			grow_rack = { "Drying table", "Put it down, lay buds out on it." },
			coca_paste = { "Coca paste", "Raw. It needs work." },
			chem_solvent = { "Solvent", "A can of it. Keep it from flames." },
			chem_base = { "Base powder", "White, and unlabelled." },
			chem_catalyst = { "Catalyst", "A small brown bottle." },
			chem_binder = { "Binder", "Holds a pill together." },
			mint_leaves = { "Mint leaves", "Fresh." },
			chili = { "Chili flakes", "Hot." },
			honey = { "Honey", "A small jar." },
			ginger = { "Ginger root", "Knobbly." },
			charcoal = { "Charcoal", "Powdered, for the kitchen." },
			sugar_cubes = { "Sugar cubes", "A box of them." },
			vanilla = { "Vanilla pod", "Smells of cake." },
			sea_salt = { "Sea salt", "Coarse." },
			meth = { "Meth", "Crystals in a small bag." },
			ecstasy = { "Pills", "Pressed, with a stamp." },
			lab_bench = { "Chemistry bench", "Put it down to cook coke and pills." },
			lab_stove = { "Camping stove", "Put it down to cook meth." },
			lab_mixer = { "Mixer", "Put it down to mix things into a product." },
		},
	},
	fr = {
		plant = "Plant de cannabis",
		rack = "Table de séchage",
		promptLook = "Regarder le plant",
		promptWater = "Arroser le plant",
		promptHarvest = "Récolter le plant",
		promptDead = "Enlever le plant mort",
		promptStation = "Utiliser la table de séchage",
		promptReady = "Prendre l'herbe séchée",
		status = "Pousse {growth} % · Eau {water} % · Engrais {feed} % · Santé {health} %",
		ripe = "Mûr : environ {count} à récolter.",
		deadStatus = "Mort.",
		owner = "À vous.",
		notOwner = "À quelqu'un d'autre.",
		water = "L'arroser",
		feed = "Lui donner de l'engrais",
		harvest = "Le récolter",
		pull = "L'arracher",
		seize = "Le saisir",
		remove = "L'enlever (staff)",
		needItem = "Il vous faut : {item}",
		planting = "Plantation",
		watering = "Arrosage",
		feeding = "Engrais",
		harvesting = "Récolte",
		pulling = "Arrachage",
		seizing = "Saisie",
		setting = "Installation",
		loading = "Vous étalez",
		collecting = "Vous prenez",
		packing = "Vous rangez",
		planted = "Planté. Arrosez-le de temps en temps.",
		placed = "Installée.",
		watered = "Arrosé.",
		fed = "Engrais donné.",
		harvested = "Vous récoltez {count} × {item}.",
		pulled = "Enlevé.",
		seized = "Saisi.",
		seizedGot = "Saisi. {count} × {item} comme pièces à conviction.",
		removed = "Enlevé.",
		stolen = "Quelqu'un a récolté un de vos plants.",
		stolenStation = "Quelqu'un a vidé une de vos tables de séchage.",
		seizedYours = "La police a pris un de vos plants ou une de vos tables.",
		notRipe = "Il n'est pas encore mûr.",
		notYours = "Ce n'est pas à vous.",
		tooMany = "Vous en avez déjà {count}. C'est le maximum.",
		crowded = "Il y a trop de plants par ici.",
		tooClose = "Trop près d'autre chose. Décalez-vous un peu.",
		full = "Plus de place sur ce serveur.",
		cantHere = "Vous ne pouvez pas faire ça ici.",
		unable = "Vous ne pouvez pas faire ça comme ça.",
		busy = "Quelqu'un s'en occupe déjà.",
		slowDown = "Un instant.",
		walkedAway = "Vous vous êtes éloigné.",
		stopped = "Vous arrêtez.",
		pocketsFull = "Vos poches sont pleines. Faites de la place, ou portez un sac : un sac de sport en prend bien plus.",
		gone = "Ce n'est plus là.",
		failed = "Ça n'a pas marché. Vérifiez avant de réessayer.",
		noProps = "C'est là, mais ce serveur ne peut pas encore le montrer.",
		stationStatus = "{count} × {item} en séchage : prêt dans {minutes} min.",
		stationReadyStatus = "Prêt : {count} × {item}.",
		stationEmpty = "Vide. Elle prend {item} : {count} au plus, pour {minutes} min.",
		load = "Étaler : {item}",
		loadPick = "Quel {item} ?",
		purityRow = "Pureté {purity} %",
		howMany = "Combien",
		collect = "Prendre {count} × {item}",
		pack = "La ranger",
		loaded = "Étalé. Prêt dans {minutes} min.",
		collected = "Vous prenez {count} × {item}.",
		packed = "Rangée.",
		notEmpty = "Videz-la d'abord.",
		nothingToLoad = "Vous n'avez pas de {item}.",
		supplier = "Jardinerie",
		supplierPrompt = "Acheter des fournitures",
		garden = "Magasin de jardinage",
		seeds = "Dealer de graines",
		seedsPrompt = "Voir ce qu'il y a",
		hardware = "Quincaillerie",
		grocer = "Épicerie",
		stores = "Herbes et épices",
		noMoney = "Vous n'avez pas assez d'argent.",
		notForSale = "Rien à vendre ici pour l'instant.",
		buyer = "Acheteur",
		buyerPrompt = "Vendre",
		bought = "Acheté pour {price}.",
		cantBuy = "Pas acheté : {reason}",
		sellAll = "Tout vendre",
		each = "{price} pièce",
		sold = "Vendu pour {price}.",
		nothing = "Revenez avec quelque chose à vendre.",
		lower = "Le prix vient de baisser. Regardez de nouveau.",
		saleReason = "Une vente",
		streetSell = "Vendre",
		streetOffer = "Vous proposez",
		streetSold = "{count} × {item} vendu pour {price}.",
		streetNo = "Pas intéressé.",
		streetCalls = "Pas intéressé. Cette personne sort son téléphone...",
		streetTired = "Trop de ventes par ici. Changez de coin.",
		streetHour = "Ça suffit pour l'instant. Faites-vous oublier un moment.",
		streetGone = "Cette personne est partie.",
		streetPlace = "une vente de rue",
		streetAlert = "Un témoin a appelé : on vend de la drogue près du lieu marqué sur votre carte.",
		streetLabel = "Vente de drogue",
		mine = "Vos plants et vos tables",
		none = "Vous n'en avez aucun.",
		away = "à {distance} m",
		bench = "Paillasse de chimie",
		stove = "Réchaud de camping",
		mixer = "Mélangeur",
		chemist = "Chimiste",
		promptLab = "Utiliser la paillasse",
		promptStove = "Utiliser le réchaud",
		promptCooking = "Regarder la préparation",
		promptTend = "S'occuper de la préparation",
		promptBatch = "Prendre la préparation",
		promptMixer = "Utiliser le mélangeur",
		promptMixed = "Prendre le mélange",
		labEmpty = "Rien dessus.",
		startCook = "Lancer une préparation",
		cook = "Préparer : {item}",
		cookNeeds = "{needs} : {count}, en {minutes} min",
		starting = "Installation",
		tending = "Vous travaillez",
		started = "C'est lancé. Prêt dans {minutes} min : restez près, il faudra s'en occuper.",
		cooking = "{item} en cours : pureté {purity} %, environ {minutes} min.",
		batchReady = "Prêt : {count} × {item}, pureté {purity} %.",
		notNow = "Rien à faire pour l'instant.",
		tooLate = "Trop tard pour ça.",
		stepRight = "Bien vu. Pureté {purity} %.",
		stepWrong = "Ce n'était pas ça. Pureté {purity} %.",
		stolenLab = "Quelqu'un a vidé un de vos postes.",
		do_stir = "Remuer",
		do_heat = "Monter le feu",
		do_cool = "Laisser refroidir",
		do_filter = "Filtrer",
		do_press = "Presser",
		sign_stir = "Ça se dépose en grumeaux au fond.",
		sign_heat = "C'est devenu froid et épais.",
		sign_cool = "Ça bout fort, et ça sent le brûlé.",
		sign_filter = "Des morceaux flottent à la surface.",
		sign_press = "Ça a pris en une pâte molle.",
		mix = "Mélanger quelque chose",
		mixWhat = "Mélanger quoi ?",
		mixWith = "Avec quoi ?",
		noProduct = "Vous n'avez rien à mélanger.",
		noAdditive = "Vous n'avez rien à ajouter.",
		mixing = "Mélange en cours. Prêt dans {minutes} min.",
		mixerEmpty = "Vide. Jusqu'à {count} à la fois.",
		mixingStatus = "{count} × {item} en mélange : prêt dans {minutes} min.",
		mixReady = "Prêt : {count} × {item}. {effects}",
		effects = {
			mellow = "Doux", bright = "Vif", chatty = "Bavard", giggly = "Rieur", warm = "Chaleureux", icy = "Glacé",
			sharp = "Affûté", numb = "Engourdi", clear = "Lucide", dreamy = "Rêveur", glowing = "Rayonnant", floaty = "Planant",
			peckish = "Creux", heavy = "Lourd", drowsy = "Somnolent", jittery = "Nerveux", bitter = "Amer",
		},
		taking = "Vous prenez : {item}",
		putAway = "Vous le rangez.",
		feel = "{feeling}. {effects}(pur à {purity} %)",
		warn = "Vous ne vous sentez pas bien. Ralentissez.",
		overdose = "Votre cœur s'emballe...",
		feelings = { weed = "Détendu", coke = "Survolté", meth = "Speedé", ecstasy = "Léger" },
		seizeAction = "Saisir un plant ou une table",
		useAction = "Le plant ou le poste ici",
		nothingHere = "Pas de plant ni de poste ici.",
		nothingNear = "Rien à saisir ici.",
		items = {
			weed_seed = { "Graine de cannabis", "À planter, dans un pot." },
			grow_pot = { "Pot de fleurs", "Avec sa terre." },
			grow_water = { "Bidon d'eau", "Cinq litres, pour les plantes." },
			grow_fertiliser = { "Engrais", "Les plantes poussent plus vite avec." },
			weed_bud = { "Têtes de cannabis", "Fraîches. À faire sécher." },
			grow_rack = { "Table de séchage", "À poser, pour y étaler les têtes." },
			coca_paste = { "Pâte de coca", "Brute. Il faut la travailler." },
			chem_solvent = { "Solvant", "Un bidon. Loin des flammes." },
			chem_base = { "Poudre de base", "Blanche, sans étiquette." },
			chem_catalyst = { "Catalyseur", "Un petit flacon brun." },
			chem_binder = { "Liant", "Tient un comprimé." },
			mint_leaves = { "Feuilles de menthe", "Fraîches." },
			chili = { "Piment en flocons", "Fort." },
			honey = { "Miel", "Un petit pot." },
			ginger = { "Gingembre", "Noueux." },
			charcoal = { "Charbon", "En poudre, pour la cuisine." },
			sugar_cubes = { "Sucre en morceaux", "Une boîte." },
			vanilla = { "Gousse de vanille", "Sent le gâteau." },
			sea_salt = { "Sel de mer", "Gros sel." },
			meth = { "Méth", "Des cristaux dans un petit sachet." },
			ecstasy = { "Cachets", "Pressés, avec un motif." },
			lab_bench = { "Paillasse de chimie", "À poser pour préparer coke et cachets." },
			lab_stove = { "Réchaud de camping", "À poser pour préparer la méth." },
			lab_mixer = { "Mélangeur", "À poser pour mélanger des choses à un produit." },
		},
	},
}
