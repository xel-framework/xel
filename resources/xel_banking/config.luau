-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Settings of xel_banking. `restart xel_banking` after a change.

Config = {
	locale = nil, -- nil: the language of xel_core. Or a table of Config.text below: "en", "fr"
	reach = 5, -- metres: someone who walks further away from the counter is done
	atmLimit = 2000, -- most per deposit or withdrawal at a cash machine (0: no limit)
	transferMax = 1000000, -- most per transfer (0: no limit)
	history = 20, -- movements shown
	dateFormat = "%d/%m %H:%M", -- "%m/%d %I:%M %p" for month first, 12 hours
	pause = 1, -- seconds between two operations of the same player
	-- The cash machines of the world open this cash machine menu where the game's own menu doesn't move the character's money
	-- (false: never, only `atm` places). Where it does (xel_core's `money.game`), the game's own is the one, without `atmLimit`.
	-- Needs a game with `atm.near` (build 197 and later); older games show nothing.
	gameAtms = true,
	gameAtmReach = 2.5, -- metres: how far from where their game says the machine is a player may stand
	-- Our own page on the screen of the game's cash machines: one uses them as before, and the page takes the place of what the
	-- game shows there. With `atmLimit`. False: the game's own screen. screenTransfer: transfers there too, not only at a bank.
	screen = true,
	screenTransfer = true,
	-- An app in the game's own phone: the balance, their identifier for a transfer, and the last movements. To read only.
	-- No page of ours: it is one of the phone's own screens. A phone the platform can't change shows nothing. A server with
	-- `empty_world` keeps the phone away: it needs `block_phone = false` in its [empty_world_parts].
	phoneApp = true,
	-- Stock apps taken off the phone, by id. Contacts is: opened on a server, it crashes the player's game (the platform's docs
	-- say so). Add "0c727881" to take the game's own bank off too.
	phoneHide = { "daaf4950" },
}

-- What players read. {words in braces} are filled in: keep them as they are.
Config.text = {
	en = {
		bank = "Bank",
		bankPrompt = "Open your account",
		-- The page on the screen of the game's own cash machines.
		screen = {
			bank = "Bank", balance = "In your account", cash = "Cash on you", withdraw = "Withdraw", deposit = "Deposit", transfer = "Transfer",
			history = "Movements", leave = "Leave", back = "Back", other = "Other amount", all = "All of it", most = "The most", confirm = "Confirm",
			next = "Next", to = "To", account = "Their citizen ID", mine = "Yours:", more = "More", nothing = "Nothing yet", wait = "One moment",
			failed = "That didn't work.", bye = "Goodbye", away = "Step back with the key shown beside the screen",
		},
		atm = "Cash machine",
		atmPrompt = "Use the cash machine",
		balances = "Bank {bank}, cash {cash}",
		deposit = "Deposit",
		depositHelp = "From your pocket to the account",
		withdraw = "Withdraw",
		withdrawHelp = "From the account to your pocket",
		transfer = "Transfer",
		transferHelp = "To someone else's account",
		history = "Recent movements",
		upTo = "Up to {amount} at a time",
		amount = "Amount",
		to = "Their citizen ID",
		deposited = "{amount} paid in.",
		withdrawn = "{amount} taken out.",
		confirmTransfer = "Send {amount} to {name}?",
		sent = "{amount} sent to {name}.",
		received = "{name} sent you {amount}.",
		noCash = "You have no cash on you.",
		noBank = "Your account is empty.",
		noMovements = "Nothing yet",
		walkedAway = "You walked away.",
		slowDown = "One moment.",
		phoneApp = "Bank",
		phoneCash = "Cash on you: {cash}",
		phoneId = "Your ID: {id}",
		phoneHistory = "Recent movements",
		transferReason = "Transfer: {from} to {to}",
		depositReason = "Deposit",
		withdrawReason = "Withdrawal",
		-- The core's own reasons, as the list of movements shows them. One that
		-- isn't here is shown as it was written.
		movements = {
			["starting money"] = "Opening balance",
			salary = "Salary",
			staff = "Staff",
			["hospital bill"] = "Hospital bill",
			["company account"] = "Company account",
			-- What the game's own shops, pumps and machines take.
			["the game: shop"] = "Shop",
			["the game: petrol"] = "Petrol",
			["the game: ATM"] = "Cash machine",
			["the game: gun given back"] = "Gun shop, refund",
			unspecified = "Other",
		},
		-- Why the core said no.
		reasons = {
			not_enough_money = "There isn't enough money for that.",
			account_full = "That account can't hold any more.",
			invalid_amount = "That amount isn't valid.",
			same_person = "That is your own account.",
			not_found = "No account has that citizen ID.",
			offline = "They are not here any more.",
			timeout = "The bank didn't answer. Check your balance before trying again.",
			other = "That didn't work.",
		},
	},
	fr = {
		bank = "Banque",
		bankPrompt = "Ouvrir votre compte",
		screen = {
			bank = "Banque", balance = "Sur votre compte", cash = "Liquide sur vous", withdraw = "Retirer", deposit = "Déposer", transfer = "Virement",
			history = "Mouvements", leave = "Quitter", back = "Retour", other = "Autre montant", all = "Tout", most = "Le maximum", confirm = "Valider",
			next = "Suivant", to = "À", account = "Son numéro de citoyen", mine = "Le vôtre :", more = "Suite", nothing = "Rien pour l'instant", wait = "Un instant",
			failed = "Ça n'a pas marché.", bye = "Au revoir", away = "Reculez avec la touche affichée à côté de l'écran",
		},
		atm = "Distributeur",
		atmPrompt = "Utiliser le distributeur",
		balances = "Banque {bank}, liquide {cash}",
		deposit = "Déposer",
		depositHelp = "De votre poche vers le compte",
		withdraw = "Retirer",
		withdrawHelp = "Du compte vers votre poche",
		transfer = "Virement",
		transferHelp = "Vers le compte de quelqu'un d'autre",
		history = "Derniers mouvements",
		upTo = "{amount} au plus à la fois",
		amount = "Montant",
		to = "Son numéro de citoyen",
		deposited = "{amount} déposés.",
		withdrawn = "{amount} retirés.",
		confirmTransfer = "Envoyer {amount} à {name} ?",
		sent = "{amount} envoyés à {name}.",
		received = "{name} vous a envoyé {amount}.",
		noCash = "Vous n'avez pas de liquide sur vous.",
		noBank = "Votre compte est vide.",
		noMovements = "Rien pour l'instant",
		walkedAway = "Vous vous êtes éloigné.",
		slowDown = "Un instant.",
		phoneApp = "Banque",
		phoneCash = "Liquide sur vous : {cash}",
		phoneId = "Votre numéro : {id}",
		phoneHistory = "Derniers mouvements",
		transferReason = "Virement : {from} à {to}",
		depositReason = "Dépôt",
		withdrawReason = "Retrait",
		movements = {
			["starting money"] = "Solde de départ",
			salary = "Salaire",
			staff = "Équipe du serveur",
			["hospital bill"] = "Frais d'hôpital",
			["company account"] = "Compte d'entreprise",
			["the game: shop"] = "Magasin",
			["the game: petrol"] = "Essence",
			["the game: ATM"] = "Distributeur",
			["the game: gun given back"] = "Armurerie, remboursement",
			unspecified = "Autre",
		},
		reasons = {
			not_enough_money = "Il n'y a pas assez d'argent pour ça.",
			account_full = "Ce compte ne peut pas contenir plus.",
			invalid_amount = "Ce montant n'est pas valable.",
			same_person = "C'est votre propre compte.",
			not_found = "Aucun compte n'a ce numéro de citoyen.",
			offline = "Cette personne n'est plus là.",
			timeout = "La banque n'a pas répondu. Vérifiez votre solde avant de réessayer.",
			other = "Ça n'a pas marché.",
		},
	},
}
