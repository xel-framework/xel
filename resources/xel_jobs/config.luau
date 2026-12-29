-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Settings of xel_jobs. `restart xel_jobs` after a change.
-- The commands go by the job's `type` in xel_core/config/jobs.luau, not its name:
-- "law" for the police, "medical" for the ambulance. A second police force with
-- type = "law" has them too. `grade` is always the lowest grade allowed, from 0.

Config = {
	locale = nil, -- nil: the language of xel_core. Or a table of Config.text below: "en", "fr"
	reach = 3, -- metres between two people for anything one does to the other

	duty = {
		command = true, -- /duty from anywhere; false: only at a "duty" place
		never = { unemployed = true }, -- jobs without duty
		pause = 10, -- seconds between two changes
	},

	-- The item isn't used up; ms 0: at once, no bar. freeze: besides walking, attacks, grabbing,
	-- the game's own actions on people and things, the weapon wheel and climbing into a car are
	-- kept from someone in handcuffs (false: only what the core holds, as before). anims: the
	-- gestures of Config.gestures below (false: none).
	-- alone: someone left in handcuffs with no police on duty within `metres` for `minutes` gets out of them, so that
	-- nobody is stuck when an officer leaves the game. 0 minutes: never.
	-- game: with `anims`, the game's own stance, hands behind the back, on a platform build that has it (`ped.cuff`, after build
	-- 198); an older one plays `Config.gestures.cuffed`. false: that pose for everyone. Where the platform has `cuff`, the server
	-- puts it on, and other resources can ask it who is in handcuffs.
	cuffs = { grade = 0, item = "handcuffs", ms = 0, freeze = true, anims = true, game = true, alone = { minutes = 10, metres = 60 } },
	-- consent: someone who is neither in handcuffs, tied up nor on the ground is asked first, and may say no (false:
	-- searched without a word). pause: seconds between two such questions by one officer.
	search = { grade = 0, ms = 4000, consent = true, pause = 10 },
	fine = {
		grade = 0,
		max = 10000,
		accounts = { "bank", "cash" }, -- tried in this order
		pause = 10, -- seconds between two fines by the same officer
	},

	-- What /licence can give and take. Scripts read it as
	-- player:getMeta("licences").weapon. Names for players are in Config.text.
	licences = {
		weapon = { grade = 2 },
		driver = { grade = 1 },
		bike = { grade = 1 },
		truck = { grade = 1 },
	},

	-- What an "armoury" place hands out, for free, to people on duty. The place names
	-- one in its data (stock = "police"); without that it is the one of the player's
	-- job. max: how many one person may carry. count: how many come at a time.
	-- limit: in `hours` hours, one character gets at most `times` times the `max` of each thing (a line's own `limit`: that
	-- many instead). Without a limit, one could take, put away and take again for ever. limit = false: no limit. Left
	-- out: 12 hours and 3 times for a job of type "law", no limit for the others.
	-- group: a name of Config.text.armouryGroups. A list of more than 12 things asks for that first, as the game's own takes 12.
	armouries = {
		police = {
			job = "police",
			limit = { hours = 12, times = 3 },
			items = {
				{ name = "handcuffs", grade = 0, max = 2, group = "gear" },
				{ name = "radio", grade = 0, max = 1, group = "gear" },
				{ name = "flashlight", grade = 0, max = 1, group = "gear" },
				{ name = "evidencebag", grade = 0, max = 20, count = 5, group = "gear" },
				{ name = "bandage", grade = 0, max = 5, group = "gear" },
				{ name = "bulletproof_vest", grade = 0, max = 1, group = "gear" }, -- of xel_character: not shown without it
				{ name = "stungun_shocker", grade = 0, max = 1, group = "weapons" }, -- what the platform can't put in a hand yet isn't shown
				{ name = "pistol", grade = 1, max = 1, group = "weapons" },
				{ name = "ammo_pistol", grade = 1, max = 120, count = 30, group = "rounds" },
				{ name = "flashbang", grade = 2, max = 2, group = "weapons" },
				{ name = "shotgun_moreland", grade = 2, max = 1, group = "weapons" },
				{ name = "ammo_shotgun", grade = 2, max = 40, count = 10, group = "rounds" },
				{ name = "rifle_556", grade = 3, max = 1, group = "weapons" },
				{ name = "ammo_rifle", grade = 3, max = 180, count = 60, group = "rounds" },
				{ name = "rifle", grade = 3, max = 1, group = "weapons" },
				{ name = "ammo_sniper", grade = 3, max = 40, count = 10, group = "rounds" },
			},
		},
		ambulance = {
			job = "ambulance",
			items = {
				{ name = "bandage", grade = 0, max = 20, count = 5 },
				{ name = "radio", grade = 0, max = 1 },
				{ name = "medkit", grade = 0, max = 5 },
				{ name = "defib", grade = 1, max = 1 },
			},
		},
	},

	-- items: any one of them will do, the first they carry is used. keep: not used up.
	rescue = { grade = 0, ms = 8000, items = { { name = "defib", keep = true }, { name = "medkit" } } },
	treat = { grade = 0, ms = 4000, items = { { name = "bandage" }, { name = "medkit" } } },

	-- /putin and /takeout. reach: metres from the vehicle, for both people. seconds: how
	-- long the game may try to get them in or out.
	seat = { grade = 0, ms = 2500, reach = 6, seconds = 12 },

	-- /escort and the job menu's Escort: an officer leads someone in handcuffs, who follows at
	-- their side. far: metres apart at which it ends by itself (the officer ran or drove off).
	escort = { grade = 0, far = 10 },

	-- Service vehicles: at a "fleet" place, people on duty take one of their job's. It is
	-- nobody's: never in a garage, never sold, nothing to pay. `name`: one of
	-- xel_core/config/vehicles.luau. `grade`: the lowest grade that may take it. `version`:
	-- a preset of the model (a livery), as the platform's spawn_car takes it, if you know one.
	-- It goes back at the place, when they go off duty or leave, and when nobody sat in it for
	-- `alone` seconds. `most`: how many one person may have out at once.
	fleet = {
		most = 1,
		alone = 600,
		jobs = {
			police = {
				{ name = "policebuffalo", grade = 0 },
				{ name = "policestanier", grade = 0 },
				{ name = "policegranger", grade = 1 },
				{ name = "policecoquette", grade = 3 },
			},
			ambulance = {
				{ name = "ambulance", grade = 0 },
				{ name = "ambulance2", grade = 1 },
			},
		},
	},

	dispatch = {
		command = "call911", -- what one types to call for help
		call = { "law", "medical" }, -- job types that get those calls
		down = { "medical" }, -- job types told when somebody goes down; {}: nobody
		pause = 20, -- seconds between two calls by the same player
		length = 150, -- characters
		ms = 12000, -- how long the notice stays; the line in the chat stays longer
		-- Alerts other resources raise (a robbery's alarm): a zone on the map of those on duty that flashes, and a
		-- question each one answers with a key. Yes sets their GPS route there and tells the others who goes.
		alerts = {
			ask = 20, -- seconds to answer; then the next alert waiting for them. 0: no question, only the map
			queue = 5, -- alerts waiting for an answer, each officer; one more pushes out the oldest
			keys = { yes = "y", no = "n" }, -- keyboard keys, as the platform names them
			others = true, -- the others told who goes
			clear = "code4", -- what one on duty types there to end the alert for everybody; "": no such command
			clearReach = 60, -- metres from the place, at least; a wider zone is its own reach
			radius = 60, -- metres of the zone drawn around the place, unless the alert says; 0: only the place
			ring = 8, -- points that draw the zone's edge on a platform that has no areas of the map; elsewhere it is a disc
			flash = 60, -- seconds the alert flashes on the map, from when it is raised; 0: never
			blink = 0.5, -- seconds on, then as long off, while it flashes
			-- true on a platform build whose map.marks take `flash`: the game blinks the marks itself, and no list is
			-- sent twice a second. Builds without it ignore `flash`: leave false there, or nothing would blink.
			buildFlash = false,
		},
		-- Crimes the game's own people see, as in the game: not everybody calls, and stopping the one who calls stops
		-- the call. Needs a platform with the `crime` event, and in server.toml `wanted = true`, `max_wanted = 1` and
		-- `cops = false` (no officers of the game's). Without them nothing is ever reported. No released build has the
		-- event yet, so it is off: then the game gives no star at all, for a crime or for a stolen car's tracker.
		crimes = {
			on = false,
			heard = false, -- shots nobody saw too
			stars = false, -- true: the game's own wanted star stays, for a server where its officers are on too
			jobs = { "law" }, -- job types told; nobody of them on duty: nothing
			pause = 60, -- seconds between two alerts about the same player
			apart = 150, -- metres: with an alert this near under way, no second one
			radius = 80, -- metres of the zone; the place is somewhere in it
			seconds = 240, -- how long it stays on their map
			icon = "blip_wanted_star_fill", colour = "red",
		},
	},
}

-- What the bodies do, with `cuffs.anims`: dict and clip are the game's own names ({sex} becomes male or female), ms
-- how long a gesture lasts. `cuffed` is for a platform build without the game's own handcuffed stance (`cuffs.game`), and with
-- that off: it loops on whoever is in handcuffs, on foot (they are still led by /escort, the pose
-- held). The others are the officer's, as they cuff, uncuff, or put someone in or take them out of a vehicle. false
-- for none. These names come from the public list of the game's clips XEL's gestures come from, not yet seen with
-- handcuffs in the game. Other poses of that list:
-- "gameplay@interaction_ped@surrender@idle" "idle" (hands up, the default), "ambient@scenarios@stand@police@guard@{sex}_a@average@base"
-- "base", "ambient@scenarios@stand@wait@{sex}_a@average@base" "base".
Config.gestures = {
	cuffed = { dict = "gameplay@interaction_ped@surrender@idle", clip = "idle" },
	cuff = { dict = "ambient@scenarios@stand@inspect@{sex}_a@average@base", clip = "base", ms = 2500 },
	uncuff = { dict = "ambient@scenarios@stand@inspect@{sex}_a@average@base", clip = "base", ms = 2000 },
	seat = { dict = "ambient@scenarios@stand@inspect@{sex}_a@average@base", clip = "base", ms = 2000 },
}

-- Where /putin puts someone: the first free one of these. 0 is next to the driver, 1 and 2
-- are in the back.
Config.seatOrder = { 1, 2, 3, 0 }

-- What players read. {words in braces} are filled in: keep them as they are.
Config.text = {
	en = {
		-- Commands, as /help shows them
		helpDuty = "Go on or off duty",
		helpCuff = "Handcuff someone next to you (police)",
		helpUncuff = "Take someone's handcuffs off (police)",
		helpSearch = "Search someone next to you (police)",
		helpFine = "Fine someone next to you, if they accept (police)",
		helpLicence = "Give someone a licence, or take it away (police)",
		helpRescue = "Bring back someone who is down next to you (ambulance)",
		helpTreat = "Treat someone's wounds (ambulance)",
		helpPutIn = "Put someone into the vehicle next to you (police, ambulance)",
		helpTakeOut = "Take someone out of a vehicle (police, ambulance)",
		helpEscort = "Lead someone in handcuffs at your side; alone, let go",
		helpCall = "Call the police and the ambulance",

		-- The job menu (F6 unless xel_core's Config.keys.jobmenu says otherwise)
		menuCuff = "Handcuff",
		menuUncuff = "Remove handcuffs",
		menuSearch = "Search",
		menuFine = "Fine",
		menuLicence = "Licences",
		menuPutIn = "Put into the vehicle",
		menuTakeOut = "Take out of the vehicle",
		menuEscort = "Escort",
		menuUnescort = "Stop escorting",
		menuRescue = "Revive",
		menuTreat = "Treat wounds",
		fineAmount = "Amount",
		fineWhy = "What for",
		licenceGive = "Give",
		licenceRemove = "Take away",

		-- Why not
		notYourJob = "That isn't your job.",
		offDuty = "You are off duty.",
		lowGrade = "Your grade doesn't allow that.",
		unable = "You can't do that in your state.",
		notYourself = "Not on yourself.",
		tooFar = "You have to stand next to them.",
		walkedAway = "You walked away.",
		slowDown = "One moment.",
		needItem = "You need: {items}",
		somebodyElse = "Someone is already doing that.",
		stopped = "Stopped.",
		tooLong = "That is too long: {max} characters at most.",

		-- Duty
		duty = "Duty",
		dutyPrompt = "Go on or off duty",
		noDuty = "Your job has no duty.",
		onDutyNow = "You are on duty.",
		offDutyNow = "You are off duty.",

		-- Police
		cuffing = "Handcuffing {name}",
		uncuffing = "Uncuffing {name}",
		cuffed = "{name} is in handcuffs.",
		youCuffed = "{name} put you in handcuffs.",
		uncuffed = "{name} is free.",
		youUncuffed = "{name} took your handcuffs off.",
		cuffsLoose = "Nobody is watching you any more: you work your hands out of the handcuffs.",
		youUntied = "{name} untied you.",
		alreadyCuffed = "{name} is already in handcuffs.",
		notCuffed = "{name} isn't in handcuffs.",
		searching = "Searching {name}",
		youSearched = "{name} is searching you.",
		searchTitle = "Search",
		searchText = "{name} wants to search you, and may take what you carry. Do you agree?",
		searchAsked = "{name} is asked to agree to a search.",
		searchRefused = "{name} won't be searched. In handcuffs, there is no asking.",
		fineTitle = "Fine: {amount}",
		fineText = "{name} fines you {amount}. Do you pay?",
		fineTextWhy = "{name} fines you {amount} for: {reason}. Do you pay?",
		fineAsked = "{name} has been asked to pay.",
		fineRefused = "{name} won't pay.",
		fineOwed = "{name} won't pay now: {amount} is in their bills.",
		fineYouOwe = "You owe this fine: {amount}. It is in your bills (/bills).",
		finePaid = "{name} paid {amount}.",
		youPaid = "You paid {amount}.",
		fineReason = "Fine",
		fineReasonWhy = "Fine: {reason}",
		licenceHow = "Say give or remove.",
		licenceUnknown = "Licences: {list}",
		licenceGiven = "{name} now has a licence: {licence}",
		licenceTaken = "{name} no longer has a licence: {licence}",
		youGotLicence = "You were given a licence: {licence}",
		youLostLicence = "You lost a licence: {licence}",
		licenceSame = "Nothing to change.",
		licences = { weapon = "weapons", driver = "driving", bike = "motorbikes", truck = "trucks" },

		-- Armoury
		armoury = "Armoury",
		armouryGroups = { gear = "Equipment", weapons = "Weapons", rounds = "Rounds", other = "Others" },
		armouryPrompt = "Get your equipment",
		armouryHelp = "For people on duty",
		armouryEmpty = "There is nothing here for you.",
		fromGrade = "From grade: {grade}",
		carryEnough = "You carry enough of those.",
		armouryUsed = "You had your share of those. More in {hours} h {minutes} min.",
		took = "You took: {count} x {item}",

		-- Service vehicles
		fleet = "Service vehicles",
		fleetPrompt = "Take a service vehicle",
		fleetHelp = "For people on duty. It goes back here, or when your shift ends.",
		fleetNone = "There is no service vehicle here for you.",
		fleetDuty = "Go on duty first.",
		fleetMost = "Bring back the one you have first.",
		fleetBack = "Put it back",
		fleetGone = "Your service vehicle went back.",
		fleetNoRoom = "No room for it here. Try again in a moment.",
		fleetOut = "{label} is out. It starts for you and your colleagues on duty.",

		-- Ambulance
		rescuing = "Reviving {name}",
		treating = "Treating {name}",
		nobodyDown = "Nobody is down next to you.",
		notDown = "{name} isn't down.",
		isDown = "{name} is down: use /rescue.",
		beingHelped = "{name} is taking care of you.",
		rescued = "{name} is back on their feet.",
		treated = "{name} feels better.",

		-- Into a vehicle, and out of it
		noVehicle = "No vehicle next to you.",
		noVehicleKnown = "No vehicle here that the server knows of: it learns where one is once somebody has sat in it.",
		targetFar = "{name} is too far from you.",
		nobodyCuffed = "Nobody in handcuffs or down next to you, on foot.",
		nobodyToPutIn = "Nobody on foot next to you.",
		nobodyInVehicle = "Nobody in a vehicle next to you.",
		vehicleFar = "{name} is too far from the vehicle.",
		vehicleMoves = "Stop the vehicle first.",
		inVehicle = "{name} is in a vehicle already.",
		notInVehicle = "{name} isn't in a vehicle.",
		cuffsFirst = "{name} isn't in handcuffs.",
		puttingIn = "Putting {name} into the vehicle",
		takingOut = "Taking {name} out of the vehicle",
		putInAsk = "Get into the vehicle?",
		takeOutAsk = "Get out of the vehicle?",
		seatAskText = "{name} wants to help you.",
		seatAsked = "{name} has been asked.",
		seatRefused = "{name} doesn't want to.",
		putIn = "{name} is in the vehicle.",
		youPutIn = "{name} put you into the vehicle.",
		takenOut = "{name} is out of the vehicle.",
		youTakenOut = "{name} took you out of the vehicle.",
		seatFull = "No free seat for {name}.",
		seatMissing = "{name}'s version of the multiplayer client can't do that yet.",
		seatFailed = "{name} couldn't get in: no free seat, or the vehicle isn't close enough in their game. Try again beside it.",
		leaveFailed = "{name} couldn't get out. Try again in a moment.",
		gotAway = "{name} got out of the vehicle!",

		-- Leading someone in handcuffs
		escorting = "You lead {name}. Walk: they follow at your side.",
		youEscorted = "{name} leads you.",
		escortStopped = "You let go of {name}.",
		escortLost = "You no longer lead {name}: {why}.",
		youReleased = "{name} let go of you.",
		escortNone = "You aren't leading anyone.",
		escortAlready = "You are already leading {name}.",
		escortIsDown = "{name} is down.",
		escortOnFoot = "Both of you have to be on foot.",
		escortMissing = "{name}'s version of the multiplayer client can't be led yet (build 196 needed).",
		escortFailed = "{name} couldn't be led. Try again.",
		nobodyToLead = "Nobody in handcuffs next to you, on foot.",
		escortWhy = {
			left = "one of you left",
			unable = "you can't any more",
			freed = "they are out of handcuffs",
			down = "they are down",
			vehicle = "one of you is in a vehicle",
			far = "too far apart",
			stopped = "you let go",
		},

		-- Dispatch. {where} is one of the two lines that follow
		down = "Someone is down, {where}.",
		call = "Call from {name} (#{id}), {where}: {text}",
		whereKnown = "{distance} m to the {direction}",
		whereUnknown = "place unknown",
		directions = { "north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west" },
		callSent = "Your call went out.",
		callNobody = "Nobody is on duty to take your call.",
		phoneApp = "Emergency",
		phoneUnder = "Police and ambulance",
		phoneQuick = "Call for help",
		phoneOther = "Something else",
		phoneText = "What is happening",
		phoneHurt = "Someone is hurt",
		phoneCrash = "A road accident",
		phoneTheft = "A theft",
		phoneDanger = "Someone is armed",
		alertTitle = "Dispatch",
		alertAsk = "{text} Respond? [{yes}] yes / [{no}] no",
		alertGo = "You respond: GPS set to {place}.",
		alertNoRoute = "No GPS route on this build: follow the flashing zone on the map.",
		alertNo = "Declined.",
		alertGone = "That alert is over.",
		crimeSeen = "Someone called: a crime, near the place marked on your map.",
		crimeHeard = "Shots heard near the place marked on your map.",
		crimePlace = "the place marked",
		crimeLabel = "Witness",
		alertOther = "{name} responds to {place}.",
		helpClear = "End the alert where you are: nothing left to do there",
		clearNone = "There is no alert here.",
		cleared = "{name}: all clear at {place}. The alert is over.",

		-- Why the core said no
		reasons = {
			not_enough_money = "They can't afford that.",
			account_full = "That account can't hold any more.",
			no_room = "Your pockets are full. Make room, or carry a bag: a duffel bag takes a lot more.",
			too_heavy = "Too much for your pockets. Make room, or carry a bag: a duffel bag takes a lot more.",
			unknown_item = "That doesn't exist any more.",
			not_enough_items = "You don't have it any more.",
			invalid_amount = "That amount isn't valid.",
			not_found = "That person can't be found.",
			offline = "They are not here any more.",
			is_down = "They are down.",
			timeout = "No answer. Check before trying again.",
			other = "That didn't work.",
		},
	},
	fr = {
		helpDuty = "Prendre ou quitter son service",
		helpCuff = "Menotter quelqu'un à côté de vous (police)",
		helpUncuff = "Enlever les menottes de quelqu'un (police)",
		helpSearch = "Fouiller quelqu'un à côté de vous (police)",
		helpFine = "Mettre une amende à quelqu'un à côté de vous, s'il l'accepte (police)",
		helpLicence = "Donner un permis à quelqu'un, ou le retirer (police)",
		helpRescue = "Relever quelqu'un à terre à côté de vous (ambulance)",
		helpTreat = "Soigner les blessures de quelqu'un (ambulance)",
		helpPutIn = "Mettre quelqu'un dans le véhicule à côté de vous (police, ambulance)",
		helpTakeOut = "Sortir quelqu'un d'un véhicule (police, ambulance)",
		helpEscort = "Emmener à vos côtés quelqu'un de menotté ; sans personne, le lâcher",
		helpCall = "Appeler la police et l'ambulance",

		menuCuff = "Menotter",
		menuUncuff = "Enlever les menottes",
		menuSearch = "Fouiller",
		menuFine = "Amende",
		menuLicence = "Permis",
		menuPutIn = "Mettre dans le véhicule",
		menuTakeOut = "Sortir du véhicule",
		menuEscort = "Escorter",
		menuUnescort = "Arrêter d'escorter",
		menuRescue = "Réanimer",
		menuTreat = "Soigner",
		fineAmount = "Montant",
		fineWhy = "Motif",
		licenceGive = "Donner",
		licenceRemove = "Retirer",

		notYourJob = "Ce n'est pas votre métier.",
		offDuty = "Vous n'êtes pas en service.",
		lowGrade = "Votre grade ne le permet pas.",
		unable = "Vous ne pouvez pas faire ça dans votre état.",
		notYourself = "Pas sur vous-même.",
		tooFar = "Il faut être à côté de la personne.",
		walkedAway = "Vous vous êtes éloigné.",
		slowDown = "Un instant.",
		needItem = "Il vous faut : {items}",
		somebodyElse = "Quelqu'un s'en occupe déjà.",
		stopped = "Interrompu.",
		tooLong = "C'est trop long : {max} caractères au plus.",

		duty = "Service",
		dutyPrompt = "Prendre ou quitter son service",
		noDuty = "Votre métier n'a pas de service.",
		onDutyNow = "Vous êtes en service.",
		offDutyNow = "Vous n'êtes plus en service.",

		cuffing = "Vous menottez {name}",
		uncuffing = "Vous démenottez {name}",
		cuffed = "{name} est menotté.",
		youCuffed = "{name} vous a menotté.",
		uncuffed = "{name} est libre.",
		youUncuffed = "{name} vous a enlevé les menottes.",
		cuffsLoose = "Plus personne ne vous surveille : vous sortez vos mains des menottes.",
		youUntied = "{name} vous a détaché.",
		alreadyCuffed = "{name} est déjà menotté.",
		notCuffed = "{name} n'est pas menotté.",
		searching = "Vous fouillez {name}",
		youSearched = "{name} vous fouille.",
		searchTitle = "Fouille",
		searchText = "{name} veut vous fouiller, et pourra prendre ce que vous portez. Vous acceptez ?",
		searchAsked = "On demande à {name} d'accepter une fouille.",
		searchRefused = "{name} refuse la fouille. Avec des menottes, on ne demande plus.",
		fineTitle = "Amende : {amount}",
		fineText = "{name} vous met une amende de {amount}. Payer ?",
		fineTextWhy = "{name} vous met une amende de {amount} pour : {reason}. Payer ?",
		fineAsked = "On demande à {name} de payer.",
		fineRefused = "{name} refuse de payer.",
		fineOwed = "{name} refuse de payer : {amount} dans ses factures.",
		fineYouOwe = "Vous devez cette amende : {amount}. Elle est dans vos factures (/bills).",
		finePaid = "{name} a payé {amount}.",
		youPaid = "Vous avez payé {amount}.",
		fineReason = "Amende",
		fineReasonWhy = "Amende : {reason}",
		licenceHow = "Dites give (donner) ou remove (retirer).",
		licenceUnknown = "Permis : {list}",
		licenceGiven = "{name} a maintenant un permis : {licence}",
		licenceTaken = "{name} n'a plus de permis : {licence}",
		youGotLicence = "On vous a donné un permis : {licence}",
		youLostLicence = "On vous a retiré un permis : {licence}",
		licenceSame = "Rien à changer.",
		licences = { weapon = "armes", driver = "conduite", bike = "moto", truck = "camion" },

		armoury = "Armurerie",
		armouryGroups = { gear = "Équipement", weapons = "Armes", rounds = "Munitions", other = "Autres" },
		armouryPrompt = "Prendre votre équipement",
		armouryHelp = "Pour les personnes en service",
		armouryEmpty = "Il n'y a rien ici pour vous.",
		fromGrade = "À partir du grade : {grade}",
		carryEnough = "Vous en portez assez.",
		armouryUsed = "Vous avez eu votre part. La suite dans {hours} h {minutes} min.",
		took = "Vous avez pris : {count} x {item}",

		fleet = "Véhicules de service",
		fleetPrompt = "Prendre un véhicule de service",
		fleetHelp = "Pour les personnes en service. Il revient ici, ou à la fin de votre service.",
		fleetNone = "Il n'y a pas de véhicule de service ici pour vous.",
		fleetDuty = "Prenez d'abord votre service.",
		fleetMost = "Ramenez d'abord celui que vous avez.",
		fleetBack = "Le ramener",
		fleetGone = "Votre véhicule de service est rentré.",
		fleetNoRoom = "Pas de place pour lui ici. Réessayez dans un instant.",
		fleetOut = "{label} est sorti. Il démarre pour vous et vos collègues en service.",

		rescuing = "Vous réanimez {name}",
		treating = "Vous soignez {name}",
		nobodyDown = "Personne n'est à terre à côté de vous.",
		notDown = "{name} n'est pas à terre.",
		isDown = "{name} est à terre : utilisez /rescue.",
		beingHelped = "{name} s'occupe de vous.",
		rescued = "{name} est de nouveau debout.",
		treated = "{name} va mieux.",

		noVehicle = "Pas de véhicule à côté de vous.",
		noVehicleKnown = "Pas de véhicule ici que le serveur connaisse : il apprend où il est quand quelqu'un s'y est assis.",
		targetFar = "{name} est trop loin de vous.",
		nobodyCuffed = "Personne de menotté ou à terre à côté de vous, à pied.",
		nobodyToPutIn = "Personne à pied à côté de vous.",
		nobodyInVehicle = "Personne dans un véhicule à côté de vous.",
		vehicleFar = "{name} est trop loin du véhicule.",
		vehicleMoves = "Arrêtez d'abord le véhicule.",
		inVehicle = "{name} est déjà dans un véhicule.",
		notInVehicle = "{name} n'est pas dans un véhicule.",
		cuffsFirst = "{name} n'est pas menotté.",
		puttingIn = "Vous mettez {name} dans le véhicule",
		takingOut = "Vous sortez {name} du véhicule",
		putInAsk = "Monter dans le véhicule ?",
		takeOutAsk = "Sortir du véhicule ?",
		seatAskText = "{name} veut vous aider.",
		seatAsked = "On demande à {name}.",
		seatRefused = "{name} ne veut pas.",
		putIn = "{name} est dans le véhicule.",
		youPutIn = "{name} vous a mis dans le véhicule.",
		takenOut = "{name} est sorti du véhicule.",
		youTakenOut = "{name} vous a sorti du véhicule.",
		seatFull = "Pas de place libre pour {name}.",
		seatMissing = "La version du client multijoueur de {name} ne le permet pas encore.",
		seatFailed = "{name} n'a pas pu monter : pas de place libre, ou le véhicule n'est pas assez près dans son jeu. Réessayez à côté.",
		leaveFailed = "{name} n'a pas pu descendre. Réessayez dans un instant.",
		gotAway = "{name} est sorti du véhicule !",

		escorting = "Vous emmenez {name}. Marchez : la personne suit à vos côtés.",
		youEscorted = "{name} vous emmène.",
		escortStopped = "Vous lâchez {name}.",
		escortLost = "Vous n'emmenez plus {name} : {why}.",
		youReleased = "{name} vous a lâché.",
		escortNone = "Vous n'emmenez personne.",
		escortAlready = "Vous emmenez déjà {name}.",
		escortIsDown = "{name} est à terre.",
		escortOnFoot = "Il faut être à pied tous les deux.",
		escortMissing = "La version du client multijoueur de {name} ne permet pas encore de l'emmener (build 196 nécessaire).",
		escortFailed = "Impossible d'emmener {name}. Réessayez.",
		nobodyToLead = "Personne de menotté à côté de vous, à pied.",
		escortWhy = {
			left = "l'un de vous est parti",
			unable = "vous ne pouvez plus",
			freed = "la personne n'est plus menottée",
			down = "la personne est à terre",
			vehicle = "l'un de vous est dans un véhicule",
			far = "trop loin l'un de l'autre",
			stopped = "vous l'avez lâchée",
		},

		down = "Quelqu'un est à terre, {where}.",
		call = "Appel de {name} (#{id}), {where} : {text}",
		whereKnown = "à {distance} m, direction {direction}",
		whereUnknown = "lieu inconnu",
		directions = { "nord", "nord-est", "est", "sud-est", "sud", "sud-ouest", "ouest", "nord-ouest" },
		callSent = "Votre appel est parti.",
		callNobody = "Personne n'est en service pour répondre.",
		phoneApp = "Urgences",
		phoneUnder = "Police et ambulance",
		phoneQuick = "Appeler à l'aide",
		phoneOther = "Autre chose",
		phoneText = "Ce qui se passe",
		phoneHurt = "Quelqu'un est blessé",
		phoneCrash = "Un accident de la route",
		phoneTheft = "Un vol",
		phoneDanger = "Quelqu'un est armé",
		alertTitle = "Central",
		alertAsk = "{text} Intervenir ? [{yes}] oui / [{no}] non",
		alertGo = "Vous intervenez : GPS réglé sur {place}.",
		alertNoRoute = "Pas d'itinéraire GPS sur cette version : suivez la zone qui clignote sur la carte.",
		alertNo = "Refusé.",
		alertGone = "Cette alerte est terminée.",
		crimeSeen = "Un témoin a appelé : un crime près du lieu marqué sur votre carte.",
		crimeHeard = "Des coups de feu entendus près du lieu marqué sur votre carte.",
		crimePlace = "le lieu marqué",
		crimeLabel = "Témoin",
		alertOther = "{name} intervient : {place}.",
		helpClear = "Clore l'alerte là où vous êtes : plus rien à faire sur place",
		clearNone = "Aucune alerte ici.",
		cleared = "{name} : rien à signaler, {place}. L'alerte est terminée.",

		reasons = {
			not_enough_money = "Cette personne n'a pas de quoi payer.",
			account_full = "Ce compte ne peut pas contenir plus.",
			no_room = "Vos poches sont pleines. Faites de la place, ou portez un sac : un sac de sport en prend bien plus.",
			too_heavy = "C'est trop pour vos poches. Faites de la place, ou portez un sac : un sac de sport en prend bien plus.",
			unknown_item = "Cet objet n'existe plus.",
			not_enough_items = "Vous ne l'avez plus.",
			invalid_amount = "Ce montant n'est pas valable.",
			not_found = "Cette personne est introuvable.",
			offline = "Cette personne n'est plus là.",
			is_down = "Cette personne est à terre.",
			timeout = "Pas de réponse. Vérifiez avant de réessayer.",
			other = "Ça n'a pas marché.",
		},
	},
}
