-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Settings of xel_native: the game's own systems in XEL. `restart xel_native` after a change.
-- Needs FasterMP's `wallet` resource, from FasterMP after p11.202: see docs/addons/xel_native.md.

Config = {
	locale = nil, -- nil: the language of xel_core. Or a table of Config.text below: "en", "fr"

	-- The game's own money is XEL's: cash in hand is `cash`, its bank (BuckMe) is `bank`. The game's shops, cash
	-- machines, BuckMe and pumps then take and move XEL money, and what the game pays is booked here.
	money = {
		enabled = true, -- false: the game's money isn't touched
		cashCap = 20000, -- the most cash in hand the game shows: its own limit. More stays in XEL, out of the game's hand
		-- Where what the game pays goes (a till, a fence, money picked up): "dirty", "cash" or "bank". false: refused
		earnings = "dirty",
		earnOnce = 5000, -- the most the game may pay at once: a report for more is refused, all of it
		earnHour = 20000, -- the most one character earns from the game in an hour
		prices = {}, -- what the game's shops charge, by item: ["1a2b3c4d"] = 150 (in the game: /prices). Empty: its own
		-- The resource that pays the game's robberies (xel_robbery: marked bills). What the game pays a player while it
		-- says they rob is its own, not booked here; their game's cash is set back all the same. false: none
		robberies = "xel_robbery",
	},

	log = true, -- write in the server's console what is refused, and a game that doesn't take a write
}

-- What players read. {words in braces} are filled in: keep them as they are.
Config.text = {
	en = {
		spent = "The game's shops", -- in the history of their money
		fuel = "Fuel",
		moved = "Cash machine",
		earned = "Paid in the game",
		dirty = "{amount} from the game: dirty money.",
		refused = "{amount} from the game wasn't kept.",
	},
	fr = {
		spent = "Les magasins du jeu",
		fuel = "Carburant",
		moved = "Distributeur",
		earned = "Payé dans le jeu",
		dirty = "{amount} venus du jeu : de l'argent sale.",
		refused = "{amount} venus du jeu n'ont pas été gardés.",
	},
}
