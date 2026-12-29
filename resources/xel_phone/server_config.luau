-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Settings of the phone's server side: numbers, contacts, messages, calls, photos, the network and notices.
-- `restart xel_phone` after a change. Players' games never receive this file.

-- The items that are a phone, and how each looks in the hand: a name of Config.looks. An item can carry its own look in
-- its data instead, or its own tint alone: player:addItem("phone", 1, { look = "slim", tint = 6 }).
Config.phones = {
	phone = "classic",
	phone_classic = "classic",
	phone_blue = "large",
	phone_slim = "slim",
	phone_edge = "edge",
	phone_pro = "pro",
}
-- The five phones the game has. The model is the shape alone; the tint, a whole number from 0 to 23, is the colour. The
-- same number is another colour on another model. On the large one: 0 blue, 1 light green, 2 orange, 3 pale yellow, 4 beige,
-- 6 black, 7 amber, 9 grey, 10 white, 11 cream, 12 bronze, 13 turquoise, 14 royal blue, 15 navy, 16 apple green, 17 dark
-- green, 18 yellow, 19 red-orange, 20 dusty pink, 21 lilac, 22 pale pink, 23 magenta.
Config.looks = {
	large = { model = "27ff07a669b198f4", tint = 0 },
	classic = { model = "63dcbe3a4dd2be9c", tint = 0 }, -- with a home button
	edge = { model = "e9ff829ea8026027", tint = 0 }, -- all screen, a camera hole in the glass
	pro = { model = "a2690c9f7f092251", tint = 0 },
	slim = { model = "327045f4eaa2af0a", tint = 0 }, -- long and thin
}

Config.sim = {
	item = "simcard", -- the item a number lives on: who carries it has the number
	weight = 5, -- grams
	first = true, -- everyone gets one, once, as soon as they carry a phone
}

-- Each # is a digit drawn by the server, never 0 for the first. At least 4 of them; the rest stays as it is.
Config.numberFormat = "5##-####"

Config.contacts = {
	max = 100, -- on one SIM
	name = 30, -- letters
	blocked = 100, -- numbers one SIM can block
	reach = 4, -- metres, to share a number with somebody
	pause = 60, -- seconds before asking someone who said no again
}

-- rate = {how many, in how many seconds}, for one person
Config.messages = {
	length = 250, -- letters
	rate = { 10, 20 },
	history = 200, -- messages kept in a conversation, on each side
	keepDays = 60, -- days a message is kept; 0: for ever. What is gone gives its photo's room back
	threads = 60, -- conversations kept on one SIM: the oldest goes first
	page = 30,
}

Config.calls = {
	enabled = true, -- by voice: needs the platform's own `voice` resource
	ring = 25, -- seconds
	how = "phone", -- the voices sound like a phone. "talk": plain, for a platform that doesn't know the word
	rate = { 6, 60 },
	log = 50, -- calls kept on one SIM
	channel = 740000, -- voice channels from this one on: change it if another script uses them
}

-- Photos are kept in this resource's database, as the platform gives scripts no files. One takes about 400 KB there.
Config.photos = {
	width = 512, -- pixels, at most, and the height too. The phone shows nothing larger than 512
	bytes = 500000, -- of one picture, 700,000 at most
	perPlayer = 30, -- in the gallery, or still shown by a message or a post
	total = 700, -- MB for the whole server. The platform stops a database at 1 GB (`file_bytes` in server.toml)
	rate = { 6, 60 },
}

Config.social = {
	enabled = true,
	needSim = false, -- true: no network without a SIM card
	length = 300, -- letters of a post
	comment = 150,
	bio = 120,
	name = 30, -- letters of the name shown beside the handle
	posts = 50, -- posts kept for one account: the oldest goes first
	comments = 200, -- under one post
	postRate = { 5, 600 },
	commentRate = { 10, 60 },
	page = 10,
	reserved = { "admin", "staff", "moderator", "support", "server", "police", "official" }, -- handles nobody can take
	-- Who sees the reports (/phonereports) and can remove what others wrote: this staff group and those above it, and any
	-- group that has the permission. group = nil: only the permission.
	group = "mod",
	permission = "command.phonereports",
	hideAfter = 0, -- reports by different people that hide a post until the staff has looked. 0: never
}

Config.notices = {
	max = 40, -- kept for one person until read: the oldest goes first
	title = 60,
	text = 200,
	toast = true, -- the words on the screen too, when a message, a call or a notice comes
}

Config.reads = { 60, 10 } -- questions of one game that have no rate of their own: how many, in how many seconds
Config.log = true -- posts, removals and reports in the server's console. Private messages never are

-- What players read. {words in braces} are filled in: keep them as they are.
Config.serverText = {
	en = {
		simItem = "SIM card",
		simAbout = "A phone number. Whoever carries it has the number.",
		simLabel = "SIM card {number}",
		simUsed = "Your number is {number}.",
		simFirst = "You have a SIM card. Your number is {number}.",
		phoneUsed = "This is the phone you take out now.",

		giveNumber = "Give my number",
		shareTitle = "A phone number",
		shareText = "{name} wants to give you this number: {contact}, {number}. Keep it?",
		shareAsked = "You offer {name} a number.",
		shareKept = "{name} kept the number.",
		shareRefused = "{name} doesn't want the number.",
		shareSaved = "{contact} is in your contacts.",

		messageFrom = "Message from {name}: {text}",
		photoFrom = "{name} sent you a photo",
		callFrom = "{name} is calling you",
		missedCall = "You missed a call from {name}",

		liked = "@{handle} likes your post",
		commented = "@{handle} commented on your post",
		followed = "@{handle} follows you",
		removedTitle = "Removed by the staff",
		removedPost = "One of your posts broke the rules.",
		removedComment = "One of your comments broke the rules.",

		helpReports = "What players reported on the phone's network",
		reports = "Reports",
		noReports = "Nothing is reported.",
		reportCount = "{count} reports",
		reportPost = "Post",
		reportComment = "Comment",
		reportPhoto = "with a photo",
		reportRemove = "Remove it",
		reportKeep = "Leave it, and close the reports",
		reportSuspend = "Remove it, and suspend the account",
		reportDone = "Done.",
		helpRestore = "Gives a suspended account of the phone's network back: /phonerestore handle",
		restored = "@{handle} can write again.",
		noAccount = "No account is called that.",

		reasons = {
			not_ready = "The phone isn't ready yet.",
			unable = "You can't do that in your state.",
			no_phone = "You don't have a phone.",
			no_sim = "You don't have a SIM card.",
			slow_down = "Not so fast.",
			invalid = "That can't be done.",
			not_found = "It isn't there any more.",
			too_long = "That is too long.",
			empty = "Write something first.",
			full = "There is no room left.",
			unknown_number = "Nobody has this number.",
			exists = "You have that already.",
			yourself = "That is your own number.",
			too_far = "Nobody is close enough.",
			refused = "They said no.",
			busy = "They are busy.",
			they_cannot = "They can't take a number now.",
			unavailable = "They can't be reached.",
			off = "Your phone is off.",
			disabled = "This isn't available here.",
			too_big = "The picture is too big.",
			not_a_picture = "That isn't a picture.",
			expired = "It took too long. Try again.",
			no_account = "You don't have an account yet.",
			bad_handle = "3 to 20 letters, digits, dots or underscores.",
			taken = "This name is taken.",
			suspended = "Your account is suspended.",
			offline = "They left.",
			database = "That didn't work. Try again.",
			failed = "That didn't work. Try again.",
			timeout = "That didn't work. Try again.",
		},
	},
	fr = {
		simItem = "Carte SIM",
		simAbout = "Un numéro de téléphone. Le numéro est à qui porte la carte.",
		simLabel = "Carte SIM {number}",
		simUsed = "Votre numéro est le {number}.",
		simFirst = "Vous avez une carte SIM. Votre numéro est le {number}.",
		phoneUsed = "C'est ce téléphone que vous sortez maintenant.",

		giveNumber = "Donner mon numéro",
		shareTitle = "Un numéro de téléphone",
		shareText = "{name} veut vous donner ce numéro : {contact}, {number}. Le garder ?",
		shareAsked = "Vous proposez un numéro à {name}.",
		shareKept = "{name} a gardé le numéro.",
		shareRefused = "{name} ne veut pas du numéro.",
		shareSaved = "{contact} est dans vos contacts.",

		messageFrom = "Message de {name} : {text}",
		photoFrom = "{name} vous a envoyé une photo",
		callFrom = "{name} vous appelle",
		missedCall = "Appel manqué de {name}",

		liked = "@{handle} aime votre publication",
		commented = "@{handle} a commenté votre publication",
		followed = "@{handle} vous suit",
		removedTitle = "Retiré par l'équipe",
		removedPost = "Une de vos publications ne respectait pas les règles.",
		removedComment = "Un de vos commentaires ne respectait pas les règles.",

		helpReports = "Ce que les joueurs ont signalé sur le réseau du téléphone",
		reports = "Signalements",
		noReports = "Rien n'est signalé.",
		reportCount = "{count} signalements",
		reportPost = "Publication",
		reportComment = "Commentaire",
		reportPhoto = "avec une photo",
		reportRemove = "Retirer",
		reportKeep = "Laisser, et fermer les signalements",
		reportSuspend = "Retirer, et suspendre le compte",
		reportDone = "C'est fait.",
		helpRestore = "Rend un compte suspendu du réseau du téléphone : /phonerestore pseudo",
		restored = "@{handle} peut de nouveau écrire.",
		noAccount = "Aucun compte ne porte ce nom.",

		reasons = {
			not_ready = "Le téléphone n'est pas encore prêt.",
			unable = "Vous ne pouvez pas faire ça dans votre état.",
			no_phone = "Vous n'avez pas de téléphone.",
			no_sim = "Vous n'avez pas de carte SIM.",
			slow_down = "Pas si vite.",
			invalid = "C'est impossible.",
			not_found = "Ce n'est plus là.",
			too_long = "C'est trop long.",
			empty = "Écrivez d'abord quelque chose.",
			full = "Il n'y a plus de place.",
			unknown_number = "Personne n'a ce numéro.",
			exists = "Vous l'avez déjà.",
			yourself = "C'est votre propre numéro.",
			too_far = "Personne n'est assez près.",
			refused = "La réponse est non.",
			busy = "Cette personne est occupée.",
			they_cannot = "Cette personne ne peut pas prendre de numéro maintenant.",
			unavailable = "Votre correspondant n'est pas joignable.",
			off = "Votre téléphone est éteint.",
			disabled = "Ce n'est pas disponible ici.",
			too_big = "L'image est trop lourde.",
			not_a_picture = "Ce n'est pas une image.",
			expired = "C'était trop long. Réessayez.",
			no_account = "Vous n'avez pas encore de compte.",
			bad_handle = "De 3 à 20 lettres, chiffres, points ou tirets bas.",
			taken = "Ce nom est pris.",
			suspended = "Votre compte est suspendu.",
			offline = "Cette personne est partie.",
			database = "Ça n'a pas marché. Réessayez.",
			failed = "Ça n'a pas marché. Réessayez.",
			timeout = "Ça n'a pas marché. Réessayez.",
		},
	},
}
