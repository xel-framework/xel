-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Settings of xel_gunparts. `restart xel_gunparts` after a change.

Config = {
	locale = nil, -- nil: the language of xel_core. Or a table of Config.text below: "en", "fr"
	ms = 2500, -- how long it takes to put a part on or take it off, in thousandths of a second
}

-- The parts there are: items of the pockets, weight in grams. Take a line away and nobody has that one.
Config.parts = {
	suppressor = { weight = 350 },
	gunlight = { weight = 120 },
	reddot = { weight = 150 },
	holosight = { weight = 300 },
}

-- What fits which gun, by the gun's item: the game's number for the part, and for the place it goes in. Two parts with the
-- same place take each other's. Each of these was put on in the game.
Config.guns = {
	pistol = { hash = "362c337e", suppressor = { "42b2465f", "386173cc" } },
	pistol_es18 = { hash = "b46f4efe", suppressor = { "42b2465f", "386173cc" } },
	pistol_k17 = { hash = "5875b5dc", suppressor = { "a789560f", "548c62f1" }, gunlight = { "7fdafdbc", "2bed60df" } },
	pistol_k17auto = { hash = "58a6daa2", suppressor = { "a789560f", "548c62f1" }, gunlight = { "7fdafdbc", "2bed60df" } },
	pistol_1922 = { hash = "63701876", suppressor = { "91f589df", "f7503ae7" }, gunlight = { "38f5754c", "c81b0d17" } },
	pistol_drx = { hash = "9fcad864", suppressor = { "2cffe32a", "cd6d48b3" }, gunlight = { "e9b02634", "b4e331e4" } },
	pistol_nipper = { hash = "a0f6d6a7", suppressor = { "fac599cf", "13588bf1" } },
	pistol_kalinga = { hash = "29eb8ae0", gunlight = { "2a0726bc", "73103fb5" } },
	revolver_mustang = { hash = "63900e61", reddot = { "74ee30e6", "de429d2d" } },
	revolver_akulus = { hash = "a96d4140", holosight = { "2accdb99", "f41937a8" } },
	smg_w10 = { hash = "241c85a2", suppressor = { "c892777a", "0ab2ac21" }, gunlight = { "2db2bc78", "0f1fd519" }, reddot = { "f3f1e073", "6d9cd683" }, holosight = { "68023a01", "6d9cd683" } },
	smg_type9 = { hash = "817f229b", reddot = { "630fd4cc", "3d816315" }, holosight = { "3eac6b7f", "3d816315" } },
	smg_vf5 = { hash = "9b877501", suppressor = { "ee1562e6", "b77890ee" }, gunlight = { "d28899ab", "a13895f5" }, reddot = { "7dcde75b", "ff43f038" }, holosight = { "7579a82d", "ff43f038" } },
	smg_vf5c = { hash = "edda1bf8", suppressor = { "ee1562e6", "b77890ee" }, gunlight = { "d28899ab", "a13895f5" }, reddot = { "7dcde75b", "ff43f038" }, holosight = { "7579a82d", "ff43f038" } },
	smg_dw9 = { hash = "42a2194a", gunlight = { "d2943d8a", "1bfc5d88" }, reddot = { "ee8220ad", "9858187f" } },
	smg_dsg = { hash = "3b209582", suppressor = { "acc192b1", "64be7f46" }, gunlight = { "c34a8588", "20dc7c72" }, reddot = { "bab3bc99", "4f65d71b" }, holosight = { "c231d23c", "4f65d71b" } },
	smg_vatra = { hash = "5ea6e528", gunlight = { "8ff858a5", "c9d50f23" }, reddot = { "d9bac15c", "9adae7b0" }, holosight = { "63052d27", "9adae7b0" } },
	smg_pd90 = { hash = "78f78bad", gunlight = { "64e96cf1", "96782f63" }, reddot = { "6fae7d22", "4b8c477a" }, holosight = { "23e84644", "4b8c477a" } },
	rifle_kz59 = { hash = "5dd5e66d", suppressor = { "bf1579ad", "39adfa62" }, gunlight = { "c5495d25", "9356fdc3" }, reddot = { "ebb3a3be", "5d7ce839" } },
	rifle_556 = { hash = "298d4e30", suppressor = { "f70aeb6b", "9d37d1a6" }, gunlight = { "77d431b1", "908fd4ae" }, reddot = { "bac978de", "a801cf6d" }, holosight = { "799a1cb0", "a801cf6d" } },
	rifle_heathen = { hash = "1cdd313e", suppressor = { "23ea9f82", "480546e9" }, gunlight = { "5edc310e", "c51809bb" }, reddot = { "7dc805e8", "1ce22f73" }, holosight = { "a822d0db", "1ce22f73" } },
	rifle_fra = { hash = "d20c3144", suppressor = { "45cb688c", "8f2bfa46" }, gunlight = { "57890374", "2dfe0234" }, reddot = { "1686aebf", "b610ad61" }, holosight = { "7b3d4a9f", "b610ad61" } },
	rifle_vfg1 = { hash = "b371b958", suppressor = { "e6f7af55", "eb26e538" }, gunlight = { "83d521a5", "4c3512cf" }, reddot = { "f019b910", "f208c2f0" }, holosight = { "a774730f", "f208c2f0" } },
	rifle_w22 = { hash = "5694b416", suppressor = { "4038c079", "21e24a4d" }, reddot = { "789a02a1", "8f05e50d" }, holosight = { "192405a9", "8f05e50d" } },
	rifle_w14 = { hash = "77080f3e", suppressor = { "d9554ccd", "25fad758" }, gunlight = { "7e2b4f59", "3e282f21" }, reddot = { "41671a99", "f5a8eb05" }, holosight = { "d143e0a1", "f5a8eb05" } },
	rifle_mediator = { hash = "e685e32f", suppressor = { "4c2e6a8a", "39016e3e" }, gunlight = { "549a5dd8", "b7f4f6f4" }, reddot = { "fbad0f34", "f51853b1" }, holosight = { "914c31dc", "f51853b1" } },
	rifle_m306 = { hash = "acbf3e81", holosight = { "68ddae1f", "0c099f66" } },
	rifle_m306tmr = { hash = "cf339c0d", gunlight = { "3cd7654b", "e83ed135" }, holosight = { "68ddae1f", "0c099f66" } },
	shotgun_moreland = { hash = "f238661c", suppressor = { "eaaff938", "f52cd30e" }, gunlight = { "3331a592", "91d5115b" }, reddot = { "c4945efb", "126441a5" }, holosight = { "45e3c0dc", "126441a5" } },
	shotgun_gorse = { hash = "73c0e6bd", suppressor = { "eaaff938", "f52cd30e" }, gunlight = { "3331a592", "91d5115b" }, reddot = { "c4945efb", "126441a5" }, holosight = { "45e3c0dc", "126441a5" } },
	shotgun_longshot = { hash = "6ee185ac", suppressor = { "c7eaa549", "944f088f" }, reddot = { "b932301a", "1ac39994" }, holosight = { "626e17a2", "1ac39994" } },
	shotgun_shortstraw = { hash = "dd26fa33", reddot = { "b932301a", "1ac39994" }, holosight = { "626e17a2", "1ac39994" } },
	shotgun_drifter = { hash = "3a7f4de1", reddot = { "20905ee8", "fe733dbc" }, holosight = { "532474f4", "fe733dbc" } },
	shotgun_hobo = { hash = "f6a49c8c", reddot = { "20905ee8", "fe733dbc" }, holosight = { "532474f4", "fe733dbc" } },
	shotgun_az1200 = { hash = "2e40179c", suppressor = { "153adeb3", "7a03bc8c" }, reddot = { "f414bf6d", "1cbb0a19" }, holosight = { "5b2282c2", "1cbb0a19" } },
	shotgun_verro = { hash = "218cbd7d", suppressor = { "153adeb3", "7a03bc8c" }, reddot = { "f414bf6d", "1cbb0a19" }, holosight = { "5b2282c2", "1cbb0a19" } },
	shotgun_super400 = { hash = "a4c51aae", suppressor = { "44fb9c6f", "cc7f06b8" }, gunlight = { "2b787839", "ba065fbc" }, reddot = { "a2f43154", "d76422f8" }, holosight = { "68159061", "d76422f8" } },
	shotgun_comshot = { hash = "8a47693c", suppressor = { "402d509c", "86540947" }, gunlight = { "1246f617", "6269ce3f" }, reddot = { "b279b411", "1fd7efe6" }, holosight = { "e234cfbd", "1fd7efe6" } },
	shotgun_kvga12 = { hash = "62315124", suppressor = { "d0517e67", "23b49915" }, gunlight = { "201d98a1", "291954c4" }, reddot = { "608f5de7", "97e4aa6b" }, holosight = { "4a4b65ae", "97e4aa6b" } },
	rifle = { hash = "13a8dc79", suppressor = { "eead0309", "3272eedb" }, reddot = { "2d6bfe47", "1360b058" }, holosight = { "538c9039", "1360b058" } },
	sniper_sm69 = { hash = "3db03763", suppressor = { "5cab5062", "a2738e95" }, reddot = { "fab85db7", "b15a34ad" }, holosight = { "a8dfd5a5", "b15a34ad" } },
	sniper_ffsr = { hash = "2f824957", suppressor = { "c434f4e4", "100cb60c" }, holosight = { "896121c8", "56270167" } },
	sniper_ff50 = { hash = "f6f083a9", suppressor = { "5af60acd", "f169c2c6" }, reddot = { "66535fdd", "7debef7d" }, holosight = { "1b24bf48", "7debef7d" } },
	machinegun_m350 = { hash = "d1882243", suppressor = { "9633bd93", "23670bae" }, gunlight = { "e24e4970", "c1e239d1" }, reddot = { "c5170d1e", "129e6131" }, holosight = { "da252d52", "129e6131" } },
	machinegun_lmg6 = { hash = "f2fb85f4", gunlight = { "68c8a6a0", "fc5eeaca" }, reddot = { "c7489e2b", "52816aa4" } },
}

-- What players read. {words in braces} are filled in: keep them as they are.
Config.text = {
	en = {
		suppressor = "Suppressor",
		gunlight = "Gun light",
		reddot = "Red dot sight",
		holosight = "Holographic sight",
		about = "Use it with the gun in your hand",
		fitting = "Fitting the part",
		takingOff = "Taking the part off",
		takeOff = "Take a part off the gun",
		which = "Which part?",
		on = "{part} fitted.",
		off = "{part} back in your pockets.",
		needGun = "Take the gun in your hand first.",
		noFit = "That doesn't fit this gun.",
		already = "There is one on it already.",
		nothing = "There is nothing on this gun to take off.",
		unable = "You can't do that now.",
		notHere = "Your version of the game's platform can't do that yet.",
		full = "Your pockets are full.",
		failed = "That didn't work.",
	},
	fr = {
		suppressor = "Silencieux",
		gunlight = "Lampe d'arme",
		reddot = "Viseur point rouge",
		holosight = "Viseur holographique",
		about = "À utiliser avec l'arme en main",
		fitting = "Vous montez la pièce",
		takingOff = "Vous démontez la pièce",
		takeOff = "Démonter une pièce de l'arme",
		which = "Quelle pièce ?",
		on = "{part} : monté.",
		off = "{part} : de retour dans vos poches.",
		needGun = "Prenez d'abord l'arme en main.",
		noFit = "Ça ne va pas sur cette arme.",
		already = "Il y en a déjà un dessus.",
		nothing = "Il n'y a rien à démonter sur cette arme.",
		unable = "Vous ne pouvez pas faire ça maintenant.",
		notHere = "Votre version de la plateforme ne sait pas encore faire ça.",
		full = "Vos poches sont pleines.",
		failed = "Ça n'a pas marché.",
	},
}
