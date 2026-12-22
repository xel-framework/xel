-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Settings of xel_robbery. `restart xel_robbery` after a change.
-- Robberies are the game's own, in its shops: XEL tells the police and pays what was taken in dirty money (`native`).
-- XEL's own hold-ups (`holdups = true`): admins put down what can be robbed with /place, a "robbery" where the clerk
-- stands, then "robbery_spot" points for its registers, cases, safes, vault and cash. Shops of xel_shops can be robbed
-- too, without anything more (`shops`).

Config = {
	locale = nil, -- nil: the language of xel_core. Or a table of Config.text below: "en", "fr"

	-- XEL's own scripted hold-ups: the Hold up prompt, aiming at XEL's clerk, and the registers, cases, safes and vaults
	-- of `robbery_spot`. false: only the game's own robberies (below). Its places still say where a shop is and its kind.
	holdups = false,

	-- Who is told of a robbery, and counts as police for `police` below: job types, on duty.
	police = { "law" },
	lawCanRob = false, -- true: police on duty may rob too
	alertSeconds = 300, -- how long the robbery stays on the police's map after the alarm
	-- true: the alarm goes through xel_jobs' dispatch, a zone that flashes on the police's map and a question each
	-- officer answers with a key (yes sets their GPS route there). false, or without xel_jobs: a mark on their map only.
	dispatch = true,
	alertRadius = nil, -- metres of the zone drawn on their map; nil: xel_jobs' Config.dispatch.alerts.radius

	-- What one holds up a place with: the item, and the weapon the game says is in their hand (as in xel_core's
	-- config/weapons.luau). They must have the item in their pockets, and that weapon in hand.
	weapons = {
		pistol = "362c337e",
		rifle = "13a8dc79",
	},

	-- Places of xel_shops robbed as one of the kinds below, by what they sell (their `stock`). {} for none.
	shops = { general = "store" },

	start = 8, -- metres from the clerk (or the point) to hold a place up; XEL's prompt shows that far too
	reach = 2, -- metres from a register, a case, a safe to work on it
	pause = 1, -- seconds between two things one player does

	-- The game's own robberies, in its shops (they need `block_shops = false` in server.toml). The robber's game says
	-- where (FasterMP's `sixm:robbery`), and how much cash the game gave it there (`money_changed`, after p11.202).
	native = {
		reach = 15, -- metres from a "robbery" place or a shop that a robbery of the game's is that one's
		anywhere = true, -- one far from any of them is a robbery of `kind` at that shop: police, alarm, cooldown
		kind = "store",
		-- With `anywhere`: seconds before the same character can begin another one away from every shop of the city
		-- (shops.luau). A changed game can tell of a robbery in an empty field, only to send the police there. 0: no wait
		elsewhere = 3600,
		-- true: the cash the game gives there becomes dirty money (FasterMP after p11.202). Off: the amount, and that there
		-- is a shop at all, are only what the player's own game says, and a changed game can say anything. `max` and
		-- `perHour` are then all that holds it back.
		money = false,
		pay = "dirty", -- "dirty": dirty money. "item": the `item` below, one for each dollar, that a fence buys
		payBank = "item", -- the same for a bank's: the game itself calls the notes in its drawers marked bills
		item = "markedbills",
		takeBack = true, -- the game's own cash is taken back in the robber's game (FasterMP after p11.202)
		max = 2000, -- the most one robbery pays
		perHour = 4000, -- the most one character is paid for the game's robberies in an hour, wherever they are. 0: no limit
		-- A FasterMP server with `shop_robbery` (traidy2222/FasterMP#1184) tells what was taken itself. With `money`
		-- on it then pays, instead of the cash claims: what each bundle of notes taken and each register emptied is worth, {least, most}
		bundle = { 60, 140 },
		register = { 0, 0 },
		grace = 20, -- seconds after the robbery that money the game gives still counts
		reports = 10, -- claims of money a player's game may make in 10 seconds
	},
}

-- The kinds of robbery. A "robbery" place says its kind in its settings: /place set <number> kind jewellery.
--   police     police on duty needed. 0: none
--   crew       robbers needed in the zone to begin
--   cooldown   seconds before the same place can be robbed again. Kept through restarts
--   zone       metres around the place: who leaves it is out, and with nobody left the robbery ends
--   alarm      seconds after the start before the police are told
--   limit      seconds a robbery lasts at most
--   steps      what can be done there, by the kind of spot (register, case, safe, vault, cash):
--     ms       how long it takes
--     dirty    {least, most}: dirty money for it
--     dye      with `dirty`: the money comes in a sealed bag, and this is the chance of a dye pack inside, 0 to 1 (Config.dye)
--     items    {{name, count = {least, most}}}: things for it
--     item     an item needed for it (none: nothing); use = true: it is used up
--     after    a kind of spot that must be done first (all of them), and opened
--     opens    seconds before what is behind it can be reached (a vault door)
-- A place without any "robbery_spot" of a kind that has `register` is its own register: the till on the counter.
Config.kinds = {
	store = {
		police = 1, crew = 1, cooldown = 3600, zone = 20, alarm = 20, limit = 600,
		steps = {
			register = { ms = 15000, dirty = { 250, 600 } },
			safe = { ms = 60000, dirty = { 800, 1600 } },
		},
	},
	pawn = {
		police = 1, crew = 1, cooldown = 3600, zone = 20, alarm = 15, limit = 600,
		steps = {
			register = { ms = 15000, dirty = { 200, 500 } },
			case = { ms = 6000, items = { { name = "goldwatch", count = { 1, 2 } } } },
			safe = { ms = 60000, dirty = { 600, 1200 } },
		},
	},
	jewellery = {
		police = 2, crew = 1, cooldown = 5400, zone = 25, alarm = 5, limit = 600,
		steps = {
			case = { ms = 5000, items = { { name = "robbery_jewels", count = { 2, 4 } } } },
		},
	},
	bank = {
		police = 3, crew = 2, cooldown = 10800, zone = 30, alarm = 30, limit = 1200,
		steps = {
			register = { ms = 15000, dirty = { 400, 900 } },
			vault = { ms = 90000, opens = 120 },
			cash = { ms = 12000, after = "vault", dirty = { 3000, 6000 }, dye = 0.75, items = { { name = "robbery_goldbar", count = { 0, 1 } } } },
		},
	},
}

-- Things a robbery gives that xel_core doesn't have. Their names and descriptions are in Config.text.
Config.items = {
	markedbills = { weight = 1 }, -- one dollar
	robbery_jewels = { weight = 50 },
	robbery_goldbar = { weight = 1000 },
	robbery_moneybag = { weight = 4000, stack = false },
	robbery_dyedmoney = { weight = 3500 },
	dyejammer = { weight = 600 }, -- only with `holdups`
}

-- The bags of a step with `dye`, and the packs in them.
Config.dye = {
	openMs = 15000, -- how long it takes to open a bag
	range = 40, -- metres from the robbery at which a pack begins to tick. More than the `zone` of the kind
	fuse = 25, -- seconds from then until it goes off
	hearing = 15, -- metres: who is told when it goes off
	tellPolice = true, -- the police are told where, as of a robbery
}

-- The item `dyejammer`: used, it keeps packs quiet until its battery is empty. Each works once.
Config.jammer = {
	seconds = 180, -- how long its battery lasts
	range = 6, -- metres: the packs of others that close are quiet too
}

-- What a fence buys, in dirty money each. A "fence" place: /place add fence docks. {} : no fences.
Config.fence = {
	markedbills = 1,
	robbery_jewels = 180,
	robbery_goldbar = 2500,
	goldwatch = 250,
}

Config.text = {
	en = {
		robbery = "Hold-up",
		robberyHelp = "Where a clerk can be held up. Its kind: store, pawn, jewellery or bank",
		spot = "Robbery: register, case, safe",
		spotHelp = "A register, a case, a safe, a vault or its cash, in a robbery",
		fence = "Fence",
		fencePrompt = "Sell what you took",
		fenceHelp = "Buys what robberies give, for dirty money",
		fieldKind = "what it is: store, pawn, jewellery, bank",
		fieldRobbery = "the robbery it belongs to: <robbery>",
		fieldShop = "or the shop it belongs to: <shop>",
		fieldWhat = "what it is: register, case, safe, vault, cash",
		kinds = { store = "Store", pawn = "Pawn shop", jewellery = "Jeweller", bank = "Bank" },
		names = { register = "the register", case = "the cases", safe = "the safe", vault = "the vault", cash = "the cash" },
		what = { register = "Empty the register", case = "Smash the case", safe = "Crack the safe", vault = "Drill the vault", cash = "Take the cash" },
		working = { register = "Emptying the register", case = "Smashing the case", safe = "Cracking the safe", vault = "Drilling the vault", cash = "Taking the cash" },
		holdUp = "Hold up",
		orWord = "or",
		started = "Hold-up: {place}. Get what you came for and get out.",
		joined = "You are in on the hold-up of {place}.",
		taskText = "{left} left. Leaving ends it",
		nativeTask = "Take the money and get out. Leaving ends it",
		siteLabel = "Store",
		bills = "{money} in marked bills.",
		billsNoRoom = "No room for the bills: {money} in dirty money.",
		billsDirty = "{money} in dirty money.",
		billsEnough = "You've taken all you can use for now. The rest is worth nothing.",
		worthless = "Nothing you take here will be worth anything.",
		notArmed = "You need a gun in your hand: {guns}.",
		wrongWeapon = "That won't scare anyone: you need {guns} in your hand.",
		notOwnGun = "That gun isn't yours: hold up a place with {guns} from your pockets.",
		notReady = "Hold-ups aren't ready yet. Try again in a moment.",
		notHere = "There is nothing to hold up here.",
		notAble = "Not now: on foot, free to move, and out of any car.",
		isPolice = "Not while on duty.",
		busy = "Someone is already robbing it.",
		cooldown = "There is nothing to take here yet. Come back in {minutes} min.",
		noPolice = "Too quiet: not enough police on duty ({have} of {count} needed).",
		noCrew = "You need {count} people for this.",
		tooFar = "Too far away.",
		notYet = "Not yet: {what} first.",
		doorWait = "The door opens in {seconds} s.",
		doorOpening = "The vault door will open in {seconds} s.",
		doorOpen = "The vault door is open.",
		needItem = "You need: {item}.",
		taken = "Done. You got {what}.",
		nothingLeft = "There is nothing left: get out.",
		left = "You left: the hold-up is over for you.",
		over = "The hold-up of {place} is over.",
		alarm = "Alarm: hold-up at {place}.",
		alarmMap = "Hold-up",
		robbers = "The alarm went off.",
		failed = "That didn't work: {reason}.",
		bagTaken = "The bag is sealed, and there may be a dye pack inside. Get away, then open it with a jammer running.",
		openTitle = "Open it without a jammer?",
		openText = "If there is a dye pack inside, it goes off and the money is lost.",
		opening = "Opening the bag",
		bagOpened = "{money} in dirty money.",
		bagEmpty = "There is nothing in this bag.",
		bagGone = "You don't have that bag any more.",
		bagFailed = "That didn't work.",
		dyeTicks = "Something in the bag begins to tick. A jammer stops it, in the next {seconds} seconds.",
		dyeBurst = "The dye pack goes off. The money is ruined.",
		dyeSeen = "A dye pack goes off in the bag of {name}.",
		dyeAlarm = "A dye pack went off.",
		dyeMap = "Dye pack",
		jammerOn = "The jammer runs for {seconds} seconds. Open the bags before it stops.",
		jammerOff = "The battery of your jammer is empty.",
		jammerAlready = "A jammer of yours is running already.",
		unable = "You can't do that in your state.",
		fenceNothing = "You have nothing they want.",
		fenceTitle = "Fence",
		fenceSell = "Sell all for {money}",
		fenceSold = "Sold for {money} in dirty money.",
		items = {
			markedbills = { "Marked bills", "Cash from a hold-up, its numbers written down. A fence takes it." },
			robbery_jewels = { "Jewels", "Rings and necklaces. Too hot to wear." },
			robbery_goldbar = { "Gold bar", "Heavy, and numbered." },
			robbery_moneybag = { "Sealed money bag", "From a bank. There may be a dye pack inside." },
			robbery_dyedmoney = { "Dyed money", "Red all over. Nobody takes it." },
			dyejammer = { "Dye pack jammer", "Keeps dye packs quiet until its battery is empty. Works once." },
		},
		reasons = { no_room = "no room left", too_heavy = "too heavy", account_full = "you can't carry more money" },
	},
	fr = {
		robbery = "Braquage",
		robberyHelp = "Là où l'on braque un employé. Son genre : store, pawn, jewellery ou bank",
		spot = "Braquage : caisse, vitrine, coffre",
		spotHelp = "Une caisse, une vitrine, un coffre, une salle forte ou son argent, dans un braquage",
		fence = "Receleur",
		fencePrompt = "Vendre le butin",
		fenceHelp = "Rachète ce que donnent les braquages, en argent sale",
		fieldKind = "ce que c'est : store, pawn, jewellery, bank",
		fieldRobbery = "le braquage dont il fait partie : <robbery>",
		fieldShop = "ou le magasin dont il fait partie : <shop>",
		fieldWhat = "ce que c'est : register, case, safe, vault, cash",
		kinds = { store = "Supérette", pawn = "Prêteur sur gages", jewellery = "Bijouterie", bank = "Banque" },
		names = { register = "la caisse", case = "les vitrines", safe = "le coffre", vault = "la salle forte", cash = "l'argent" },
		what = { register = "Vider la caisse", case = "Briser la vitrine", safe = "Forcer le coffre", vault = "Percer la salle forte", cash = "Prendre l'argent" },
		working = { register = "Vous videz la caisse", case = "Vous brisez la vitrine", safe = "Vous forcez le coffre", vault = "Vous percez la salle forte", cash = "Vous prenez l'argent" },
		holdUp = "Braquer",
		orWord = "ou",
		started = "Braquage : {place}. Prenez ce que vous êtes venus chercher et partez.",
		joined = "Vous êtes du braquage : {place}.",
		taskText = "Il reste {left}. Partir y met fin",
		nativeTask = "Prenez l'argent et partez. Partir y met fin",
		siteLabel = "Magasin",
		bills = "{money} en billets marqués.",
		billsNoRoom = "Pas de place pour les billets : {money} en argent sale.",
		billsDirty = "{money} en argent sale.",
		billsEnough = "Vous avez pris tout ce que vous pouvez écouler pour l'instant. Le reste ne vaut rien.",
		worthless = "Rien de ce que vous prendrez ici ne vaudra quoi que ce soit.",
		notArmed = "Il vous faut une arme à feu en main : {guns}.",
		wrongWeapon = "Ça ne fera peur à personne : il vous faut {guns} en main.",
		notOwnGun = "Cette arme n'est pas à vous : on braque avec {guns} de ses poches.",
		notReady = "Les braquages ne sont pas encore prêts. Réessayez dans un instant.",
		notHere = "Il n'y a rien à braquer ici.",
		notAble = "Pas maintenant : à pied, libre de bouger, et hors de tout véhicule.",
		isPolice = "Pas en service.",
		busy = "Quelqu'un le braque déjà.",
		cooldown = "Il n'y a rien à prendre ici pour l'instant. Revenez dans {minutes} min.",
		noPolice = "Trop calme : pas assez de police en service ({have} sur {count}).",
		noCrew = "Il faut être {count} pour ça.",
		tooFar = "Trop loin.",
		notYet = "Pas encore : d'abord {what}.",
		doorWait = "La porte s'ouvre dans {seconds} s.",
		doorOpening = "La porte de la salle forte s'ouvrira dans {seconds} s.",
		doorOpen = "La porte de la salle forte est ouverte.",
		needItem = "Il vous faut : {item}.",
		taken = "C'est fait. Vous avez eu {what}.",
		nothingLeft = "Il ne reste rien : partez.",
		left = "Vous êtes parti : le braquage est fini pour vous.",
		over = "Le braquage est fini : {place}.",
		alarm = "Alarme : braquage, {place}.",
		alarmMap = "Braquage",
		robbers = "L'alarme s'est déclenchée.",
		failed = "Ça n'a pas marché : {reason}.",
		bagTaken = "Le sac est scellé, et il y a peut-être un piège à encre dedans. Partez, puis ouvrez-le avec un brouilleur en marche.",
		openTitle = "L'ouvrir sans brouilleur ?",
		openText = "S'il y a un piège à encre dedans, il se déclenche et l'argent est perdu.",
		opening = "Vous ouvrez le sac",
		bagOpened = "{money} en argent sale.",
		bagEmpty = "Il n'y a rien dans ce sac.",
		bagGone = "Vous n'avez plus ce sac.",
		bagFailed = "Ça n'a pas marché.",
		dyeTicks = "Quelque chose fait tic-tac dans le sac. Un brouilleur l'arrête, dans les {seconds} secondes.",
		dyeBurst = "Le piège à encre se déclenche. L'argent est perdu.",
		dyeSeen = "Un piège à encre se déclenche dans le sac de {name}.",
		dyeAlarm = "Un piège à encre s'est déclenché.",
		dyeMap = "Piège à encre",
		jammerOn = "Le brouilleur marche pour {seconds} secondes. Ouvrez les sacs avant qu'il s'arrête.",
		jammerOff = "La batterie de votre brouilleur est vide.",
		jammerAlready = "Un de vos brouilleurs marche déjà.",
		unable = "Vous ne pouvez pas faire ça dans votre état.",
		fenceNothing = "Vous n'avez rien qui l'intéresse.",
		fenceTitle = "Receleur",
		fenceSell = "Tout vendre pour {money}",
		fenceSold = "Vendu pour {money} en argent sale.",
		items = {
			markedbills = { "Billets marqués", "L'argent d'un braquage, numéros relevés. Un receleur le prend." },
			robbery_jewels = { "Bijoux", "Bagues et colliers. Trop chauds pour être portés." },
			robbery_goldbar = { "Lingot d'or", "Lourd, et numéroté." },
			robbery_moneybag = { "Sac d'argent scellé", "Vient d'une banque. Il y a peut-être un piège à encre dedans." },
			robbery_dyedmoney = { "Argent taché", "Rouge partout. Personne n'en veut." },
			dyejammer = { "Brouilleur de pièges à encre", "Fait taire les pièges à encre jusqu'à la fin de sa batterie. Sert une fois." },
		},
		reasons = { no_room = "plus de place", too_heavy = "trop lourd", account_full = "vous ne pouvez pas porter plus d'argent" },
	},
}
