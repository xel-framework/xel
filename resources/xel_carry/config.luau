-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Settings of xel_carry. `restart xel_carry` after a change.

Config = {
	locale = nil, -- nil: the language of xel_core. Or a table of Config.text below: "en", "fr"

	reach = 2.5, -- metres between the two
	ms = 1500, -- how long it takes to pick someone up, in thousandths of a second
	key = "x", -- puts them down; the one carried gets down with it, unless their hands are tied. "": only /carry

	askHandsUp = false, -- true: someone with their hands up is asked too. Tied up or in handcuffs, nobody ever is
	askSeconds = 15, -- how long the question stays
	pause = 10, -- seconds between two questions by the same player
	askedPause = 20, -- seconds before someone can be asked again, by anyone

	-- true: as the game itself carries somebody, where the platform can (hold and pose below are then of no use)
	shoulder = true,

	-- How they hang: over the shoulder. offset and rotation are { x =, y =, z = }, in metres (x right, y forward, z up) and in
	-- degrees; bone is named as the platform does. nil: the platform's own, which has them at the hip.
	hold = { bone = nil, offset = { x = 0.2, y = -0.05, z = 1.3 }, rotation = nil },
	-- What they look like meanwhile: a clip of the game. {sex} is male or female. false: as they stand.
	pose = { dict = "ambient@scenarios@lying@ground@passedout@{sex}_a@average@base", clip = "base" },
}

-- What players read. {words in braces} are filled in: keep them as they are.
Config.text = {
	en = {
		action = "Carry",
		putDownAction = "Put down",
		about = "Over the shoulder. They are asked first, unless their hands are up or tied",
		help = "Carries someone close to you, or puts them down",

		whom = "Carry whom?",
		askTitle = "Let yourself be carried?",
		askText = "{name} wants to carry you.",
		asked = "{name} is asked.",
		refused = "{name} doesn't let you.",
		lifting = "Picking up {name}",
		carrying = "You carry {name}. [{key}] puts them down.",
		carryingPlain = "You carry {name}. /carry puts them down.",
		carried = "{name} carries you. [{key}] to get down.",
		carriedPlain = "{name} carries you.",
		carriedTied = "{name} carries you.",
		tied = "Your hands are tied: you can't get down.",
		putDown = "You put {name} down.",
		wasPutDown = "{name} puts you down.",
		gotDown = "{name} gets down.",
		youGotDown = "You get down.",
		lost = "You no longer carry {name}.",
		freed = "Nobody carries you any more.",

		isDown = "{name} is down: the game lets you pick them up, with the key it shows.",
		held = "{name} is held already.",
		holding = "You carry someone already.",
		old = "This server's version can't do that.",
		inVehicle = "Not in a vehicle.",
		unable = "You can't do that in your state.",
		nobody = "There is nobody close to you.",
		tooFar = "{name} isn't close to you any more.",
		slowDown = "One moment.",
		stopped = "You stopped.",
		failed = "That didn't work.",
	},
	fr = {
		action = "Porter",
		putDownAction = "Poser",
		about = "Sur l'épaule. On demande d'abord à la personne, sauf si elle a les mains en l'air ou attachées",
		help = "Porte quelqu'un à côté de vous, ou le pose",

		whom = "Porter qui ?",
		askTitle = "Vous laisser porter ?",
		askText = "{name} veut vous porter.",
		asked = "On demande à {name}.",
		refused = "{name} ne se laisse pas faire.",
		lifting = "Vous soulevez {name}",
		carrying = "Vous portez {name}. [{key}] pour le poser.",
		carryingPlain = "Vous portez {name}. /carry pour le poser.",
		carried = "{name} vous porte. [{key}] pour descendre.",
		carriedPlain = "{name} vous porte.",
		carriedTied = "{name} vous porte.",
		tied = "Vos mains sont attachées : vous ne pouvez pas descendre.",
		putDown = "Vous posez {name}.",
		wasPutDown = "{name} vous pose.",
		gotDown = "{name} descend.",
		youGotDown = "Vous descendez.",
		lost = "Vous ne portez plus {name}.",
		freed = "Plus personne ne vous porte.",

		isDown = "{name} est à terre : le jeu permet de le soulever, avec la touche qu'il affiche.",
		held = "Quelqu'un tient déjà {name}.",
		holding = "Vous portez déjà quelqu'un.",
		old = "La version de ce serveur ne le permet pas.",
		inVehicle = "Pas dans un véhicule.",
		unable = "Vous ne pouvez pas faire ça dans votre état.",
		nobody = "Il n'y a personne à côté de vous.",
		tooFar = "{name} n'est plus à côté de vous.",
		slowDown = "Un instant.",
		stopped = "Vous avez arrêté.",
		failed = "Ça n'a pas marché.",
	},
}
