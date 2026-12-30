-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Settings of xel_shops. `restart xel_shops` after a change.
-- What dealerships sell is in vehicles.luau (models from Kerosene's list, MIT licence).

Config = {
	locale = nil, -- nil: the language of xel_core. Or a table of Config.text below: "en", "fr"
	reach = 5, -- metres: someone who walks further away from the shop is done
	accounts = { "cash", "bank" }, -- how one may pay, in the order shown
	maxCount = 20, -- most of one item in one purchase, unless the item says otherwise
	pause = 1, -- seconds between two purchases of the same player
	-- Resources that put things of theirs on the shelves below, while they run (their `shopLines`). {}: none.
	brought = { "xel_grow" },

	dealership = {
		-- Part of each sale that goes to a job's shared account, in percent (0: none).
		share = 10,
		society = "cardealer",
		-- true: the vehicle stands there once it is paid, for its owner to drive away. Where:
		-- a `vehiclespawn` place with the dealership's name, else one of a garage within `spotReach` metres; without
		-- any free one it waits in the garage, and the buyer is told why. Its papers name a
		-- garage all the same: the dealership's `garage` setting, else the nearest. false: it is stored there.
		handOver = true,
		-- Who picks a vehicle sees it before they pay: at the `showroom` place with the dealership's name, with
		-- nobody else there. Without such a place, or with false: the price at once.
		showroom = true,
		showroomReach = 120, -- metres from the dealership to its showroom, at most
		showroomTime = 180, -- seconds a list may stay open there without a choice
		spotReach = 80,
		-- A car dealer on duty sells to the person nearest him with a bill, at a price he sets. The buyer
		-- pays it all; the company gets what is above the price of vehicles.luau, plus `share` of that
		-- price; the seller gets `sellerShare` of what the company got. To himself, he sells at the list price.
		sale = {
			grade = 0, -- the lowest grade of the company that sells
			margins = { 0, 10, 20, 30 }, -- percent above the price of the list: the rows of the menu
			minMargin = 0, -- percent: the lowest price he may ask. Never below the list price
			maxMargin = 100, -- percent: the highest. 100: twice the list price
			sellerShare = 20, -- percent of what the company gets, for the seller (0: none)
			reach = 4, -- metres between the seller and the buyer
			wait = 60, -- seconds the buyer has to answer. No answer is a no
			pause = 5, -- seconds between two bills of the same seller
		},
	},
}

-- What shops sell. A place of type "shop" names one of these in its data:
-- stock = "general". Item names are those of xel_core/config/items.luau.
-- licence: needed to buy (kept in the character's metadata, given by xel_jobs'
-- /licence). On the whole shop, or on one item. max: most at once.
-- colours: the buyer picks one, all at the same price: {name, tint}. The name is in Config.text, under `colours`; the tint goes
-- into the item's data (see xel_phone). With a single one nothing is asked: that is how to price a colour apart.
-- service: instead of a name and a price, what another resource does at the counter, with its own words, price and checks.
-- A shop's name is in Config.text, under `stock`.
-- The colours of the phones. A number below 5 is another colour on another phone: see server_config.luau of xel_phone.
local BRIGHT_PHONE = { -- the large one and the classic one
	{ "black", 6 }, { "white", 10 }, { "grey", 9 }, { "blue", 0 }, { "navy", 15 }, { "turquoise", 13 },
	{ "darkGreen", 17 }, { "yellow", 18 }, { "redOrange", 19 }, { "dustyPink", 20 }, { "lilac", 21 }, { "cream", 11 },
}
local EDGE_PHONE = {
	{ "black", 0 }, { "white", 10 }, { "silver", 3 }, { "royalBlue", 1 }, { "green", 2 }, { "bronze", 12 }, { "lilac", 21 }, { "palePink", 22 },
}
local PRO_PHONE = {
	{ "silver", 9 }, { "black", 6 }, { "white", 10 }, { "taupe", 4 }, { "bronze", 12 }, { "teal", 13 }, { "royalBlue", 14 }, { "plum", 23 },
}
local SLIM_PHONE = {
	{ "black", 0 }, { "white", 10 }, { "silver", 9 }, { "darkGrey", 4 }, { "indigo", 1 }, { "navy", 15 }, { "khaki", 2 }, { "pink", 3 },
}
Config.stock = {
	general = {
		items = {
			{ name = "water", price = 4, group = "food" },
			{ name = "cola", price = 5, group = "food" },
			{ name = "coffee", price = 6, group = "food" },
			{ name = "energydrink", price = 6, group = "food" },
			{ name = "apple", price = 3, group = "food" },
			{ name = "proteinbar", price = 6, group = "food" },
			{ name = "chocolate", price = 4, group = "food" },
			{ name = "chips", price = 4, group = "food" },
			{ name = "bread", price = 5, group = "food" },
			{ name = "orange", price = 3, group = "food" },
			{ name = "sandwich", price = 14, group = "food" },
			{ name = "burger", price = 12, group = "food" },
			{ name = "lighter", price = 8 },
			{ name = "phone", price = 350, max = 1, group = "phones" },
			{ name = "phone_classic", price = 300, max = 1, group = "phones", colours = BRIGHT_PHONE },
			{ name = "phone_blue", price = 400, max = 1, group = "phones", colours = BRIGHT_PHONE },
			{ name = "phone_slim", price = 550, max = 1, group = "phones", colours = SLIM_PHONE },
			{ name = "phone_edge", price = 700, max = 1, group = "phones", colours = EDGE_PHONE },
			{ name = "phone_pro", price = 950, max = 1, group = "phones", colours = PRO_PHONE },
			{ name = "simcard", price = 20, max = 1, group = "phones" }, -- of xel_phone: not shown without it
			{ service = "xel_phone", group = "phones" }, -- a lost card replaced: its price is in xel_phone
			{ name = "radio", price = 180, max = 1 },
			{ name = "duffelbag", price = 120, max = 1 },
		},
	},
	hardware = {
		items = {
			{ name = "repairkit", price = 250, max = 5 },
			{ name = "rope", price = 35 },
			{ name = "flashlight", price = 45, max = 1 },
			{ name = "binoculars", price = 120, max = 1 },
			{ name = "fishingrod", price = 95, max = 1 },
			{ name = "crowbar", price = 60, max = 1 },
			{ name = "sledgehammer", price = 110, max = 1 },
		},
	},
	clinic = {
		items = {
			{ name = "bandage", price = 25 },
			{ name = "medkit", price = 400, max = 3 },
			{ name = "water", price = 4 },
		},
	},
	electronics = {
		items = {
			{ name = "phone_classic", price = 280, max = 1, colours = BRIGHT_PHONE },
			{ name = "phone", price = 330, max = 1 },
			{ name = "phone_blue", price = 380, max = 1, colours = BRIGHT_PHONE },
			{ name = "phone_slim", price = 520, max = 1, colours = SLIM_PHONE },
			{ name = "phone_edge", price = 660, max = 1, colours = EDGE_PHONE },
			{ name = "phone_pro", price = 900, max = 1, colours = PRO_PHONE },
			{ name = "simcard", price = 15, max = 1 }, -- of xel_phone: not shown without it
			{ service = "xel_phone" },
			{ name = "radio", price = 170, max = 1 },
			{ name = "flashlight", price = 45, max = 1 },
		},
	},
	-- Second hand. A gold watch costs more anywhere than a fence of xel_robbery pays for it.
	pawn = {
		items = {
			{ name = "goldwatch", price = 600, max = 1 },
			{ name = "phone_classic", price = 220, max = 1 },
			{ name = "binoculars", price = 90, max = 1 },
			{ name = "fishingrod", price = 70, max = 1 },
			{ name = "golfclub", price = 60, max = 1 },
			{ name = "duffelbag", price = 90, max = 1 },
			{ name = "crowbar", price = 45, max = 1 },
		},
	},
	jewellery = {
		items = {
			{ name = "goldwatch", price = 950, max = 2 },
			{ name = "earrings", price = 450, max = 2 },
			{ name = "goldchain", price = 1400, max = 2 },
			{ name = "diamondring", price = 4800, max = 1 },
		},
	},
	guns = {
		items = {
			{ name = "knife", price = 180, max = 1 },
			{ name = "bat", price = 70, max = 1 },
			-- Guns and rounds, as in xel_core/config/guns.luau. One that the platform can't put in a hand yet isn't shown. group: a name of
			-- Config.text.groups; with many things on the shelf they are asked for that first.
			{ name = "pistol", price = 2500, max = 1, licence = "weapon", group = "pistols" },
			{ name = "pistol_es18", price = 4200, max = 1, licence = "weapon", group = "pistols" },
			{ name = "pistol_k17", price = 2300, max = 1, licence = "weapon", group = "pistols" },
			{ name = "pistol_k17auto", price = 5200, max = 1, licence = "weapon", group = "pistols" },
			{ name = "pistol_1922", price = 2800, max = 1, licence = "weapon", group = "pistols" },
			{ name = "pistol_drx", price = 3400, max = 1, licence = "weapon", group = "pistols" },
			{ name = "pistol_nipper", price = 1400, max = 1, licence = "weapon", group = "pistols" },
			{ name = "pistol_kalinga", price = 6500, max = 1, licence = "weapon", group = "pistols" },
			{ name = "revolver_38", price = 1500, max = 1, licence = "weapon", group = "revolvers" },
			{ name = "revolver_wcr1", price = 1700, max = 1, licence = "weapon", group = "revolvers" },
			{ name = "revolver_mustang", price = 3600, max = 1, licence = "weapon", group = "revolvers" },
			{ name = "revolver_morgan", price = 3900, max = 1, licence = "weapon", group = "revolvers" },
			{ name = "revolver_akulus", price = 4800, max = 1, licence = "weapon", group = "revolvers" },
			{ name = "smg_w10", price = 5200, max = 1, licence = "weapon", group = "smgs" },
			{ name = "smg_type9", price = 4800, max = 1, licence = "weapon", group = "smgs" },
			{ name = "smg_vf5", price = 7800, max = 1, licence = "weapon", group = "smgs" },
			{ name = "smg_vf5c", price = 7400, max = 1, licence = "weapon", group = "smgs" },
			{ name = "smg_dw9", price = 8200, max = 1, licence = "weapon", group = "smgs" },
			{ name = "smg_dsg", price = 8600, max = 1, licence = "weapon", group = "smgs" },
			{ name = "smg_vatra", price = 9200, max = 1, licence = "weapon", group = "smgs" },
			{ name = "smg_pd90", price = 9800, max = 1, licence = "weapon", group = "smgs" },
			{ name = "rifle_kz59", price = 11500, max = 1, licence = "weapon", group = "rifles" },
			{ name = "rifle_hind", price = 10800, max = 1, licence = "weapon", group = "rifles" },
			{ name = "rifle_556", price = 12500, max = 1, licence = "weapon", group = "rifles" },
			{ name = "rifle_heathen", price = 13500, max = 1, licence = "weapon", group = "rifles" },
			{ name = "rifle_fra", price = 15000, max = 1, licence = "weapon", group = "rifles" },
			{ name = "rifle_vfg1", price = 16500, max = 1, licence = "weapon", group = "rifles" },
			{ name = "rifle_w22", price = 3200, max = 1, licence = "weapon", group = "tactical" },
			{ name = "rifle_w14", price = 7600, max = 1, licence = "weapon", group = "tactical" },
			{ name = "rifle_mediator", price = 8900, max = 1, licence = "weapon", group = "tactical" },
			{ name = "rifle_m306", price = 14500, max = 1, licence = "weapon", group = "tactical" },
			{ name = "rifle_m306tmr", price = 17500, max = 1, licence = "weapon", group = "tactical" },
			{ name = "shotgun_moreland", price = 4200, max = 1, licence = "weapon", group = "shotguns" },
			{ name = "shotgun_gorse", price = 3900, max = 1, licence = "weapon", group = "shotguns" },
			{ name = "shotgun_longshot", price = 3400, max = 1, licence = "weapon", group = "shotguns" },
			{ name = "shotgun_shortstraw", price = 3100, max = 1, licence = "weapon", group = "shotguns" },
			{ name = "shotgun_drifter", price = 3200, max = 1, licence = "weapon", group = "shotguns" },
			{ name = "shotgun_hobo", price = 2900, max = 1, licence = "weapon", group = "shotguns" },
			{ name = "shotgun_az1200", price = 7200, max = 1, licence = "weapon", group = "shotguns" },
			{ name = "shotgun_verro", price = 6900, max = 1, licence = "weapon", group = "shotguns" },
			{ name = "shotgun_super400", price = 9400, max = 1, licence = "weapon", group = "shotguns" },
			{ name = "shotgun_comshot", price = 13800, max = 1, licence = "weapon", group = "shotguns" },
			{ name = "shotgun_kvga12", price = 12800, max = 1, licence = "weapon", group = "shotguns" },
			{ name = "rifle", price = 9500, max = 1, licence = "weapon", group = "snipers" },
			{ name = "sniper_sm69", price = 14000, max = 1, licence = "weapon", group = "snipers" },
			{ name = "sniper_sms01", price = 17000, max = 1, licence = "weapon", group = "snipers" },
			{ name = "sniper_ffsr", price = 22000, max = 1, licence = "weapon", group = "snipers" },
			{ name = "sniper_ff50", price = 45000, max = 1, licence = "weapon", group = "snipers" },
			{ name = "machinegun_m350", price = 38000, max = 1, licence = "weapon", group = "heavy" },
			{ name = "machinegun_lmg6", price = 48000, max = 1, licence = "weapon", group = "heavy" },
			{ name = "launcher_boomer", price = 32000, max = 1, licence = "weapon", group = "launchers" },
			{ name = "launcher_glr40", price = 42000, max = 1, licence = "weapon", group = "launchers" },
			{ name = "launcher_hat", price = 65000, max = 1, licence = "weapon", group = "launchers" },
			{ name = "speargun_bullhead", price = 900, max = 1, licence = "weapon", group = "launchers" },
			{ name = "stungun_shocker", price = 1200, max = 1, licence = "weapon", group = "other" },
			-- Parts that go on a gun, of xel_gunparts: without that resource they aren't shown.
			{ name = "suppressor", price = 1800, max = 2, licence = "weapon", group = "other" },
			{ name = "gunlight", price = 350, max = 2, licence = "weapon", group = "other" },
			{ name = "reddot", price = 600, max = 2, licence = "weapon", group = "other" },
			{ name = "holosight", price = 900, max = 2, licence = "weapon", group = "other" },
			{ name = "bulletproof_vest", price = 250, max = 1, group = "other" }, -- of xel_character: not shown without it
			{ name = "ammo_pistol", price = 3, max = 250, licence = "weapon", group = "rounds" },
			{ name = "ammo_revolver", price = 4, max = 250, licence = "weapon", group = "rounds" },
			{ name = "ammo_smg", price = 4, max = 250, licence = "weapon", group = "rounds" },
			{ name = "ammo_rifle", price = 6, max = 250, licence = "weapon", group = "rounds" },
			{ name = "ammo_tactical", price = 7, max = 250, licence = "weapon", group = "rounds" },
			{ name = "ammo_smallgame", price = 1, max = 250, licence = "weapon", group = "rounds" },
			{ name = "ammo_shotgun", price = 5, max = 250, licence = "weapon", group = "rounds" },
			{ name = "ammo_sniper", price = 12, max = 250, licence = "weapon", group = "rounds" },
			{ name = "ammo_mg", price = 8, max = 250, licence = "weapon", group = "rounds" },
			{ name = "ammo_launcher", price = 450, max = 5, licence = "weapon", group = "rounds" },
			{ name = "ammo_rocket", price = 1500, max = 5, licence = "weapon", group = "rounds" },
			{ name = "ammo_spear", price = 12, max = 250, licence = "weapon", group = "rounds" },
		},
	},
}

-- What players read. {words in braces} are filled in: keep them as they are.
Config.text = {
	en = {
		groups = { food = "Food and drink", phones = "Phones", pistols = "Pistols", revolvers = "Revolvers", smgs = "Submachine guns", rifles = "Assault rifles", tactical = "Tactical rifles", shotguns = "Shotguns", snipers = "Sniper rifles", heavy = "Machine guns", launchers = "Launchers", other = "Others", rounds = "Rounds" },
		shop = "Shop",
		shopPrompt = "See what they sell",
		dealership = "Dealership",
		dealershipPrompt = "See the vehicles",
		purse = "Cash {cash}, bank {bank}",
		each = "{price} each",
		count = "How many",
		payWith = "Pay with",
		cash = "Cash",
		bank = "Bank",
		payCash = "Pay in cash",
		payBank = "Pay by bank",
		several = "Take several",
		bought = "{count} x {item} for {price}.",
		needsLicence = "Needs a licence: {licence}",
		closed = "This shop has nothing to sell yet.",
		otherThings = "Other things",
		walkedAway = "You walked away.",
		slowDown = "One moment.",
		shopReason = "{shop}: {count} x {item}",
		vehicleReason = "Vehicle: {label}",
		shareReason = "Sale: {label}",
		boughtHere = "The {label} is yours. Its garage: {garage}. Store it there or at any other.",
		boughtVehicle = "The {label} is yours. It is stored at: {garage}",
		noRoomHere = "Every parking spot here is taken, so it went to the garage.",
		anotherOut = "Another vehicle of yours is in use, so it went to the garage.",
		noGarage = "There is no garage to deliver to yet. Tell the staff.",
		showroomSpot = "Where vehicles are shown",
		notShown = "The {label} can't be shown right now.",
		-- Sales by a car dealer.
		sell = "Sell a vehicle",
		sellHelp = "The vehicles of the dealership you stand at, for you or for the person nearest you",
		sellTitle = "Sell the {label}",
		forMe = "For me",
		forMeHelp = "You pay the list price: {price}",
		forThem = "For {name}",
		forThemHelp = "A bill at the price you set. The vehicle is theirs once they pay it",
		forSomeone = "For someone",
		nobodyNear = "Nobody is near you",
		priceTitle = "Price of the {label}",
		priceBase = "List price {price}. From {low} to {high}",
		basePrice = "List price",
		margin = "+{margin}%",
		otherMargin = "Another margin (%)",
		otherPrice = "Another price",
		marginField = "Margin, in percent",
		priceField = "Price",
		billTitle = "Bill: {price}",
		billFrom = "{label}. {name}, {company}",
		refuse = "Refuse",
		asked = "{name} has your bill in front of them.",
		refused = "{name} refuses the bill.",
		youRefused = "You refused the bill.",
		saleOff = "The sale is off.",
		notPaid = "{name} couldn't pay.",
		sold = "{name} paid {price} for the {label}. For the company: {part}.",
		earned = "Your share of the sale: {amount}",
		notSeller = "You can't sell for the dealership now.",
		notAtDealership = "Go to a dealership first.",
		tooFar = "{name} is too far away.",
		busy = "{name} has another bill in front of them.",
		saleReason = "Sale: {label} to {name}",
		sellerReason = "Share of a sale: {label}",
		-- Names of what is in Config.stock and vehicles.luau, and of the licences.
		stock = { general = "General store", hardware = "Hardware store", clinic = "Clinic supplies", guns = "Gun shop", electronics = "Electronics shop", pawn = "Pawn shop", jewellery = "Jeweller" },
		categories = {
			sedans = "Coupes & sedans",
			suvs = "SUVs & pickups",
			super = "Supercars",
			sports = "Sports",
			classics = "Sports classics",
			muscle = "Muscle",
			offroad = "Off-road",
			motorcycles = "Motorcycles",
			vans = "Vans",
		},
		colours = { black = "black", white = "white", grey = "grey", blue = "blue", navy = "navy", turquoise = "turquoise", darkGreen = "dark green", yellow = "yellow", redOrange = "red-orange", dustyPink = "dusty pink", lilac = "lilac", cream = "cream", silver = "silver", royalBlue = "royal blue", green = "green", bronze = "bronze", palePink = "pale pink", taupe = "taupe", teal = "teal", plum = "plum", darkGrey = "dark grey", indigo = "indigo", khaki = "khaki", pink = "pink" },
		licences = { weapon = "weapons" },
		-- Why the core said no.
		reasons = {
			not_enough_money = "You can't afford that.",
			no_room = "Your pockets are full. Make room, or carry a bag: a duffel bag takes a lot more.",
			too_heavy = "Too much for your pockets. Make room, or carry a bag: a duffel bag takes a lot more.",
			unknown_item = "They are out of that.",
			unknown_model = "They are out of that one.",
			invalid_amount = "That number isn't valid.",
			offline = "You are not connected any more.",
			timeout = "No answer. Check your money before trying again.",
			other = "That didn't work.",
		},
	},
	fr = {
		groups = { food = "À manger et à boire", phones = "Téléphones", pistols = "Pistolets", revolvers = "Revolvers", smgs = "Pistolets-mitrailleurs", rifles = "Fusils d'assaut", tactical = "Fusils tactiques", shotguns = "Fusils à pompe", snipers = "Fusils de précision", heavy = "Mitrailleuses", launchers = "Lanceurs", other = "Autres", rounds = "Munitions" },
		shop = "Magasin",
		shopPrompt = "Voir ce qui est en vente",
		dealership = "Concession",
		dealershipPrompt = "Voir les véhicules",
		purse = "Liquide {cash}, banque {bank}",
		each = "{price} pièce",
		count = "Combien",
		payWith = "Payer avec",
		cash = "Liquide",
		bank = "Banque",
		payCash = "Payer en liquide",
		payBank = "Payer par la banque",
		several = "En prendre plusieurs",
		bought = "{count} x {item} pour {price}.",
		needsLicence = "Permis nécessaire : {licence}",
		closed = "Ce magasin n'a encore rien à vendre.",
		otherThings = "Autres choses",
		walkedAway = "Vous vous êtes éloigné.",
		slowDown = "Un instant.",
		shopReason = "{shop} : {count} x {item}",
		vehicleReason = "Véhicule : {label}",
		shareReason = "Vente : {label}",
		boughtHere = "Le véhicule {label} est à vous. Son garage : {garage}. Rangez-le là ou dans un autre.",
		boughtVehicle = "Le véhicule {label} est à vous. Il est rangé ici : {garage}",
		noRoomHere = "Toutes les places d'ici sont prises : il est parti au garage.",
		anotherOut = "Un autre de vos véhicules est utilisé : il est parti au garage.",
		noGarage = "Aucun garage où livrer pour l'instant. Prévenez l'équipe.",
		showroomSpot = "Où les véhicules sont exposés",
		notShown = "Impossible de montrer : {label}.",
		sell = "Vendre un véhicule",
		sellHelp = "Les véhicules de la concession où vous êtes, pour vous ou pour la personne la plus proche",
		sellTitle = "Vendre : {label}",
		forMe = "Pour moi",
		forMeHelp = "Vous payez le prix catalogue : {price}",
		forThem = "Pour {name}",
		forThemHelp = "Une facture au prix que vous fixez. Le véhicule est à elle une fois payé",
		forSomeone = "Pour quelqu'un",
		nobodyNear = "Il n'y a personne près de vous",
		priceTitle = "Prix : {label}",
		priceBase = "Prix catalogue {price}. De {low} à {high}",
		basePrice = "Prix catalogue",
		margin = "+{margin} %",
		otherMargin = "Une autre marge (%)",
		otherPrice = "Un autre prix",
		marginField = "Marge, en pour cent",
		priceField = "Prix",
		billTitle = "Facture : {price}",
		billFrom = "{label}. {name}, {company}",
		refuse = "Refuser",
		asked = "{name} a votre facture sous les yeux.",
		refused = "{name} refuse la facture.",
		youRefused = "Vous avez refusé la facture.",
		saleOff = "La vente est annulée.",
		notPaid = "{name} n'a pas pu payer.",
		sold = "{name} a payé {price} pour : {label}. Pour l'entreprise : {part}.",
		earned = "Votre part de la vente : {amount}",
		notSeller = "Vous ne pouvez pas vendre pour la concession maintenant.",
		notAtDealership = "Allez d'abord à une concession.",
		tooFar = "{name} est trop loin.",
		busy = "{name} a déjà une autre facture sous les yeux.",
		saleReason = "Vente : {label} à {name}",
		sellerReason = "Part d'une vente : {label}",
		stock = { general = "Épicerie", hardware = "Quincaillerie", clinic = "Fournitures médicales", guns = "Armurerie", electronics = "Électronique", pawn = "Prêteur sur gages", jewellery = "Bijouterie" },
		categories = {
			sedans = "Coupés et berlines",
			suvs = "SUV et pick-up",
			super = "Supersportives",
			sports = "Sportives",
			classics = "Sportives anciennes",
			muscle = "Grosses cylindrées",
			offroad = "Tout-terrain",
			motorcycles = "Motos",
			vans = "Fourgons",
		},
		colours = { black = "noir", white = "blanc", grey = "gris", blue = "bleu", navy = "bleu marine", turquoise = "turquoise", darkGreen = "vert foncé", yellow = "jaune", redOrange = "rouge orangé", dustyPink = "vieux rose", lilac = "lilas", cream = "crème", silver = "argent", royalBlue = "bleu roi", green = "vert", bronze = "bronze", palePink = "rose pâle", taupe = "taupe", teal = "bleu canard", plum = "prune", darkGrey = "gris foncé", indigo = "indigo", khaki = "kaki", pink = "rose" },
		licences = { weapon = "armes" },
		reasons = {
			not_enough_money = "Vous n'avez pas de quoi payer.",
			no_room = "Vos poches sont pleines. Faites de la place, ou portez un sac : un sac de sport en prend bien plus.",
			too_heavy = "C'est trop pour vos poches. Faites de la place, ou portez un sac : un sac de sport en prend bien plus.",
			unknown_item = "Il n'y en a plus.",
			unknown_model = "Il n'y en a plus.",
			invalid_amount = "Ce nombre n'est pas valable.",
			offline = "Vous n'êtes plus connecté.",
			timeout = "Pas de réponse. Vérifiez votre argent avant de réessayer.",
			other = "Ça n'a pas marché.",
		},
	},
}
