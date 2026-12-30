-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Settings of xel_chat. `restart xel_chat` after a change.

Config = {
	locale = nil, -- nil: the language of xel_core. Or a table of Config.text below: "en", "fr"

	-- What a line without a command is: "near", speech heard by those around, or "ooc",
	-- out of character and to everyone.
	plain = "near",
	range = 20, -- metres speech, /me and /do carry
	length = 200, -- characters in one line
	pause = 2, -- seconds between two lines of the same player

	-- Against spam, in every line a player writes: speech, /me, /do, /ooc, whispers and /twt.
	-- spam = false: none of it, only `pause` and `length` above.
	spam = {
		lines = 6, -- at most this many lines in `within` seconds...
		within = 20,
		mute = 60, -- ...or they can't write for this many seconds
		again = 30, -- the same line as their last one, within this many seconds, is refused. false: allowed
		caps = 0.7, -- a line of 10 letters or more, more than 70 % capitals, is written in small letters. false: as typed
		flood = 5, -- a letter or sign more than 5 times in a row is cut to 5 ("noooooooo": "nooooo"). Digits stay. false: as typed
		links = true, -- a line with a web address (http, www., discord.gg) is refused. false: allowed
		staff = "helper", -- from this group of xel_core/config/permissions.luau up, never held. false: everyone is
	},

	fadeSeconds = 8, -- how long a line stays while the chat is closed
	-- A tag before the name of the staff: its colour for each group of xel_core/config/permissions.luau, its words in
	-- Config.text below. A group left out has none; tags = false: none at all.
	tags = { owner = "#e2563f", admin = "#e2563f", mod = "#4f8ad0", helper = "#5fae4c" },
	-- Where the tags show: out of character, in whispers, and in speech, /me and /do (those are in character: off).
	tagsIn = { ooc = true, whisper = true, near = false, me = false, ["do"] = false },
	tagCommand = true, -- /tag: the staff hide their own tag, or show it again. false: no /tag

	-- What each player may set in /ui, the tab Chat: the size of the text, the height of the chat, how long lines stay,
	-- whether they see the staff's tags. false for one: not offered, as the server has it. screen = false: no tab at all.
	screen = { size = true, height = true, fade = true, tags = true },

	-- /twt: a short public post, as on a phone's social app, read by everyone under the character's name.
	twt = {
		enabled = true, -- false: no /twt
		colour = "#1da1f2", -- of its tag
		pause = 15, -- seconds between two posts of the same player
		phone = false, -- true: only who carries a phone (an item whose name begins with "phone")
	},
	joinLeave = false, -- say when a character arrives or leaves
	log = true, -- write what is said in the server's console
}

Config.text = {
	en = {
		helpMe = "What you do, seen by those nearby: /me looks around",
		helpDo = "What can be seen or heard: /do The door is locked",
		helpOoc = "Out of character, to everyone",
		helpWhisper = "To one player, wherever they are",
		helpReply = "Answers the last one who whispered to you",
		helpPlayers = "Who is here",
		helpSay = "An announcement to everyone",
		helpClear = "Empties your chat",
		helpHelp = "The commands you may use, or how to use one: /help givecash",
		helpTag = "Hide or show your staff tag in the chat",
		tagHidden = "Your tag is hidden in the chat.",
		tagShown = "Your tag shows again in the chat.",
		tagNone = "You have no tag in the chat.",
		helpTwt = "A public post everyone reads, under your character's name: /twt Nice sunset on the beach",
		twtTag = "Twt",
		twtPhone = "You need a phone to post.",
		twtUnable = "Not now.",
		twtSoon = "Wait a moment before posting again.",
		-- The words of each group's tag. A group without words here shows its name.
		tags = { owner = "Owner", admin = "Admin", mod = "Mod", helper = "Helper" },

		choose = "Choose a character first.",
		tooLong = "That is too long: {max} characters at most.",
		slowDown = "One moment.",
		spamMuted = "Slow down: you can write again in {seconds} s.",
		spamAgain = "You just said that.",
		spamLink = "No web addresses in the chat.",
		nobody = "Nobody whispered to you yet.",
		gone = "They are not here any more.",
		yourself = "That is you.",
		online = "{count} here: {list}",
		joined = "{name} is here.",
		left = "{name} left.",
		commands = "Commands: {list}. More about one: /help <command>",
		unknown = "There is no command /{name}.",
		-- The page's own words.
		page = {
			placeholder_chat = "Say something to those nearby",
			placeholder_command = "Type a command",
			paste_again = "once more to paste",
			copy_again = "once more to copy",
			ooc = "OOC",
			whisper_from = "From {name}",
			whisper_to = "To {name}",
			server = "Announcement",
			-- The tab of /ui, in the menu of xel_core.
			options = "Chat",
			option_size = "Text size",
			option_height = "Height",
			option_fade = "Lines stay",
			option_tags = "Staff tags",
		},
	},
	fr = {
		helpMe = "Ce que vous faites, vu par ceux qui sont autour : /me regarde autour de lui",
		helpDo = "Ce qu'on peut voir ou entendre : /do La porte est fermée à clé",
		helpOoc = "Hors RP, à tout le monde",
		helpWhisper = "À un joueur, où qu'il soit",
		helpReply = "Répond au dernier qui vous a chuchoté",
		helpPlayers = "Qui est là",
		helpSay = "Une annonce à tout le monde",
		helpClear = "Vide votre chat",
		helpHelp = "Les commandes que vous pouvez utiliser, ou comment en utiliser une : /help givecash",
		helpTag = "Cacher ou montrer votre tag de l'équipe dans le chat",
		tagHidden = "Votre tag est caché dans le chat.",
		tagShown = "Votre tag se voit de nouveau dans le chat.",
		tagNone = "Vous n'avez pas de tag dans le chat.",
		helpTwt = "Un message public que tout le monde lit, sous le nom de votre personnage : /twt Beau coucher de soleil sur la plage",
		twtTag = "Twt",
		twtPhone = "Il vous faut un téléphone pour publier.",
		twtUnable = "Pas maintenant.",
		twtSoon = "Attendez un peu avant de publier de nouveau.",
		tags = { owner = "Fondateur", admin = "Admin", mod = "Modo", helper = "Assistant" },

		choose = "Choisissez d'abord un personnage.",
		tooLong = "C'est trop long : {max} caractères au plus.",
		slowDown = "Un instant.",
		spamMuted = "Doucement : vous pourrez écrire de nouveau dans {seconds} s.",
		spamAgain = "Vous venez de le dire.",
		spamLink = "Pas d'adresses web dans le chat.",
		nobody = "Personne ne vous a encore chuchoté.",
		gone = "Cette personne n'est plus là.",
		yourself = "C'est vous.",
		online = "{count} ici : {list}",
		joined = "{name} est là.",
		left = "{name} est parti.",
		commands = "Commandes : {list}. Pour en savoir plus : /help <commande>",
		unknown = "Il n'y a pas de commande /{name}.",
		page = {
			placeholder_chat = "Parlez à ceux qui sont autour",
			placeholder_command = "Tapez une commande",
			paste_again = "encore une fois pour coller",
			copy_again = "encore une fois pour copier",
			ooc = "HRP",
			whisper_from = "De {name}",
			whisper_to = "À {name}",
			server = "Annonce",
			options = "Chat",
			option_size = "Taille du texte",
			option_height = "Hauteur",
			option_fade = "Les lignes restent",
			option_tags = "Tags de l'équipe",
		},
	},
}
