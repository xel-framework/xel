-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
Config = {}

-- The object each item is on the ground, by the name of the item: its model's number, 16 hex digits. Items that aren't
-- here are in a box, and so is a pile of different things. The numbers are the game's own for the names in Kerosene's list
-- of objects (github.com/ACDevkit/Kerosene, MIT licence); the first six are those xel_core puts in a hand.
Config.models = {
	bread = 'c91b46cee1fe87a7', -- a bun
	sandwich = '480e29e97a70e849',
	burger = 'b1878daf5ddee55a',
	water = 'cd3cde49d1a9d19c', -- a small bottle
	cola = 'ff69f88bfce45d50', -- a can
	coffee = '47b99392bac2290f',
	orange = 'a8d6fddbece70c9f',
	phone = '63dcbe3a4dd2be9c', -- as in the hand (xel_phone)
	phone_pro = 'a2690c9f7f092251',
	phone_classic = '63dcbe3a4dd2be9c',
	phone_edge = 'e9ff829ea8026027',
	phone_slim = '327045f4eaa2af0a',
	phone_blue = '27ff07a669b198f4',
	idcard = 'baaa505d66034fd3', -- a wallet
	lighter = '3e4ed5ea980f14e1',
	radio = '811a343152ca7caf',
	lockpick = 'bf962190a070f745', -- a screwdriver
	rope = '6df4fcdbfa3ccdf8',
	duffelbag = 'cc8b2ec5037e818d',
	bandage = '0298ae816e747562', -- a small first aid kit
	medkit = 'dd14e556aeeea79f',
	defib = '652770ec2dc070ce',
	repairkit = '8dfaab9cee48f691', -- a toolbox
	handcuffs = '5c0492435044971c',
	evidencebag = 'c4214c473f25539a',
	scrap = '413a01416e977d27', -- a wheel rim
	weed = 'b044a4e8456d5a52',
	coke = 'a1360bd78b054a34',
	goldwatch = '5f99f9e7ed86c391',
	pistol = '1253c31c1605636a', -- in its case
	rifle = '901409d8ee363c81', -- in its case
	bat = '1b2f3b04d7780028',
	sledgehammer = '9c4d0af149809a5d',
	knife = '873f824a6d88773b',
	crowbar = '3277b214739c9f68',
	molotov = 'fa6fa270da4acc03', -- a bottle
	flashlight = '2c855c24aeb18e09',
	jerrycan = '551b82612392c67e',
	flyer = '6677c01e5ed50e0c',
}

-- The colour of those whose model has several: a whole number, 0 to 31, the platform's `tint` of an object. An item with a
-- `tint` in its data has that one instead. Without either, or on a platform that knows no tint, each game picks one.
Config.tints = { phone = 6, phone_pro = 9, phone_classic = 6, phone_edge = 0, phone_slim = 0, phone_blue = 0 } -- as in the hand (Config.looks of xel_phone)

-- Names that begin like this, where there is no line of their own above: the guns, in a case.
Config.like = {
	{ 'pistol_', 'pistol' }, { 'revolver_', 'pistol' }, { 'stungun_', 'pistol' }, { 'smg_', 'rifle' }, { 'rifle_', 'rifle' }, { 'shotgun_', 'rifle' },
	{ 'sniper_', 'rifle' }, { 'machinegun_', 'rifle' }, { 'launcher_', 'rifle' }, { 'speargun_', 'rifle' },
}

-- The boxes. More than one, because two of the same can't stand right beside each other.
Config.boxes = { '12e9374fbe172f78', '4c04e5ce026355be', 'a96a198da252988f' }

-- Where someone stands is measured at their waist: the ground is this much lower, in metres.
Config.down = 0.92
-- Objects the game measures from above their bottom: how much higher they are put, in metres, by their model.
-- Below 0 for what lies flat and frozen (Config.tip): the others are put 8 cm up, and fall.
Config.lift = {
	['cc8b2ec5037e818d'] = 0.07, -- the duffel bag
	['27ff07a669b198f4'] = -0.075, ['63dcbe3a4dd2be9c'] = -0.075, ['e9ff829ea8026027'] = -0.075, ['a2690c9f7f092251'] = -0.075, ['327045f4eaa2af0a'] = -0.075, -- the phones
}
-- Made standing up: tipped over, by so many degrees, to lie on the ground. Nothing moves these: they would roll or slide
-- away from where they can be picked up.
Config.tip = {
	['1b2f3b04d7780028'] = 90, -- the bat
	-- The phones, on their screen: the back is what has the colour. -90: on their back.
	['27ff07a669b198f4'] = 90, ['63dcbe3a4dd2be9c'] = 90, ['e9ff829ea8026027'] = 90, ['a2690c9f7f092251'] = 90, ['327045f4eaa2af0a'] = 90,
}
Config.frozen = false -- true: nothing moves it. false: it falls to the ground, and can be kicked
Config.solid = true -- false: people and cars go through it
Config.distance = 60 -- metres from which it is seen
