-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Settings of xel_trunk. `restart xel_trunk` after a change. Weights are in grams, as everywhere in XEL.

Config = {
	locale = nil, -- nil: the language of xel_core. Or a table of Config.text below: "en", "fr"
	commands = { trunk = "trunk", glovebox = "glovebox" }, -- what one types, beside the actions menu (F5)

	reach = 4.5, -- metres from the middle of the vehicle to whoever opens its trunk
	behind = 0.8, -- and at least this far behind its middle, along its length: at its back (or this far before it, for those below)

	-- Vehicles with their boot in front: names of xel_core/config/vehicles.luau, or a model's hash in hex.
	front = {
		"thrax", "furia", "tempesta", "vitello", "zorrusso", "cheetah2", "infernus2", "comet7", "cometretro", "coquettewrapped",
		"coquette4", "italirsx",
	},

	police = { "law" }, -- types of jobs (xel_core/config/jobs.luau) that open any trunk on duty, to search it
	staff = "admin.trunk", -- staff with this permission open any trunk. Admins have "admin.*". "": nobody

	-- Vehicles without papers (the street's, those of /car, service vehicles): a trunk that lasts as long as the
	-- vehicle, emptied when it goes. false: they have none.
	street = true,

	-- The boot opens in the game while somebody stands at it, where the platform can (car.door), and shuts after.
	boot = true,
	bootSeconds = 120, -- shut after this long at most

	glovebox = { slots = 5, maxWeight = 4000, seats = { -1, 0 } }, -- seats: the driver's (-1) and the one beside it (0)

	default = "car", -- the size of a vehicle that no list of Config.classes names
}

-- The size of each kind of vehicle. false: no trunk and no glovebox. `glovebox = false`: a trunk only;
-- `trunk = false`: a glovebox only, and what an older version let them put in its trunk can still be taken out.
Config.sizes = {
	none = false,
	bicycle = false,
	bike = { slots = 4, maxWeight = 8000, glovebox = false },
	sports = { slots = 10, maxWeight = 25000 },
	noboot = { trunk = false }, -- cars the game gives no lid that opens
	car = { slots = 20, maxWeight = 50000 },
	suv = { slots = 30, maxWeight = 100000 },
	van = { slots = 50, maxWeight = 250000 },
	boat = { slots = 10, maxWeight = 40000, glovebox = false },
}

-- Which vehicles are of which kind: names of xel_core/config/vehicles.luau, or a model's hash in hex.
Config.classes = {
	none = {
		"buzzard", "maverick", "seasparrow", "supervolito", "swift", "volatus", "polmav", "cargobob", "valkyrie", "policebuzzard",
		"216cstreamer", "dodo", "duster", "duster2", "dzy200", "dzy80", "jet", "jet2", "mallard", "mammatus", "nimbus",
		"shamal", "lazer", "airtug", "bulldozer", "crane", "digger", "forklift", "telehandler", "tractor2", "golfcarthotrod",
		"baletrailer", "graintrailer", "muckspreader", "sprayer", "spreader", "furrowtc2350", "wheelchair", "mobilityscooter",
		"kayak", "inflatableflamingo", "inflatabletowring", "rhino", "apc", "policeapc",
	},
	bicycle = { "bmx", "cruiser", "scorcher", "tribike", "eboost", "pulsebike", "lombike" },
	bike = {
		"alvinov1", "aphid", "avarus", "carbonrs", "cliffhanger", "crusher", "double", "enduro", "erode", "esskey", "fcr",
		"lectro", "manchez", "nightblade2", "nimbe", "ragno", "sanchez", "sfb1000", "sovereign107", "zombieb",
		"blazer4", "verus",
	},
	sports = {
		"coquettewrapped", "furia", "tempesta", "tempestablack", "tempestawrapped", "thrax", "vitello", "zorrusso",
		"banshee", "carbonizzare", "comet7", "cometretro", "coquette", "coquette4", "elegy", "growler", "italirsx", "jugular",
		"neon", "cheetah2", "infernus2", "mambagt", "policecoquette", "valianttempestapolice",
	},
	noboot = { "emerus", "coquette2" },
	suv = {
		"aleutian", "allander", "astron", "baller2", "baller8", "bison", "bison1800", "bison3800", "bison900", "bobcatxl",
		"caracara4x4", "cavalcade3", "contender", "crawler", "declasse500", "dorado", "dubsta", "ganado", "granger",
		"granger3600lx", "gresleyxt", "hellion", "kamacho", "landstalker2", "montagne", "montagnepu", "montagnexl", "picador",
		"rancher", "rebel", "reblagts", "reclaimer", "reclaimerclassic", "riata", "riataclassic", "sandking4dr", "sandkingxt",
		"toros", "walton", "xls", "yosemite", "yosemite1500", "bandito", "bfinjection4", "bison4", "blast", "dominatorbuggy",
		"marshall", "mesa", "outlaw", "swamp", "wastelander", "patriot3", "ridgway", "militarypatriot", "policebison1800",
		"policeblast", "policegranger", "policelandstalker", "policemontagne", "coastguardgranger3600lx",
	},
	van = {
		"ambulance", "ambulance2", "brigade", "crake", "firetruk2", "gruppesechsstockade", "riot", "stockade", "policebrigade",
		"policeriot", "benson", "biff", "caddy", "caddy2", "dump", "guardiantx2", "hauler", "iota", "mb210", "mule", "packer",
		"phantom3", "ripley", "rubble", "tiptruck", "towtruck", "airbus", "boxville", "burrito", "bus2", "bus2dmg",
		"bus2frag", "coach", "journey", "minivan", "moocher", "rentalbus", "rumpo", "shifter", "shuttle", "speedo", "spritz",
		"taco", "trotter", "vivanite", "voyager", "youga2", "yougaxl", "taximinivan",
	},
	boat = {
		"airgator", "azure", "blade500", "bombora", "calder", "clarion", "cretacean", "dibnah", "dinghy", "flatdeck",
		"fortune", "hemming", "lurepredator", "marquis", "nepa", "pontoon", "rhode", "seacab", "seaenchantress", "seashark",
		"sedna", "shasa", "skivvy", "speeder700gt", "squalo", "tao", "torlan", "yakuruna", "coastguard",
		"policelurepredatorboat",
	},
}

-- One model's own size, before its kind's: { slots = 30, maxWeight = 80000 }, a glovebox = false in it, or false for none.
Config.models = {
	-- stanier = { slots = 25, maxWeight = 70000 },
}

-- What players read. {words in braces} are filled in: keep them as they are.
Config.text = {
	en = {
		trunkAction = "Open the trunk",
		trunkHere = "The trunk here",
		trunkHelp = "Of the vehicle you stand behind",
		gloveboxAction = "The glovebox",
		gloveboxHelp = "Of the vehicle you sit in, in front",
		helpTrunk = "Open the trunk of the vehicle you stand behind",
		helpGlovebox = "Open the glovebox of the vehicle you sit in",
		trunk = "Trunk: {label}",
		glovebox = "Glovebox: {label}",
		vehicle = "vehicle",
		noVehicle = "There is no vehicle here.",
		notBehind = "Go round to the back of the vehicle.",
		notFront = "Go round to the front of the vehicle: its boot is there.",
		inVehicle = "Get out of the vehicle first.",
		notInVehicle = "Sit in a vehicle first.",
		frontSeat = "Only from the front seats.",
		noTrunk = "This vehicle has no trunk.",
		noGlovebox = "This vehicle has no glovebox.",
		locked = "It's locked, and you have no key.",
		unable = "You can't do that now.",
		failed = "That didn't work. Try again in a moment.",
		slowDown = "One moment.",
	},
	fr = {
		trunkAction = "Ouvrir le coffre",
		trunkHere = "Le coffre ici",
		trunkHelp = "Du véhicule derrière lequel vous êtes",
		gloveboxAction = "La boîte à gants",
		gloveboxHelp = "Du véhicule où vous êtes assis, à l'avant",
		helpTrunk = "Ouvrir le coffre du véhicule derrière lequel vous êtes",
		helpGlovebox = "Ouvrir la boîte à gants du véhicule où vous êtes assis",
		trunk = "Coffre : {label}",
		glovebox = "Boîte à gants : {label}",
		vehicle = "véhicule",
		noVehicle = "Il n'y a pas de véhicule ici.",
		notBehind = "Passez à l'arrière du véhicule.",
		notFront = "Passez à l'avant du véhicule : son coffre est là.",
		inVehicle = "Sortez d'abord du véhicule.",
		notInVehicle = "Montez d'abord dans un véhicule.",
		frontSeat = "Seulement depuis les sièges avant.",
		noTrunk = "Ce véhicule n'a pas de coffre.",
		noGlovebox = "Ce véhicule n'a pas de boîte à gants.",
		locked = "C'est fermé à clé, et vous n'avez pas la clé.",
		unable = "Vous ne pouvez pas faire ça maintenant.",
		failed = "Ça n'a pas marché. Réessayez dans un instant.",
		slowDown = "Un instant.",
	},
}
