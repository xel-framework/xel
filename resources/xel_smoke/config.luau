-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Settings of xel_smoke. `restart xel_smoke` after a change.
-- Made by BlckPhantom.
--
-- A tobacconist is a place: an admin stands where one should be and puts it down with
-- `/place add tobacconist <name>`. None come with the resource.

Config = {
	locale = nil, -- nil: the language of xel_core. Or a table of Config.text below: "en", "fr"
	lighter = "lighter", -- the item needed to light up (xel_core's), never used up. nil: nothing needed
	weed = "weed", -- the item that is rolled and put in a pipe: xel_core's, which xel_grow's drying tables make
	purity = 60, -- weed whose item has no purity (from a dealer, or given by staff) counts as this
	pause = 2, -- seconds between two uses of anything of this resource
	lightMs = 2000, -- the bar of lighting up
	rollMs = 3000, -- the bar of rolling one. More at once take longer, up to 4 times as long
	maxRoll = 10, -- the most rolled at once
	maxArmour = 50, -- smoking never takes armour above this, in the game's points
	reach = 6, -- metres from a tobacconist. Someone who walks further away is done

	-- The police smell weed: jobs of these types, on duty, within `smell` metres of someone who lights a joint, a
	-- blunt or a pipe of weed are told. 0: never.
	police = { types = { "law" }, smell = 20 },

	-- Puff, puff, pass: whoever smokes can hand what burns to the nearest player within `pass` metres, who says yes
	-- or no. 0: nobody can.
	pass = 3,

	-- The habit. Tobacco adds its `nicotine` to it, up to 100; it goes down by `fall` an hour, also while they are
	-- away. From `craves`, a smoker who hasn't smoked for `minutes` craves one: they are told every `remind` minutes,
	-- and tire `stamina` times as fast until they smoke. enabled = false: no habit at all.
	habit = { enabled = true, fall = 4, craves = 40, minutes = 30, remind = 10, stamina = 1.25 },
}

-- What can be smoked, in the order of the menus. Take one out, or set `enabled = false`, and nobody can smoke it.
--   item      the item smoked, used up when lit. weight, in grams: this resource makes it, and its name is in
--             Config.text.items; without one, it is an item that exists already
--   tool      smoked in that item, which stays (a pipe). Without one, the item is lit itself
--   weed      true: it is weed. Strength goes with the purity kept with the item, its effects (xel_grow's mixer)
--             count, and the police may smell it
--   roll      {wrap, weed}: used, `wrap` rolls one of these from `weed` of the weed item, keeping its purity
--   seconds   how long it burns. Meanwhile it gives `heal` health and `armour`, spread over the time
--   heal      health over the whole smoke, in the game's points, at 100 % purity
--   armour    armour over the whole smoke, given like `heal`, at 100 % purity
--   hunger    what it takes off the hunger need when it is out, for all of it smoked: the munchies
--   nicotine  what it adds to the habit
--   high      seconds the screen and the stamina stay changed after it is out
--   filter    the screen's colour while it burns and during `high`: POSTFX_DRUG_cokeGOOD, MKU_drugtrip_intro or
--             Drug_Mandy_Spangled, at `strength` (0 to 1). nil: none
--   stamina   how fast they tire meanwhile: 0.5 is half as fast. nil: as always
--   gesture   a key of Config.gestures, played when it is lit
--   prop      {model, bone, offset?, rotation?}: what is in the hand while it burns, as the platform's props.attach takes
--             it. nil: nothing. No model is given: none has been seen in the game yet
Config.smokes = {
	{
		name = "cigarette", enabled = true, item = "cigarette", weight = 2, icon = "smoke",
		seconds = 60, heal = 4, nicotine = 4, gesture = "cigarette",
	},
	{
		name = "cigarillo", enabled = true, item = "cigarillo", weight = 5, icon = "smoke",
		seconds = 90, heal = 6, nicotine = 6, gesture = "cigarette",
	},
	{
		name = "cigar", enabled = true, item = "cigar", weight = 25, icon = "smoke",
		seconds = 180, heal = 12, nicotine = 10, stamina = 1.1, gesture = "cigar",
	},
	{
		name = "pipe", enabled = true, item = "pipe_tobacco", weight = 10, tool = "pipe", icon = "smoke",
		seconds = 120, heal = 8, nicotine = 6, gesture = "pipe",
	},
	{
		name = "joint", enabled = true, item = "joint", weight = 3, icon = "leaf", weed = true,
		roll = { wrap = "rolling_papers", weed = 1 },
		seconds = 60, heal = 12, armour = 10, hunger = 15, high = 120,
		filter = "MKU_drugtrip_intro", strength = 0.3, gesture = "joint",
	},
	{
		name = "blunt", enabled = true, item = "blunt", weight = 6, icon = "leaf", weed = true,
		roll = { wrap = "blunt_wrap", weed = 2 },
		seconds = 90, heal = 25, armour = 20, hunger = 30, nicotine = 2, high = 180,
		filter = "MKU_drugtrip_intro", strength = 0.45, gesture = "blunt",
	},
	{
		name = "bowl", enabled = true, item = "weed", tool = "pipe", icon = "leaf", weed = true,
		seconds = 45, heal = 10, armour = 8, hunger = 12, high = 90,
		filter = "MKU_drugtrip_intro", strength = 0.3, gesture = "pipe",
	},
}

-- What xel_grow's effects (made at its mixer) change in a smoke of weed that has them. Each is optional:
--   heal, hunger  times as much      strength  added to the filter's      stamina  how fast they tire, as above
Config.traits = {
	peckish = { hunger = 2 },
	drowsy = { stamina = 1.3 },
	heavy = { stamina = 1.2, heal = 1.2 },
	jittery = { stamina = 0.8, heal = 0.8 },
	sharp = { stamina = 0.7 },
	numb = { heal = 1.5 },
	dreamy = { strength = 0.15 },
	glowing = { strength = 0.25 },
	floaty = { strength = 0.2, stamina = 0.8 },
}

-- Items this resource makes besides what is smoked. weight: in grams. Their names are in Config.text.items.
--   gives = {item, count}: used, it opens into so many of them (a pack of cigarettes)
Config.items = {
	cigarette_pack = { weight = 30, gives = { "cigarette", 20 } },
	cigarillo_box = { weight = 60, gives = { "cigarillo", 10 } },
	rolling_papers = { weight = 2 },
	blunt_wrap = { weight = 4 },
	pipe = { weight = 120, stack = false },
}

-- The gestures: {dictionary, clip}, with {sex} for male or female. From xel_emotes' list. nil: none.
Config.gestures = {
	cigarette = { "ambient@scenarios@stand@smoke@{sex}_a@average@base", "base" },
	cigar = { "ambient@scenarios@stand@smoke@{sex}_a@average@base", "base" },
	joint = { "ambient@scenarios@stand@smoke@{sex}_a@average@base", "base" },
	blunt = { "ambient@scenarios@stand@smoke@blunt@hiphop@{sex}_a@average@base", "base" },
	pipe = { "ambient@scenarios@stand@smoke@pipe@{sex}_a@average@base", "base" },
}

-- What a tobacconist sells (place type tobacconist), and the account it takes.
Config.shop = {
	account = "cash",
	items = {
		{ name = "cigarette_pack", price = 12 },
		{ name = "cigarillo_box", price = 30 },
		{ name = "cigar", price = 25 },
		{ name = "pipe", price = 60 },
		{ name = "pipe_tobacco", price = 6 },
		{ name = "rolling_papers", price = 2 },
		{ name = "blunt_wrap", price = 4 },
		{ name = "lighter", price = 3 },
	},
}

-- What players read. {words in braces} are filled in: keep them as they are.
Config.text = {
	en = {
		shop = "Tobacconist",
		shopPrompt = "Browse",
		shopHelp = "Cigarettes, cigars, papers and lighters",
		howMany = "How many?",
		count = "Count",
		bought = "You bought {count} x {item} for {price}.",
		walkedAway = "You walked away.",
		lighting = "Lighting the {item}",
		lit = "{feel}",
		litWeed = "{feel}. ({purity}% pure{effects})",
		noLighter = "You need something to light it with.",
		already = "You're already smoking. /putout to stop.",
		notLit = "You aren't smoking anything.",
		burntOut = "Your {item} burnt out.",
		putOut = "You put out the {item}.",
		stopped = "You put it away.",
		unable = "Not like this.",
		slowDown = "One moment.",
		rolling = "Rolling",
		rollWhat = "Roll from which weed?",
		purityRow = "{purity}% pure{effects}",
		noWeed = "You need {count} x {item} for that.",
		rolled = "You rolled {count} x {item}.",
		fillWhat = "Fill the pipe with",
		nothingFor = "You have nothing to smoke in it.",
		opened = "You open it: {count} x {item}.",
		munchies = "You could eat something.",
		crave = "You could really use a smoke.",
		smell = "You smell weed around here.",
		passLabel = "Pass what you smoke",
		passHelp = "To the nearest person",
		passNobody = "There's nobody to pass it to.",
		passAsk = "{name} passes you a {item}.",
		passAskText = "Take a hit?",
		passNo = "They don't want it.",
		passBusy = "They're smoking already.",
		passed = "You passed the {item}.",
		got = "You took the {item}.",
		poor = "You don't have the money.",
		heavy = "You can't carry that.",
		gone = "You don't have that any more.",
		failed = "That didn't work. Check before trying again.",
		buyReason = "Tobacconist",
		putoutHelp = "Put out what you smoke",
		passCommandHelp = "Pass what you smoke to the nearest person",
		smokes = {
			cigarette = { "Cigarette", "A drag of smoke" },
			cigarillo = { "Cigarillo", "Sweet smoke" },
			cigar = { "Cigar", "Slow and rich" },
			pipe = { "Pipe", "An old man's smoke" },
			joint = { "Joint", "Mellow" },
			blunt = { "Blunt", "Heavy and slow" },
			bowl = { "Bowl", "Mellow" },
		},
		items = {
			cigarette = { "Cigarette", "One, loose." },
			cigarillo = { "Cigarillo", "Thin, sweet, with a wooden tip." },
			cigar = { "Cigar", "Hand rolled, in a tube." },
			pipe_tobacco = { "Pipe tobacco", "A pouch, cherry scented." },
			joint = { "Joint", "Rolled tight." },
			blunt = { "Blunt", "Fat, in a leaf wrap." },
			cigarette_pack = { "Pack of cigarettes", "Twenty, still sealed." },
			cigarillo_box = { "Box of cigarillos", "Ten, in a tin." },
			rolling_papers = { "Rolling papers", "Thin, for one joint each." },
			blunt_wrap = { "Blunt wrap", "A tobacco leaf, for one blunt." },
			pipe = { "Pipe", "Briar wood. Fill it with tobacco or weed." },
		},
	},
	fr = {
		shop = "Bureau de tabac",
		shopPrompt = "Regarder",
		shopHelp = "Cigarettes, cigares, feuilles et briquets",
		howMany = "Combien ?",
		count = "Nombre",
		bought = "Vous avez acheté {count} x {item} pour {price}.",
		walkedAway = "Vous vous êtes éloigné.",
		lighting = "Vous allumez : {item}",
		lit = "{feel}",
		litWeed = "{feel}. (pur à {purity} %{effects})",
		noLighter = "Il vous faut de quoi l'allumer.",
		already = "Vous fumez déjà. /putout pour arrêter.",
		notLit = "Vous ne fumez rien.",
		burntOut = "Fini : {item}.",
		putOut = "Vous éteignez : {item}.",
		stopped = "Vous le rangez.",
		unable = "Pas comme ça.",
		slowDown = "Un instant.",
		rolling = "Vous roulez",
		rollWhat = "Rouler avec quelle herbe ?",
		purityRow = "Pure à {purity} %{effects}",
		noWeed = "Il vous faut {count} x {item} pour ça.",
		rolled = "Vous avez roulé {count} x {item}.",
		fillWhat = "Remplir la pipe avec",
		nothingFor = "Vous n'avez rien à fumer dedans.",
		opened = "Vous l'ouvrez : {count} x {item}.",
		munchies = "Vous mangeriez bien quelque chose.",
		crave = "Vous avez vraiment envie d'une cigarette.",
		smell = "Ça sent l'herbe par ici.",
		passLabel = "Faire tourner",
		passHelp = "À la personne la plus proche",
		passNobody = "Il n'y a personne à qui le passer.",
		passAsk = "{name} vous fait tourner : {item}.",
		passAskText = "Une taffe ?",
		passNo = "Ça ne l'intéresse pas.",
		passBusy = "Cette personne fume déjà.",
		passed = "Vous avez fait tourner : {item}.",
		got = "Vous prenez : {item}.",
		poor = "Vous n'avez pas l'argent.",
		heavy = "Vous ne pouvez pas porter ça.",
		gone = "Vous ne l'avez plus.",
		failed = "Ça n'a pas marché. Vérifiez avant de réessayer.",
		buyReason = "Bureau de tabac",
		putoutHelp = "Éteindre ce que vous fumez",
		passCommandHelp = "Faire tourner à la personne la plus proche",
		smokes = {
			cigarette = { "Cigarette", "Une bouffée" },
			cigarillo = { "Cigarillo", "Une fumée sucrée" },
			cigar = { "Cigare", "Lent et riche" },
			pipe = { "Pipe", "Une fumée d'autrefois" },
			joint = { "Joint", "Détendu" },
			blunt = { "Blunt", "Lourd et lent" },
			bowl = { "Douille", "Détendu" },
		},
		items = {
			cigarette = { "Cigarette", "Une seule, à l'unité." },
			cigarillo = { "Cigarillo", "Fin, sucré, avec un embout en bois." },
			cigar = { "Cigare", "Roulé à la main, en tube." },
			pipe_tobacco = { "Tabac à pipe", "Une blague, parfum cerise." },
			joint = { "Joint", "Bien roulé." },
			blunt = { "Blunt", "Gros, dans une feuille de tabac." },
			cigarette_pack = { "Paquet de cigarettes", "Vingt, encore scellé." },
			cigarillo_box = { "Boîte de cigarillos", "Dix, dans une boîte en fer." },
			rolling_papers = { "Feuilles à rouler", "Fines, une par joint." },
			blunt_wrap = { "Feuille de blunt", "Une feuille de tabac, pour un blunt." },
			pipe = { "Pipe", "En bruyère. À remplir de tabac ou d'herbe." },
		},
	},
}
