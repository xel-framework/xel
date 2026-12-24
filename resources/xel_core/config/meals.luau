-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The game's own food and drink, and the item each one is in the pockets. Used from there, it comes to the hand as the
-- game's own: its keys (eat, drink, drop), its bites and its wrapper. Taken from a shelf of the game's and paid
-- (`money.game`), it goes to the pockets as that item, and comes out as the very same thing.
--
-- { item, way it is held, the game's things... }: the first thing is the one an item comes out as, when it was not taken
-- from a shelf. Ways: fruit, bar, bag, sandwich, taco, can, water, large_bottle, bottle, glass, cup, generic.
-- An item that isn't here, or a platform build without `ped.hold_item`, keeps the gesture of config/anims.luau.

Config.meals = {
	{ "apple", "fruit", "4406fed0", "6b36d3c5" },
	{ "donut", "fruit", "ea94b33a" },
	{ "empanada", "fruit", "43db61f5" },
	{ "proteinbar", "bar", "918f1678", "bf5af20f", "2beda44a", "fb46c2fd" },
	{ "chocolate", "bar", "63d38f18", "6d98a2a2", "016f1802", "306775f6" },
	{ "chips", "bag", "52e1f510", "30c97ac1", "f488ea4b", "d1af50e3", "703bda1b", "c2af49a0" },
	{ "sandwich", "sandwich", "bcc97ab7", "b34b51f9" },
	{ "burger", "sandwich", "2e68fcc6" },
	{ "hotdog", "sandwich", "58c85228" },
	{ "water", "water", "b71c4296", "69bc5388" },
	{ "cola", "can", "547dc52a", "65136655", "37e10bf1", "49bdafaa", "1a5650dc", "2c19f463", "c56e5b95", "74d97430", "3f9c09b6" },
	{ "energydrink", "can", "2a9057ee", "f1141769" },
	{ "soda", "cup", "994bd97c", "84c1307f", "ab867df1", "74e110a7", "e67473e4", "c3b52e66" },
	{ "coffee", "cup", "001c44e7", "eb2f2d22" },
	{ "beer", "bottle", "9a754a3d", "7936c965", "8e2245ef", "b71dfb36", "9b086567", "866b1ade", "82c50f74", "dbd9db1f",
		"f27b3598", "d8f22377", "d399e63c", "367de062" },
	{ "beer", "can", "c9dabb95", "868bc293", "8019df14", "d123a7b0" },
}
