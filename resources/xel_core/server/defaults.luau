-- The settings as they ship. An owner's config.luau is kept when XEL is updated, so it
-- may lack what came since: whatever is missing there is taken from here.
-- `node tools/defaults.mjs` writes this file from config/config.luau.

local Defaults = {
	locale = "en",
	currency = "$",
	debug = false,
	theme = {
	},
	hud = "auto",
	hudShift = 0,
	start = {
		money = { cash = 500, bank = 2500, dirty = 0 },
		items = { { name = "water", count = 2 }, { name = "bread", count = 2 }, { name = "phone", count = 1 }, { name = "idcard", count = 1 } },
		job = { name = "unemployed", grade = 0 },
	},
	characters = {
		slots = 3,
		canDelete = true,
		uniqueNames = true,
		isolate = true,
		minAge = 18,
		maxAge = 90,
		spawn = nil,
		scene = {
			lastPlace = true,
			at = { x = -1502.90, y = 166.93, z = 17.51 },
			heading = 123.2,
			camera = { distance = 4, height = -0.5, side = 0.7, fov = 40 },
		},
		skyCamera = true,
		logoutSeconds = 0,
		logoutBar = true,
		fightSeconds = 60,
		switchSeconds = 0,
	},
	money = {
		max = 1000000000000,
		keepDays = 60,
		giveDistance = 5,
	},
	paycheck = {
		minutes = 15,
		account = "bank",
		fromSociety = false,
	},
	inventory = {
		slots = 30,
		maxWeight = 30000,
	},
	needs = {
		enabled = true,
		hungerMinutes = 100,
		thirstMinutes = 70,
		deadly = false,
	},
	death = {
		enabled = true,
		seconds = 180,
		fee = 250,
		payFrom = { "cash", "bank" },
		loseItems = false,
		rejoinDead = true,
	},
	vehicles = {
		plate = "AAA 000",
		onLeave = "garage",
		impoundFee = 500,
	},
	weapons = {
		enforce = true,
		blockUnknown = false,
	},
	keys = { inventory = "i", interact = "e", hud = "u", cancel = "x", hospital = "e", respawn = "g" },
	pad = { inventory = "rb+down", interact = "right", hospital = "left", respawn = "right" },
	blips = { enabled = true, max = 12, style = "icon" },
	markers = { enabled = true, distance = 25, kind = "cylinder", colour = "blue", scale = 0.5 },
	saveSeconds = 60,
}

local function fill(into, from)
	for key, value in from do
		if into[key] == nil then
			into[key] = value
		elseif type(value) == "table" and type(into[key]) == "table" and #value == 0 then
			fill(into[key], value)
		end
	end
end

fill(Config, Defaults)
