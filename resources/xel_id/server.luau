-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The card is written here, from what the server knows of the character: nothing on it
-- comes from a player's game, and nothing on it is kept in the item.

local english = Config.text.en

local function texts()
	return Config.text[XEL.language(Config.locale)] or english
end

local function say(key: string, values): string
	return (((texts()[key] or english[key]):gsub("{(%w+)}", values or {})))
end

-- What a value of the card is called: named("sexes", "f").
local function named(kind: string, id: string): string
	local list = texts()[kind] or english[kind]
	return list[id] or english[kind][id] or id
end

local function licences_of(player): string
	local held, list = player:getMeta("licences"), {}
	if type(held) == "table" then
		for id, has in held do
			if has == true then
				table.insert(list, named("licenceNames", tostring(id)))
			end
		end
	end
	table.sort(list)
	return #list > 0 and table.concat(list, ", ") or say("noLicence")
end

local function card_of(player)
	local year, month, day = player.dob:match("^(%d+)-(%d+)-(%d+)$")
	return {
		{ label = player.fullname, description = say("name"), icon = "id" },
		{ label = year and say("date", { year = year, month = month, day = day }) or player.dob, description = say("dob") },
		{ label = named("sexes", player.sex), description = say("sex") },
		{ label = player.nationality, description = say("nationality") },
		{ label = player.citizenid, description = say("citizenid") },
		{ label = licences_of(player), description = say("licences") },
	}
end

-- The same as papers, for a game with our page: the card itself, and one for each licence that has
-- a paper of its own (`Config.papers`).
local pages = {} -- player number -> true
net.on("xel_id:hello", function(source)
	pages[source] = true
end)
on("player_left", function(p)
	pages[p.id] = nil
end)

local function plain(words: string): string
	return (words:upper():gsub("[^A-Z0-9]+", "<"))
end

local function papers_of(player)
	local year, month, day = player.dob:match("^(%d+)-(%d+)-(%d+)$")
	local born = year and say("date", { year = year, month = month, day = day }) or player.dob
	local held = player:getMeta("licences")
	local name = { say("name"), player.fullname }
	local dob, id = { say("dob"), born }, { say("citizenid"), player.citizenid }
	local function code(letters: string): string
		return (`{letters}<<{plain(player.lastname or "")}<<{plain(player.firstname or "")}<<{player.citizenid}{string.rep("<", 40)}`):sub(1, 44)
	end
	local papers = { {
		kind = "id",
		title = say("title"),
		issuer = say("issuer"),
		code = code("ID"),
		fields = { name, dob, { say("sex"), named("sexes", player.sex) }, { say("nationality"), player.nationality }, id },
	} }
	for _, paper in Config.papers do
		local good = {}
		for _, licence in paper.licences do
			if type(held) == "table" and held[licence] == true then
				table.insert(good, named("licenceNames", licence))
			end
		end
		if #good > 0 then
			table.insert(papers, {
				kind = paper.kind,
				title = named("paperNames", paper.kind),
				issuer = named("paperIssuers", paper.kind),
				code = code(paper.letters),
				fields = { name, dob, id, #paper.licences > 1 and { say("categories"), table.concat(good, ", ") } or nil },
			})
		end
	end
	local look = player:getMeta("look")
	local at = type(look) == "table" and call("xel_character", "face", player.sex, look.face)
	return {
		photo = type(at) == "number" and { sex = player.sex == "f" and "f" or "m", at = at } or nil,
		sign = player.fullname,
		papers = papers,
	}
end

-- Still here, as the same character, and free to move: asked again after each wait.
local function able(player): boolean
	if not player.source or XEL.getPlayer(player.source) ~= player then
		return false
	end
	if player.metadata.isDead or player.metadata.cuffed then
		player:notify(say("unable"), "error")
		return false
	end
	return true
end

-- Whether a card is this person's. One given by a command or a shop bears no name: it is
-- whoever's has it.
local function is_own(player, metadata): boolean
	local owner = type(metadata) == "table" and metadata.citizenid
	return not owner or owner == player.citizenid
end

-- Waits: the pockets are looked at, because someone else's card doesn't count.
local function has_card(player): boolean
	if not Config.needItem then
		return true
	end
	local pockets, reason
	if player:hasItem(Config.item) then
		pockets, reason = player:getInventory()
		if not pockets and reason then
			player:notify(say("failed"), "error")
			return false
		end
	end
	for _, item in pockets and pockets.items or {} do
		if item.name == Config.item and is_own(player, item.metadata) then
			return true
		end
	end
	player:notify(say("noCard"), "error")
	return false
end

-- False when they step back to the menu before.
local function show(player): boolean?
	local items = {}
	for _, other in XEL.nearbyPlayers(player.source, Config.range) do
		table.insert(items, { label = other.fullname, right = `#{other.source}`, icon = "person", value = other })
	end
	if #items == 0 then
		return player:notify(say("nobody"), "warning")
	end
	local other = player:menu({ title = say("showTo"), items = items, game = true })
	-- The list may have stayed open for minutes: the card, and who is close, again.
	if not other then
		return false
	elseif not able(player) or not has_card(player) or not able(player) then
		return
	end
	if not other.source or not table.find(XEL.nearbyPlayers(player.source, Config.range), other) then
		return player:notify(say("walkedAway", { name = other.fullname }), "error")
	end
	-- A card takes the place of what they have on screen: not again and again.
	if not XEL.cooldown(player.source, "show", Config.pause) then
		return player:notify(say("slowDown"), "warning")
	end
	if not XEL.cooldown(other.source, "look", Config.lookPause) then
		return player:notify(say("looking", { name = other.fullname }), "warning")
	end
	player:notify(say("showed", { name = other.fullname }), "success")
	other:notify(say("shown", { name = player.fullname }))
	if pages[other.source] then
		return net.emit(other.source, "xel_id:card", papers_of(player), false, Config.seconds)
	end
	other:menu({ title = say("title"), subtitle = player.fullname, items = card_of(player), timeout = Config.seconds })
end

local function open(player)
	if not XEL.cooldown(player.source, "open", 0.5) or not able(player) or not has_card(player) then
		return
	end
	while true do
		local choice = player:menu({
			title = say("title"),
			items = {
				{ label = say("look"), icon = "id", value = "look" },
				{ label = say("show"), description = say("showHelp"), icon = "people", value = "show" },
			},
			game = true,
		})
		if not choice or not able(player) then
			return
		end
		if choice == "show" then
			if show(player) ~= false then
				return
			end
			continue
		end
		if pages[player.source] then
			local hints = { { "ESC", say("close") } }
			local card = papers_of(player)
			if #card.papers > 1 then
				table.insert(hints, { "\u{2190} \u{2192}", say("next") })
			end
			return net.emit(player.source, "xel_id:card", card, true, nil, hints)
		end
		local _, _, back = player:menu({ title = player.fullname, subtitle = say("title"), items = card_of(player) })
		if not back then
			return
		end
	end
end

XEL.registerCommand("id", { help = function() return say("help") end, playersOnly = true }, function(ctx)
	open(ctx.player)
end)

XEL.registerUsableItem(Config.item, function(player, item)
	-- The core wrote the name on it when the card was made.
	if not is_own(player, item.metadata) then
		return player:notify(say("notYours", { name = tostring(item.metadata.name or item.metadata.citizenid) }))
	end
	open(player)
end)
