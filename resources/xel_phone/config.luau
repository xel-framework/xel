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

	network = true, -- the players' network, on the phone's own feed. To post: its first entry, or a photo of the gallery
	messages = true, -- conversations and contacts, on the phone's own messages screen
	-- Stock apps taken off the phone, by id, so that yours fit: its home screen shows 16 tiles. Those here do nothing on a server,
	-- or crash the game: contacts, fitness, scooters, rides, houses for sale, calls to strangers. The stock gallery, feed and
	-- messages go by themselves while ours are there.
	hide = { "daaf4950", "00945ad8", "bb08193c", "c703db5f", "67158214", "c55f9698" },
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
		failed = "It didn't work. Try again.",
		sent = "Sent",
		givenUp = "Nothing sent",
		send = "Send (Enter)",
		notices = "Notifications",
		clearNotices = "Clear all",
		noNotices = "Nothing new",
		photos = "Photos",
		myPhotos = "My photos",
		noPhotos = "No photos yet",
		deletePhotos = "Delete a photo",
		takePhoto = "Keep a photo",
		photoKept = "It is in your photos. New post takes it with it.",
		photoDeleted = "Photo deleted.",
		postThis = "Post it",
		deleteThis = "Delete it",
		newPost = "New post",
		newPostHint = "Choose it to write. A photo you just took goes with it.",
		postText = "Post",
		photoText = "Words for the photo",
		posted = "Posted.",
		handle = "Your name on the network",
		comment = "Comment",
		commentHint = "The button beside the phone writes yours.",
		commentText = "Comment",
		messages = "Messages",
		newMessage = "New message",
		newMessageHint = "To a contact or a number",
		allMessages = "‹ Messages",
		contacts = "Contacts",
		myNumber = "My number:",
		newContact = "New contact",
		contactName = "Name of the contact",
		contactNumber = "Number",
		contactKept = "Contact saved.",
		noNumber = "No number",
		to = "To (name or number)",
		write = "Write",
		you = "You:",
		photo = "Photo",
		when = "%m/%d, %H:%M", -- month, day, hour, minute
	},
	fr = {
		back = "‹ Retour",
		more = "Suite »",
		nothing = "Rien ici",
		network = "Réseau",
		wait = "Un instant...",
		route = "L'itinéraire est sur votre carte.",
		noRoute = "La carte ne peut pas montrer le chemin.",
		failed = "Ça n'a pas marché. Réessayez.",
		sent = "Envoyé",
		givenUp = "Rien d'envoyé",
		send = "Envoyer (Entrée)",
		notices = "Notifications",
		clearNotices = "Tout effacer",
		noNotices = "Rien de nouveau",
		photos = "Photos",
		myPhotos = "Mes photos",
		noPhotos = "Pas encore de photo",
		deletePhotos = "Supprimer une photo",
		takePhoto = "Garder une photo",
		photoKept = "Elle est dans vos photos. Une publication la prend avec elle.",
		photoDeleted = "Photo supprimée.",
		postThis = "Publier",
		deleteThis = "Supprimer",
		newPost = "Nouvelle publication",
		newPostHint = "Choisissez-la pour écrire. Une photo que vous venez de prendre part avec.",
		postText = "Publication",
		photoText = "Légende de la photo",
		posted = "Publié.",
		handle = "Votre nom sur le réseau",
		comment = "Commenter",
		commentHint = "Le bouton à côté du téléphone écrit le vôtre.",
		commentText = "Commentaire",
		messages = "Messages",
		newMessage = "Nouveau message",
		newMessageHint = "À un contact ou un numéro",
		allMessages = "‹ Messages",
		contacts = "Contacts",
		myNumber = "Mon numéro :",
		newContact = "Nouveau contact",
		contactName = "Nom du contact",
		contactNumber = "Numéro",
		contactKept = "Contact enregistré.",
		noNumber = "Pas de numéro",
		to = "À (nom ou numéro)",
		write = "Écrire",
		you = "Vous :",
		photo = "Photo",
		when = "%d/%m, %H:%M", -- day, month, hour, minute
	},
}
