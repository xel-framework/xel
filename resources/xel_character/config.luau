-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Settings of xel_character. `restart xel_character` after a change. Players never receive this file.

Config = {
	locale = nil, -- nil: the language of xel_core. Or a table of Config.text below: "en", "fr"

	-- A new character whose look is "Your own face" (xel_core/config/models.luau) starts here.
	-- false: only staff open it, with /face.
	onCreate = true,

	-- true: everyone makes their own face. A new character can only choose "Your own face", and one that has another look comes
	-- here the next time it plays, once. false: only who chooses it.
	everyone = false,

	-- What a barber and a tattoo parlour change, and what each new piece costs (0: free). A part left out isn't offered there.
	-- Taking off is free. Open one with /place add barber <name>, or /place add tattoo <name>.
	shops = {
		barber = { hair = 40, haircolor = 30, brows = 10, browscolor = 10, beard = 20, beardcolor = 15, lips = 15, liner = 15, shadow = 15, blush = 15,
			nails = 25, toenails = 25 },
		tattoo = { tattooface = 350, tattooneck = 250, tattooleft = 300, tattooright = 300, tattoohandl = 150, tattoohandr = 150, tattoochest = 400, tattooback = 500,
			tattoolegl = 300, tattoolegr = 300 },
	},

	-- What people wear on duty, by job (xel_core/config/jobs.luau), man and woman. `pieces` ("hash", or "hash:state") take the
	-- place of all their clothes but glasses, masks and jewellery; off duty they have their own back. Pieces that only one of
	-- the game's own people has need that person's model as `donor`: it is brought near for a moment, out of sight.
	-- {}: no uniforms.
	uniforms = {
		police = {
			m = { donor = "96146f1ca3588219", pieces = { "2ee324b7", "03b49e0f", "4efa7dce", "1f3f0430", "fd84964d", "831304ac" } },
			f = { donor = "9b6f23983acbef8a", pieces = { "be70fc2b", "c779d0e5", "6efb7834", "9c016b72", "2aba46fd" } },
		},
		ambulance = {
			m = { donor = "7462bbdceb2b8c3b", pieces = { "f70c339b", "32360ec2", "48af64c0", "a90d8b9a", "95a1ee51", "3e56f366:1e2f0834", "b330ca99" } },
			f = { donor = "8eb4dcf5d5e5a2d4", pieces = { "44e14540", "3cd13d07", "ddb7d8eb", "3ca91bba", "c6c39e46", "af1eea53", "531a7496", "ec97e4b8" } },
		},
	},

	-- true: about 15,000 more clothes, each of which only one of the game's street people has, on the character screen and in
	-- the clothes shop. They have no pictures yet, choosing one takes a few seconds, some don't fit, and THE OTHER PLAYERS
	-- DON'T SEE THEM until the platform can show them. Off again, who wears one gets an ordinary piece in its place.
	street = false,

	-- true: hats, glasses, masks, jewellery, watches and gloves are things in the pockets. Using one puts it on or takes it off,
	-- and one that is given, dropped or taken is no longer worn. Characters from before get the things for what they wear.
	-- false: they are only chosen on the screens.
	accessories = true,

	-- true: what the game's own stores sell of these comes to the pockets as the thing, at the game's price, where the platform can
	-- and with `money.game` in xel_core. false: those stores don't show them, as on any other server.
	racks = true,

	-- The bulletproof vest, an item: all there is of armour. `points`: what a new one stops, in the game's points; it is written in
	-- the vest, goes down with each hit, and at 0 the vest is gone. A vest from the clothes screens stops nothing. `m`, `f`: the
	-- piece one sees on a man and a woman, and the one of the police (`law`) on duty. false: no such item, and the game gives
	-- armour to whoever wears a vest, full again each time they dress.
	vest = {
		points = 50,
		m = { plain = "63eebfa8", law = "7e14276e" },
		f = { plain = "aa9decef", law = "4336720c" },
	},

	-- true: what somebody wears can be folded into one thing, with a name (the actions menu, or /fold <name>), given, kept in a boot,
	-- and put on again: what they wore then takes its place. Accessories stay on. false: no such item.
	outfits = true,

	-- What the police wear: badges, their vests and holsters. false: nobody chooses them for themselves, but /uniform has them
	-- for a job. true: anyone may. A badge gives no rights.
	-- Badges are among the clothes of `street` above.
	police = false,

	-- What is behind the people in the pictures of the character screen, the clothes shop and the barber: "purple" or "gray".
	background = "purple",

	-- The bag that hangs on the back of who wears these straps (a man's and a woman's), for everyone to see. Metres from
	-- the bone (up, forward and to the left), and degrees. {}: only the straps.
	bags = {
		{ straps = "fb3bd114 6e684b48", model = "cbc44c77a3df5b86", bone = "chest", offset = { x = 0.13, y = -0.14, z = 0 }, rotation = { x = 0, y = -89.5, z = 179 } }, -- leather
		{ straps = "b8574b4c 9e3016fe 569207c3 7448c450 58a80d0f 80a5efc3 50fe9075 634134fa c4bef6d4 c323f3a2", model = "57147a01fdd70491", bone = "chest", offset = { x = 0.15, y = -0.14, z = 0 }, rotation = { x = 0, y = -89.5, z = 179 } }, -- black
		{ straps = "8298dfc4 905b7b49 bd245606 cbd5f369 80fddc9a 47977d9f fff96e64 ce1c898f 98ed9f36 47ac7dcd", model = "73cf13e2cfb27510", bone = "chest", offset = { x = 0, y = -0.17, z = 0 }, rotation = { x = 0, y = 89.5, z = 0 } }, -- grey
		{ straps = "8ee47867 3577d960", model = "dd8ae069395a9438", bone = "chest", offset = { x = 0, y = -0.17, z = 0 }, rotation = { x = 0, y = 89.5, z = 0 } }, -- camouflage
		{ straps = "6712a9e4 82a060ff 93051361 6b58c409", model = "615f7a1275fb9e47", bone = "chest", offset = { x = 0.13, y = -0.14, z = 0 }, rotation = { x = 0, y = -89.5, z = 179 } }, -- brown
		{ straps = "645fa35e 3574d95e", model = "4584c807d535e753", bone = "chest", offset = { x = 0.13, y = -0.14, z = 0 }, rotation = { x = 0, y = -89.5, z = 179 } }, -- parachute
	},

	-- Our own badge, pinned over a jacket, a vest or a thick top, which cover the game's: the number the server says "xel_badge" is
	-- on when this resource starts (models/). false: the game's own, under the clothes.
	badge = "5a5aea37833b3d5e",

	drop = {}, -- pieces nobody may choose, by their hash: { ["c83bab95"] = true }
}

Config.text = {
	en = {
		title = "New character", ready = "Enter the city", keep = "Keep this face", old = "Your version of the multiplayer client can't make faces yet.",
		leave = "Leave", pay = "Pay {price}", bought = "Clothes", poor = "You don't have enough money.", saved = "It's you.", failed = "That didn't work. Try again in a moment.", away = "This one can't be shown right now.", beltTop = "A belt only goes with a top marked “Tucks in”. Choose one of those.", beltOver = "This belt doesn't fit under a jacket or a long vest. Take that off first.", command = "Opens the character screen for a player",
		face = "Face", skin = "Skin", hair = "Hair", haircolor = "Hair colour", brows = "Eyebrows", browscolor = "Eyebrow colour", beard = "Beard", beardcolor = "Beard colour",
		makeup = "Make-up", lips = "Lips", liner = "Eyeliner", shadow = "Eyeshadow", blush = "Blush", body = "Body", weight = "Weight", muscle = "Muscle", shoulders = "Shoulders", chest = "Chest", lift = "Chest height", belly = "Belly", arms = "Arms", forearms = "Forearms", hips = "Hips", butt = "Bottom", thighs = "Thighs", calves = "Calves",
		tattoos = "Tattoos", tattooface = "Face", tattooneck = "Neck", tattooleft = "Left arm", tattooright = "Right arm", tattoohandl = "Left hand", tattoohandr = "Right hand", tattoochest = "Chest", tattooback = "Back", tattoolegl = "Left leg", tattoolegr = "Right leg",
		outfit = "Outfit", top = "Top", jacket = "Jacket", dress = "One-piece", legs = "Trousers", socks = "Socks", shoes = "Shoes", gloves = "Gloves",
		extras = "Extras", hat = "Hat", glasses = "Glasses", mask = "Mask", neck = "Necklace", piercing = "Piercing", watch = "Watch", bracelet = "Bracelet", ring = "Ring", nails = "Nails", toenails = "Toenails",
		gear = "Gear", vest = "Vest", belt = "Belt and pouches", badge = "Badge", bag = "Backpack", mouth = "Teeth", teeth = "Teeth", grillz = "Grillz",
		barber = "Barber", barberPrompt = "Have your hair done", barberBought = "Barber",
		tattoo = "Tattoo parlour", tattooPrompt = "Get a tattoo", tattooBought = "Tattoos",
		uniform = "Put the uniform on or take it off", uniformOn = "In uniform.", uniformOff = "In your own clothes.",
		uniformKeep = "Keep this uniform", uniformKept = "The uniform is kept. Everyone in that job wears it on duty.", uniformForgotten = "That uniform is gone.",
		uniformNoJob = "No such job, or no such grade in it.", uniformCommand = "Puts together the uniform of a job: /uniform <job> [from grade] [off]",
		notOurs = "They can only do this for someone with a face of their own. Choose Change look in the list of characters.",
		wearAbout = "Use it to put it on or take it off.", wearNo = "That doesn't go on you.", wearBlank = "There is nothing to wear in this one.",
		wearUnder = "You will see it when you are out of uniform.", wearRoom = "Your pockets are full. Make some room first.", wearBusy = "Finish what you are doing first.",
		armour = "Bulletproof vest", armourAbout = "Use it to put it on or take it off. It stops bullets until it is worn out.", armourGone = "Your bulletproof vest is worn out.",
		pocketed = "Bought, and in your pockets: {what}.",
		lost = "Knocked off you, and back in your pockets: {what}.",
		outfitItem = "Folded outfit", outfitNamed = "Outfit: {name}", outfitAbout = "Use it to put it on. What you wear takes its place.", outfitOn = "You put on: {name}.",
		fold = "Fold my clothes", folded = "Folded and in your pockets: {name}.", foldNothing = "You only wear the simplest clothes.",
		foldCommand = "Folds what you wear into one thing: /fold [name]",
		page = {},
	},
	fr = {
		title = "Nouveau personnage", ready = "Entrer en ville", keep = "Garder ce visage", old = "Ta version du client multijoueur ne sait pas encore faire de visages.",
		leave = "Sortir", pay = "Payer {price}", bought = "Vêtements", poor = "Tu n'as pas assez d'argent.", saved = "C'est bien toi.", failed = "Ça n'a pas marché. Réessaie dans un instant.", away = "Impossible de montrer celui-là pour l'instant.", beltTop = "Une ceinture ne va qu'avec un haut marqué « Se rentre ». Choisis-en un.", beltOver = "Cette ceinture ne tient pas sous une veste ou un gilet long. Enlève-le d'abord.", command = "Ouvre l'écran du personnage pour un joueur",
		face = "Visage", skin = "Peau", hair = "Cheveux", haircolor = "Couleur des cheveux", brows = "Sourcils", browscolor = "Couleur des sourcils", beard = "Barbe", beardcolor = "Couleur de la barbe",
		makeup = "Maquillage", lips = "Lèvres", liner = "Eye-liner", shadow = "Fard à paupières", blush = "Blush", body = "Corps", weight = "Poids", muscle = "Muscles", shoulders = "Épaules", chest = "Poitrine", lift = "Hauteur de poitrine", belly = "Ventre", arms = "Bras", forearms = "Avant-bras", hips = "Hanches", butt = "Fessier", thighs = "Cuisses", calves = "Mollets",
		tattoos = "Tatouages", tattooface = "Visage", tattooneck = "Cou", tattooleft = "Bras gauche", tattooright = "Bras droit", tattoohandl = "Main gauche", tattoohandr = "Main droite", tattoochest = "Torse", tattooback = "Dos", tattoolegl = "Jambe gauche", tattoolegr = "Jambe droite",
		outfit = "Tenue", top = "Haut", jacket = "Veste", dress = "Une pièce", legs = "Bas", socks = "Chaussettes", shoes = "Chaussures", gloves = "Gants",
		extras = "Accessoires", hat = "Chapeau", glasses = "Lunettes", mask = "Masque", neck = "Collier", piercing = "Piercing", watch = "Montre", bracelet = "Bracelet", ring = "Bague", nails = "Ongles", toenails = "Ongles des pieds",
		gear = "Équipement", vest = "Gilet", belt = "Ceinture et sacoches", badge = "Insigne", bag = "Sac à dos", mouth = "Dents", teeth = "Dents", grillz = "Grillz",
		barber = "Coiffeur", barberPrompt = "Se faire coiffer", barberBought = "Coiffeur",
		tattoo = "Salon de tatouage", tattooPrompt = "Se faire tatouer", tattooBought = "Tatouages",
		uniform = "Mettre ou enlever l'uniforme", uniformOn = "En uniforme.", uniformOff = "Dans tes propres habits.",
		uniformKeep = "Garder cet uniforme", uniformKept = "L'uniforme est gardé. Tout le métier le porte en service.", uniformForgotten = "Cet uniforme n'existe plus.",
		uniformNoJob = "Ce métier ou ce grade n'existe pas.", uniformCommand = "Compose l'uniforme d'un métier : /uniform <métier> [à partir du grade] [off]",
		notOurs = "Il faut un visage à toi pour ça. Choisis Changer d'apparence dans la liste des personnages.",
		wearAbout = "Utilise-le pour le mettre ou l'enlever.", wearNo = "Ça ne te va pas.", wearBlank = "Il n'y a rien à porter là-dedans.",
		wearUnder = "Tu le verras quand tu ne seras plus en uniforme.", wearRoom = "Tes poches sont pleines. Fais d'abord de la place.", wearBusy = "Finis d'abord ce que tu fais.",
		armour = "Gilet pare-balles", armourAbout = "Utilise-le pour le mettre ou l'enlever. Il arrête les balles jusqu'à être usé.", armourGone = "Ton gilet pare-balles est usé.",
		pocketed = "Acheté, et dans tes poches : {what}.",
		lost = "Tombé sous le coup, et remis dans tes poches : {what}.",
		outfitItem = "Tenue pliée", outfitNamed = "Tenue {name}", outfitAbout = "Utilise-la pour la mettre. Ce que tu portes prend sa place.", outfitOn = "Tu as mis : {name}.",
		fold = "Plier mes vêtements", folded = "Plié et dans tes poches : {name}.", foldNothing = "Tu ne portes que les vêtements les plus simples.",
		foldCommand = "Plie ce que tu portes en un seul objet : /fold [nom]",
		page = {
			all = "Tous", none = "Aucun", undo = "Annuler", random = "Au hasard", before = "Avant", turn = "Tourner", zoom = "Zoomer", drag = "Glisser", wheel = "Molette",
			shaping = "Le visage prend forme", coloring = "La couleur prend", step = "{n} sur {max}", variant = "Coloris", natural = "Naturel", less = "Moins", more = "Plus", tag_young = "Jeune", tag_adult = "Adulte", tag_old = "Âgé", mark_tuck = "Se rentre",
		},
	},
}
