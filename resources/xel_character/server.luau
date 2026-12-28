-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Who looks like what. The look is kept with the character, as hashes of this server's own list:
-- what a player's game sends is read through Pieces.checked and never worn as it came.

Pieces.street = Config.street == true
-- What nobody may choose for themselves: `drop`, and what the police wear when `police` is off. A uniform may have the latter.
local FREE = table.clone(type(Config.drop) == "table" and Config.drop or {})
if Config.police ~= true then
	for hash in Pieces.police do
		FREE[hash] = true
	end
end

local able = {} -- player number -> their game can make faces; nil: not heard yet
local choosing = {} -- player number -> {citizenid, prices: in a shop, what a new piece of each part it sells costs, reason: for the bank}

local function texts()
	return Config.text[XEL.language(Config.locale)] or Config.text.en
end
local function say(key: string, values: { [string]: string }?): string
	local text = texts()[key] or Config.text.en[key] or key
	return values and (text:gsub("{(%w+)}", values)) or text
end

local function sex_of(player): string
	return player.sex == "f" and "f" or "m"
end
local function same_model(a: any, b: string): boolean
	return type(a) == "string" and a:lower():gsub("^0+", "") == b:lower():gsub("^0+", "")
end
local function ours(player): boolean
	return same_model(player.model, Pieces.model(sex_of(player)))
end

-- What they wear at work, or nil: on duty, in a job that has one, and not taken off.
local uniforms = {} -- job -> sex -> {pieces, donor}
local function read_uniform(where: string, def)
	if type(def) ~= "table" or type(def.pieces) ~= "table" or #def.pieces == 0 or #def.pieces > 24 then
		return print(`{where}: it needs pieces, 24 at most`)
	end
	for _, piece in def.pieces do
		if type(piece) ~= "string" or not (piece:match("^%x%x%x%x%x%x%x%x$") or piece:match("^%x%x%x%x%x%x%x%x:%x%x%x%x%x%x%x%x$")) then
			return print(`{where}: {tostring(piece)} is not a piece (8 characters, 0 to 9 and a to f)`)
		end
	end
	if def.donor ~= nil and not (type(def.donor) == "string" and #def.donor <= 16 and def.donor:match("^%x+$")) then
		return print(`{where}: the donor is a model, up to 16 characters, 0 to 9 and a to f`)
	end
	return { pieces = def.pieces, donor = def.donor }
end
for job, by_sex in type(Config.uniforms) == "table" and Config.uniforms or {} do
	uniforms[job] = { m = read_uniform(`Config.uniforms.{job}.m`, by_sex.m), f = read_uniform(`Config.uniforms.{job}.f`, by_sex.f) }
end
-- Those the staff put together in the game (/uniform): job -> sex -> list of {grade, parts}. They come before the
-- configuration's, each from its grade up to the next one's. Kept in this resource's store.
local made = store.get("uniforms")
made = type(made) == "table" and made or {}
local function made_for(job: string, sex: string, grade: number)
	local best
	for _, one in made[job] and made[job][sex] or {} do
		if one.grade <= grade and (not best or one.grade > best.grade) then
			best = one
		end
	end
	return best
end
local function uniform_for(job: string, sex: string, grade: number)
	return made_for(job, sex, grade) or uniforms[job] and uniforms[job][sex] or nil
end
local function uniform_of(player)
	if not player.job.onDuty or player:getMeta("plainClothes") then
		return nil
	end
	return uniform_for(player.job.name, sex_of(player), player.job.grade.level)
end

-- The bulletproof vest they have on (vest.luau), over whatever else they wear.
local function vest_of(player): string?
	local worn = Vest.enabled and player:getMeta("worn")
	return type(worn) == "table" and type(worn[Vest.part]) == "string" and worn[Vest.part] or nil
end
local function vested(player, look)
	return vest_of(player) and Vest.over(sex_of(player), look, player.job.type == "law" and player.job.onDuty == true) or look
end

local wearing = {} -- player number -> the uniform they were last given
local backs = {} -- player number -> the bag they wear
local fronts = {} -- player number -> our own badge, over what covers the game's
local badges = { m = {}, f = {} } -- what covers it (see Pieces.spot) -> the same, and where it is on that
local pins = type(Config.badge) == "string" and type(props) == "table" and type(props.attach) == "function"
for sex, by in badges do
	local places = table.clone(pins and Pieces.spots[sex] or {})
	for _, on in pins and { "jacket", "top", "vest" } or {} do
		places[on] = Kit[sex].pin[on]
	end
	for on, at in places do
		by[on] = { model = Config.badge, name = "xel_badge", bone = "chest", offset = at.offset, rotation = at.rotation, calm = Kit[sex].calm }
	end
end
-- The same on a body that pushes the clothes out by so many metres.
local function pushed(badge, by: number)
	local out = table.clone(badge)
	out.offset = { x = badge.offset.x, y = badge.offset.y + by, z = badge.offset.z }
	return out
end
-- The look as their game makes it, without the badge that would be covered, and ours for it.
local function pinned(sex: string, look): (any, any)
	local on = pins and Pieces.spot(sex, look)
	if not on then
		return look, nil
	end
	local out = table.clone(look)
	out.badge = nil
	return out, pushed(badges[sex][on], Pieces.push(sex, look))
end
-- What hangs on a body while their game makes them another can fall off, and the platform doesn't try that one again: a
-- back without its bag, but with the straps. So it comes off first, and a new one is hung when they are made.
local hung = {} -- player number -> what ("bag", "badge") -> {bag, prop}
local making = {} -- player number -> until when their game may still be making them, should it never say
local again = {} -- player number -> when it is hung once more: the others' games make their copy of them a little later
-- `what`: only that; else all.
local function take_off(source: number, what: string?)
	for name, one in table.clone(hung[source] or {}) do
		if not what or what == name then
			hung[source][name] = nil
			pcall(props.detach, one.prop)
		end
	end
end
-- `look`: as it is kept. As they are seen: in uniform when there is one to wear, with their vest on. Then who has to be near for
-- it, and our badge.
local function seen_as(player, look): (any, string?, any)
	local sex, uniform = sex_of(player), uniform_of(player)
	if uniform and uniform.parts then
		look = Pieces.checked(sex, Pieces.dress(look, uniform.parts), Config.drop)
	elseif uniform then
		return vested(player, Pieces.uniform(look, uniform.pieces)), uniform.donor, nil
	end
	local badge
	look, badge = pinned(sex, vested(player, look))
	return look, nil, badge
end
-- The same for a body about to be made.
local function dressed(player, look): (any, string?)
	local uniform = uniform_of(player)
	wearing[player.source] = uniform
	take_off(player.source)
	making[player.source], again[player.source] = now() + 30, nil
	local shown, donor, badge = seen_as(player, look)
	backs[player.source] = not (uniform and uniform.pieces) and shown.bag or nil
	fronts[player.source] = badge
	return shown, donor
end

local function wear(player)
	local look = player:getMeta("look")
	if player.source and look and ours(player) then
		local sex = sex_of(player)
		net.emit(player.source, "xel_character:wear", sex, dressed(player, Pieces.checked(sex, look, FREE)))
	end
end

---------------------------------------------------------------------------
-- Accessories as things (wardrobe.luau)
---------------------------------------------------------------------------

-- The parts whose things they have been given are in "asItems", kept with the character: only those come off with their thing.
local function as_items(player)
	local done = player:getMeta("asItems")
	return type(done) == "table" and done or {}
end
local late = {} -- player number -> true: something came off somebody who is down, whose body is left alone until they are up

-- Once for each character: the things for what they wear already. All of them, or none while their pockets have no room, and
-- then nothing comes off either. Waits. Whether it is done.
local function hand_over(player): boolean
	local done = as_items(player)
	local all = true
	for _, part in Wardrobe.parts do
		all = all and done[part] == true
	end
	if all then
		return true
	end
	local box = player:getInventory()
	local look = player:getMeta("look")
	if not box or not look or choosing[player.source] then
		return false
	end
	local sex, now_done = sex_of(player), table.clone(as_items(player))
	local give = Wardrobe.missing(sex, Pieces.checked(sex, look, FREE), Wardrobe.owned(box), function(part)
		return not now_done[part]
	end)
	for _, part in Wardrobe.parts do
		now_done[part] = true
	end
	return (player:exchange({ give = give, meta = { asItems = now_done } }))
end

-- Only an accessory changed: on the body they have, where their game can; else they are made again.
local light = {} -- player number -> their game can
local function fit(player)
	local look = player:getMeta("look")
	if not player.source or not look or not ours(player) then
		return
	elseif not light[player.source] or now() < (making[player.source] or 0) or uniform_of(player) ~= wearing[player.source] then
		return wear(player)
	end
	local sex = sex_of(player)
	local shown, _, badge = seen_as(player, Pieces.checked(sex, look, FREE))
	fronts[player.source] = badge
	net.emit(player.source, "xel_character:fit", sex, shown)
end
net.on("xel_character:unfit", function(source)
	local player = XEL.getPlayer(source)
	if player and not choosing[source] and XEL.cooldown(source, "unfit", 2) then
		wear(player)
	end
end)

-- Knocked off in a fight: not worn any more, and in the pockets. Without the things for it, their look is left alone.
net.on("xel_character:lost", function(source, part, piece)
	local player = XEL.getPlayer(source)
	local look = player and player:getMeta("look")
	if not Wardrobe.enabled or not look or choosing[source] or type(piece) ~= "string" or not table.find({ "hat", "glasses", "mask" }, part)
		or look[part] ~= piece or not as_items(player)[part] or uniform_of(player) or not XEL.cooldown(source, "lost", 0.5) then
		return
	end
	look = table.clone(look)
	look[part] = nil
	XEL.thread(function()
		if player:setMeta("look", look) then
			fit(player)
			player:notify(say("lost", { what = say(part) }), "info")
		end
	end)
end)

-- Tells their game what armour they have: what their vest still stops, or none. The one that has left their pockets is off.
local guard = {} -- player number -> {id, left} as their game was told; {}: none
local function protect(player, box)
	local source, id = player.source, vest_of(player)
	if not Vest.enabled or not source or not player:getMeta("look") then
		return
	end
	local item = id and Vest.find(box, id)
	if id and not item then
		local worn = table.clone(player:getMeta("worn"))
		worn[Vest.part] = nil
		if player:setMeta("worn", worn) then
			if player.metadata.isDead then
				late[source] = true
			else
				fit(player)
			end
		end
		id = nil
	end
	local left = item and Vest.left(item) or 0
	local told = guard[source]
	if not told or told.id ~= id or told.left ~= left then
		guard[source] = { id = id, left = left }
		net.emit(source, "xel_character:armour", id, left)
	end
end

-- What has left their pockets comes off. Asked for at each change of the pockets, and looked at once, when they are still.
local turn = {} -- player number -> counts the changes: an answer from before the last one is an old one
local function review(player, mine: number)
	local source = player.source
	if not source or choosing[source] or not player:getMeta("look") or not ours(player) then
		return
	end
	local handed = Wardrobe.enabled and hand_over(player)
	local box = player:getInventory()
	if not box or turn[source] ~= mine or choosing[source] or player.source ~= source then
		return
	end
	protect(player, box)
	if not handed then
		return
	end
	local left = Wardrobe.left(player:getMeta("look"), Wardrobe.owned(box))
	if left and player:setMeta("look", left) then
		if player.metadata.isDead then
			late[source] = true
		else
			fit(player)
		end
	end
end
local function look_through(player)
	local source = player.source
	if not (Wardrobe.enabled or Vest.enabled) or not source then
		return
	end
	local mine = (turn[source] or 0) + 1
	turn[source] = mine
	set_timeout(300, function()
		if turn[source] == mine and player.source == source then
			XEL.thread(review, player, mine)
		end
	end)
end
XEL.on("playerUpdated", function(player, key)
	if key == "items" then
		look_through(player)
	elseif key == "metadata" and late[player.source] and not player.metadata.isDead then
		late[player.source] = nil
		fit(player)
	end
end)

for _, part in Wardrobe.enabled and Wardrobe.parts or {} do
	XEL.registerItem(Wardrobe.name(part), {
		label = function() return say(part) end,
		description = function() return say("wearAbout") end,
		weight = Wardrobe.weight(part),
		stack = false,
		wear = part,
	})
	XEL.registerUsableItem(Wardrobe.name(part), function(player, item)
		local source, look = player.source, player:getMeta("look")
		local piece = type(item.metadata) == "table" and item.metadata.piece
		if not source then
			return
		elseif not look or not ours(player) then
			return player:notify(say("notOurs"), "info")
		elseif type(piece) ~= "string" then
			return player:notify(say("wearBlank"), "warning")
		elseif choosing[source] then
			return player:notify(say("wearBusy"), "warning")
		elseif not hand_over(player) then
			return player:notify(say("wearRoom"), "warning")
		end
		look = player:getMeta("look") -- it may have changed meanwhile
		if player.source ~= source or choosing[source] or not look then
			return
		end
		local sex = sex_of(player)
		local new = Wardrobe.turned(sex, Pieces.checked(sex, look, FREE), part, piece, FREE)
		if not new then
			return player:notify(say("wearNo"), "warning")
		elseif not player:setMeta("look", new) then
			return player:notify(say("failed"), "error")
		end
		if uniform_of(player) and table.find(Pieces.work, part) then
			player:notify(say("wearUnder"), "info")
		else
			fit(player)
		end
		look_through(player) -- it may have left the pockets just then
	end)
end

-- Clothes folded into one thing (outfits.luau). Folding them leaves the simple ones on; using the thing puts it on, and what they
-- wore takes its place. The thing and the look change in one go, or neither does.
if Outfits.enabled then
	-- `item`: the one to put on, or nil to fold what they wear.
	local function change_clothes(player, item, name: string?)
		local source, look = player.source, player:getMeta("look")
		if not source or player.metadata.isDead then
			return
		elseif not look or not ours(player) then
			return player:notify(say("notOurs"), "info")
		elseif choosing[source] or now() < (making[source] or 0) or not XEL.cooldown(source, "outfit", 3) then
			return player:notify(say("wearBusy"), "warning")
		end
		local sex = sex_of(player)
		look = Pieces.checked(sex, look, FREE)
		local new
		if item then
			new = Outfits.worn(sex, look, item.metadata)
		else
			new = Outfits.plain(sex, look)
		end
		if not new then
			return player:notify(say(if item then "wearNo" else "foldNothing"), "info")
		end
		local called = name or player:getMeta("outfitName") or say("outfit")
		local ok, why = player:exchange({
			take = item and { { name = Outfits.item, count = 1, slot = item.slot, metadata = item.metadata } } or nil,
			give = { Outfits.folded(sex, look, called, called ~= say("outfit") and say("outfitNamed", { name = called }) or nil) },
			meta = { look = new, outfitName = item and item.metadata.name or nil },
		})
		if not ok then
			return player:notify(say((why == "no_room" or why == "too_heavy") and "wearRoom" or "failed"), "warning")
		end
		if not item and player:getMeta("outfitName") then
			player:setMeta("outfitName", nil)
		end
		if uniform_of(player) then
			player:notify(say("wearUnder"), "info")
		else
			wear(player)
			player:notify(say(if item then "outfitOn" else "folded", { name = item and item.metadata.name or called }), "success")
		end
	end

	XEL.registerItem(Outfits.item, {
		label = function() return say("outfitItem") end,
		description = function() return say("outfitAbout") end,
		weight = 1200,
		stack = false,
		wear = "clothes",
	})
	XEL.registerUsableItem(Outfits.item, change_clothes)
	XEL.registerAction("fold", { label = function() return say("fold") end, icon = "shirt", everyone = true, order = 60 }, function(player)
		change_clothes(player)
	end)
	XEL.registerCommand("fold", {
		help = function() return say("foldCommand") end,
		playersOnly = true,
		args = { { name = "name", type = "text", optional = true } },
	}, function(ctx, args)
		change_clothes(ctx.player, nil, args.name and XEL.cleanText(args.name, 1, 30) or nil)
	end)
end

-- The bulletproof vest: one at a time, on or off.
if Vest.enabled then
	XEL.registerItem(Vest.item, {
		label = function() return say("armour") end,
		description = function() return say("armourAbout") end,
		weight = 2500,
		stack = false,
		wear = Vest.part,
	})
	XEL.registerUsableItem(Vest.item, function(player, item)
		local source, look = player.source, player:getMeta("look")
		if not source then
			return
		elseif not look or not ours(player) then
			return player:notify(say("notOurs"), "info")
		elseif choosing[source] then
			return player:notify(say("wearBusy"), "warning")
		elseif player.metadata.isDead then
			return
		end
		-- Its number, from the first time it is put on.
		local was = item.metadata
		local id = type(was) == "table" and type(was.id) == "string" and was.id or nil
		if not id then
			id = string.format("%06x%06x", math.random(0, 0xffffff), math.random(0, 0xffffff))
			local ok = XEL.call("inventory.setMetadata", "player:" .. player.citizenid, item.slot, { id = id, armour = Vest.points }, was or {})
			if not ok then
				return player:notify(say("failed"), "error")
			end
		end
		if player.source ~= source or choosing[source] then
			return
		end
		local worn = player:getMeta("worn")
		worn = type(worn) == "table" and table.clone(worn) or {}
		worn[Vest.part] = worn[Vest.part] ~= id and id or nil
		if not player:setMeta("worn", worn) then
			return player:notify(say("failed"), "error")
		end
		if not worn[Vest.part] then
			guard[source] = { left = 0 }
			net.emit(source, "xel_character:armour", nil, 0) -- before it goes: else it would seem shot to pieces
		end
		fit(player)
		look_through(player) -- their game is told what it still stops
	end)

	-- It stopped something. Their own game says so, as it does for their health: it can only be less than it was.
	local hurting = {} -- player number -> true: one after the other
	net.on("xel_character:hit", function(source, id, left)
		local player = XEL.getPlayer(source)
		if not player or type(id) ~= "string" or type(left) ~= "number" or left ~= left or left < 0 or left ~= math.floor(left) or hurting[source] then
			return
		end
		hurting[source] = true
		XEL.thread(function()
			local box = player:getInventory()
			local item = box and Vest.find(box, id)
			local before = item and Vest.left(item)
			if item and left < before then
				if guard[source] and guard[source].id == id then
					guard[source].left = left
				end
				local after = table.clone(item.metadata)
				after.armour = left
				local ok = XEL.call("inventory.setMetadata", "player:" .. player.citizenid, item.slot, after, item.metadata)
				if ok and left <= 0 and player:exchange({ take = { { name = Vest.item, count = 1, slot = item.slot, metadata = after } } }) then
					player:notify(say("armourGone"), "warning")
				end
			end
			hurting[source] = nil
		end)
	end)
end

-- For scripts: armour for a while, on a vest that still stops something. It isn't kept. Whether they wear one; nil where this
-- resource doesn't look after armour.
provide("armour", function(source, points)
	local player = XEL.getPlayer(source)
	if not Vest.enabled or not player or not player:getMeta("look") or not ours(player) then
		return nil
	end
	local on = guard[source]
	if not on or not on.id or on.left <= 0 or type(points) ~= "number" or points ~= points or points <= 0 then
		return false
	end
	net.emit(source, "xel_character:armour", nil, 0, math.min(points, 1000))
	return true
end)

-- On or off duty, or another job: only when that changes what they wear. Their game listens to nothing while the screen is open.
local function change(player)
	if player.source and not choosing[player.source] and uniform_of(player) ~= wearing[player.source] then
		wear(player)
	elseif player.source and vest_of(player) and not choosing[player.source] then
		fit(player) -- the police have a vest of their own
	end
end
XEL.on("jobChanged", function(player)
	change(player)
end)

-- The bag that goes with the straps they wear, on their back for everyone to see.
local bags = {} -- hash of the straps -> what hangs there
for i, bag in type(Config.bags) == "table" and Config.bags or {} do
	if type(bag) == "table" and type(bag.straps) == "string" and type(bag.model) == "string" then
		for hash in bag.straps:gmatch("%x+") do
			bags[hash] = bag
		end
	else
		print(`Config.bags: number {i} needs straps and a model`)
	end
end
-- Whether xel_bag runs, and so hangs the inventory's bags: a name it doesn't provide is answered "provides no ...", and "is not
-- running" without it. Asked every few seconds: it may be started or stopped.
local asked_at, bag_runs = -math.huge, true
local function bags_hung(): boolean
	if type(call) == "function" and now() - asked_at >= 5 then
		asked_at = now()
		local ok, _, reason = pcall(call, "xel_bag", "xel_running")
		bag_runs = not (ok and type(reason) == "string" and reason:find("not running", 1, true))
	end
	return bag_runs
end
-- What should hang on them now, nothing on a body about to go. No bag in a car, whose seat it would go through, nor with one
-- from the inventory, which has the same place (xel_bag).
local function bag_for(p)
	local bag = bags[backs[p.source] or ""]
	local at = bag and player(p.source)
	if not at or type(at.car) == "table" then
		return nil
	end
	for name in p.items or {} do
		local def = XEL.shared.items[name]
		if def and def.holds and p:hasItem(name) and bags_hung() then
			return nil
		end
	end
	return bag
end
local function all_for(p)
	if now() < (making[p.source] or 0) or not ours(p) or not player(p.source) then
		return {}
	end
	return { bag = bag_for(p), badge = fronts[p.source] }
end
-- Whether somebody else is near enough to see what they wear.
local function seen(source: number): boolean
	local at = player(source)
	for _, p in XEL.getPlayers() do
		local other = p.source and p.source ~= source and player(p.source)
		if at and other and at.pos and other.pos and math.abs(at.pos.x - other.pos.x) + math.abs(at.pos.y - other.pos.y) < 100 then
			return true
		end
	end
	return false
end
if (next(bags) or pins) and type(props) == "table" and type(props.attach) == "function" then
	local function hang()
		local now_ = {}
		for _, p in XEL.getPlayers() do
			if p.source then
				now_[p.source] = all_for(p)
			end
		end
		for source, all in table.clone(hung) do
			local once_more = again[source] and now() >= again[source]
			if once_more then
				again[source] = nil
			end
			for name, one in table.clone(all) do
				if (now_[source] or {})[name] ~= one.bag or once_more and seen(source) then
					take_off(source, name)
				end
			end
		end
		for source, all in now_ do
			hung[source] = hung[source] or {}
			for name, bag in all do
				if not hung[source][name] then
					local called, prop = pcall(props.attach, source, bag.model, bag.bone or "chest", bag.offset, bag.rotation)
					hung[source][name] = called and prop and { bag = bag, prop = prop } or nil
				end
			end
		end
	end
	set_interval(1000, hang)
	-- Their game has made them.
	net.on("xel_character:made", function(source)
		if making[source] then
			making[source], again[source] = nil, now() + 8
			take_off(source)
			hang()
		end
	end)
end

-- On the screen nothing can be hung on the one who stands in for them: the same bag, or badge, is an object of the world there,
-- put where the bone would hold it.
if (next(bags) or pins) and type(prop) == "table" and type(prop.place) == "function" then
	local stands = {} -- player number -> {back, prop}: what is behind their stand-in, and what they last asked for
	-- `what`: straps, or what the badge is pinned on, and then how far their body pushes that out.
	net.on("xel_character:bag", function(source, what, yaw, push)
		local c, p = choosing[source], XEL.getPlayer(source)
		if c and p then
			local bag = type(what) == "string" and type(yaw) == "number" and math.abs(yaw) <= 360 and (bags[what] or badges[sex_of(p)][what])
			if bag and not bags[what] and type(push) == "number" and push == push then
				bag = pushed(bag, math.clamp(push, -0.03, 0.1))
			end
			c.back = bag and (bag.bone or "chest") == "chest" and { bag = bag, yaw = yaw } or nil
		end
	end)
	set_interval(200, function()
		for source, one in table.clone(stands) do
			local c = choosing[source]
			if not c or c.back ~= one.back then
				stands[source] = nil
				if one.prop then
					pcall(prop.remove, one.prop)
				end
			end
		end
		for source, c in choosing do
			local p, at = XEL.getPlayer(source), player(source)
			if c.back and not stands[source] and p and at and at.pos then
				local spec = Pieces.behind(c.back.bag, sex_of(p), at.pos, c.back.yaw, true)
				-- Close by only: the others see them as they are, facing another way.
				spec.model, spec.solid, spec.distance, spec.zone = c.back.bag.name or "0x" .. c.back.bag.model, false, 8, at.zone
				local ok, id = pcall(prop.place, spec)
				stands[source] = { back = c.back, prop = ok and id or nil }
			end
		end
	end)
end

-- The line of the job menu, for the jobs that have a uniform now.
local function offer()
	local at_work = {}
	for _, list in { uniforms, made } do
		for job in list do
			if not table.find(at_work, job) then
				table.insert(at_work, job)
			end
		end
	end
	if #at_work == 0 then
		return XEL.removeAction("uniform")
	end
	XEL.registerAction("uniform", {
		label = function() return say("uniform") end,
		jobs = at_work,
	}, function(player)
		if not player:getMeta("look") or not ours(player) then
			return player:notify(say("notOurs"), "info")
		end
		local plain = not player:getMeta("plainClothes")
		if player:setMeta("plainClothes", plain or nil) then
			change(player)
			player:notify(say(plain and "uniformOff" or "uniformOn"), "success")
		end
	end)
end
offer()

-- Keeps the uniform of a job from a grade up, or forgets it with nil. False when it couldn't be saved.
local function set_made(job: string, sex: string, grade: number, parts): boolean
	local new = table.clone(made)
	local by_sex = table.clone(new[job] or {})
	local list = {}
	for _, one in by_sex[sex] or {} do
		if one.grade ~= grade then
			table.insert(list, one)
		end
	end
	if parts then
		table.insert(list, { grade = grade, parts = parts })
	end
	by_sex[sex] = #list > 0 and list or nil
	new[job] = next(by_sex) and by_sex or nil
	if not pcall(store.set, "uniforms", new) then
		return false
	end
	made = new
	offer()
	for _, player in XEL.getPlayers() do
		change(player)
	end
	return true
end

-- The screen goes, and whoever stands at the place they are in may be seen again.
local function shut(source: number, ...)
	net.emit(source, "xel:client:alone", false)
	net.emit(source, "xel_character:close", ...)
end

-- The screen, for a player who is in the city. `prices`: only the parts it names, to buy. True, or false and why.
-- `work`: {job, grade, look}, a uniform to put together instead of their own clothes.
local function open(player, fresh: boolean, prices, reason: string?, work): (boolean, string?)
	local source = player.source
	if not source or able[source] ~= true then
		return false, "old"
	end
	local sex = sex_of(player)
	if not ours(player) then
		local ok, why = player:setModel(Pieces.model(sex))
		if not ok then
			return false, why
		end
	end
	choosing[source] = { citizenid = player.citizenid, prices = prices, reason = reason or say("bought"), work = work }
	local words = table.clone(Config.text.en)
	for key, text in texts() do
		words[key] = text
	end
	net.emit(source, "xel:client:alone", true)
	net.emit(source, "xel_character:open", {
		sex = sex,
		look = Pieces.checked(sex, work and work.look or player:getMeta("look"), work and Config.drop or FREE),
		name = `{player.firstname} {player.lastname}`,
		words = words,
		ready = say(fresh and "ready" or work and "uniformKeep" or prices and "leave" or "keep"),
		leave = not fresh and say("leave") or nil,
		prices = prices,
		work = work ~= nil, -- a uniform: nothing to pay, and unchanged clothes are kept too
		drop = work and Config.drop or FREE,
		street = Pieces.street,
		pins = pins,
		background = (Config.background == "gray" or Config.background == "grey") and "gray" or nil,
	})
	return true
end

local function keep(source, look)
	local player, c = XEL.getPlayer(source), choosing[source]
	if not player or not c or c.citizenid ~= player.citizenid or not XEL.cooldown(source, "face", 1) then
		return
	end
	local sex = sex_of(player)
	local kept = Pieces.checked(sex, look, c.work and Config.drop or FREE)
	if c.work then
		local parts = {}
		for _, part in Pieces.work do
			parts[part] = kept[part]
		end
		if not set_made(c.work.job, sex, c.work.grade, parts) then
			return net.emit(source, "xel_character:note", say("failed"))
		end
		choosing[source] = nil
		shut(source, sex, dressed(player, Pieces.checked(sex, player:getMeta("look"), FREE)))
		print(`{player.fullname} {player.citizenid} made the uniform of {c.work.job} ({sex}), from grade {c.work.grade}`)
		return player:notify(say("uniformKept"), "success")
	end
	-- What is new and a thing of its own comes with its thing. Not chosen in a shop: one they have already is enough.
	local owned = nil
	if Wardrobe.enabled then
		local box = player:getInventory()
		if player.source ~= source or choosing[source] ~= c then
			return
		elseif not box then
			return net.emit(source, "xel_character:note", say("failed"))
		end
		owned = Wardrobe.owned(box)
	end
	local total = 0
	local worn = player:getMeta("look") and Pieces.checked(sex, player:getMeta("look"), FREE) or {}
	if c.prices then
		-- A shop changes what it sells, whatever else was sent.
		local before = worn
		local bought = table.clone(before)
		for part, price in c.prices do
			bought[part] = kept[part]
			if kept[part] and kept[part] ~= before[part] then
				total += price
			end
		end
		kept = bought
	end
	local give, done = {}, as_items(player)
	for _, part in owned and Wardrobe.parts or {} do
		local piece = kept[part]
		if piece and done[part] and piece ~= worn[part] and (c.prices or not owned[part][piece]) then
			table.insert(give, Wardrobe.thing(sex, part, piece))
		end
	end
	-- The money, the things and the look in one go, or nothing of it.
	local ok, why = nil, nil
	for _, name in total > 0 and { "cash", "bank" } or { "cash" } do
		ok, why = player:exchange({ give = give, money = -total, account = name, meta = { look = kept } }, c.reason)
		if ok or why ~= "not_enough_money" then
			break
		end
	end
	if not ok then
		local note = why == "not_enough_money" and "poor" or (why == "no_room" or why == "too_heavy") and "wearRoom" or "failed"
		if note == "failed" then
			print(`look of {player.citizenid} not saved: {why}`)
		end
		return net.emit(source, "xel_character:note", say(note))
	end
	if not Wardrobe.enabled and player:getMeta("asItems") then
		player:setMeta("asItems", nil) -- should the setting be on again: the things for what they wear by then
	end
	choosing[source] = nil
	shut(source, sex, dressed(player, kept))
	player:notify(say("saved"), "success")
	look_through(player)
end
net.on("xel_character:done", function(source, look)
	XEL.thread(keep, source, look)
end)

-- Away without a change.
net.on("xel_character:leave", function(source)
	local c, player = choosing[source], XEL.getPlayer(source)
	if c and player and player:getMeta("look") then
		choosing[source] = nil
		shut(source, "same")
		change(player)
		look_through(player)
	end
end)

-- For the core: whether new characters can only choose a face of their own.
provide("everyone", function()
	return Config.everyone == true
end)

-- For an ID card: which picture of the sheet of faces is theirs, from 0. Nil for an unknown face.
provide("face", function(sex, face)
	for i, line in Looks[sex == "f" and "f" or "m"].faces do
		if line[1] == face then
			return i - 1
		end
	end
	return nil
end)

-- For the core: what a character kept with `look` is made of. Nil for a body that isn't ours. Without what only the street
-- people have: the core brings nobody, and a piece refused once is refused until the game is closed. Their own game puts it
-- on right after.
provide("pieces", function(sex, model, look)
	sex = sex == "f" and "f" or "m"
	return same_model(model, Pieces.model(sex)) and Pieces.list(sex, Pieces.without(sex, (pinned(sex, Pieces.checked(sex, look, FREE))))) or nil
end)
-- The same with the clothes of the street people on, and `donors`: who has them, for a platform that brings them itself.
-- Nil for a look without any, and for one that needs more of them than the platform takes.
provide("whole", function(sex, model, look)
	sex = sex == "f" and "f" or "m"
	if not same_model(model, Pieces.model(sex)) then
		return nil
	end
	local is = pinned(sex, Pieces.checked(sex, look, FREE))
	local donors = Pieces.donors(sex, is)
	return #donors > 0 and #donors <= 4 and { pieces = Pieces.list(sex, is), donors = donors } or nil
end)

-- For a clothes shop: `call("xel_character", "shop", source, {top = 35, ...})`. Nil for someone this
-- resource doesn't dress; else whether the screen opened.
provide("shop", function(source, prices)
	local player = XEL.getPlayer(source)
	if not player or not player:getMeta("look") or not ours(player) then
		return nil
	end
	local sold = {}
	for _, part in Pieces.garments do
		local price = type(prices) == "table" and tonumber(prices[part])
		if price and price >= 0 then
			sold[part] = price
		end
	end
	return (open(player, false, sold))
end)

-- A barber and a tattoo parlour: the same screen, with what they change.
for kind, icon in { barber = "blip_store_barber", tattoo = "blip_store_tattoo" } do
	local prices = {}
	for part, price in type(Config.shops) == "table" and Config.shops[kind] or {} do
		if Pieces.part(part) and type(price) == "number" and price >= 0 then
			prices[part] = price
		else
			print(`Config.shops.{kind}.{part}: not a part of the screen, or not a price`)
		end
	end
	if next(prices) then
		XEL.registerPlaceType(kind, {
			label = function() return say(kind) end,
			prompt = function() return say(kind .. "Prompt") end,
			icon = icon,
			ped = "a_f_x_kl_genshopkeeper_00", -- who stands there, where the platform can show them
			counter = true, -- the game's own person instead, where it has one
			radius = 2,
			group = "shops",
		}, function(player)
			if able[player.source] ~= true then
				return player:notify(say("old"), "warning")
			elseif not player:getMeta("look") or not ours(player) then
				return player:notify(say("notOurs"), "info")
			end
			if not open(player, false, prices, say(kind .. "Bought")) then
				player:notify(say("failed"), "error")
			end
		end)
	end
end

local function begin(player)
	if not player.source or able[player.source] == nil then
		return -- heard of again when their game says hello
	end
	-- Chosen with "Change look" in the list: the screen, once.
	if player:getMeta("lookAgain") then
		player:setMeta("lookAgain", nil)
		local has = player:getMeta("look") ~= nil and ours(player)
		if has then
			wear(player)
		end
		local ok, why = open(player, not has)
		if not ok then
			player:notify(say(why == "old" and "old" or "failed"), "warning")
		end
		return
	end
	if player:getMeta("look") then
		wear(player)
	elseif (Config.onCreate and ours(player)) or Config.everyone then
		local ok, why = open(player, true)
		if not ok and why == "old" then
			player:notify(say("old"), "warning")
		end
	end
end

-- What they bought on a page of the game's own stores: their game says what is new there, and it is worth nothing without the
-- payment, which the core knows. The price may be told later than the thing.
local racks = Wardrobe.enabled and Config.racks ~= false
local LEAST = 2 -- the cheapest of them, in the game's own dollars
local buying = {} -- player number -> how many are looked at now
net.on("xel_character:bought", function(source, piece)
	local player = XEL.getPlayer(source)
	if not racks or not player or (buying[source] or 0) >= 5 or not player:getMeta("look") or not ours(player) then
		return
	end
	local sex = sex_of(player)
	local part = Wardrobe.part(sex, piece)
	if not part or FREE[piece] then
		return
	end
	buying[source] = (buying[source] or 0) + 1
	XEL.thread(function()
		local thing = Wardrobe.thing(sex, part, piece)
		local ok, why
		for try = 1, 3 do
			ok, why = XEL.call("item.paid", player.citizenid, thing.name, thing.metadata, LEAST)
			if ok or why ~= "not_paid" or try == 3 then
				break
			end
			XEL.wait(1500)
			if player.source ~= source then
				break
			end
		end
		buying[source] = buying[source] and buying[source] > 1 and buying[source] - 1 or nil
		if player.source ~= source or not ok and why == "not_paid" then
			return
		end
		net.emit(source, "xel_character:kept", piece) -- the game's own goes: it can be bought again
		if ok then
			player:notify(say("pocketed", { what = say(part) }), "success")
		else
			player:notify(say("wearRoom"), "warning")
		end
	end)
end)

-- Their game stands in the city, and can or can't do this.
net.on("xel_character:hello", function(source, can, fits)
	able[source], light[source], guard[source] = can == true, fits == true or nil, nil
	local player = XEL.getPlayer(source)
	if player and XEL.cooldown(source, "look", 1) then
		XEL.thread(begin, player)
		look_through(player)
	end
	if player and racks and XEL.shared.config.gameMoney then
		net.emit(source, "xel_character:racks", FREE)
	end
end)
XEL.on("playerUnloaded", function(_, _, source)
	choosing[source], wearing[source], backs[source], fronts[source], late[source], guard[source] = nil, nil, nil, nil, nil, nil
	shut(source)
end)
on("player_left", function(p)
	able[p.id], choosing[p.id], wearing[p.id], backs[p.id], hung[p.id], making[p.id], again[p.id], fronts[p.id], late[p.id], turn[p.id], light[p.id], guard[p.id] = nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil
end)

XEL.registerCommand("face", {
	help = function() return say("command") end,
	group = "admin",
	args = { { name = "player", type = "player", optional = true } },
}, function(ctx, args)
	local player = args.player or ctx.player
	local ok, why = false, nil
	if player then
		ok, why = open(player, false)
	end
	if not ok then
		ctx.reply(say(why == "old" and "old" or "failed"))
	end
end)

-- The staff put a uniform together on the same screen: only clothes, for nothing, and their own don't change.
XEL.registerCommand("uniform", {
	help = function() return say("uniformCommand") end,
	group = "admin",
	playersOnly = true,
	args = { { name = "job", type = "string" }, { name = "grade", type = "number", optional = true }, { name = "off", type = "string", optional = true } },
}, function(ctx, args)
	local player = ctx.player
	local job = XEL.shared.jobs[args.job]
	local grade = args.grade or 0
	local known = false
	for _, one in job and job.grades or {} do
		known = known or one.level == grade
	end
	if not known then
		return ctx.reply(say("uniformNoJob"))
	end
	local sex = sex_of(player)
	if args.off then
		if args.off ~= "off" then
			return ctx.reply(say("uniformCommand"))
		end
		return ctx.reply(say(set_made(args.job, sex, grade, nil) and "uniformForgotten" or "failed"))
	elseif not player:getMeta("look") or not ours(player) then
		return ctx.reply(say("notOurs"))
	end
	local look = Pieces.checked(sex, player:getMeta("look"), FREE)
	local now_ = made_for(args.job, sex, grade)
	local free = {}
	for _, part in Pieces.work do
		free[part] = 0
	end
	local ok, why = open(player, false, free, nil, { job = args.job, grade = grade, look = now_ and Pieces.dress(look, now_.parts) or look })
	if not ok then
		ctx.reply(say(why == "old" and "old" or "failed"))
	end
end)
