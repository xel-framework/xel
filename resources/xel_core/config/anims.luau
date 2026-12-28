-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Gestures: what a character does while eating, drinking or lying on the ground.
--
-- dict, clip: the game's own names for it ({sex} becomes male or female).
-- ms: how long it lasts; without it, until something ends it. once: to its end and no further.
-- prop: what is in the right hand meanwhile, {model = the 64-bit hash, bone = number}.
--
-- An item chooses one with `use = { anim = "burger" }` in config/items.luau; without it,
-- food takes `eat` and a drink takes `drink`. The menu of gestures is xel_emotes.
--
-- The clips were read in the game itself.

local HAND = 371 -- the bone of the right hand

Config.anims = {
	down = { dict = "ambient@scenarios@lying@ground@passedout@{sex}_a@average@base", clip = "base" },
	eat = {
		dict = "ambient@iteminteraction@eat@generic@male@rh",
		clip = "eat_generic_rh",
		ms = 3500,
		prop = { model = "c91b46cee1fe87a7", bone = HAND }, -- a bun
	},
	sandwich = {
		dict = "ambient@iteminteraction@eat@multibite@sandwich@righthand@male",
		clip = "bite_a",
		ms = 3500,
		prop = { model = "480e29e97a70e849", bone = HAND },
	},
	burger = {
		dict = "ambient@iteminteraction@eat@multibite@sandwich@righthand@male",
		clip = "bite_a",
		ms = 3500,
		prop = { model = "b1878daf5ddee55a", bone = HAND },
	},
	-- At a door, and for what one owns (xel_housing).
	ring = { dict = "gameplay@interaction_prop@ambient@button_press_over@default@stand@very_high@rh", clip = "rf_base", ms = 3700, once = true },
	key_give = { dict = "gameplay@interaction_ped@handover@sml_item_generic@hand@give@partial@stand@pocket@rh", clip = "front_0", ms = 2850, once = true },
	key_take = { dict = "gameplay@interaction_ped@handover@sml_item_generic@hand@receive@partial@stand@pocket@rh", clip = "front_0", ms = 2650, once = true },
	sign = { dict = "ambient@scenarios@stand@write@notebook@{sex}_a@average@idles@idle_lo", clip = "idle_b", ms = 4500 },
	storage = { dict = "gameplay@interaction_prop@ambient@secure_drawer@open@mid@unarmed@front@rh", clip = "rf_base", ms = 4200, once = true },
	till = { dict = "gameplay@interaction_prop@looting@register@rh@main", clip = "multi_01", ms = 2250, once = true },
	drink = {
		dict = "ambient@iteminteraction@drink@can@righthand@male@storyped@high",
		clip = "chug_a",
		ms = 3500,
		prop = { model = "cd3cde49d1a9d19c", bone = HAND }, -- a small bottle of water
	},
	can = {
		dict = "ambient@iteminteraction@drink@can@righthand@male@storyped@high",
		clip = "chug_a",
		ms = 3500,
		prop = { model = "ff69f88bfce45d50", bone = HAND },
	},
	-- A duffel bag: something goes in or out of it, it is set down, and pulled up onto the back.
	bag_in = { dict = "gameplay@interaction_prop@looting@generic@sml_item@stand@unarmed@duffle@front@rh@ground", clip = "chain_rh", ms = 2500, once = true },
	bag_out = { dict = "gameplay@interaction_prop@looting@generic@sml_item@stand@unarmed@duffle@front@rh@ground", clip = "rf_enter", ms = 2500, once = true },
	-- The hand is on the ground after 0.65 seconds: the bag changes places then (GRAB in server/drops.luau, handMs in xel_bag).
	bag_down = { dict = "gameplay@interaction_prop@pickup@med_duffle@default@stand@rh@ground", clip = "enter_rf", ms = 800, once = true },
	bag_up = { dict = "gameplay@interaction_prop@pickup@med_duffle@default@stand@rh@ground", clip = "enter_rf", ms = 800, once = true },
	coffee = {
		dict = "ambient@iteminteraction@drink@can@righthand@male@storyped@high",
		clip = "chug_a",
		ms = 3500,
		prop = { model = "47b99392bac2290f", bone = HAND },
	},
}
