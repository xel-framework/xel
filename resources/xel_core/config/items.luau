-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Items. weight in grams. stack = false: one per slot (for things with their own
-- history). use: what the core does when a player uses it:
--   hunger / thirst: added to the need      health = true: full health
--   weapon: puts that weapon in hand (a name from config/weapons.luau)
--   ammo: goes into the gun in the hand (a name from config/guns.luau)
--   anim: the gesture meanwhile (a name from config/anims.luau)
--   keep = true: not used up
-- holds = { slots, maxWeight }: a bag. What is in it has its own room, opens beside the pockets, and goes where the bag
-- goes. One for each person, and none inside another.
-- image = "file.png": a picture of your own, a PNG or WebP file you put in resources/xel_images/images.
-- For anything else, XEL.registerUsableItem("name", function(player, item) ... end).
-- Another resource can add items with XEL.registerItem(name, {...}) in the same shape.

Config.items = {
	-- Food and drink
	bread = { label = "Bread", weight = 250, description = "A soft roll.", use = { hunger = 20 } },
	sandwich = { label = "Cuban sandwich", weight = 350, description = "Ham, cheese, pickles, pressed flat.", use = { anim = "sandwich", hunger = 40 } },
	burger = { label = "Burger", weight = 350, description = "Still warm.", use = { anim = "burger", hunger = 45 } },
	orange = { label = "Orange", weight = 180, description = "Local.", use = { hunger = 8, thirst = 10 } },
	water = { label = "Water", weight = 500, description = "Half a litre.", use = { thirst = 35 } },
	cola = { label = "Cola", weight = 350, description = "Cold can.", use = { anim = "can", thirst = 25 } },
	soda = { label = "Soda cup", weight = 450, description = "More ice than soda.", use = { anim = "can", thirst = 30 } },
	energydrink = { label = "Energy drink", weight = 350, description = "Tastes like a battery.", use = { anim = "can", thirst = 20 } },
	beer = { label = "Beer", weight = 400, description = "For grown-ups.", use = { anim = "can", thirst = 10 } },
	apple = { label = "Apple", weight = 180, description = "Red and crisp.", use = { hunger = 10, thirst = 5 } },
	proteinbar = { label = "Protein bar", weight = 60, description = "Chewy.", use = { hunger = 20 } },
	chocolate = { label = "Chocolate bar", weight = 50, description = "Melts fast here.", use = { hunger = 15 } },
	chips = { label = "Chips", weight = 80, description = "Half of it is air.", use = { hunger = 15 } },
	donut = { label = "Donut", weight = 90, description = "With icing.", use = { hunger = 15 } },
	empanada = { label = "Empanada", weight = 150, description = "Filled with meat.", use = { hunger = 25 } },
	hotdog = { label = "Hot dog", weight = 250, description = "With mustard.", use = { anim = "sandwich", hunger = 35 } },
	coffee = { label = "Coffee", weight = 250, description = "Short and strong.", use = { anim = "coffee", thirst = 15 } },

	-- Everyday
	phone = { label = "Phone", weight = 190, description = "Cracked in one corner.", stack = false },
	-- Phones that look different in the hand: a phone resource can make the one carried the one
	-- that comes out (the platform's phone.model). Each works as a phone like the plain one. The name is the shape:
	-- the colour is the `tint` in an item's data (xel_phone).
	phone_pro = { label = "Pro Phone", weight = 200, description = "For those who want the best.", stack = false },
	phone_classic = { label = "Classic Phone", weight = 180, description = "With a home button.", stack = false },
	phone_edge = { label = "Edge Phone", weight = 190, description = "All screen, a camera hole in the glass.", stack = false },
	phone_slim = { label = "Slim Phone", weight = 170, description = "Long and thin.", stack = false },
	phone_blue = { label = "Large Phone", weight = 190, description = "A big screen.", stack = false },
	idcard = { label = "ID card", weight = 10, description = "State identification.", stack = false },
	lighter = { label = "Lighter", weight = 20 },
	radio = { label = "Radio", weight = 400, description = "Short range.", stack = false },
	lockpick = { label = "Lockpick", weight = 60 },
	rope = { label = "Rope", weight = 900 },
	duffelbag = { label = "Duffel bag", weight = 900, description = "Room for a lot more. Others can take it.", holds = { slots = 24, maxWeight = 30000 } },

	-- Care
	bandage = { label = "Bandage", weight = 80, description = "For someone trained to use it." },
	medkit = { label = "First aid kit", weight = 900, description = "Full health.", use = { health = true } },
	defib = { label = "Defibrillator", weight = 2500, description = "For paramedics.", stack = false },

	-- Work
	repairkit = { label = "Repair kit", weight = 2500 },
	handcuffs = { label = "Handcuffs", weight = 300 },
	evidencebag = { label = "Evidence bag", weight = 20 },
	fish = { label = "Fish", weight = 800 },
	scrap = { label = "Scrap metal", weight = 1000 },

	-- Trouble
	weed = { label = "Weed", weight = 5 },
	coke = { label = "Coke", weight = 5 },
	goldwatch = { label = "Gold watch", weight = 150 },
	earrings = { label = "Earrings", weight = 10 },
	goldchain = { label = "Gold chain", weight = 60 },
	diamondring = { label = "Diamond ring", weight = 10 },

	-- Weapons and tools in hand. One per slot, each with a serial number. The guns and their rounds are in guns.luau.
	bat = { label = "Baseball bat", weight = 900, stack = false, use = { weapon = "bat", keep = true } },
	golfclub = { label = "Golf club", weight = 450, stack = false, use = { weapon = "golf-club", keep = true } },
	sledgehammer = { label = "Sledgehammer", weight = 4500, stack = false, use = { weapon = "sledgehammer", keep = true } },
	machete = { label = "Machete", weight = 700, stack = false, use = { weapon = "machete", keep = true } },
	knife = { label = "Hunting knife", weight = 300, stack = false, use = { weapon = "hunting-knife", keep = true } },
	crowbar = { label = "Crowbar", weight = 1800, stack = false, use = { weapon = "crowbar", keep = true } },
	molotov = { label = "Molotov", weight = 700, use = { weapon = "molotov" } },
	stickybomb = { label = "Sticky bomb", weight = 900, use = { weapon = "sticky-bomb" } },
	grenade = { label = "Frag grenade", weight = 400, use = { weapon = "frag-grenade" } },
	flashbang = { label = "Flash grenade", weight = 300, use = { weapon = "flash-grenade" } },
	flashlight = { label = "Flashlight", weight = 350, stack = false, use = { weapon = "flashlight", keep = true } },
	binoculars = { label = "Binoculars", weight = 600, stack = false, use = { weapon = "binoculars", keep = true } },
	fishingrod = { label = "Fishing rod", weight = 800, stack = false, use = { weapon = "fishing-rod", keep = true } },
}
