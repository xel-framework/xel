-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Settings of xel_phone. `restart xel_phone` after a change.

Config = {
	locale = nil, -- nil: the language of xel_core. Or a table of Config.text below: "en", "fr"

	-- The apps, in this order: the resource that answers for each, and its picture in icons.luau. One whose resource isn't
	-- there, or has no app, shows nothing. The phone takes 12 in all, those of xel_banking and xel_bills included.
	-- A server with `empty_world` keeps the phone away: it needs `block_phone = false` in its [empty_world_parts].
	apps = {
		{ resource = "xel_jobs", picture = "help" },
		{ resource = "xel_taxi", picture = "taxi" },
		{ resource = "xel_garage", picture = "cars" },
		{ resource = "xel_ads", picture = "ads" },
	},

	network = true, -- the players' network, on the phone's own feed. It reads and likes; posting has no screen yet
	demo = false, -- a feed with made-up posts, to see that screen
}

-- What players read.
Config.text = {
	en = {
		back = "‹ Back",
		more = "More »",
		nothing = "Nothing here",
		network = "Network",
		wait = "One moment...",
		route = "The route is on your map.",
		noRoute = "The map can't show the way.",
	},
	fr = {
		back = "‹ Retour",
		more = "Suite »",
		nothing = "Rien ici",
		network = "Réseau",
		wait = "Un instant...",
		route = "L'itinéraire est sur votre carte.",
		noRoute = "La carte ne peut pas montrer le chemin.",
	},
}
