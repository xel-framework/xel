-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Settings of xel_bag. `restart xel_bag` after a change.

Config = {
	locale = nil, -- nil: the language of xel_core. Or a table of Config.text below: "en", "fr"

	helpless = true, -- from who has their hands up (/e handsup), is tied up, cuffed or down
	snatch = true, -- from behind, at any time. They are warned, and stop it by turning round or getting away

	reach = 1.8, -- metres
	helplessMs = 3000, -- how long it takes
	snatchMs = 4000,
	pause = 15, -- seconds between two tries by the same player
	spared = 60, -- seconds somebody can't be pulled at again after a try that failed

	-- The game's own clips: what who takes it does, and who has to give it. {dictionary, clip, milliseconds}
	takes = { "gameplay@interaction_prop@pickup@med_duffle@default@stand@back@mid", "enter_rf", 2500 },
	searches = { "gameplay@interaction_prop@pickup@med_duffle@default@stand@back@ground", "enter_rf", 2500 }, -- from who lies there
	gives = { "gameplay@interaction_ped@handover@robbery@victim@toss@default_01@rh@stand@bag_hip", "front_0", 2500 },

	-- The bag of who carries one, for everyone to see: the game's own, on the bone the game hangs it from (a number). With
	-- offset and rotation left at 0, a platform build that can has the game carry it, its strap over the shoulder, and the
	-- game's wheel puts it down; others hang it there. With another bone: metres from it, and degrees.
	back = { model = "cc8b2ec5037e818d", bone = 61625, offset = { x = 0, y = 0, z = 0 }, rotation = { x = 0, y = 0, z = 0 } },
	handMs = 650, -- how long after it changed hands it is seen to: when the hand reaches it, in the game's gesture
}

-- What players read. {words in braces} are filled in: keep them as they are.
Config.text = {
	en = {
		take = "Take the bag",
		about = "From someone with their hands up, tied up, cuffed or down, or from behind.",
		nobag = "There is no bag to take here.",
		pull = "Pull the bag off",
		taking = "Taking the bag",
		taken = "You have the bag.",
		lost = "{name} took your bag.",
		lostUnseen = "Somebody took your bag.",
		warned = "Somebody is pulling at your bag! Turn round or get away.",
		away = "They got away.",
		seen = "They turned round.",
		stopped = "You let go.",
		soon = "Not again so soon.",
		full = "You already carry a bag.",
		failed = "That didn't work.",
	},
	fr = {
		take = "Prendre le sac",
		about = "À quelqu'un qui lève les mains, ligoté, menotté ou à terre, ou par derrière.",
		nobag = "Il n'y a pas de sac à prendre ici.",
		pull = "Arracher le sac",
		taking = "Vous prenez le sac",
		taken = "Vous avez le sac.",
		lost = "{name} a pris votre sac.",
		lostUnseen = "Quelqu'un a pris votre sac.",
		warned = "Quelqu'un tire sur votre sac ! Retournez-vous ou éloignez-vous.",
		away = "La personne s'est éloignée.",
		seen = "La personne s'est retournée.",
		stopped = "Vous lâchez prise.",
		soon = "Pas si vite.",
		full = "Vous portez déjà un sac.",
		failed = "Cela n'a pas marché.",
	},
}
