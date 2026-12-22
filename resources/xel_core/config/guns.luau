-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The game's guns, by what they are, each by its model. Every one is an item, and so are the rounds. Take a
-- line away and that gun is gone from this server, from the shops and armouries too.
--
--   ammo: the rounds they take, a name of Config.ammo below. small: carried out of sight (see weapons.luau)
--   a gun: { item, label, the game's number for it, weight in grams }. A fifth word: rounds of its own
--
-- platform p11.201 lets scripts give two of them: "pistol" and "rifle". The others are items that can be
-- carried, given and locked away, but not yet taken in the hand, and no shop sells them. With the next platform build they all work, and
-- nothing has to be changed here. The platform hasn't tried them one by one: take out one that doesn't behave.

Config.guns = {
	pistols = {
		label = "Pistol", ammo = "pistol", small = true,
		{ "pistol", "ES9 pistol", "362c337e", 1000 },
		{ "pistol_es18", "ES18 pistol", "b46f4efe", 1050 },
		{ "pistol_k17", "K17 pistol", "5875b5dc", 880 },
		{ "pistol_k17auto", "K17 MCD pistol", "58a6daa2", 950 },
		{ "pistol_1922", "1922 pistol", "63701876", 1100 },
		{ "pistol_drx", "DRX pistol", "9fcad864", 900 },
		{ "pistol_nipper", "Nipper .38 pistol", "a0f6d6a7", 650 },
		{ "pistol_kalinga", "Kalinga .50 pistol", "29eb8ae0", 2000 },
	},
	revolvers = {
		label = "Revolver", ammo = "revolver", small = true,
		{ "revolver_38", ".38 revolver", "b0942fb7", 800 },
		{ "revolver_wcr1", "WCR1 revolver", "40c2bfb8", 600 },
		{ "revolver_mustang", "Mustang .357 revolver", "63900e61", 1300 },
		{ "revolver_morgan", "Morgan revolver", "796a1f2a", 1400 },
		{ "revolver_akulus", "Akulus revolver", "a96d4140", 1600 },
	},
	smgs = {
		label = "Submachine gun", ammo = "smg",
		{ "smg_w10", "W-10 submachine gun", "241c85a2", 2700 },
		{ "smg_type9", "Type 9 submachine gun", "817f229b", 1900 },
		{ "smg_vf5", "VF5 submachine gun", "9b877501", 2900 },
		{ "smg_vf5c", "VF5C submachine gun", "edda1bf8", 2200 },
		{ "smg_dw9", "DW-9 submachine gun", "42a2194a", 2500 },
		{ "smg_dsg", "DSG submachine gun", "3b209582", 2800 },
		{ "smg_vatra", "Vatra submachine gun", "5ea6e528", 3100 },
		{ "smg_pd90", "PD-90 submachine gun", "78f78bad", 2600 },
	},
	rifles = {
		label = "Assault rifle", ammo = "rifle",
		{ "rifle_kz59", "KZ-59 assault rifle", "5dd5e66d", 3900 },
		{ "rifle_hind", "Hind assault rifle", "01b42dd9", 3100 },
		{ "rifle_556", "556 assault rifle", "298d4e30", 3200 },
		{ "rifle_heathen", "Heathen assault rifle", "1cdd313e", 3600 },
		{ "rifle_fra", "FRA assault rifle", "d20c3144", 4300 },
		{ "rifle_vfg1", "VF-G1 assault rifle", "b371b958", 3700 },
	},
	tactical = {
		label = "Tactical rifle", ammo = "tactical",
		{ "rifle_w22", "W-22 tactical rifle", "5694b416", 2400, "smallgame" },
		{ "rifle_w14", "W-14 tactical rifle", "77080f3e", 4100 },
		{ "rifle_mediator", "Mediator tactical rifle", "e685e32f", 3300 },
		{ "rifle_m306", "M306 tactical rifle", "acbf3e81", 4500 },
		{ "rifle_m306tmr", "M306 TMR tactical rifle", "cf339c0d", 4900 },
	},
	shotguns = {
		label = "Shotgun", ammo = "shotgun",
		{ "shotgun_moreland", "Moreland 850 shotgun", "f238661c", 3300 },
		{ "shotgun_gorse", "Gorse 425 shotgun", "73c0e6bd", 2500 },
		{ "shotgun_longshot", "Longshot shotgun", "6ee185ac", 3200 },
		{ "shotgun_shortstraw", "Shortstraw shotgun", "dd26fa33", 2100 },
		{ "shotgun_drifter", "Drifter shotgun", "3a7f4de1", 3000 },
		{ "shotgun_hobo", "Hobo shotgun", "f6a49c8c", 1900 },
		{ "shotgun_az1200", "AZ1200 shotgun", "2e40179c", 3600 },
		{ "shotgun_verro", "Verro shotgun", "218cbd7d", 3000 },
		{ "shotgun_super400", "Super400 shotgun", "a4c51aae", 3700 },
		{ "shotgun_comshot", "Comshot 12 shotgun", "8a47693c", 4600 },
		{ "shotgun_kvga12", "KVGA-12 shotgun", "62315124", 4200 },
	},
	snipers = {
		label = "Sniper rifle", ammo = "sniper",
		{ "rifle", "Laird 350 sniper rifle", "13a8dc79", 3800 },
		{ "sniper_sm69", "SM-69 sniper rifle", "3db03763", 5200 },
		{ "sniper_sms01", "SMS-01 sniper rifle", "c4e9d4ed", 5600 },
		{ "sniper_ffsr", "FF-SR sniper rifle", "2f824957", 6100 },
		{ "sniper_ff50", "FF-50 sniper rifle", "f6f083a9", 12500 },
	},
	heavy = {
		label = "Machine gun", ammo = "mg",
		{ "machinegun_m350", "M350 machine gun", "d1882243", 7800 },
		{ "machinegun_lmg6", "LMG 6 machine gun", "f2fb85f4", 10500 },
	},
	launchers = {
		label = "Launcher",
		{ "launcher_boomer", "Boomer launcher", "9a605b86", 3400, "launcher" },
		{ "launcher_glr40", "GLR40 launcher", "7115d13a", 5300, "launcher" },
		{ "launcher_hat", "H-AT launcher", "1fef3cbd", 7000, "rocket" },
		{ "speargun_bullhead", "Bullhead speargun", "9c7767fe", 2600, "spear" },
	},
	other = {
		label = "Stun gun", small = true,
		{ "stungun_shocker", "Shocker stun gun", "f591e1d5", 400 },
	},
}

-- The rounds: one item is one round. Used from the pockets they go into the gun in the hand, as many as it takes. The game counts them
-- by kind: all pistols share theirs.
Config.ammo = {
	pistol = { item = "ammo_pistol", label = "Pistol rounds", weight = 12 },
	revolver = { item = "ammo_revolver", label = "Revolver rounds", weight = 16 },
	smg = { item = "ammo_smg", label = "SMG rounds", weight = 12 },
	rifle = { item = "ammo_rifle", label = "Assault rifle rounds", weight = 16 },
	tactical = { item = "ammo_tactical", label = "Tactical rifle rounds", weight = 24 },
	smallgame = { item = "ammo_smallgame", label = "Small game rounds", weight = 4 },
	shotgun = { item = "ammo_shotgun", label = "Shotgun shells", weight = 45 },
	sniper = { item = "ammo_sniper", label = "Sniper rifle rounds", weight = 40 },
	mg = { item = "ammo_mg", label = "Machine gun rounds", weight = 26 },
	launcher = { item = "ammo_launcher", label = "Launcher grenades", weight = 230 },
	rocket = { item = "ammo_rocket", label = "Rockets", weight = 2200 },
	spear = { item = "ammo_spear", label = "Spears", weight = 150 },
}

-- The two lists above as items and weapons. Below here is nothing to change.
for _, kind in Config.guns do
	for _, gun in kind do
		if type(gun) == "table" then
			local item, label, hash, weight = gun[1], gun[2], gun[3], gun[4]
			local w = Config.weaponHashes[item]
			if not w then
				w = { hash = hash, lethal = true, untested = true }
				Config.weaponHashes[item] = w
			end
			w.ammo, w.small = gun[5] or kind.ammo, kind.small
			Config.items[item] = { label = label, weight = weight, description = kind.label, stack = false, use = { weapon = item, keep = true } }
		end
	end
end
for kind, rounds in Config.ammo do
	Config.items[rounds.item] = { label = rounds.label, weight = rounds.weight, use = { ammo = kind } }
end
