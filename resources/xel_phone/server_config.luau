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
-- The five phones the game has. The model is the shape alone; the tint, a whole number from 0 to 23, is the colour: of the
-- whole body on the large one, of the back and a thin edge around the glass on the others. From 5 on they are the same on all five: 5 black with
-- a gold edge, 6 black, 7 amber, 8 black, 9 silver, 10 white, 11 cream, 12 bronze, 13 turquoise, 14 royal blue, 15 navy, 16 apple
-- green, 17 dark green, 18 yellow, 19 red-orange, 20 dusty pink, 21 lilac, 22 pale pink, 23 magenta (darker on the pro: 13
-- teal, 23 plum). From 0 to 4:
--   large, classic  0 blue   1 light green  2 orange  3 pale yellow  4 beige
--   edge            0 black  1 royal blue   2 green   3 silver       4 cream
--   pro             0 blue   1 light green  2 copper  3 olive        4 taupe
--   slim            0 black  1 indigo       2 khaki   3 pink         4 dark grey
Config.looks = {
	large = { model = "27ff07a669b198f4", tint = 0 },
	classic = { model = "63dcbe3a4dd2be9c", tint = 6 }, -- with a home button
	edge = { model = "e9ff829ea8026027", tint = 0 }, -- all screen, a camera hole in the glass
	pro = { model = "a2690c9f7f092251", tint = 9 },
	slim = { model = "327045f4eaa2af0a", tint = 0 }, -- long and thin
}

Config.sim = {
	item = "simcard", -- the item a number lives on: who carries it has the number
	weight = 5, -- grams
	first = true, -- everyone gets one, once, as soon as they carry a phone
	-- A new card with the same number, contacts, messages and calls, for the line's holder: the character the number was
	-- first given to. The old card is blocked for good. Shops with a line { service = "xel_phone" } offer it.
	replace = {
		enabled = true,
		price = 50,
		accounts = { "cash", "bank" }, -- how one may pay, in the order shown
		reach = 5, -- metres from the shop
		rate = { 4, 60 }, -- how many tries, in how many seconds, for one person
	},
	transfer = true, -- at the same counter, the holder can hand the line over for good: both say yes
	transferReach = 4, -- metres between the two
}

-- Taking a phone or a SIM card off somebody with their hands up, tied up, cuffed or down. Nothing else of their pockets.
Config.theft = {
	enabled = true,
	phones = true,
	sims = true,
	reach = 1.8, -- metres
	ms = 3000, -- how long it takes
	pause = 15, -- seconds between two tries by the same player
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
	threads = 60, -- conversations kept on one SIM with contacts and people one wrote to: the oldest goes as one writes to somebody new
	strangers = 15, -- and with anybody else. The phone shows 24 in all: fewer than that
	first = { 8, 600 }, -- first messages to people who don't know the sender, whichever card they write with
	page = 30,
}

Config.calls = {
	enabled = true, -- by voice: needs the platform's own `voice` resource
	ring = 25, -- seconds
	how = "phone", -- the voices sound like a phone. "talk": plain, for a platform that doesn't know the word
	rate = { 6, 60 },
	log = 50, -- calls kept on one SIM
	strangers = 15, -- and missed calls from people one doesn't know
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
	commentsEach = 20, -- of those, by one person who isn't its author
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
	network = 8, -- and of the players' network (likes, comments, follows), beside those. The phone shows 11 in all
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
		simBlockedLabel = "Blocked SIM card",
		simBlocked = "This SIM card is blocked: its number was moved to a new card.",
		phoneUsed = "This is the phone you take out now.",

		deskTitle = "My phone lines",
		deskAbout = "A lost card replaced, with the same number, or a line handed over",
		noLine = "No phone line is in your name.",
		carried = "On you",
		inBag = "In your bag",
		bagTitle = "Your card is in your bag",
		bagAsk = "The card of {number} is in your bag, and it works. Put it in your pockets and your phone has its number again: that is free. Pay {price} for a new card all the same? The one in your bag would stop working for good.",
		replaceCash = "New card, pay in cash",
		replaceBank = "New card, pay by bank",
		replaceAbout = "Same number, contacts and messages. The old card stops working for good",
		replaceReason = "New SIM card: {number}",
		replaceDone = "Your new card has the number {number}. The old one is blocked.",
		transferLine = "Hand the line over",
		transferAbout = "To someone here, for good",
		transferTitle = "Hand a phone line over",
		transferAsk = "Give the line {number} to {name} for good? Its card, contacts, messages and calls go with it, and you can't get it back.",
		transferText = "{name} wants to give you the phone line {number}, with its card. It will be in your name. Accept?",
		transferDone = "The line {number} isn't yours any more.",
		transferGot = "The line {number} is in your name now.",

		theft = "Take their phone or SIM card",
		theftAbout = "From someone with their hands up, tied up, cuffed or down.",
		theftTitle = "What to take",
		theftTaking = "Looking for a phone",
		theftWarned = "{name} is going for your phone.",
		theftNobody = "Nobody here is unable to stop you.",
		theftNothing = "They have no phone or SIM card.",
		theftStopped = "You let go.",
		theftTaken = "You took: {item}.",
		theftLost = "{name} took this from you: {item}.",

		giveNumber = "Give my number",
		shareTitle = "A phone number",
		shareText = "{name} wants to give you this number: {contact}, {number}. Keep it?",
		shareAsked = "You offer {name} a number.",
		shareKept = "{name} kept the number.",
		shareRefused = "{name} doesn't want the number.",
		shareSaved = "{contact} is in your contacts.",

		messageFrom = "Message from {name}: {text}",
		photoFrom = "{name} sent you a photo",
		callFrom = "{name} is calling you. Take out your phone to answer",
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
			sim_blocked = "Your SIM card is blocked: its number was moved to a new card.",
			sim_in_bag = "Your SIM card is in your bag. Put it in your pockets: the phone needs it there.",
			not_holder = "This line isn't in your name.",
			have_card = "You have this line's card on you, and it works.",
			no_card = "One of you needs the line's card. A lost one has to be replaced first.",
			walked_away = "You walked away.",
			not_enough_money = "You can't afford that.",
			no_room = "There is no room in the pockets.",
			too_heavy = "That is too heavy to carry.",
			slow_down = "Not so fast.",
			too_many_new = "You wrote to many new people. Wait a few minutes before the next one.",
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
		simBlockedLabel = "Carte SIM bloquée",
		simBlocked = "Cette carte SIM est bloquée : son numéro est passé sur une nouvelle carte.",
		phoneUsed = "C'est ce téléphone que vous sortez maintenant.",

		deskTitle = "Mes lignes de téléphone",
		deskAbout = "Une carte perdue remplacée, avec le même numéro, ou une ligne cédée",
		noLine = "Aucune ligne de téléphone n'est à votre nom.",
		carried = "Sur vous",
		inBag = "Dans votre sac",
		bagTitle = "Votre carte est dans votre sac",
		bagAsk = "La carte du {number} est dans votre sac, et elle marche. Mettez-la dans vos poches et votre téléphone retrouve son numéro : c'est gratuit. Payer quand même {price} pour une nouvelle carte ? Celle de votre sac ne marcherait plus jamais.",
		replaceCash = "Nouvelle carte, en liquide",
		replaceBank = "Nouvelle carte, par la banque",
		replaceAbout = "Même numéro, mêmes contacts et messages. L'ancienne carte ne marchera plus jamais",
		replaceReason = "Nouvelle carte SIM : {number}",
		replaceDone = "Votre nouvelle carte a le numéro {number}. L'ancienne est bloquée.",
		transferLine = "Céder la ligne",
		transferAbout = "À quelqu'un ici, pour de bon",
		transferTitle = "Céder une ligne de téléphone",
		transferAsk = "Donner la ligne {number} à {name} pour de bon ? Sa carte, ses contacts, ses messages et ses appels partent avec, et vous ne pourrez pas la reprendre.",
		transferText = "{name} veut vous céder la ligne {number}, avec sa carte. Elle sera à votre nom. Accepter ?",
		transferDone = "La ligne {number} n'est plus à vous.",
		transferGot = "La ligne {number} est maintenant à votre nom.",

		theft = "Prendre son téléphone ou sa SIM",
		theftAbout = "À quelqu'un qui lève les mains, ligoté, menotté ou à terre.",
		theftTitle = "Quoi prendre",
		theftTaking = "Vous cherchez un téléphone",
		theftWarned = "{name} cherche votre téléphone.",
		theftNobody = "Personne ici n'est hors d'état de vous arrêter.",
		theftNothing = "Cette personne n'a ni téléphone ni carte SIM.",
		theftStopped = "Vous lâchez prise.",
		theftTaken = "Vous avez pris : {item}.",
		theftLost = "{name} vous a pris : {item}.",

		giveNumber = "Donner mon numéro",
		shareTitle = "Un numéro de téléphone",
		shareText = "{name} veut vous donner ce numéro : {contact}, {number}. Le garder ?",
		shareAsked = "Vous proposez un numéro à {name}.",
		shareKept = "{name} a gardé le numéro.",
		shareRefused = "{name} ne veut pas du numéro.",
		shareSaved = "{contact} est dans vos contacts.",

		messageFrom = "Message de {name} : {text}",
		photoFrom = "{name} vous a envoyé une photo",
		callFrom = "{name} vous appelle. Sortez votre téléphone pour répondre",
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
			sim_blocked = "Votre carte SIM est bloquée : son numéro est passé sur une nouvelle carte.",
			sim_in_bag = "Votre carte SIM est dans votre sac. Mettez-la dans vos poches : le téléphone en a besoin là.",
			not_holder = "Cette ligne n'est pas à votre nom.",
			have_card = "Vous avez sur vous la carte de cette ligne, et elle marche.",
			no_card = "L'un de vous doit avoir la carte de la ligne. Perdue, il faut d'abord la remplacer.",
			walked_away = "Vous vous êtes éloigné.",
			not_enough_money = "Vous n'avez pas de quoi payer.",
			no_room = "Il n'y a plus de place dans les poches.",
			too_heavy = "C'est trop lourd à porter.",
			slow_down = "Pas si vite.",
			too_many_new = "Vous avez écrit à beaucoup de nouvelles personnes. Attendez quelques minutes avant la suivante.",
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
