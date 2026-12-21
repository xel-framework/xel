-- Settings of xel_drugs. `restart xel_drugs` after a change.
-- Made by BlckPhantom.
--
-- Dealers and buyers are places: an admin stands where one should be and puts it down with
-- `/place add drug_dealer <name>` or `/place add drug_buyer <name>`. None come with the resource.

Config = {
	locale = nil, -- nil: the language of xel_core. Or a table of Config.text below: "en", "fr"
	reach = 6, -- metres from a dealer or a buyer. Someone who walks further away is done
	buyAccount = "cash", -- what dealers are paid from: "cash", "bank" or "dirty"
	sellAccount = "dirty", -- what buyers pay into
	maxPerDrug = 20, -- the most of one drug a character may carry when buying. 0: no limit but weight
	maxTotal = 50, -- the most of all the drugs together. 0: no limit but weight
	maxPerDeal = 10, -- the most one purchase or one sale moves
	dailyStock = 20, -- what dealers sell one character in a day, all drugs together. 0: no limit
	pause = 1, -- seconds between two deals, and between two doses
	useSeconds = 3, -- how long taking a dose takes. They can stop it
	-- What a dose does goes with the purity kept with the item (xel_grow's cooking and drying give one): heal, armour
	-- and regen at 60 % purity are 60 % of the numbers below. A drug without a purity, from a dealer or from staff,
	-- counts as this.
	purity = 60,

	-- The places. With xel_grow, players can make and sell drugs there instead: set them to false to keep only
	-- the doses, so that what is taken comes from its plants, benches and buyer.
	places = { dealer = true, buyer = true },

	-- Buyers. Chances are from 0 to 1.
	buyer = {
		refuse = 0.15, -- the buyer says no
		refuseMinutes = 1, -- after a no, no buyer deals with them for this long
		heat = 0.10, -- after a sale, someone calls it in: the police on duty are told where
	},
	police = { types = { "law" } }, -- the job types told of a sale, on duty. The same name as xel_grow's

	-- Toxicity, from 0 up. Each dose adds its `tox`; a different drug within `mixSeconds` of the last
	-- one adds `mix` times as much. It goes down by `decay` a minute, also while they are away.
	toxicity = {
		decay = 2,
		mixSeconds = 300,
		mix = 1.5,
		warn = 60, -- they are told once they reach it
		drain = 80, -- from here, they lose `drainPerSecond` health a second
		drainPerSecond = 1,
		lethal = 100, -- an overdose: they go down. Down or revived, it starts again from 0
	},

	maxArmour = 50, -- drugs never take armour above this, in the game's points
	loseOnDeath = 50, -- percent of each drug they carry that is lost when they go down. 100: all

	-- What the drugs do. For servers on FasterMP 197 or later: an older server can't read health, and
	-- then heal, regen and drain do nothing. The screen and stamina work on any.
	effects = true, -- false: drugs only add toxicity
}

-- The drugs, in the order of the menus. Take one out, or set `enabled = false`, and nobody can buy, sell or
-- take it. `item`: the item it is. weight, in grams: this resource makes the item, and its name is in
-- Config.text.items; without one, it is an item that exists already (`weed` and `coke` are xel_core's).
-- `meth` and `ecstasy` are xel_grow's items too, with the same weight and names: either may make them.
-- `icon`: its picture in the menus (the list is in the documentation of the interface).
--   price         what a dealer asks for one
--   sell          {lowest, highest}: what a buyer pays for one, drawn for each sale
--   heal, armour  health and armour given at once, in the game's points, at 100 % purity
--   tox           toxicity one dose adds
--   seconds       how long the effect lasts, and regen the health it gives back each second meanwhile (at 100 %)
--   crash         {seconds, drain}: after the effect, how long they lose `drain` health a second. nil: none
--   filter        the screen's colour while it lasts: POSTFX_DRUG_cokeGOOD, MKU_drugtrip_intro or
--                 Drug_Mandy_Spangled, at `strength` (0 to 1). nil: none
--   stamina       how fast they tire while it lasts: 0.5 is half as fast. nil: as always
Config.drugs = {
	{
		name = "weed", enabled = true, icon = "leaf", item = "weed",
		price = 20, sell = { 35, 55 },
		heal = 10, armour = 10, tox = 5,
		seconds = 120, regen = 0.2,
		filter = "MKU_drugtrip_intro", strength = 0.3,
	},
	{
		name = "cocaine", enabled = true, icon = "bag", item = "coke",
		price = 80, sell = { 120, 180 },
		heal = 0, armour = 0, tox = 18,
		seconds = 90, regen = 0.5,
		filter = "POSTFX_DRUG_cokeGOOD", strength = 0.5, stamina = 0.5,
	},
	{
		name = "meth", enabled = true, icon = "bag", item = "meth", weight = 5,
		price = 60, sell = { 150, 240 },
		heal = 0, armour = 0, tox = 30,
		seconds = 120, regen = 0.8, crash = { 60, 0.5 },
		filter = "Drug_Mandy_Spangled", strength = 0.5, stamina = 0.3,
	},
	{
		name = "heroin", enabled = true, icon = "bag", item = "heroin", weight = 50,
		price = 90, sell = { 140, 210 },
		heal = 25, armour = 25, tox = 40,
		seconds = 120, regen = 0.3, crash = { 60, 0.3 },
		filter = "MKU_drugtrip_intro", strength = 0.6,
	},
	{
		name = "pills", enabled = true, icon = "pills", item = "ecstasy", weight = 2,
		price = 15, sell = { 25, 45 },
		heal = 15, armour = 0, tox = 8,
		seconds = 60, regen = 0.1,
	},
}

-- What players read. {words in braces} are filled in: keep them as they are.
Config.text = {
	en = {
		dealer = "Dealer",
		dealerPrompt = "Buy",
		dealerHelp = "Sells drugs, for cash",
		buyer = "Buyer",
		buyerPrompt = "Sell",
		buyerHelp = "Buys drugs, for dirty money",
		each = "{price} each",
		range = "{low} to {high} each",
		howMany = "How many?",
		count = "Count",
		bought = "You bought {count} x {item} for {price}.",
		offer = "{count} x {item} for {price}?",
		offerText = "The buyer won't wait long.",
		sold = "Sold for {price}.",
		refused = "\"Not from you. Get lost.\"",
		cold = "Nobody here wants to deal with you right now.",
		seen = "Someone saw that.",
		alert = "A drug deal was reported near {place}.",
		nothing = "You have nothing they want.",
		soldOut = "That's all you get today. Come back tomorrow.",
		stockLeft = "{count} more today",
		tooMany = "You can't carry that many.",
		walkedAway = "You walked away.",
		unable = "Not like this.",
		slowDown = "One moment.",
		taking = "Taking {item}",
		stopped = "You put it away.",
		feel = "{effect}. ({purity}% pure)",
		warn = "You don't feel well. Slow down.",
		overdose = "Your heart is racing out of control...",
		lost = "You lost {count} x {item}.",
		gone = "You don't have that many any more.",
		poor = "You don't have the money.",
		heavy = "You can't carry that.",
		failed = "That didn't work. Check before trying again.",
		buyReason = "Dealer",
		sellReason = "Street sale",
		lostReason = "Lost when down",
		drugs = {
			weed = { "Weed", "Mellow" },
			cocaine = { "Cocaine", "Wired" },
			meth = { "Meth", "Tweaking" },
			heroin = { "Heroin", "Nodding" },
			pills = { "Pills", "Loose" },
		},
		items = {
			meth = { "Meth", "Crystals in a small bag." },
			heroin = { "Heroin", "A folded paper." },
			ecstasy = { "Pills", "Pressed, with a stamp." },
		},
	},
	fr = {
		dealer = "Dealer",
		dealerPrompt = "Acheter",
		dealerHelp = "Vend de la drogue, en liquide",
		buyer = "Acheteur",
		buyerPrompt = "Vendre",
		buyerHelp = "Achète de la drogue, en argent sale",
		each = "{price} l'unité",
		range = "De {low} à {high} l'unité",
		howMany = "Combien ?",
		count = "Nombre",
		bought = "Vous avez acheté {count} x {item} pour {price}.",
		offer = "{count} x {item} pour {price} ?",
		offerText = "L'acheteur n'attendra pas longtemps.",
		sold = "Vendu pour {price}.",
		refused = "« Pas avec toi. Dégage. »",
		cold = "Personne ici ne veut traiter avec vous pour l'instant.",
		seen = "Quelqu'un a vu ça.",
		alert = "Un trafic de drogue a été signalé près de {place}.",
		nothing = "Vous n'avez rien qui l'intéresse.",
		soldOut = "C'est tout pour aujourd'hui. Revenez demain.",
		stockLeft = "Encore {count} aujourd'hui",
		tooMany = "Vous ne pouvez pas en porter autant.",
		walkedAway = "Vous vous êtes éloigné.",
		unable = "Pas comme ça.",
		slowDown = "Un instant.",
		taking = "Vous prenez : {item}",
		stopped = "Vous le rangez.",
		feel = "{effect}. (pur à {purity} %)",
		warn = "Vous ne vous sentez pas bien. Ralentissez.",
		overdose = "Votre cœur s'emballe...",
		lost = "Vous avez perdu {count} x {item}.",
		gone = "Vous n'en avez plus autant.",
		poor = "Vous n'avez pas l'argent.",
		heavy = "Vous ne pouvez pas porter ça.",
		failed = "Ça n'a pas marché. Vérifiez avant de réessayer.",
		buyReason = "Dealer",
		sellReason = "Vente dans la rue",
		lostReason = "Perdu à terre",
		drugs = {
			weed = { "Herbe", "Détendu" },
			cocaine = { "Cocaïne", "Survolté" },
			meth = { "Méth", "Speedé" },
			heroin = { "Héroïne", "Dans le coton" },
			pills = { "Cachets", "Léger" },
		},
		items = {
			meth = { "Méth", "Des cristaux dans un petit sachet." },
			heroin = { "Héroïne", "Un papier plié." },
			ecstasy = { "Cachets", "Pressés, avec un motif." },
		},
	},
}
