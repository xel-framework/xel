-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Settings of xel_housing. `restart xel_housing` after a change. The properties themselves are made in the game, with /property.

Config = {
	locale = nil, -- nil: the language of xel_core. Or a table of Config.text below: "en", "fr"
	accounts = { "bank", "cash" }, -- what one may pay with, in this order
	most = 3, -- properties one character may own at once. 0: as many as they like
	keys = 8, -- people an owner may give a key to, for each property
	resale = 0.5, -- what the city gives back, as a part of the price paid. 0: it buys nothing back
	reach = 1.8, -- metres: how close one must be to a point of a property
	offerReach = 6, -- metres: how close the buyer of an owner's own sale must be
	map = {
		own = true, -- one's own properties, and those one has a key of
		forSale = true, -- those nobody owns yet, for everyone
		most = 40, -- icons at once, the nearest first
	},

	-- The boards that stand in front of what is for sale: one buys at them. The staff choose which, and where, with /property.
	--   model: one of the game's objects. turn: degrees, for one whose written side is its back. reach: metres, how close one must be
	--   ahead: metres in front of whoever puts it down. order: in the menu
	signs = {
		post = { model = "0x7a8f11efb8e300da", turn = 0, reach = 1.8, ahead = 1.5, order = 1 },
		board = { model = "0x791fe325297e8f8e", turn = 180, reach = 2.2, ahead = 1.8, order = 2 },
		big = { model = "0xc2c32b10de010395", turn = 180, reach = 3, ahead = 2.5, order = 3 },
	},

	-- What a property can be. Take one out, change it, or add yours: the name (small letters) is what a property keeps.
	--   icon: on the map. price: the one proposed to the staff
	--   points: what may be put down in it, with /property. stash: its size (slots, grams)
	--   sign: the board proposed first, one of `signs`
	--   units: it is a building, whose flats are bought one by one
	--   business: the types of place whose sales are its owner's, and share: the owner's part of each sale
	kinds = {
		house = { icon = "blip_house", sign = "post", price = 150000, points = { "stash", "wardrobe", "locker", "garage", "inside" }, stash = { slots = 60, weight = 150000 } },
		building = { icon = "blip_house", sign = "board", price = 60000, units = true, points = { "stash", "wardrobe", "locker", "garage", "inside" }, stash = { slots = 40, weight = 100000 } },
		hangar = { icon = "blip_garage", sign = "big", price = 250000, points = { "stash", "wardrobe", "locker", "garage", "inside" }, stash = { slots = 120, weight = 600000 } },
		store = { icon = "blip_store_convenience", sign = "board", price = 200000, points = { "stash" }, stash = { slots = 60, weight = 200000 }, business = { "shop" }, share = 0.25 },
		clothes = { icon = "blip_store_clothes", sign = "board", price = 220000, points = { "stash" }, stash = { slots = 60, weight = 200000 }, business = { "clothing" }, share = 0.3 },
		tattoo = { icon = "blip_store_tattoo", sign = "board", price = 180000, points = { "stash" }, stash = { slots = 40, weight = 100000 }, business = { "tattoo", "barber" }, share = 0.3 },
		area = { icon = "blip_house", sign = "big", price = 100000, private = true, points = { "stash", "wardrobe", "locker", "garage", "inside" }, stash = { slots = 60, weight = 150000 } },
	},
	wardrobe = { slots = 40, weight = 50000 }, -- for clothes and accessories, beside the storage
	locker = { slots = 30, weight = 80000 }, -- for weapons, their rounds and parts: it takes nothing else
	alert = 300, -- seconds: how often at most the owner of a private area hears that a stranger is in it. 0: never
	businessReach = 40, -- metres: how far from its entrance a shop is still the property's, when it has no zone
}

-- What players read. {words in braces} are filled in: keep them as they are.
Config.text = {
	en = {
		kinds = { house = "House", building = "Building", hangar = "Hangar", store = "Convenience store", clothes = "Clothes shop", tattoo = "Tattoo parlour", area = "Private area" },
		points = { stash = "Storage", wardrobe = "Wardrobe", locker = "Weapon locker", garage = "Garage", inside = "Inside" },
		promptBuy = "{name}: for sale", promptSign = "Buy {name} ({price})", promptMine = "{name}", promptOther = "Ring: {name}", promptUnits = "{name}",
		promptStash = "Open the storage", promptWardrobe = "Open the wardrobe", wardrobe = "Wardrobe: {name}", promptLocker = "Open the weapon locker", locker = "Weapon locker: {name}", ownLocker = "Your weapon locker", promptGarage = "Garage", garagePut = "Put away: {label}", promptLeave = "Go out",
		forSale = "For sale", mapSale = "For sale: {name}", owned = "Sold", yours = "Yours", keyOf = "You have a key",
		buy = "Buy it", buyAsk = "Buy {name}?", buyText = "{price}, from your {account}.", bank = "bank account", cash = "cash",
		bought = "{name} is yours.", buyReason = "Property: {name}", refund = "Property not bought: {name}",
		poor = "You don't have enough money.", taken = "Someone was quicker.", tooMany = "You own {most} properties already.", failed = "It didn't work. Try again.",
		enter = "Go in", ring = "Ring", rang = "You ring the bell.", nobody = "Nobody answers.", letIn = "{name} is at the door", letInText = "Let them in?",
		keys = "Keys", giveKey = "Give a key to someone near", noOneNear = "Nobody is close enough.", keyGiven = "{name} has a key now.", keyGot = "You have a key of {name}.",
		keyTaken = "{name} has no key any more.", keysFull = "You can't give more than {most} keys.", takeKey = "Choose someone to take their key back",
		till = "Take the money of the till", tillEmpty = "The till is empty.", tillTook = "{price} from the till.", tillReason = "Till of {name}",
		sell = "Sell", sellCity = "Sell it back to the city", sellPlayer = "Sell it to someone near", sellAsk = "Sell {name} back?", sellText = "You get {price}. Everyone's keys go.",
		sellPrice = "Price", sold = "{name} is sold for {price}.", soldReason = "Sold: {name}", notEmpty = "Empty its storage first.", tillFirst = "Take the money of the till first.",
		offer = "{seller} sells you {name}", offerText = "{price}, from your bank account.", offerNo = "They said no.", offerWait = "Waiting for their answer.",
		walked = "You are too far.", unable = "You can't do that now.", units = "{free} of {all} for sale", garageEmpty = "None of your vehicles is here.", garageStored = "{label} is put away.",
		garageOut = "{label} is out.", garageNo = "It can't come out here now.", notYours = "This vehicle isn't yours.",
		-- the staff
		help = "The properties: make one, change it, see them all", new = "Make one here", all = "Properties", none = "No property yet.",
		kind = "Kind", name = "Name", price = "Price", made = "{name} is for sale.", entry = "Put its entrance here", addPoint = "Put down here: {point}", removePoint = "{point}: choose it to take it away",
		sign = "Put a for sale sign here", signHelp = "In front of you. One buys the property at it", signWhich = "Which sign", signAway = "For sale sign: choose it to take it away", signClose = "Another sign is too close.",
		signs = { post = "Small, on a post", board = "Medium, low", big = "Large, for land and hangars" },
		addUnits = "Add flats", unitsCount = "How many", unitName = "{name} {n}", zone = "Zone", phoneApp = "Property", phoneMine = "Yours, and for sale", phoneNone = "Nothing is yours yet", phoneCount = "{count} yours or with a key", phoneNearest = "The nearest for sale", phoneNoSale = "Nothing is for sale", phoneTill = "{name}: {price} in the till", phoneKey = "{name}: a key", phoneSale = "For sale: {name}, {price}", private = "Private property: {name}.", stranger = "Somebody is at {name}.", zoneHelp = "One of those drawn with /zone", zoneNone = "No zone", zoneHere = "Around it", zoneOn = "Chosen", noZone = "Draw a zone first, with /zone.",
		doors = "Doors", doorsHelp = "The locks of /door around: its owner and their keys open those chosen", noDoors = "No lock within 40 m. Make one with /door first.", doorOn = "Opens with its keys",
		go = "Go there", evict = "Take it from its owner", evictAsk = "Take {name} from {owner}?", evictText = "Nothing is paid back. What is in its storage and its till is lost.", evicted = "{name} is for sale again.",
		remove = "Remove it", removeAsk = "Remove {name}?", removeText = "Its storage can't be opened any more.", removed = "{name} is removed.", owner = "Owner: {name}", saved = "Done.",
		insideFirst = "Put the point Inside down first.", noWorlds = "This server can't give flats an inside of their own.",
	},
	fr = {
		kinds = { house = "Maison", building = "Immeuble", hangar = "Hangar", store = "Supérette", clothes = "Magasin de vêtements", tattoo = "Salon de tatouage", area = "Zone privée" },
		points = { stash = "Rangement", wardrobe = "Garde-robe", locker = "Casier d'armes", garage = "Garage", inside = "Intérieur" },
		promptBuy = "{name} : à vendre", promptSign = "Acheter {name} ({price})", promptMine = "{name}", promptOther = "Sonner : {name}", promptUnits = "{name}",
		promptStash = "Ouvrir le rangement", promptWardrobe = "Ouvrir la garde-robe", wardrobe = "Garde-robe : {name}", promptLocker = "Ouvrir le casier d'armes", locker = "Casier d'armes : {name}", ownLocker = "Votre casier d'armes", promptGarage = "Garage", garagePut = "Ranger : {label}", promptLeave = "Sortir",
		forSale = "À vendre", mapSale = "À vendre : {name}", owned = "Vendu", yours = "À vous", keyOf = "Vous avez une clé",
		buy = "Acheter", buyAsk = "Acheter {name} ?", buyText = "{price}, avec votre {account}.", bank = "compte en banque", cash = "argent liquide",
		bought = "{name} est à vous.", buyReason = "Propriété : {name}", refund = "Propriété non achetée : {name}",
		poor = "Vous n'avez pas assez d'argent.", taken = "Quelqu'un a été plus rapide.", tooMany = "Vous avez déjà {most} propriétés.", failed = "Cela n'a pas marché. Réessayez.",
		enter = "Entrer", ring = "Sonner", rang = "Vous sonnez.", nobody = "Personne ne répond.", letIn = "{name} est à la porte", letInText = "Le laisser entrer ?",
		keys = "Clés", giveKey = "Donner une clé à quelqu'un de proche", noOneNear = "Personne n'est assez près.", keyGiven = "{name} a maintenant une clé.", keyGot = "Vous avez une clé de {name}.",
		keyTaken = "{name} n'a plus de clé.", keysFull = "Vous ne pouvez pas donner plus de {most} clés.", takeKey = "Choisissez quelqu'un pour reprendre sa clé",
		till = "Prendre l'argent de la caisse", tillEmpty = "La caisse est vide.", tillTook = "{price} pris dans la caisse.", tillReason = "Caisse de {name}",
		sell = "Vendre", sellCity = "Revendre à la ville", sellPlayer = "Vendre à quelqu'un de proche", sellAsk = "Revendre {name} ?", sellText = "Vous recevez {price}. Toutes les clés sont reprises.",
		sellPrice = "Prix", sold = "{name} est vendu pour {price}.", soldReason = "Vendu : {name}", notEmpty = "Videz d'abord son rangement.", tillFirst = "Prenez d'abord l'argent de la caisse.",
		offer = "{seller} vous vend {name}", offerText = "{price}, avec votre compte en banque.", offerNo = "La réponse est non.", offerWait = "En attente de sa réponse.",
		walked = "Vous êtes trop loin.", unable = "Vous ne pouvez pas faire cela maintenant.", units = "{free} sur {all} à vendre", garageEmpty = "Aucun de vos véhicules n'est ici.", garageStored = "{label} est rangé.",
		garageOut = "{label} est sorti.", garageNo = "Il ne peut pas sortir ici maintenant.", notYours = "Ce véhicule n'est pas à vous.",
		help = "Les propriétés : en créer une, la changer, les voir toutes", new = "En créer une ici", all = "Propriétés", none = "Aucune propriété pour l'instant.",
		kind = "Type", name = "Nom", price = "Prix", made = "{name} est à vendre.", entry = "Mettre son entrée ici", addPoint = "Poser ici : {point}", removePoint = "{point} : choisir pour l'enlever",
		sign = "Poser un panneau à vendre ici", signHelp = "Devant vous. C'est là qu'on achète le bien", signWhich = "Quel panneau", signAway = "Panneau à vendre : choisir pour l'enlever", signClose = "Un autre panneau est trop près.",
		signs = { post = "Petit, sur un poteau", board = "Moyen, bas", big = "Grand, pour terrains et hangars" },
		addUnits = "Ajouter des appartements", unitsCount = "Combien", unitName = "{name} {n}", zone = "Zone", phoneApp = "Immobilier", phoneMine = "Vos biens et à vendre", phoneNone = "Rien à vous pour l'instant", phoneCount = "{count} à vous ou avec une clé", phoneNearest = "Le plus proche à vendre", phoneNoSale = "Rien n'est à vendre", phoneTill = "{name} : {price} en caisse", phoneKey = "{name} : une clé", phoneSale = "À vendre : {name}, {price}", private = "Propriété privée : {name}.", stranger = "Quelqu'un est chez vous : {name}.", zoneHelp = "Une de celles dessinées avec /zone", zoneNone = "Aucune zone", zoneHere = "Autour", zoneOn = "Choisie", noZone = "Dessinez d'abord une zone, avec /zone.",
		doors = "Portes", doorsHelp = "Les serrures de /door autour : son propriétaire et ses clés ouvrent celles choisies", noDoors = "Aucune serrure à moins de 40 m. Créez-en une avec /door d'abord.", doorOn = "S'ouvre avec ses clés",
		go = "Y aller", evict = "La reprendre à son propriétaire", evictAsk = "Reprendre {name} à {owner} ?", evictText = "Rien n'est remboursé. Ce qu'il y a dans son rangement et sa caisse est perdu.", evicted = "{name} est de nouveau à vendre.",
		remove = "Supprimer", removeAsk = "Supprimer {name} ?", removeText = "Son rangement ne pourra plus être ouvert.", removed = "{name} est supprimé.", owner = "Propriétaire : {name}", saved = "C'est fait.",
		insideFirst = "Posez d'abord le point Intérieur.", noWorlds = "Ce serveur ne peut pas donner un intérieur à chaque appartement.",
	},
}
