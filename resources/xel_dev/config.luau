-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Settings of xel_dev. `restart xel_dev` after a change.
--
-- The dev menu is for who makes the server: /dev, or /admin, Dev mode. On a server full of players it costs nothing while
-- nobody has it open, but it can do anything, so give it to people you would give the server to.

Config = {
	locale = nil, -- nil: the language of xel_core. Or a table of Config.text below: "en", "fr"

	-- Who may: a permission of xel_core/config/permissions.luau. Nobody has "dev" unless you give it to their group, but for
	-- the owner, who has everything.
	permission = "dev",

	-- What "Give me the test kit" gives: {item, how many}, and cash.
	kit = { { "water", 2 }, { "bread", 2 }, { "phone", 1 }, { "duffelbag", 1 }, { "pistol", 1 }, { "knife", 1 }, { "rope", 1 }, { "handcuffs", 1 } },
	cash = 1000,

	-- Things to hold while a gesture plays: what it is called and its model's number.
	things = {
		{ "Duffel bag", "cc8b2ec5037e818d" },
		{ "Rucksack", "57147a01fdd70491" },
		{ "Briefcase", "8cf931304f7cc9b1" },
		{ "Bottle", "cd3cde49d1a9d19c" },
		{ "Phone", "27ff07a669b198f4" },
	},
	hand = 371, -- the bone of the right hand
}

-- What the menu says. {words in braces} are filled in: keep them as they are.
Config.text = {
	en = {
		help = "The dev menu: tests, errors, scripts, tryouts",
		title = "Dev mode",
		running = "{n} scripts run, {e} errors since {t}",
		notNow = "Only for who makes this server.",

		tests = "Tests", testsAbout = "Buttons your scripts have put here",
		testsNone = "None yet. xel_dev_tests/tests.luau says how.",
		testsAgain = "Load the tests again", testsAgainAbout = "After a change to xel_dev_tests/tests.luau",
		testDone = "{name}: done.", testFailed = "{name}: {why}", testGone = "That script doesn't run any more.",

		panel = "Live panel", panelAbout = "Where you are, what you hold and drive, and how the server does",
		watch = "Show what happens", watchAbout = "Money, items, places, vehicles and work, as scripts hear of it",
		tellErrors = "Tell me about errors", tellErrorsAbout = "The moment a script of the server or of any player's game fails",
		on = "On", off = "Off",

		errors = "Errors", errorsAbout = "Since the dev menu was started, the latest first", errorsNone = "None. Good.",
		server = "server", game = "{who}'s game", times = "{n} times, last {t}",
		print = "Write it to the server's window", printed = "It is in the server's window.",
		forget = "Forget it", forgetAll = "Forget them all", bugs = "All bug reports", bugsAbout = "/bugs: what testers report, and older errors",

		scripts = "Scripts", scriptsAbout = "Restart, stop and start them without leaving the game",
		runs = "runs", stopped = "stopped", restart = "Restart", stop = "Stop", start = "Start",
		another = "One that isn't here", anotherAbout = "A new folder in resources, by its name", name = "Name of its folder",
		sure = "{name}?", sureCore = "Everyone's character is loaded again, and menus close.", sureOther = "It belongs to the platform, and others may need it.",
		okAgain = "{name} runs, without errors.", badAgain = "{name} runs, with {n} errors.", notUp = "{name} doesn't run. The server's window says why.",
		stillOld = "The new {name} has a mistake, so the old one goes on. The server's window says where.", down = "{name} is stopped.",
		badName = "Letters, digits, _ and - only.",

		try = "Try things out", tryAbout = "Gestures, things in the hand, the bag on the back, messages",
		gestures = "Gestures of XEL", gesturesAbout = "What config/anims.luau has", clips = "Clips of the game", clipsAbout = "For bags and robberies: not used yet",
		byName = "A clip by its name", dict = "Dictionary", clip = "Clip", keptClips = "Kept", keptNone = "Nothing kept yet",
		again = "Play it again", stopIt = "Stop it", mode = "How", once = "once, to its end", loop = "again and again",
		length = "How long", whole = "all of it", seconds = "{n} s", inHand = "In the right hand", nothing = "nothing", model = "Number of a model, 16 characters",
		keep = "Keep it", unkeep = "Don't keep it", kept = "Kept: Try things out, Kept.", next = "The next one", before = "The one before", line = "As a line for a config",
		plays = "It plays.", playsNot = "The game doesn't play it: {why}",
		back = "The bag on the back", backAbout = "Find where it hangs well, then copy the line", backNot = "The platform can't hang things on people yet: after p11.201",
		backOn = "Hang it there again", backOff = "Take it off", bone = "Bone", backFailed = "It doesn't hang: {why}",
		screens = "Messages and forms", screensAbout = "One of each, to see how they look",
		info = "A message", success = "Good news", warning = "A warning", error = "Bad news", question = "A question", form = "A form", bar = "A bar that fills", sample = "It looks like this.",

		me = "My character", meAbout = "Remember it, do anything, put it back",
		remember = "Remember me as I am", rememberAbout = "Pockets, bag, money, work, hunger, place", remembered = "Remembered. Do what you like.",
		putBack = "Put everything back", putBackAbout = "As it was {t}. Food and rounds you gave away stay away", putDone = "Everything is as it was.", putFailed = "That didn't work: {why}",
		dontPut = "Keep it as it is now", dontPutAbout = "Forgets what was remembered",
		kit = "Give me the test kit", kitDone = "Given: {list}", hungry = "Hungry and thirsty", fed = "Fed", downNow = "Down, as if hurt", up = "Up again",
		cuffs = "Handcuffs", fillWheel = "Every weapon into the wheel", emptyHand = "Empty my hand",

		look = "Look into", lookAbout = "What XEL knows about a player or a place", mine = "Myself", nearestPlayer = "The nearest player", nobody = "Nobody is near.",
		places = "Places near me", metres = "{n} m", go = "Go there", all = "Write all of it to the server's window",
		who = "Who", money = "Money", metadata = "What is known of them", pockets = "Pockets", empty = "empty",
	},
	fr = {
		help = "Le menu développeur : tests, erreurs, scripts, essais",
		title = "Mode développeur",
		running = "{n} scripts tournent, {e} erreurs depuis {t}",
		notNow = "Réservé à qui fait ce serveur.",

		tests = "Tests", testsAbout = "Les boutons que vos scripts ont mis ici",
		testsNone = "Aucun pour l'instant. xel_dev_tests/tests.luau explique comment.",
		testsAgain = "Recharger les tests", testsAgainAbout = "Après un changement de xel_dev_tests/tests.luau",
		testDone = "{name} : terminé.", testFailed = "{name} : {why}", testGone = "Ce script ne tourne plus.",

		panel = "Panneau en direct", panelAbout = "Où vous êtes, ce que vous tenez et conduisez, et l'état du serveur",
		watch = "Montrer ce qui se passe", watchAbout = "Argent, objets, lieux, véhicules et travail, comme les scripts l'apprennent",
		tellErrors = "Me dire les erreurs", tellErrorsAbout = "Dès qu'un script du serveur ou du jeu d'un joueur échoue",
		on = "Oui", off = "Non",

		errors = "Erreurs", errorsAbout = "Depuis le démarrage de ce menu, la dernière d'abord", errorsNone = "Aucune. Bien.",
		server = "serveur", game = "jeu de {who}", times = "{n} fois, la dernière {t}",
		print = "L'écrire dans la fenêtre du serveur", printed = "C'est dans la fenêtre du serveur.",
		forget = "L'oublier", forgetAll = "Tout oublier", bugs = "Tous les rapports", bugsAbout = "/bugs : ce que signalent les testeurs, et les erreurs plus anciennes",

		scripts = "Scripts", scriptsAbout = "Les redémarrer, arrêter et démarrer sans quitter le jeu",
		runs = "tourne", stopped = "arrêté", restart = "Redémarrer", stop = "Arrêter", start = "Démarrer",
		another = "Un qui n'est pas là", anotherAbout = "Un nouveau dossier de resources, par son nom", name = "Nom de son dossier",
		sure = "{name} ?", sureCore = "Le personnage de chacun est rechargé, et les menus se ferment.", sureOther = "Il vient de la plateforme, et d'autres peuvent en avoir besoin.",
		okAgain = "{name} tourne, sans erreur.", badAgain = "{name} tourne, avec {n} erreurs.", notUp = "{name} ne tourne pas. La fenêtre du serveur dit pourquoi.",
		stillOld = "Le nouveau {name} a une faute, donc l'ancien continue. La fenêtre du serveur dit où.", down = "{name} est arrêté.",
		badName = "Lettres, chiffres, _ et - seulement.",

		try = "Essayer", tryAbout = "Gestes, objets en main, le sac sur le dos, messages",
		gestures = "Gestes de XEL", gesturesAbout = "Ceux de config/anims.luau", clips = "Animations du jeu", clipsAbout = "Pour les sacs et les vols : pas encore utilisées",
		byName = "Une animation par son nom", dict = "Dictionnaire", clip = "Animation", keptClips = "Gardées", keptNone = "Rien de gardé",
		again = "La rejouer", stopIt = "L'arrêter", mode = "Comment", once = "une fois, jusqu'au bout", loop = "en boucle",
		length = "Durée", whole = "en entier", seconds = "{n} s", inHand = "Dans la main droite", nothing = "rien", model = "Numéro d'un modèle, 16 caractères",
		keep = "La garder", unkeep = "Ne plus la garder", kept = "Gardée : Essayer, Gardées.", next = "La suivante", before = "La précédente", line = "En ligne pour une config",
		plays = "Elle se joue.", playsNot = "Le jeu ne la joue pas : {why}",
		back = "Le sac sur le dos", backAbout = "Trouvez où il tombe bien, puis copiez la ligne", backNot = "La plateforme ne peut encore rien accrocher aux gens : après p11.201",
		backOn = "L'y accrocher de nouveau", backOff = "L'enlever", bone = "Os", backFailed = "Il ne tient pas : {why}",
		screens = "Messages et formulaires", screensAbout = "Un de chaque, pour voir leur allure",
		info = "Un message", success = "Bonne nouvelle", warning = "Un avertissement", error = "Mauvaise nouvelle", question = "Une question", form = "Un formulaire", bar = "Une barre qui se remplit", sample = "Cela ressemble à ceci.",

		me = "Mon personnage", meAbout = "Le retenir, tout essayer, le remettre",
		remember = "Me retenir comme je suis", rememberAbout = "Poches, sac, argent, travail, faim, endroit", remembered = "C'est retenu. Faites ce que vous voulez.",
		putBack = "Tout remettre", putBackAbout = "Comme c'était {t}. La nourriture et les balles données ne reviennent pas", putDone = "Tout est comme avant.", putFailed = "Cela n'a pas marché : {why}",
		dontPut = "Laisser comme maintenant", dontPutAbout = "Oublie ce qui était retenu",
		kit = "Me donner le lot de test", kitDone = "Donné : {list}", hungry = "Faim et soif", fed = "Rassasié", downNow = "À terre, comme blessé", up = "Debout",
		cuffs = "Menottes", fillWheel = "Toutes les armes dans la roue", emptyHand = "Vider ma main",

		look = "Regarder", lookAbout = "Ce que XEL sait d'un joueur ou d'un lieu", mine = "Moi-même", nearestPlayer = "Le joueur le plus proche", nobody = "Personne n'est près.",
		places = "Les lieux près de moi", metres = "{n} m", go = "Y aller", all = "Tout écrire dans la fenêtre du serveur",
		who = "Qui", money = "Argent", metadata = "Ce qu'on sait d'eux", pockets = "Poches", empty = "vide",
	},
}
