-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The weapons the platform can put in a player's hand, by the name items use.
-- The list is the platform's (its `weapons` resource must be running); a hash
-- that isn't on it is refused by players' games. `lethal` ones are what
-- Config.weapons.enforce watches. `small` ones are carried out of sight: the platform can take one out of the hand, but not
-- out of the weapon wheel. Once a later platform build can, take the word away here. `melee` ones are held in the hands,
-- such as a bat: in this game one falls to the ground when another weapon comes to the hand, so with
-- `weapons.wheel` it is put in the hand only when it is used, and nothing else is given while it is held. The fishing
-- rod is one too: held in both hands, it fell the same way when a player joined (build 196).

Config.weaponHashes = {
	rifle = { hash = "13a8dc79", lethal = true },
	pistol = { hash = "362c337e", lethal = true, small = true },
	bat = { hash = "29e48687", lethal = true, melee = true },
	["golf-club"] = { hash = "0208ac5f", lethal = true, melee = true },
	sledgehammer = { hash = "027df103", lethal = true, melee = true },
	machete = { hash = "ed6e6008", lethal = true, melee = true },
	["hunting-knife"] = { hash = "6b992eee", lethal = true, small = true },
	crowbar = { hash = "d39bacd9", lethal = true, melee = true },
	molotov = { hash = "517ab3f0", lethal = true, thrown = true },
	["sticky-bomb"] = { hash = "25eae03c", lethal = true, thrown = true },
	["frag-grenade"] = { hash = "c24e18bf", lethal = true, thrown = true },
	["flash-grenade"] = { hash = "82ace2d4", thrown = true },
	flashlight = { hash = "eba4bbde", small = true },
	binoculars = { hash = "9b1c613c", small = true },
	["fishing-rod"] = { hash = "ccca787d", melee = true },
}
