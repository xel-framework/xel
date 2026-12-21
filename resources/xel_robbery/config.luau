-- Settings of xel_robbery. `restart xel_robbery` after a change.
-- Admins put down what can be robbed with /place: a "robbery" where the clerk stands, then "robbery_spot" points for its
-- registers, cases, safes, vault and cash. Shops of xel_shops can be robbed too, without anything more (`shops`).

Config = {
	locale = nil, -- nil: the language of xel_core. Or a table of Config.text below: "en", "fr"

	-- Who is told of a robbery, and counts as police for `police` below: job types, on duty.
	police = { "law" },
	lawCanRob = false, -- true: police on duty may rob too
	alertSeconds = 300, -- how long the robbery stays on the police's map after the alarm

	-- What one holds up a place with: the item, and the weapon the game says is in their hand (as in xel_core's
	-- config/weapons.luau). They must have the item in their pockets, and that weapon in hand.
	weapons = {
		pistol = "362c337e",
		rifle = "13a8dc79",
	},

	-- Places of xel_shops robbed as one of the kinds below, by what they sell (their `stock`). {} for none.
	shops = { general = "store" },

	start = 8, -- metres from the clerk (or the point) to hold a place up
	reach = 2, -- metres from a register, a case, a safe to work on it
	pause = 1, -- seconds between two things one player does

	-- For a bridge to the game's own robberies, where the server keeps them on (another resource reads them and calls
	-- `nativeRobbery`, see the documentation): how far from the place their site may be, and the most dirty money
	-- one robbery pays for what was taken there.
	native = { reach = 15, max = 2000 },
}

-- The kinds of robbery. A "robbery" place says its kind in its settings: /place set <number> kind jewellery.
--   police     police on duty needed. 0: none
--   crew       robbers needed in the zone to begin
--   cooldown   seconds before the same place can be robbed again. Kept through restarts
--   zone       metres around the place: who leaves it is out, and with nobody left the robbery ends
--   alarm      seconds after the start before the police are told
--   limit      seconds a robbery lasts at most
--   steps      what can be done there, by the kind of spot (register, case, safe, vault, cash):
--     ms       how long it takes
--     dirty    {least, most}: dirty money for it
--     items    {{name, count = {least, most}}}: things for it
--     item     an item needed for it (none: nothing); use = true: it is used up
--     after    a kind of spot that must be done first (all of them), and opened
--     opens    seconds before what is behind it can be reached (a vault door)
-- A place without any "robbery_spot" of a kind that has `register` is its own register: the till on the counter.
Config.kinds = {
	store = {
		police = 1, crew = 1, cooldown = 3600, zone = 20, alarm = 20, limit = 600,
		steps = {
			register = { ms = 15000, dirty = { 250, 600 } },
			safe = { ms = 60000, dirty = { 800, 1600 } },
		},
	},
	pawn = {
		police = 1, crew = 1, cooldown = 3600, zone = 20, alarm = 15, limit = 600,
		steps = {
			register = { ms = 15000, dirty = { 200, 500 } },
			case = { ms = 6000, items = { { name = "goldwatch", count = { 1, 2 } } } },
			safe = { ms = 60000, dirty = { 600, 1200 } },
		},
	},
	jewellery = {
		police = 2, crew = 1, cooldown = 5400, zone = 25, alarm = 5, limit = 600,
		steps = {
			case = { ms = 5000, items = { { name = "robbery_jewels", count = { 2, 4 } } } },
		},
	},
	bank = {
		police = 3, crew = 2, cooldown = 10800, zone = 30, alarm = 30, limit = 1200,
		steps = {
			register = { ms = 15000, dirty = { 400, 900 } },
			vault = { ms = 90000, opens = 120 },
			cash = { ms = 12000, after = "vault", dirty = { 3000, 6000 }, items = { { name = "robbery_goldbar", count = { 0, 1 } } } },
		},
	},
}

-- Things a robbery gives that xel_core doesn't have. Their names and descriptions are in Config.text.
Config.items = {
	robbery_jewels = { weight = 50 },
	robbery_goldbar = { weight = 1000 },
}

-- What a fence buys, in dirty money each. A "fence" place: /place add fence docks. {} : no fences.
Config.fence = {
	robbery_jewels = 180,
	robbery_goldbar = 2500,
	goldwatch = 250,
}

Config.text = {
	en = {
		robbery = "Hold-up",
		robberyHelp = "Where a clerk can be held up. Its kind: store, pawn, jewellery or bank",
		spot = "Robbery: register, case, safe",
		spotHelp = "A register, a case, a safe, a vault or its cash, in a robbery",
		fence = "Fence",
		fencePrompt = "Sell what you took",
		fenceHelp = "Buys what robberies give, for dirty money",
		fieldKind = "what it is: store, pawn, jewellery, bank",
		fieldRobbery = "the robbery it belongs to: <robbery>",
		fieldShop = "or the shop it belongs to: <shop>",
		fieldWhat = "what it is: register, case, safe, vault, cash",
		kinds = { store = "Store", pawn = "Pawn shop", jewellery = "Jeweller", bank = "Bank" },
		names = { register = "the register", case = "the cases", safe = "the safe", vault = "the vault", cash = "the cash" },
		what = { register = "Empty the register", case = "Smash the case", safe = "Crack the safe", vault = "Drill the vault", cash = "Take the cash" },
		working = { register = "Emptying the register", case = "Smashing the case", safe = "Cracking the safe", vault = "Drilling the vault", cash = "Taking the cash" },
		holdUp = "Hold up",
		started = "Hold-up: {place}. Get what you came for and get out.",
		joined = "You are in on the hold-up of {place}.",
		taskText = "{left} left. Leaving ends it",
		notArmed = "You need a gun in your hand.",
		isPolice = "Not while on duty.",
		busy = "Someone is already robbing it.",
		cooldown = "There is nothing to take here yet. Come back later.",
		noPolice = "Too quiet: not enough police in town ({count} needed).",
		noCrew = "You need {count} people for this.",
		tooFar = "Too far away.",
		notYet = "Not yet: {what} first.",
		doorWait = "The door opens in {seconds} s.",
		doorOpening = "The vault door will open in {seconds} s.",
		doorOpen = "The vault door is open.",
		needItem = "You need: {item}.",
		taken = "Done. You got {what}.",
		nothingLeft = "There is nothing left: get out.",
		left = "You left: the hold-up is over for you.",
		over = "The hold-up of {place} is over.",
		alarm = "Alarm: hold-up at {place}.",
		alarmMap = "Hold-up",
		robbers = "The alarm went off.",
		failed = "That didn't work: {reason}.",
		fenceNothing = "You have nothing they want.",
		fenceTitle = "Fence",
		fenceSell = "Sell all for {money}",
		fenceSold = "Sold for {money} in dirty money.",
		items = {
			robbery_jewels = { "Jewels", "Rings and necklaces. Too hot to wear." },
			robbery_goldbar = { "Gold bar", "Heavy, and numbered." },
		},
		reasons = { no_room = "no room left", too_heavy = "too heavy", account_full = "you can't carry more money" },
	},
	fr = {
		robbery = "Braquage",
		robberyHelp = "Là où l'on braque un employé. Son genre : store, pawn, jewellery ou bank",
		spot = "Braquage : caisse, vitrine, coffre",
		spotHelp = "Une caisse, une vitrine, un coffre, une salle forte ou son argent, dans un braquage",
		fence = "Receleur",
		fencePrompt = "Vendre le butin",
		fenceHelp = "Rachète ce que donnent les braquages, en argent sale",
		fieldKind = "ce que c'est : store, pawn, jewellery, bank",
		fieldRobbery = "le braquage dont il fait partie : <robbery>",
		fieldShop = "ou le magasin dont il fait partie : <shop>",
		fieldWhat = "ce que c'est : register, case, safe, vault, cash",
		kinds = { store = "Supérette", pawn = "Prêteur sur gages", jewellery = "Bijouterie", bank = "Banque" },
		names = { register = "la caisse", case = "les vitrines", safe = "le coffre", vault = "la salle forte", cash = "l'argent" },
		what = { register = "Vider la caisse", case = "Briser la vitrine", safe = "Forcer le coffre", vault = "Percer la salle forte", cash = "Prendre l'argent" },
		working = { register = "Vous videz la caisse", case = "Vous brisez la vitrine", safe = "Vous forcez le coffre", vault = "Vous percez la salle forte", cash = "Vous prenez l'argent" },
		holdUp = "Braquer",
		started = "Braquage : {place}. Prenez ce que vous êtes venus chercher et partez.",
		joined = "Vous êtes du braquage : {place}.",
		taskText = "Il reste {left}. Partir y met fin",
		notArmed = "Il vous faut une arme à feu en main.",
		isPolice = "Pas en service.",
		busy = "Quelqu'un le braque déjà.",
		cooldown = "Il n'y a rien à prendre ici pour l'instant. Revenez plus tard.",
		noPolice = "Trop calme : pas assez de police en ville (il en faut {count}).",
		noCrew = "Il faut être {count} pour ça.",
		tooFar = "Trop loin.",
		notYet = "Pas encore : d'abord {what}.",
		doorWait = "La porte s'ouvre dans {seconds} s.",
		doorOpening = "La porte de la salle forte s'ouvrira dans {seconds} s.",
		doorOpen = "La porte de la salle forte est ouverte.",
		needItem = "Il vous faut : {item}.",
		taken = "C'est fait. Vous avez eu {what}.",
		nothingLeft = "Il ne reste rien : partez.",
		left = "Vous êtes parti : le braquage est fini pour vous.",
		over = "Le braquage est fini : {place}.",
		alarm = "Alarme : braquage, {place}.",
		alarmMap = "Braquage",
		robbers = "L'alarme s'est déclenchée.",
		failed = "Ça n'a pas marché : {reason}.",
		fenceNothing = "Vous n'avez rien qui l'intéresse.",
		fenceTitle = "Receleur",
		fenceSell = "Tout vendre pour {money}",
		fenceSold = "Vendu pour {money} en argent sale.",
		items = {
			robbery_jewels = { "Bijoux", "Bagues et colliers. Trop chauds pour être portés." },
			robbery_goldbar = { "Lingot d'or", "Lourd, et numéroté." },
		},
		reasons = { no_room = "plus de place", too_heavy = "trop lourd", account_full = "vous ne pouvez pas porter plus d'argent" },
	},
}
