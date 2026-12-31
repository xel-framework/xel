-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
Config = {
	key = "tab", -- held for the weapons, as the game's own wheel
	hold = 0.5, -- seconds: let go sooner, it puts the weapon in the hand away or takes the last one again
	switch = "a", -- the other half: weapons, items. The letter on the keyboard
	-- With the wheel open: the first thing to eat and the first to drink of the pockets, and the weapon aimed at let go.
	keys = { food = "r", drink = "f", drop = "ctrl" },
	-- The same with a controller, where the right stick aims. `switch` opens XEL's own inventory, which knows the controller.
	pad = { key = "lb", switch = "rb", food = "left", drink = "right", drop = "down" },
}

-- What players read.
Config.text = {
	en = {
		weapons = "Weapons", items = "Items", none = "None", empty = "Empty", hand = "In hand", pockets = "Pockets", bag = "Bag",
		all = "All", on = "On me", arms = "Weapons", wear = "Clothes", nobag = "No bag: one carries far more than the pockets", off = "Take off", put = "Put on",
		food = "Food", care = "Care", gear = "Gear", other = "Other", use = "Use", drop = "Drop", away = "Put away", kg = "kg", give = "Give", destroy = "Destroy", sure = "Really?", take = "Take", store = "Put in", let = "Let go", partoff = "Take a part off", fold = "Fold my clothes",
		stats = { "Damage", "Accuracy", "Handling", "Range" },
		slots = { "Handgun", "Handgun", "In hand", "Equipment", "Shoulder weapon", "Melee", "Shoulder weapon", "Explosives" },
	},
	fr = {
		weapons = "Armes", items = "Objets", none = "Aucune", empty = "Vide", hand = "En main", pockets = "Poches", bag = "Sac",
		all = "Tout", on = "Sur moi", arms = "Armes", wear = "Tenue", nobag = "Pas de sac : on y met bien plus que dans les poches", off = "Enlever", put = "Mettre",
		food = "Nourriture", care = "Soins", gear = "Outils", other = "Divers", use = "Utiliser", drop = "Jeter", away = "Ranger", kg = "kg", give = "Donner", destroy = "Détruire", sure = "Vraiment ?", take = "Prendre", store = "Mettre dedans", let = "Lâcher", partoff = "Enlever une pièce", fold = "Plier mes vêtements",
		stats = { "Dégâts", "Précision", "Maniabilité", "Portée" },
		slots = { "Arme de poing", "Arme de poing", "En main", "Équipement", "Arme d'épaule", "Corps à corps", "Arme d'épaule", "Explosifs" },
	},
}
