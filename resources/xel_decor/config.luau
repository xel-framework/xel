-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Settings of xel_decor. `restart xel_decor` after a change. A new file goes in the lists of resource.toml too.

Config = {
	locale = nil, -- nil: the language of xel_core. Or one of the languages of the labels below: "en", "fr"

	-- Map icons made from your own pictures: /place, a place, "Map icon", "Pick it from the pictures", "Your own pictures".
	-- The name (small letters, digits, _ and -) is what a place keeps: don't change it afterwards.
	-- file: a PNG with a transparent background, 256 pixels a side and 300 KiB at most. The game takes only its shape:
	--   what isn't transparent is drawn in one colour. A picture without transparency is a plain square.
	-- colour: grey, green, pink, purple, teal or yellow, where the place has none of its own. Blue is a square on the big
	--   map, and white and red only show there once zoomed in.
	-- The game has room for 10 pictures from all resources together, and for 8 from one. Only those in use take any.
	icons = {
		paw = { file = "icons/paw.png", colour = "yellow", label = { en = "Paw", fr = "Patte" } },
		music = { file = "icons/music.png", colour = "purple", label = { en = "Music", fr = "Musique" } },
	},

	-- What can stand around a place: /place, a place, "Decor". The objects of a map file, put down around it as they are in
	-- the file around `at`. They move and turn with the place, and go with it.
	-- at: the point of the file that is the place's, and the way the place faces there (`heading`, 0 is north). Left out, it is
	--   `bench` below. For a map file made in the city, stand on that point and take what /coords says.
	decors = {
		counter = { map = "maps/counter.map.json", label = { en = "Shop counter", fr = "Comptoir de magasin" } },
		stall = { map = "maps/stall.map.json", label = { en = "Market stall", fr = "Étal de marché" } },
		desk = { map = "maps/desk.map.json", label = { en = "Office desk", fr = "Bureau" } },
		workshop = { map = "maps/workshop.map.json", label = { en = "Workshop", fr = "Atelier" } },
	},
	-- The game also puts the objects of a map file where the file says. Ours say a spot far out at sea, where nobody goes. The
	-- floor there is at 100; a place is where an admin stood, at their waist, 0.95 above the floor.
	bench = { x = 90000, y = 90000, z = 100.95, heading = 0 },

	most = 400, -- objects at once on the whole server, for every place together. The platform stops at 512
}
