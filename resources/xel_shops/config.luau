-- Settings of xel_shops. `restart xel_shops` after a change.
-- What dealerships sell is in vehicles.luau (models from Kerosene's list, MIT licence).

Config = {
	locale = nil, -- nil: the language of xel_core. Or a table of Config.text below: "en", "fr"
	reach = 5, -- metres: someone who walks further away from the shop is done
	accounts = { "cash", "bank" }, -- how one may pay, in the order shown
	maxCount = 20, -- most of one item in one purchase, unless the item says otherwise
	pause = 1, -- seconds between two purchases of the same player

	dealership = {
		-- Part of each sale that goes to a job's shared account, in percent (0: none).
		share = 10,
		society = "cardealer",
		-- true: the vehicle stands there once it is paid, for its owner to drive away. Where:
		-- a `vehiclespawn` place with the dealership's name, else in front of them. Its papers name a
		-- garage all the same: the dealership's `garage` setting, else the nearest. false: it is stored there.
		handOver = true,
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
-- A shop's name is in Config.text, under `stock`.
Config.stock = {
	general = {
		items = {
			{ name = "water", price = 4 },
			{ name = "cola", price = 5 },
			{ name = "coffee", price = 6 },
			{ name = "bread", price = 5 },
			{ name = "orange", price = 3 },
			{ name = "sandwich", price = 14 },
			{ name = "burger", price = 12 },
			{ name = "lighter", price = 8 },
			{ name = "phone", price = 350, max = 1 },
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
	guns = {
		items = {
			{ name = "knife", price = 180, max = 1 },
			{ name = "bat", price = 70, max = 1 },
			{ name = "pistol", price = 2500, max = 1, licence = "weapon" },
			{ name = "rifle", price = 9500, max = 1, licence = "weapon" },
		},
	},
}

-- What players read. {words in braces} are filled in: keep them as they are.
Config.text = {
	en = {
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
		bought = "{count} x {item} for {price}.",
		needsLicence = "Needs a licence: {licence}",
		closed = "This shop has nothing to sell yet.",
		walkedAway = "You walked away.",
		slowDown = "One moment.",
		shopReason = "{shop}: {count} x {item}",
		vehicleReason = "Vehicle: {label}",
		shareReason = "Sale: {label}",
		boughtHere = "The {label} is yours. Its garage: {garage}. Store it there or at any other.",
		boughtVehicle = "The {label} is yours. It is stored at: {garage}",
		noGarage = "There is no garage to deliver to yet. Tell the staff.",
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
		stock = { general = "General store", hardware = "Hardware store", clinic = "Clinic supplies", guns = "Gun shop" },
		categories = {
			sedans = "Coupes & sedans",
			suvs = "SUVs & pickups",
			sports = "Sports",
			classics = "Sports classics",
			muscle = "Muscle",
			offroad = "Off-road",
			motorcycles = "Motorcycles",
			vans = "Vans",
		},
		licences = { weapon = "weapons" },
		-- Why the core said no.
		reasons = {
			not_enough_money = "You can't afford that.",
			no_room = "Your pockets are full.",
			too_heavy = "That is too heavy for you to carry.",
			unknown_item = "They are out of that.",
			unknown_model = "They are out of that one.",
			invalid_amount = "That number isn't valid.",
			offline = "You are not connected any more.",
			timeout = "No answer. Check your money before trying again.",
			other = "That didn't work.",
		},
	},
	fr = {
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
		bought = "{count} x {item} pour {price}.",
		needsLicence = "Permis nécessaire : {licence}",
		closed = "Ce magasin n'a encore rien à vendre.",
		walkedAway = "Vous vous êtes éloigné.",
		slowDown = "Un instant.",
		shopReason = "{shop} : {count} x {item}",
		vehicleReason = "Véhicule : {label}",
		shareReason = "Vente : {label}",
		boughtHere = "Le véhicule {label} est à vous. Son garage : {garage}. Rangez-le là ou dans un autre.",
		boughtVehicle = "Le véhicule {label} est à vous. Il est rangé ici : {garage}",
		noGarage = "Aucun garage où livrer pour l'instant. Prévenez l'équipe.",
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
		stock = { general = "Épicerie", hardware = "Quincaillerie", clinic = "Fournitures médicales", guns = "Armurerie" },
		categories = {
			sedans = "Coupés et berlines",
			suvs = "SUV et pick-up",
			sports = "Sportives",
			classics = "Sportives anciennes",
			muscle = "Grosses cylindrées",
			offroad = "Tout-terrain",
			motorcycles = "Motos",
			vans = "Fourgons",
		},
		licences = { weapon = "armes" },
		reasons = {
			not_enough_money = "Vous n'avez pas de quoi payer.",
			no_room = "Vos poches sont pleines.",
			too_heavy = "C'est trop lourd pour vous.",
			unknown_item = "Il n'y en a plus.",
			unknown_model = "Il n'y en a plus.",
			invalid_amount = "Ce nombre n'est pas valable.",
			offline = "Vous n'êtes plus connecté.",
			timeout = "Pas de réponse. Vérifiez votre argent avant de réessayer.",
			other = "Ça n'a pas marché.",
		},
	},
}
