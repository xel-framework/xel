-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Settings of your server. Restart xel_core (`restart xel_core`) after a change.
-- Everything here stays on the server; players only receive what they need.

Config = {
	locale = "en", -- a file in locales/: "en", "fr"
	currency = "$",
	debug = false, -- true: more lines in the console
	-- Says in the console when a newer XEL is out. It reads one file on GitHub, twice a day, and sends nothing about your
	-- server. The platform must allow it: the console says which two lines to add to server.toml. false: never asked.
	updates = true,
	banner = "colour", -- the XEL at the top of the console. "plain": without colours, for a panel that shows "[97m" around it
	-- The platform's own save, car and peds fight with XEL (save puts a new player straight in the
	-- world, without making a character), and chat with xel_chat. true: XEL stops those that run,
	-- at each start of the server (chat only when xel_chat runs). A panel that never ran
	-- preparer.cmd needs it. false: they run, and the console says so at each start.
	stockOff = true,

	-- The look of the interface. Take the two dashes off a line to change it.
	theme = {
		-- style = "game", -- "game": the game's own tiles. "glass": rounded smoked glass
		-- accent = "#ff93b2", -- the chosen thing, the main button
		-- surface = "#30142a", text = "#ffffff", -- the panels, and what is written on them
		-- glass = 0.72, -- how solid the panels are, from 0 to 1
		-- radius = 26, -- round corners, with the style "glass"
		-- name = "My server", logo = "logo.png", -- shown when choosing a character
		-- displayFont = "fonts/mine.woff2", -- the numbers of the money
		-- A file you add goes in ui/ and in `files` of resource.toml.
	},

	-- The HUD carries on the game's own: money and job under its stars, hunger and
	-- thirst under its bars. "auto": each shows when it changes or runs low, and all of
	-- them while the key below is held. "always": all the time. "off": never.
	hud = "auto",
	hudWithGame = true, -- with "auto": all of it also comes and goes with the game's own HUD, on the game's key for that
	hudShift = 0, -- moves the money down, in pixels of a 1080-line screen, if the game's own gets in the way

	-- Players may arrange their own screen with /ui, or the gear of their pockets: where the inventory and the parts of
	-- the HUD stand, how large they are, their colours. What is set in this file is where they begin. false: they can't.
	ui = { customize = true },

	-- What is shown at the wheel: speed, fuel (with xel_fuel), lights, and what is wrong. Part of the HUD:
	-- with hud = "off" there is none.
	speedometer = {
		enabled = true,
		style = "dial", -- "dial": round, with the fuel at its foot. "bars": the number over straight bars
		side = "map", -- "map": beside the mini-map. "right": above the button prompts
		unit = "kmh", -- "kmh" or "mph". Boats and aircraft show knots
		passengers = true, -- false: only the driver sees it
		full = { car = 260, boat = 120, air = 500, pedal = 60 }, -- km/h at which the band is full, by kind of vehicle
	},

	-- What a new character starts with.
	start = {
		money = { cash = 500, bank = 2500, dirty = 0 },
		items = { { name = "water", count = 2 }, { name = "bread", count = 2 }, { name = "phone", count = 1 }, { name = "idcard", count = 1 } },
		job = { name = "unemployed", grade = 0 },
	},

	characters = {
		slots = 3, -- characters per player
		canDelete = true, -- players may delete their own (kept in the database, hidden)
		uniqueNames = true, -- no two characters with the same first and last name
		isolate = true, -- nobody sees a player who is still choosing
		minAge = 18,
		maxAge = 90,
		-- Where characters without a saved position start: {x=, y=, z=}. nil leaves
		-- them where the game puts them. `/setspawn` in game sets it for you.
		spawn = nil,
		-- Where someone stands while choosing, and the still camera on them. `/startspot`
		-- in game sets the place and the way they face. false: where they are, with the
		-- game's own camera. camera: metres in front of them, up (below: negative), to the
		-- side (they stand right of the middle when it is positive), and the field of view.
		-- lastPlace: at the last place of the character in front (the first of the list, or the one
		-- just left with /logout), and `at` only for a new player. false: always at `at`.
		scene = {
			lastPlace = true,
			at = { x = -1502.90, y = 166.93, z = 17.51 },
			heading = 123.2,
			camera = { distance = 4, height = -0.5, side = 0.7, fov = 40 },
		},
		skyCamera = true, -- a character who is somewhere else: there through the clouds, with the game's own camera (false: a black screen)
		logoutSeconds = 0, -- /logout takes this long, standing still (0: at once)
		logoutBar = true, -- shows that time as a bar
		fightSeconds = 60, -- no /logout for this long after a hit given or taken
		switchSeconds = 0, -- after /logout, this long before a character can be played again
	},

	money = {
		max = 1000000000000, -- most an account may hold
		keepDays = 60, -- days the list of money movements is kept (0: for ever)
		giveDistance = 5, -- metres, for handing over cash or items
		-- true: the game's own shops and pumps use the character's cash (platform build 198 and later,
		-- with its `wallet` resource). What the game gives by itself is never added.
		game = true,
	},

	paycheck = {
		minutes = 15, -- 0: no salaries
		account = "bank",
		fromSociety = false, -- true: a job with a shared account pays from it, while it can
	},

	inventory = {
		slots = 6, -- the pockets are for little: the bag is where things go
		maxWeight = 5000, -- grams
		-- What they have on them has its own places, outside the pockets, and weighs nothing there: how many things to wear
		-- (hats, glasses, masks, folded clothes, the bag), and how many weapons (with `weapons.wheel`). false: in the pockets.
		apart = { wear = 24, weapons = 14 },
		-- Where it stands on the screen. "stacked": on the right, a stash or a trunk over the pockets. "belt": along
		-- the bottom, wide and low. "sides": the pockets on the left, the other on the right.
		layout = "stacked",
		-- With mouse and keyboard they can walk about while it is open. false: they stand still.
		walk = true,
		-- While it is open on foot, the mouse doesn't turn the view. false: it may.
		stillView = true,
		-- Things dropped on the ground, for anyone to pick up. Not saved: gone after `minutes`, or a restart.
		-- perPlayer: piles one character may have lying around.
		drop = { enabled = true, minutes = 15, perPlayer = 8 },
	},

	needs = {
		enabled = true,
		hungerMinutes = 100, -- minutes from full to empty
		thirstMinutes = 70,
		-- At zero, hunger or thirst hurts: `hurt` percent of their health each minute, down to `least` percent and never
		-- below it. least = 0: until they collapse. deadly = false: it only warns them.
		deadly = true,
		hurt = 5,
		least = 0,
		remind = 10, -- minutes between two reminders at zero. 0: they are told once
		-- The game's own food and drink (from its stores and machines) count too, on a platform build that tells of it
		-- (`item_consumed`, after build 198). It says the kind, not the thing: each portion gives this. most: portions
		-- that count in 10 minutes, as only the player's game says so. game = false: only what is in the pockets counts.
		game = {
			food = { hunger = 15 },
			drink = { thirst = 20 },
			alcohol = { thirst = 5 },
			most = 10,
			-- Where the platform doesn't tell of it: what costs `upTo` dollars or less in a shop of the game's counts when it is
			-- paid, whatever it was (needs money.game). bought = false: it doesn't.
			bought = { upTo = 12, hunger = 15, thirst = 10 },
		},
	},

	death = {
		enabled = true, -- false: the game's own respawn
		seconds = 180, -- before they may respawn on their own
		fee = 500, -- taken from the bank when they do (never below zero)
		account = "bank",
		loseItems = false, -- true: pockets are emptied on respawn
		rejoinDead = true, -- leaving while down doesn't save you
		carry = true, -- anyone may pick up whoever is down and carry them, with the game's own key. false: nobody
	},

	vehicles = {
		plate = "AAA 000", -- A: a letter, 0: a digit
		-- Where a vehicle goes when whoever took it out leaves the server. "street": it stays where it is, with its doors locked,
		-- through restarts of the server too, and its owner finds it on their map. On a platform without `world_car`, and in a place
		-- of its own such as an apartment, it goes to its garage. "garage", or "impound".
		onLeave = "street",
		-- `max`: how many each person may leave there; one more, and the oldest goes back to its garage. `hours`: nobody has sat in
		-- it for that long, it goes to the impound (nil: never).
		street = { max = 1, hours = 48 },
		impoundFee = 500,
	},

	weapons = {
		-- The server cancels the damage of a weapon that isn't in the attacker's
		-- pockets: the game itself gives weapons away.
		enforce = true,
		blockUnknown = false, -- also cancel weapons this server has no item for
		-- true: every weapon in the pockets is in the game's weapon wheel, and none that isn't (a small one may still be seen
		-- there, and can't be held: see config/weapons.luau): the long ones are seen on the back. An older platform can add one only by putting it in the hand for a moment:
		-- players see each one as they join. false: only the one that was used is there: one weapon out
		-- at a time, and using another puts it back in the pockets.
		wheel = true,
		-- How many guns somebody has in the pockets, as in the game: pistols, revolvers and the stun gun, then all the others.
		-- More go in a bag, a trunk or a stash. The game's gun shops then offer no more of that kind. A number left out: no limit for those. false: no limit at all.
		most = { handguns = 2, longGuns = 2, thrown = 10 },
		-- true: a weapon in the hand that no item in the pockets backs (one picked up in the world, taken from someone the
		-- player fought, handed by the game or by the platform's /weapon) is taken off at once, out of the wheel too where the
		-- game lets it. keep: hashes (as `player(id).weapon` says them) of things the game holds like a weapon, never taken off.
		strip = true,
		keep = {},
		-- true: a thing the game holds like a weapon that this server has no item for (a bottle picked up in a bar) stays in the
		-- hand, to swing or throw. It could be a gun too: with this on, bullets of one without an item never hurt anyone.
		loose = false,
		-- The game's own interactions switched off in each player's game, on a platform build that can (`interaction.block`,
		-- after build 196): picking up what lies in the world, and a weapon handed over. {} for none.
		gameActions = { "pickup", "hand_over_weapon" },
		-- Rounds of the game's own: walking over somebody it killed, or over what lies on the ground, fills the guns one carries.
		-- false: they are taken out again at once, and only what comes from this server counts: its items, and what is paid at a
		-- counter of the game's gun shops (with `money.game`). true: the game's rounds stay in the gun.
		groundRounds = false,
		-- Minutes a thrown melee weapon's item waits for whoever picks the game's one up, then lies there as an XEL pile.
		thrownMinutes = 10,
		-- A weapon of the game picked up in the world (lying in the map, dropped by someone the game moves). "xel": taken off,
		-- only weapons that are items count (but a weapon a player threw comes back with its item). "melee": a bat, a crowbar
		-- and the like become an item in the pockets. "all": guns too. worldPickupMax: at most so many a character in 10 minutes.
		worldPickup = "xel",
		-- With `money.game`: a gun paid at a counter of the game's gun shops becomes the item, for whoever has the licence
		-- xel_shops asks for it. The game asks xel_shops' price, on builds of the platform that can set it (after 198), else its
		-- own. The number: the least of xel_shops' price the game must have taken (0.2: a fifth). Below it, or
		-- where it can't be had, the gun is taken off and the staff's log says what was paid. false: always so.
		counter = 0.2,
		worldPickupMax = 5,
	},

	-- One choice for all of it.
	-- "native": the game's own way, on builds of the platform that have it (after build 198). Its button in the world ("F  Garage")
	-- and on the player in front of them ("F  Interact"), its list of choices for the menus whose script asks for it
	-- (`game = true`), its targeting for things (Left Alt). No menu on F5 and F6 then. On an older build: targeting and those two menus.
	-- For a server whose platform has its own button on players turned off (gestures = false in server.toml): else there are two.
	-- "menus": XEL's own menus and prompts for everything, with F5 and F6 (`keys` below), and nothing of the game's.
	interaction = "native",
	-- With "native", on a platform build that can (`target.with_aim`): the right button of the mouse with empty hands does what the
	-- targeting key does, on the server's people (`npc.create`) that have an action. false: the key only.
	aimToAct = true,
	-- With "native", on a platform build that says whom the player aims at (`peds.focus`), and with `block_lockon = false` in
	-- server.toml: aim at a passer-by with empty hands, and the game's own buttons are there (greet, taunt). Never on a player. false:
	-- nowhere.
	passersBy = true,

	-- The game's own buttons nobody sees, on a platform build that can hide them (`interaction.hide_prompts`); elsewhere they
	-- stay. "tactical_rifles", "assault_rifles", "hunting_rifles", "sniper_rifles": those racks of the gun shops. "gun_finishes": their
	-- cases with a gun in a finish of its own, which costs up to three times as much and comes to the pockets as the plain gun. "clothes": the
	-- garments in the clothes shops and the gun shops. "weapon_locker": the game's lockers, which know nothing of the pockets. Any other by the id of its words, 8 hex digits, or "type:" and 8 hex digits for a hint the game draws by itself. {} for none.
	hidePrompts = { "tactical_rifles", "assault_rifles", "hunting_rifles", "sniper_rifles", "gun_finishes", "clothes", "weapon_locker" },

	-- actions: the actions menu, what anyone can do (take a bag, the plant here...). jobmenu: the actions of one's
	-- job (cuff, treat, bill...), for those whose job has some. "" for none. The same key for both: one menu with all.
	keys = { inventory = "i", interact = "e", hud = "u", cancel = "x", actions = "f5", jobmenu = "f6" },
	-- The same on a controller, or "" for none: a, b, x, y, up, down, left, right, lb, rb,
	-- lb+left, lb+right, rb+up, rb+down. The game keeps its own use of the button too.
	-- The two menus have none unless given one, such as actions = "lb+right", jobmenu = "lb+left".
	pad = { inventory = "rb+down", interact = "right" },

	-- Places marked on the map, the nearest first: `max` of them. The blips staff make in /admin all go in first,
	-- then these, 400 in all on a platform whose `map.blips` has `tint`. Another takes 100 from each resource, or
	-- `map_marks_per_resource` in server.toml, and the farthest are cut. 12 also have a row in the list beside the
	-- map (`listed`), the nearest of each kind first. style: "icon", the game's own icon for each kind of place
	-- (a plain point on platform build 192); "dot", always a plain point; or "race", the race flag with a ring on the ground.
	-- game: false takes all the game's own icons off the map, its shops, gangs and strangers, so that no shop is there twice.
	-- It is for a server without empty_world, which hides them already; it needs a platform that has `map.hide_game_icons`.
	blips = { enabled = true, max = 400, style = "icon", listed = true, game = true },

	-- A mark on the ground at places within `distance` metres (75 at most), and none where
	-- someone stands. After platform build 192. kind: "cylinder", "chevron" or "pink_cylinder".
	markers = { enabled = true, distance = 25, kind = "cylinder", colour = "blue", scale = 0.3 },

	-- Who stands at a place set in /place to "someone" without a model: one of these, by the place's number, so
	-- the same one for everyone and after a restart. Names of config/peds.luau, or hashes.
	people = {
		"s_m_x_aa_shopkeeperbodega_00", "s_f_x_aa_shopkeeperbodega_00", "s_m_x_aa_shopkeepercarsales_00",
		"s_f_x_aa_shopkeepercarsales_00", "s_f_x_aa_shopkeeperclothingmid_00", "s_m_x_aa_gasstation_00",
		"s_f_x_aa_gasstation_uniform_mixed_mid_00", "s_m_x_aa_carrentalstaff_00", "s_f_x_aa_carrentalstaff_00",
		"a_m_x_kl_genshopkeeper_00", "a_f_x_kl_genshopkeeper_00",
	},

	-- How fast staff fly with /noclip, in metres a second: no key, Shift, Alt. Needs a platform build after build 197;
	-- before it, its own (12, 36, 3). Higher is not always faster: it moves at most 1 m a frame.
	noclip = { normal = 12, fast = 36, slow = 3 },

	saveSeconds = 60, -- positions and needs; money and items are saved at once
}
