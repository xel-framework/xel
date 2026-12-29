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

	-- The rooms a property can have without a building of its own: the staff choose one with /property. They are the game's, far from
	-- its door, and each property and each flat is alone in them. The name (small letters) is what a property keeps.
	--   at: just behind their door. stash, wardrobe, locker: where these are, if there. order: in the menu
	--   rooms: the box they are in, from its lowest corner to its highest: where furniture may stand. Begin it 0.3 below the floor: a piece on it is refused otherwise
	insides = {
		motel = { order = 1, at = { x = -6793.2, y = 143.43, z = 15.32 }, stash = { x = -6792.67, y = 142.18, z = 15.32 }, wardrobe = { x = -6792.02, y = 144.95, z = 15.32 }, rooms = { x1 = -6794.9, y1 = 139.5, z1 = 14.0, x2 = -6785.9, y2 = 147.0, z2 = 17.2 } },
		studio = { order = 2, at = { x = -1162.32, y = -218.8, z = 6.08 }, stash = { x = -1161.46, y = -214.29, z = 6.08 }, wardrobe = { x = -1158.69, y = -214.65, z = 6.08 }, rooms = { x1 = -1164.8, y1 = -220.1, z1 = 4.7, x2 = -1155.9, y2 = -212.4, z2 = 7.8 } },
		flat = { order = 3, at = { x = -1264.64, y = 836.44, z = 9.89 }, stash = { x = -1264.22, y = 834.23, z = 9.89 }, wardrobe = { x = -1264.98, y = 833.67, z = 9.89 }, rooms = { x1 = -1265.8, y1 = 831.2, z1 = 8.5, x2 = -1258.2, y2 = 839.3, z2 = 11.7 } },
		apartment = { order = 4, at = { x = 1363.26, y = 1384.1, z = 12.31 }, stash = { x = 1358.30, y = 1382.64, z = 12.31 }, wardrobe = { x = 1357.92, y = 1378.21, z = 12.31 }, locker = { x = 1363.01, y = 1377.47, z = 12.31 }, rooms = { x1 = 1348.0, y1 = 1376.0, z1 = 10.3, x2 = 1364.6, y2 = 1391.2, z2 = 14.3 } },
		house = { order = 5, at = { x = -1874.09, y = -2072.4, z = 5.83 }, stash = { x = -1872.62, y = -2069.28, z = 5.83 }, wardrobe = { x = -1868.76, y = -2071.57, z = 5.83 }, locker = { x = -1871.02, y = -2069.66, z = 5.83 }, rooms = { x1 = -1879.9, y1 = -2077.3, z1 = 4.5, x2 = -1860.7, y2 = -2057.8, z2 = 7.5 } },
		big = { order = 6, at = { x = -4579.63, y = -2936.93, z = 6.21 }, stash = { x = -4577.66, y = -2933.23, z = 6.21 }, wardrobe = { x = -4586.57, y = -2929.95, z = 6.21 }, locker = { x = -4584.13, y = -2932.97, z = 6.21 }, rooms = { x1 = -4589.3, y1 = -2939.8, z1 = 4.8, x2 = -4572.4, y2 = -2924.9, z2 = 8.2 } },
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
	-- The furniture: see catalogue.luau for what is sold.
	decor = {
		most = 60, -- pieces a property may have, those put away with them. 0: nobody decorates
		gone = 120, -- of the game's own things that may be taken out of one
		resale = 0.5, -- what a piece brings back, as a part of its price. 0: they can't be sold
		around = 20, -- metres from the point Inside, for an inside whose rooms nobody marked
	},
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
		keyTaken = "{name} has no key any more.", keysFull = "You can't give more than {most} keys.", takeKey = "Take their key back",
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
		ready = "Choose a ready-made inside", readyHelp = "For a closed door: rooms of its own, wherever it is", readyWhich = "Which inside", readyAway = "Inside: {name}. Choose it to take it away",
		insides = { motel = "Motel room", studio = "Small flat", flat = "Flat, two rooms", apartment = "Large flat", house = "House", big = "Large house" },
		addUnits = "Add flats", unitsCount = "How many", unitName = "{name} {n}", zone = "Zone", phoneApp = "Property", phoneMine = "Yours, and for sale", phoneNone = "Nothing is yours yet", phoneCount = "{count} yours or with a key", phoneNearest = "The nearest for sale", phoneNoSale = "Nothing is for sale", phoneTill = "{name}: {price} in the till", phoneKey = "{name}: a key", phoneSale = "For sale: {name}, {price}", private = "Private property: {name}.", stranger = "Somebody is at {name}.", zoneHelp = "One of those drawn with /zone", zoneNone = "No zone", zoneHere = "Around it", zoneOn = "Chosen", noZone = "Draw a zone first, with /zone.",
		doors = "Doors", doorsHelp = "The locks of /door around: its owner and their keys open those chosen", noDoors = "No lock within 40 m. Make one with /door first.", doorOn = "Opens with its keys",
		go = "Go there", evict = "Take it from its owner", evictAsk = "Take {name} from {owner}?", evictText = "Nothing is paid back. What is in its storage and its till is lost.", evicted = "{name} is for sale again.",
		remove = "Remove it", removeAsk = "Remove {name}?", removeText = "Its storage can't be opened any more.", removed = "{name} is removed.", owner = "Owner: {name}", saved = "Done.",
		insideFirst = "Put the point Inside down first.", noWorlds = "This server can't give flats an inside of their own.",
		-- the furniture
		decorate = "Decorate", decorHelp = "Furnish the property you are in, or stop", decorWhere = "Go into one of your properties first.", decorCount = "Furniture: {count} / {most}",
		decorBuy = "Buy furniture", decorAway = "Put away", decorGone = "Taken out", decorAllBack = "Put everything back", decorDone = "Stop decorating",
		decorTake = "Take out: {name}", decorMove = "Move", decorStore = "Put away", decorPut = "Put down", decorSell = "Sell", decorSellAsk = "Sell: {name}?", decorSellText = "You get {price}.",
		decorGot = "{name}: sold for {price}.", decorSold = "Furniture sold: {name}", decorReason = "Furniture: {name}", decorRefund = "Furniture not bought: {name}",
		decorFull = "There is room for {most} pieces only.", decorGoneFull = "No more than {most} things can be taken out.", decorBusy = "One moment.", decorFar = "That is too far from you.", decorOutside = "That is outside your rooms.", decorWayIn = "Leave the way in free.",
		decorKeys = "Arrows: turn, raise, lower. Enter (A): put down. Backspace (B): cancel", decorMore = "Page up, page down (LB, RB): another model",
		keyDecor = "Decorates", keyChange = "Take their key back, or let them decorate", decorAllow = "Let them decorate", decorDeny = "Don't let them decorate any more", decorAllowHelp = "They buy, move and put away. Only you can sell.", decorGranted = "You may decorate {name}.",
		sellTextDecor = "You get {price}, {furniture} of it for the furniture. Everyone's keys go.",
		rooms = "Rooms to furnish: stand in a corner, choose this", roomsSecond = "Rooms to furnish: now from the opposite corner", roomsHelp = "Two opposite corners of its rooms: furniture stays between them", roomsNext = "Now stand in the opposite corner, on the highest floor, and choose the same line.", roomsAway = "Rooms to furnish: choose it to mark them again", roomsSize = "Between 1 and {most} metres a side.",
		things = { sofa = "Sofa", stool = "Stool", chair = "Chair", bed = "Bed", pillow = "Cushion", lamp = "Lamp", ceiling = "Light", tv = "Television", computer = "Computer", sound = "Sound", music = "Instrument", desk = "Desk", workbench = "Workbench", table = "Table", storage = "Storage", fridge = "Fridge", cooker = "Cooker", laundry = "Laundry", bathroom = "Bathroom", plant = "Plant", rug = "Rug", curtain = "Curtain", mirror = "Mirror", picture = "Picture", clock = "Clock", fan = "Fan", ornament = "Ornament", game = "Game", book = "Books and papers", bin = "Bin", box = "Box", rubbish = "Rubbish", clothes = "Clothes", food = "Kitchen things", thing = "Small thing" },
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
		keyTaken = "{name} n'a plus de clé.", keysFull = "Vous ne pouvez pas donner plus de {most} clés.", takeKey = "Reprendre sa clé",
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
		ready = "Choisir un intérieur tout prêt", readyHelp = "Pour une porte fermée : ses propres pièces, où que ce soit", readyWhich = "Quel intérieur", readyAway = "Intérieur : {name}. Choisir pour l'enlever",
		insides = { motel = "Chambre de motel", studio = "Petit appartement", flat = "Appartement, deux pièces", apartment = "Grand appartement", house = "Maison", big = "Grande maison" },
		addUnits = "Ajouter des appartements", unitsCount = "Combien", unitName = "{name} {n}", zone = "Zone", phoneApp = "Immobilier", phoneMine = "Vos biens et à vendre", phoneNone = "Rien à vous pour l'instant", phoneCount = "{count} à vous ou avec une clé", phoneNearest = "Le plus proche à vendre", phoneNoSale = "Rien n'est à vendre", phoneTill = "{name} : {price} en caisse", phoneKey = "{name} : une clé", phoneSale = "À vendre : {name}, {price}", private = "Propriété privée : {name}.", stranger = "Quelqu'un est chez vous : {name}.", zoneHelp = "Une de celles dessinées avec /zone", zoneNone = "Aucune zone", zoneHere = "Autour", zoneOn = "Choisie", noZone = "Dessinez d'abord une zone, avec /zone.",
		doors = "Portes", doorsHelp = "Les serrures de /door autour : son propriétaire et ses clés ouvrent celles choisies", noDoors = "Aucune serrure à moins de 40 m. Créez-en une avec /door d'abord.", doorOn = "S'ouvre avec ses clés",
		go = "Y aller", evict = "La reprendre à son propriétaire", evictAsk = "Reprendre {name} à {owner} ?", evictText = "Rien n'est remboursé. Ce qu'il y a dans son rangement et sa caisse est perdu.", evicted = "{name} est de nouveau à vendre.",
		remove = "Supprimer", removeAsk = "Supprimer {name} ?", removeText = "Son rangement ne pourra plus être ouvert.", removed = "{name} est supprimé.", owner = "Propriétaire : {name}", saved = "C'est fait.",
		insideFirst = "Posez d'abord le point Intérieur.", noWorlds = "Ce serveur ne peut pas donner un intérieur à chaque appartement.",
		decorate = "Décorer", decorHelp = "Meubler la propriété où vous êtes, ou arrêter", decorWhere = "Entrez d'abord dans une de vos propriétés.", decorCount = "Meubles : {count} / {most}",
		decorBuy = "Acheter un meuble", decorAway = "Rangés", decorGone = "Enlevés", decorAllBack = "Tout remettre", decorDone = "Arrêter de décorer",
		decorTake = "Enlever : {name}", decorMove = "Déplacer", decorStore = "Ranger", decorPut = "Poser", decorSell = "Vendre", decorSellAsk = "Vendre : {name} ?", decorSellText = "Vous recevez {price}.",
		decorGot = "{name} : vendu pour {price}.", decorSold = "Meuble vendu : {name}", decorReason = "Meuble : {name}", decorRefund = "Meuble non acheté : {name}",
		decorFull = "Il y a de la place pour {most} meubles seulement.", decorGoneFull = "On ne peut pas enlever plus de {most} choses.", decorBusy = "Un instant.", decorFar = "C'est trop loin de vous.", decorOutside = "C'est en dehors de vos pièces.", decorWayIn = "Laissez l'entrée libre.",
		decorKeys = "Flèches : tourner, monter, descendre. Entrée (A) : poser. Retour (B) : annuler", decorMore = "Page haut, page bas (LB, RB) : autre modèle",
		keyDecor = "Décore", keyChange = "Reprendre sa clé, ou lui permettre de décorer", decorAllow = "Lui permettre de décorer", decorDeny = "Ne plus lui permettre de décorer", decorAllowHelp = "Acheter, déplacer et ranger. Vous seul pouvez vendre.", decorGranted = "Vous pouvez décorer {name}.",
		sellTextDecor = "Vous recevez {price}, dont {furniture} pour les meubles. Toutes les clés sont reprises.",
		rooms = "Pièces à meubler : se mettre dans un coin, puis choisir", roomsSecond = "Pièces à meubler : maintenant depuis le coin opposé", roomsHelp = "Deux coins opposés de ses pièces : les meubles restent entre les deux", roomsNext = "Mettez-vous maintenant dans le coin opposé, à l'étage le plus haut, et choisissez la même ligne.", roomsAway = "Pièces à meubler : choisir pour les refaire", roomsSize = "Entre 1 et {most} mètres de côté.",
		things = { sofa = "Canapé", stool = "Tabouret", chair = "Chaise", bed = "Lit", pillow = "Coussin", lamp = "Lampe", ceiling = "Éclairage", tv = "Télévision", computer = "Ordinateur", sound = "Son", music = "Instrument", desk = "Bureau", workbench = "Établi", table = "Table", storage = "Rangement", fridge = "Réfrigérateur", cooker = "Cuisson", laundry = "Buanderie", bathroom = "Salle de bain", plant = "Plante", rug = "Tapis", curtain = "Rideau", mirror = "Miroir", picture = "Cadre", clock = "Horloge", fan = "Ventilateur", ornament = "Bibelot", game = "Jeu", book = "Livres et papiers", bin = "Poubelle", box = "Boîte", rubbish = "Déchets", clothes = "Vêtements", food = "Vaisselle et nourriture", thing = "Petit objet" },
	},
}
