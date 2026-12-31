-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Inventories: what is in a character's pockets, a stash, a trunk.
-- Each is a set of numbered slots. Every change is worked out first and applied
-- whole, so nothing is ever half added or left in two places.

local Inventory = {}
Core.inventory = Inventory

local open = {} -- id -> inventory in memory
-- The same, for as long as anything still holds one: a script that waited while an
-- inventory was put away gets the same table back, never a second copy.
local alive = setmetatable({}, { __mode = "v" })
local loading = {} -- id -> threads waiting for it

local function definition(name: any)
	return type(name) == "string" and Core.shared.items[name] or nil
end

-- A thing that takes a slot of its own (a weapon, a phone) has a number nobody else's has, kept with it wherever it
-- goes. No script and no game ever sees it. If the same number turns up in two places, one of the two is a copy.
local whereabouts = setmetatable({}, { __mode = "v" }) -- number -> the inventory it is in

local function settle(inv, item)
	local def = definition(item.name)
	if inv.id and def and not def.stack then
		item.uid = item.uid or Core.uniqueId()
		whereabouts[item.uid] = inv
	end
end

-- A bag holds things of its own (`holds` of an item). They are an inventory named after the bag's number, so they go
-- wherever the bag goes: pockets, a trunk, the ground, somebody else.
local IN_BAG = "bag:"
local function holds(name: any)
	local def = definition(name)
	return def and def.holds or nil
end

-- What somebody has on them and not in their pockets: things to wear and the bag, and with the wheel the weapons
-- (`inventory.apart`). It is all one inventory, so whoever counts, searches or takes finds everything. Such a thing only has
-- a slot of another room, and its weight isn't the pockets'.
local ROOMS = { { name = "wear", first = 1001 }, { name = "weapons", first = 2001 } }
local PAST = 1000 -- slots of the pockets are all below

local function room_of(inv, def): any?
	local apart = inv.owner and def and Config.inventory.apart
	if type(apart) ~= "table" then
		return nil
	end
	local which = if def.wear or def.holds then 1 elseif def.weapon and Config.weapons.wheel == true then 2 else nil
	local r = which and ROOMS[which]
	local size = r and XEL.int(apart[r.name], 1, 200)
	return size and { name = r.name, first = r.first, last = r.first + size - 1 } or nil
end

-- The first and the last slot a thing can have there.
local function range(inv, def): (number, number)
	local r = room_of(inv, def)
	if r then
		return r.first, r.last
	end
	return 1, inv.slots
end

local function weigh(inv, def): number
	return if not def or room_of(inv, def) then 0 else def.weight or 0
end

-- What a weapon is, as the game's wheel sorts them: "handguns", "longGuns", "melee", "thrown" or "tools" (binoculars and the like).
local function weapon_kind(def): string?
	local w = def and def.weapon and Config.weaponHashes[def.weapon]
	if not w then
		return nil
	elseif w.thrown then
		return "thrown"
	elseif w.melee then
		return "melee"
	elseif w.ammo or w.untested then
		return if w.small then "handguns" else "longGuns"
	end
	return if w.lethal then "melee" else "tools"
end

-- "handguns", "longGuns" or "thrown", and how many of them somebody carries at most (`weapons.most`): the game has a place for
-- two guns of each, and what is thrown weighs nothing on them. Nil: no gun, or no limit.
local function gun_limit(name: any): (string?, number?)
	local kind = weapon_kind(definition(name))
	if kind ~= "handguns" and kind ~= "longGuns" and kind ~= "thrown" then
		return nil, nil
	end
	local most = Config.weapons.most
	return kind, if type(most) == "table" then tonumber(most[kind]) else nil
end

-- Why something can't go into `inv`, or nil. A bag: not into another bag, and one on each back. A gun: so many in the pockets;
-- what was there before the limit stays. `leaving`: what makes room for it.
local function misfit(inv, name: string, leaving: any?, count: number?): string?
	-- A weapon locker: guns, blades, their rounds and parts.
	if inv.only == "weapons" and not (definition(name) or {}).arms then
		return "only_weapons"
	end
	local kind, limit = gun_limit(name)
	if kind and limit and inv.owner and not inv.anything then
		local n = count or 1
		for _, item in inv.items do
			if item ~= leaving and gun_limit(item.name) == kind then
				n += item.count
			end
		end
		if n > limit then
			return if kind == "handguns" then "handguns_full" elseif kind == "thrown" then "thrown_full" else "long_guns_full"
		end
	end
	if not holds(name) then
		return nil
	elseif inv.inBag then
		return "bag_in_bag"
	elseif inv.owner then
		for _, item in inv.items do
			if item ~= leaving and holds(item.name) then
				return "one_bag"
			end
		end
	end
	return nil
end

-- Another inventory in memory that has it, or nil.
local function holder_of(uid: string, but)
	local other = whereabouts[uid]
	if other and other ~= but then
		for _, item in other.items do
			if item.uid == uid then
				return other
			end
		end
	end
	return nil
end

-- A stash that doesn't say how big it is. The settings are those of the pockets.
local STASH = { slots = 30, maxWeight = 30000 }

local function new(id: string, options)
	local size = if id:sub(1, 7) == "player:" then Config.inventory else STASH
	return {
		id = id,
		label = options.label or id,
		slots = options.slots or size.slots,
		maxWeight = options.maxWeight or size.maxWeight,
		only = options.only, -- "weapons": it takes nothing else
		items = {}, -- slot number -> {name, count, metadata}
		owner = options.owner, -- the character whose pockets these are
		inBag = id:sub(1, #IN_BAG) == IN_BAG or nil,
		viewers = {}, -- player number -> true
		usedAt = now(),
	}
end

-- Reads what was saved. An item this server no longer has is kept, not lost:
-- it shows by its name and comes back to life when its definition does.
local function fill(inv, text: any)
	if type(text) ~= "string" then
		return
	end
	local ok, list = pcall(json.decode, text)
	if not ok or type(list) ~= "table" then
		print(`inventory {inv.id}: what was saved can't be read; left as it is, starting empty in memory`)
		inv.frozen = true
		return
	end
	local seen = {}
	for _, item in list do
		local good = type(item) == "table" and type(item.name) == "string" and XEL.int(item.slot, 1) and XEL.int(item.count, 1)
		local uid = good and type(item.uid) == "string" and item.uid or nil
		local copy_of = uid and (seen[uid] and inv or holder_of(uid, inv))
		if copy_of then
			print(`inventory {inv.id}: a copy of {item.name} (number {uid}), which is in {copy_of.id}, was taken away`)
			inv.cleaned = true
		elseif good then
			if uid then
				seen[uid] = true
			end
			inv.items[item.slot] = { name = item.name, count = item.count, metadata = item.metadata, uid = uid }
			settle(inv, inv.items[item.slot])
		else
			print(`inventory {inv.id}: one entry can't be read and is left out`)
		end
	end
end

local function saved(inv): string
	local list = {}
	for slot, item in inv.items do
		table.insert(list, { slot = slot, name = item.name, count = item.count, metadata = item.metadata, uid = item.uid })
	end
	table.sort(list, function(a, b)
		return a.slot < b.slot
	end)
	return #list == 0 and "[]" or json.encode(list)
end

function Inventory.weight(inv): number
	local total = 0
	for _, item in inv.items do
		total += weigh(inv, definition(item.name)) * item.count
	end
	return total
end

-- Each thing in its room: those from before there were any, or from before a change of the settings. One without a place left
-- stays where it is; pockets that are full keep it in a slot past their size, to be taken out of. Whether something moved.
local function tidy(inv): boolean
	if not inv.owner or inv.frozen then
		return false
	end
	local slots, moved = {}, false
	for slot in inv.items do
		table.insert(slots, slot)
	end
	table.sort(slots)
	for _, slot in slots do
		local def = definition(inv.items[slot].name)
		local first, last = range(inv, def)
		if first == 1 then
			last = PAST
		end
		if (slot < first or slot > last) and (def or slot > PAST) then
			for to = first, last do
				if not inv.items[to] then
					inv.items[to], inv.items[slot] = inv.items[slot], nil
					moved = true
					break
				end
			end
		end
	end
	return moved
end
Inventory.tidy = tidy

function Inventory.count(inv, name: string): number
	local total = 0
	for _, item in inv.items do
		if item.name == name then
			total += item.count
		end
	end
	return total
end

-- {name = count}, as players' mirrors carry it.
function Inventory.totals(inv)
	local out = {}
	for _, item in inv.items do
		out[item.name] = (out[item.name] or 0) + item.count
	end
	return out
end

-- What goes from the pockets to the bag and back by itself. What is worn, a weapon and the bag never do: the bag's aren't on them.
local function loose(def): boolean
	return not (def and (def.weapon or def.wear or def.holds))
end

-- {name = count} of what they can hand over, sell or work with: the pockets, and the loose things in the bag they carry.
-- What scripts count (`itemCount`), and what they can take without naming a slot.
function Inventory.counts(inv)
	local out, inside = Inventory.totals(inv), Inventory.inside(inv)
	for _, item in inside and inside.items or {} do
		if loose(definition(item.name)) then
			out[item.name] = (out[item.name] or 0) + item.count
		end
	end
	return out
end

-- Whether they have it on. A thing to wear says which part of a look it is (`wear`), and its own data which piece: the look
-- kept with the character is what they wear, so nothing has to be written in the thing, and it is worn in nobody else's pockets.
-- One that has a number of its own (`id`) instead is worn when the character's `worn` names it for that part.
local function worn(inv, item): boolean
	local def = definition(item.name)
	local owner = def and def.wear and inv.owner
	if not owner or type(item.metadata) ~= "table" then
		return false
	end
	local look, on_ = owner.metadata.look, owner.metadata.worn
	local piece, id = item.metadata.piece, item.metadata.id
	return type(look) == "table" and type(piece) == "string" and look[def.wear] == piece
		or type(on_) == "table" and type(id) == "string" and on_[def.wear] == id
end

-- As the page and other resources read it.
function Inventory.public(inv)
	local list = {}
	for slot, item in inv.items do
		local def = definition(item.name)
		local own = item.metadata and item.metadata.label -- one with a name of its own
		table.insert(list, {
			slot = slot,
			name = item.name,
			label = type(own) == "string" and own ~= "" and own or def and def.label or item.name,
			count = item.count,
			weight = (def and def.weight or 0) * item.count,
			description = def and def.description or nil,
			usable = def ~= nil and def.usable,
			drawn = def ~= nil and def.weapon ~= nil and Core.weapons.out(inv.owner, def.weapon) or nil,
			wear = def and def.wear or nil,
			worn = worn(inv, item) or nil,
			metadata = item.metadata,
		})
	end
	table.sort(list, function(a, b)
		return a.slot < b.slot
	end)
	-- A weapon is out by its kind: two items of it would both say so. Only one is: the slot last used, else the first.
	local owner = inv.owner
	local sess = owner and owner.source and Core.sessions[owner.source]
	local chosen = sess and sess.drawnSlot or {}
	local seen, on = {}, {}
	for _, item in list do
		-- Two of the same piece: one is on.
		if item.worn then
			item.worn = not on[item.wear] or nil
			on[item.wear] = true
		end
		local def = item.drawn and definition(item.name)
		local weapon = def and def.weapon
		if weapon then
			local want = chosen[weapon]
			local there = want and inv.items[want]
			if seen[weapon] or (there and there.name == item.name and want ~= item.slot) then
				item.drawn = nil
			else
				seen[weapon] = true
				-- With parts on it, and a resource that takes them off (xel_gunparts): the page has a button for it.
				local parts = item.metadata and item.metadata.parts
				item.partoff = type(parts) == "table" and next(parts) ~= nil and owner.source ~= nil
					and Core.jobmenu.named(owner, "partoff") ~= nil or nil
			end
		end
	end
	return {
		id = inv.id,
		label = inv.label,
		slots = inv.slots,
		weight = Inventory.weight(inv),
		maxWeight = inv.maxWeight,
		items = list,
	}
end

-- Which of an item's own data the page shows: those with a text `ui.meta_<key>`.
local shown_keys = nil
local function for_page(metadata)
	if type(metadata) ~= "table" then
		return nil
	end
	if not shown_keys then
		shown_keys = {}
		for key in Core.pageText() do
			local name = key:match("^meta_(.+)$")
			if name then
				shown_keys[name] = true
			end
		end
		for _, name in { "name", "dob", "citizenid", "serial", "plate", "purity", "effects", "style" } do
			shown_keys[name] = true
		end
	end
	local out = nil
	for key, value in metadata do
		if shown_keys[key] and (type(value) == "string" or type(value) == "number") then
			out = out or {}
			out[key] = value
		end
	end
	return out
end

-- An inventory for someone's screen: what it draws, and no more. The rest of the items' data stays here (a mark a
-- script put on them is nobody's to read), and so does the id: that of someone's pockets is their citizen ID.
-- Things beyond the present size, from a time when it was bigger, get slots to be taken out of.
local function for_screen(inv, name: string)
	local view = Inventory.public(inv)
	view.id = name
	view.only = inv.only
	view.rooms = {}
	for _, r in ROOMS do
		local size = inv.owner and type(Config.inventory.apart) == "table" and XEL.int(Config.inventory.apart[r.name], 1, 200)
		if size and (r.name ~= "weapons" or Config.weapons.wheel == true) then
			table.insert(view.rooms, { name = r.name, first = r.first, slots = size })
		end
	end
	for _, item in view.items do
		item.metadata = for_page(item.metadata)
		local def = definition(item.name)
		item.weaponKind = weapon_kind(def)
		item.weapon = item.weaponKind and Config.weaponHashes[def.weapon].hash or nil
		item.held = item.drawn and Core.weapons.held(inv.owner, definition(item.name).weapon) or nil
		if item.slot <= PAST then
			view.slots = math.max(view.slots, item.slot)
		end
	end
	return view
end

-- What they have, for `tell`: the pockets, and all that is in their bag with that bag's id.
local function has_now(inv)
	local inside = Inventory.inside(inv)
	return { own = Inventory.totals(inv), bag = inside and inside.id, inside = inside and Inventory.totals(inside) or {} }
end

-- Tells a player what they got and what is gone, all that happened at once in one go. From the pockets to the bag and back
-- is no news, and with another bag than before, what is in it isn't either. `inv.told`: what they know of; nil while they
-- aren't playing.
local function tell(inv)
	if inv.telling or not inv.told then
		return
	end
	inv.telling = true
	set_timeout(60, function()
		inv.telling = nil
		local source, before = inv.owner and inv.owner.source, inv.told
		if not source or not before then
			return
		end
		local after = has_now(inv)
		inv.told = after
		local same = after.bag == before.bag
		local function had(of, name: string): number
			return (of.own[name] or 0) + (same and of.inside[name] or 0)
		end
		local news, seen = {}, {}
		local function look(name: string)
			if seen[name] then
				return
			end
			seen[name] = true
			local by = had(after, name) - had(before, name)
			if by ~= 0 then
				local def = definition(name)
				table.insert(news, { name = name, label = def and def.label or name, by = by })
			end
		end
		for _, of in { after.own, after.inside, before.own, before.inside } do
			for name in of do
				look(name)
			end
		end
		if #news > 0 then
			table.sort(news, function(a, b)
				return a.label < b.label
			end)
			net.emit(source, "xel:client:items", news)
		end
	end)
end

-- From here on, changes are news to them.
function Inventory.watch(inv)
	inv.told = has_now(inv)
end

-- Shows it again to whoever is looking, when only its look changed.
function Inventory.refresh(inv)
	for source in inv.viewers do
		Inventory.show(source)
	end
end

-- Saves it and tells whoever is looking.
local function changed(inv)
	inv.usedAt = now()
	tell(inv)
	if not inv.frozen and not inv.onGround then
		Core.db.touch("inventory:" .. inv.id, function()
			return "INSERT INTO xel_inventories(id, items, updated_at) VALUES(?, ?, ?) ON CONFLICT(id) DO UPDATE SET items = excluded.items, updated_at = excluded.updated_at",
				{ inv.id, saved(inv), os.time() }
		end)
	end
	if inv.owner then
		Core.weapons.check(inv.owner)
		Core.characters.update(inv.owner, "items")
	end
	local on_ = inv.inBag and whereabouts[inv.id:sub(#IN_BAG + 1)]
	if on_ and on_.owner and Inventory.inside(on_) == inv then
		tell(on_) -- what is in the bag they carry is theirs to count, too
		Core.characters.update(on_.owner, "items")
	end
	for source in inv.viewers do
		Inventory.show(source)
	end
	if inv.onGround then
		inv.onGround() -- a pile on the ground (server/drops.luau): not saved, and gone once it is empty
	end
end

-- The slots `count` of an item would go to, or nil and why not.
-- {{slot, count, metadata}}, nothing is changed yet.
local function plan(inv, name: string, count: number, metadata, slot: number?)
	if inv.frozen then
		return nil, "database" -- it can't be saved: what went in would be gone after a restart
	end
	local def = definition(name)
	if not def then
		return nil, "unknown_item"
	end
	local why = misfit(inv, name, nil, count) or (inv.owner and def.holds and count > 1 and "one_bag") or nil
	if why then
		return nil, why
	end
	local heavy = weigh(inv, def) * count
	if heavy > 0 and Inventory.weight(inv) + heavy > inv.maxWeight then
		return nil, "too_heavy"
	end
	local first, last = range(inv, def)
	if slot then
		local there = inv.items[slot]
		if slot < first or slot > last then
			return nil, "no_room"
		end
		if there and not (def.stack and there.name == name and Core.same(there.metadata, metadata)) then
			return nil, "no_room"
		end
		if not def.stack and count > 1 then
			return nil, "no_room"
		end
		return { { slot = slot, count = count, metadata = metadata } }
	end
	if def.stack then
		for s = first, last do
			local item = inv.items[s]
			if item and item.name == name and Core.same(item.metadata, metadata) then
				return { { slot = s, count = count, metadata = metadata } }
			end
		end
	end
	local steps = {}
	local left = def.stack and 1 or count
	for s = first, last do
		if left == 0 then
			break
		end
		if not inv.items[s] then
			table.insert(steps, { slot = s, count = def.stack and count or 1, metadata = metadata })
			left -= 1
		end
	end
	if left > 0 then
		return nil, "no_room"
	end
	return steps
end

local function place(inv, name: string, steps)
	local def = definition(name)
	for _, step in steps do
		local there = inv.items[step.slot]
		if there then
			there.count += step.count
		else
			local metadata = Core.copy(step.metadata)
			-- Something with its own history: a weapon gets a serial number.
			if def.weapon and not def.stack and not (metadata and metadata.serial) then
				metadata = metadata or {}
				metadata.serial = Core.randomCode(8)
			end
			inv.items[step.slot] = { name = name, count = step.count, metadata = metadata, uid = step.uid }
			settle(inv, inv.items[step.slot])
		end
	end
end

local function good_count(count: any): number?
	return type(count) == "number" and XEL.int(count, 1, 1000000) or nil
end

local function depth_of(value: any, deep: number): number
	if type(value) ~= "table" or deep > 12 then
		return deep
	end
	local most = deep
	for _, v in value do
		most = math.max(most, depth_of(v, deep + 1))
	end
	return most
end

-- Plain data, small and shallow: it is saved inside the whole inventory.
local function good_metadata(metadata: any): boolean
	if metadata == nil then
		return true
	end
	if type(metadata) ~= "table" or depth_of(metadata, 1) > 10 then
		return false
	end
	local ok, text = pcall(json.encode, metadata)
	return ok and #text <= 4000
end

function Inventory.canCarry(inv, name, count, metadata)
	local n = good_count(count)
	if not n then
		return nil, "invalid_amount"
	end
	local steps, why = plan(inv, name, n, metadata)
	if not steps then
		return nil, why
	end
	return true
end

function Inventory.add(inv, name, count, metadata, slot)
	local n = good_count(count)
	if not n then
		return nil, "invalid_amount"
	end
	if not good_metadata(metadata) then
		return nil, "invalid_metadata"
	end
	if metadata and next(metadata) == nil then
		metadata = nil
	end
	local steps, why = plan(inv, name, n, metadata, slot)
	if not steps then
		return nil, why
	end
	place(inv, name, steps)
	changed(inv)
	return true
end

-- Several at once, all or none. list = {{name, count, metadata?}}.
-- `before` runs once everything is known to fit; returning nil and a reason
-- there stops it all (the money of a purchase).
function Inventory.addAll(inv, list, before)
	-- Tried on a copy: later items have to fit beside the earlier ones.
	local trial = { slots = inv.slots, maxWeight = inv.maxWeight, items = Core.copy(inv.items), frozen = inv.frozen, owner = inv.owner, inBag = inv.inBag, only = inv.only }
	local all = {}
	for _, entry in list do
		local n = good_count(entry.count)
		if not n then
			return nil, "invalid_amount"
		end
		if not good_metadata(entry.metadata) then
			return nil, "invalid_metadata"
		end
		local steps, why = plan(trial, entry.name, n, entry.metadata)
		if not steps then
			return nil, why
		end
		if #steps == 1 then
			steps[1].uid = entry.uid
		end
		place(trial, entry.name, steps)
		table.insert(all, { name = entry.name, steps = steps })
	end
	if before then
		local ok, why = before()
		if not ok then
			return nil, why
		end
	end
	for _, entry in all do
		place(inv, entry.name, entry.steps)
	end
	changed(inv)
	return true
end

-- An empty one that isn't in the database yet: a new character's pockets.
function Inventory.fresh(id: string, options)
	local inv = new(id, options)
	open[id], alive[id] = inv, inv
	return inv
end

local function take(inv, slot: number, count: number)
	local item = inv.items[slot]
	item.count -= count
	if item.count <= 0 then
		inv.items[slot] = nil
	end
end

-- Out of `inv`, or nil and why not. Nobody is told and nothing saved yet. `metadata`, with a slot: what is in it must
-- be exactly that one, not another of the same name put there meanwhile.
local function pull(inv, name, count, slot, metadata)
	local n = good_count(count)
	if not n then
		return nil, "invalid_amount"
	end
	if slot then
		local item = inv.items[slot]
		if not item or item.name ~= name or item.count < n then
			return nil, "not_enough_items"
		end
		if metadata ~= nil and not Core.same(item.metadata or {}, metadata) then
			return nil, "not_enough_items"
		end
		take(inv, slot, n)
	else
		if type(name) ~= "string" or Inventory.count(inv, name) < n then
			return nil, "not_enough_items"
		end
		for s = inv.slots, 1, -1 do
			local item = inv.items[s]
			if item and item.name == name and n > 0 then
				local part = math.min(n, item.count)
				take(inv, s, part)
				n -= part
			end
		end
		-- Slots beyond the present size, from a time when it was bigger.
		for s, item in Core.copy(inv.items) do
			if item.name == name and n > 0 then
				local part = math.min(n, item.count)
				take(inv, s, part)
				n -= part
			end
		end
	end
	return true
end

-- Takes `count` of an item, from `slot` only if given.
function Inventory.remove(inv, name, count, slot)
	local ok, why = pull(inv, name, count, slot)
	if ok then
		changed(inv)
	end
	return ok, why
end

-- The most of `count` of an item that `inv` takes now.
local function most(inv, name: string, count: number, metadata): number
	local least, top = 0, count
	while least < top do
		local n = (least + top + 1) // 2
		if plan(inv, name, n, metadata) then
			least = n
		else
			top = n - 1
		end
	end
	return least
end

-- As much of `count` of an item as fits, into the first of `into` that has room, then the next (a bag, then the
-- pockets). How many went in.
function Inventory.stow(into, name, count)
	local n = good_count(count)
	if not n or not definition(name) then
		return nil, if n then "unknown_item" else "invalid_amount"
	end
	local left = n
	-- What is worn or carried on them goes there, not in the bag.
	local def = definition(name)
	local order = table.clone(into)
	table.sort(order, function(a, b)
		local on_a, on_b = room_of(a, def) ~= nil, room_of(b, def) ~= nil
		if on_a ~= on_b then
			return on_a
		end
		return table.find(into, a) < table.find(into, b)
	end)
	for _, inv in order do
		local part = most(inv, name, left)
		if part > 0 then
			place(inv, name, plan(inv, name, part))
			changed(inv)
			left -= part
		end
		if left == 0 then
			break
		end
	end
	return n - left
end

-- Some things out and others in, all or nothing: what leaves makes room for what comes.
-- takes = {{name, count, slot?, metadata?, inBag?}}, gives = {{name, count, metadata?, inBag?}}.
-- `bag`: what is in the bag they carry counts too: the pockets first, then the bag, but for what isn't `loose`. With
-- `bag_first`, or `inBag` on a thing that comes, the other way round. A `slot` is one of the pockets, or with `inBag` of the bag.
-- `before` runs once it is known to work; nil and a reason there stops it. It changes no inventory.
function Inventory.exchange(inv, takes, gives, bag, bag_first: boolean?, before)
	-- Somebody with more than there is room for now: they may end up with as much as they had, not with more.
	local function stacks(of): (number, number)
		local n, top = 0, 0
		for slot in of.items do
			if slot <= PAST then
				n, top = n + 1, math.max(top, slot)
			end
		end
		return n, top
	end
	local function copy(of)
		local n, top = stacks(of)
		return {
			slots = if n > of.slots then top else of.slots, most = math.max(n, of.slots), maxWeight = math.max(of.maxWeight, Inventory.weight(of)),
			items = Core.copy(of.items), frozen = of.frozen, owner = of.owner, inBag = of.inBag,
		}
	end
	for _, entry in takes do
		if holds(entry.name) then
			bag = nil -- the bag itself goes: nothing is put into it
		end
	end
	if bag and bag.frozen then
		bag = nil -- it can't be saved
	end
	local trial, inside = copy(inv), bag and copy(bag)
	for _, entry in takes do
		local count = entry.count
		if entry.slot and entry.inBag then
			local ok, why
			if inside then
				ok, why = pull(inside, entry.name, count, entry.slot, entry.metadata)
			end
			if not ok then
				return nil, why or "not_enough_items"
			end
			count = 0
		elseif inside and not entry.slot and good_count(count) and type(entry.name) == "string" and (bag_first or loose(definition(entry.name))) then
			local want = if bag_first then count else count - Inventory.count(trial, entry.name)
			local there = math.min(want, Inventory.count(inside, entry.name))
			if there > 0 then
				pull(inside, entry.name, there)
				count -= there
			end
		end
		if count ~= 0 then
			local ok, why = pull(trial, entry.name, count, entry.slot, entry.metadata)
			if not ok then
				return nil, why
			end
		end
	end
	for _, entry in gives do
		local n = good_count(entry.count)
		if not n then
			return nil, "invalid_amount"
		end
		if not good_metadata(entry.metadata) then
			return nil, "invalid_metadata"
		end
		local metadata = entry.metadata
		if metadata and next(metadata) == nil then
			metadata = nil
		end
		local def = definition(entry.name)
		local a, b = trial, nil -- where it goes, and where the rest of it
		if inside and (bag_first or entry.inBag) and def and not room_of(trial, def) then
			a, b = inside, trial
		elseif inside and loose(def) then
			b = inside
		end
		local part = if b then most(a, entry.name, n, metadata) else 0
		if part > 0 then
			place(a, entry.name, plan(a, entry.name, part, metadata))
		end
		if part < n then
			local steps, why = plan(b or a, entry.name, n - part, metadata)
			if not steps then
				return nil, why
			end
			place(b or a, entry.name, steps)
		end
	end
	for _, one in { trial, inside } do
		if stacks(one) > one.most then
			return nil, "no_room"
		end
	end
	if before then
		local ok, why = before()
		if not ok then
			return nil, why
		end
	end
	local both = if bag then { [inv] = trial, [bag] = inside } else { [inv] = trial }
	for of, now_ in both do
		for slot, item in now_.items do
			local was = of.items[slot]
			if was and Core.same(was, item) then
				now_.items[slot] = was -- the very same table: whoever eats or looks at it meanwhile knows it by that
			end
		end
		of.items = now_.items
		for _, item in of.items do
			settle(of, item)
		end
	end
	Core.db.atomic(function() -- saved together
		for of in both do
			changed(of)
		end
	end)
	return true
end

-- What the pockets alone can't do, their bag may.
local SHORT = { too_heavy = true, no_room = true, not_enough_items = true }
Inventory.SHORT = SHORT
local FULL = { handguns_full = true, long_guns_full = true, thrown_full = true }

-- Into the pockets, and what doesn't fit there into the bag they carry: all of it or nothing. Where they carry no bag, or
-- it isn't in memory yet, as `add`.
function Inventory.put(inv, name, count, metadata, dry: boolean?)
	local ok, why
	if dry then
		ok, why = Inventory.canCarry(inv, name, count, metadata)
	else
		ok, why = Inventory.add(inv, name, count, metadata)
	end
	local inside = SHORT[why] and Inventory.inside(inv)
	if not inside then
		return ok, why
	end
	local stop = dry and function()
		return nil, "fits"
	end or nil
	ok, why = Inventory.exchange(inv, {}, { { name = name, count = count, metadata = metadata } }, inside, false, stop)
	if why == "fits" then
		return true
	end
	return ok, why
end

-- Whether `put` would.
function Inventory.fits(inv, name, count, metadata)
	return Inventory.put(inv, name, count, metadata, true)
end

-- What was theirs a moment ago comes back, though there is no room for it: somebody with more than the pockets take now, from a
-- time when they were bigger, or who picked something up meanwhile. It gets a slot past their size, to be taken out of.
function Inventory.giveBack(inv, name, count, metadata)
	local ok, why = Inventory.put(inv, name, count, metadata)
	if ok or not (SHORT[why] or FULL[why]) then
		return ok, why
	end
	local trial = { slots = PAST, maxWeight = math.huge, items = inv.items, owner = inv.owner, anything = true }
	local steps, no = plan(trial, name, count, metadata)
	if not steps then
		return nil, no
	end
	place(inv, name, steps)
	changed(inv)
	return true
end

-- Out of the pockets, and what they lack out of the bag. From `slot`, one of the pockets, only if given.
function Inventory.takeOut(inv, name, count, slot)
	local ok, why = Inventory.remove(inv, name, count, slot)
	local inside = not slot and SHORT[why] and Inventory.inside(inv)
	if not inside then
		return ok, why
	end
	return Inventory.exchange(inv, { { name = name, count = count } }, {}, inside)
end

-- How many there are of each thing in both, and whether every slot holds a whole number of something.
local function weigh_up(a, b): ({ [string]: number }, boolean)
	local totals, sound = Inventory.totals(a), true
	if b ~= a then
		for name, n in Inventory.totals(b) do
			totals[name] = (totals[name] or 0) + n
		end
	end
	for _, inv in if b ~= a then { a, b } else { a } do
		for _, item in inv.items do
			sound = sound and XEL.int(item.count, 1) ~= nil
		end
	end
	return totals, sound
end

-- Whatever goes from one inventory to another goes through here: as much must be there after as before. If it isn't, or
-- if something broke half way, both are put back as they were, and the console says so.
local function exactly(a, b, fn, ...)
	local before = weigh_up(a, b)
	local items_a, items_b = Core.copy(a.items), Core.copy(b.items)
	local result = table.pack(pcall(fn, ...))
	local after, sound = weigh_up(a, b)
	if result[1] and sound and Core.same(before, after) then
		return table.unpack(result, 2, result.n)
	end
	a.items = items_a
	if b ~= a then
		b.items = items_b
	end
	for _, inv in if b ~= a then { a, b } else { a } do
		for _, item in inv.items do
			settle(inv, item)
		end
		pcall(changed, inv)
	end
	print(`inventory: a move between {a.id} and {b.id} was undone: {if result[1] then "it would have changed how much there is" else tostring(result[2])}`)
	return nil, "failed"
end

local give

-- Moves part or all of a slot, within one inventory or to another. Onto a
-- different item: the two change places, if both fit.
local function move(from, from_slot, to, to_slot, count)
	local item = type(from_slot) == "number" and from.items[from_slot]
	if not item then
		return nil, "not_enough_items"
	end
	local n = good_count(count or item.count)
	if not n or n > item.count then
		return nil, "invalid_amount"
	end
	local target = type(to_slot) == "number" and XEL.int(to_slot, 1, 3000)
	if not target or (from == to and from_slot == target) then
		return nil, "no_room"
	end
	if to.frozen then
		return nil, "database"
	end
	if from ~= to and to.inBag and holds(item.name) then
		return nil, "bag_in_bag"
	end
	local first, last = range(to, definition(item.name))
	if target < first or target > last then
		-- Let go of over the pockets, a thing of another room finds its own place there.
		if from ~= to and first > PAST and target <= to.slots then
			return give(from, from_slot, to, n)
		end
		return nil, "no_room"
	end
	local there = to.items[target]
	if there then
		-- What was there has to be able to go where this one came from.
		local low, high = range(from, definition(there.name))
		local same = there.name == item.name
		if not same and (from_slot < low or from_slot > high) then
			return nil, "no_room"
		end
	end
	-- One this server has no more can be put elsewhere in the same place, so that it is in nobody's way.
	local def = definition(item.name) or (from == to and { weight = 0 } or nil)
	if not def or (there and from ~= to and not definition(there.name)) then
		return nil, "unknown_item"
	end
	if from ~= to then
		local why = misfit(to, item.name, there) or (there and misfit(from, there.name, item)) or nil
		if why then
			return nil, why
		end
	end
	local merge = there ~= nil and def.stack and there.name == item.name and Core.same(there.metadata, item.metadata)
	if there and not merge then
		if n ~= item.count then
			return nil, "no_room"
		end
		if from ~= to then
			local other = definition(there.name)
			local mine, theirs = weigh(to, def) * item.count - weigh(to, other) * there.count, weigh(from, other) * there.count - weigh(from, def) * item.count
			-- Only what makes it heavier can be too much: somebody who has more than fits may still put things away.
			if
				mine > 0 and Inventory.weight(to) + mine > to.maxWeight
				or theirs > 0 and Inventory.weight(from) + theirs > from.maxWeight
			then
				return nil, "too_heavy"
			end
		end
		from.items[from_slot], to.items[target] = there, item
		settle(from, there)
		settle(to, item)
	else
		local heavy = weigh(to, def) * n
		if from ~= to and heavy > 0 and Inventory.weight(to) + heavy > to.maxWeight then
			return nil, "too_heavy"
		end
		take(from, from_slot, n)
		if merge then
			there.count += n
		else
			to.items[target] = { name = item.name, count = n, metadata = Core.copy(item.metadata), uid = item.uid }
			settle(to, to.items[target])
		end
	end
	changed(from)
	if from ~= to then
		changed(to)
	end
	return true
end

function Inventory.move(from, from_slot, to, to_slot, count)
	return Core.db.atomic(exactly, from, to, move, from, from_slot, to, to_slot, count)
end

-- To the first place that takes it, whole or not at all.
function give(from, slot, to, count)
	local item = type(slot) == "number" and from.items[slot]
	local n = item and good_count(count or item.count)
	if not item or not n or n > item.count then
		return nil, "not_enough_items"
	end
	local steps, why = plan(to, item.name, n, item.metadata)
	if not steps then
		return nil, why
	end
	local name = item.name
	if #steps == 1 then
		steps[1].uid = item.uid
	end
	take(from, slot, n)
	place(to, name, steps)
	changed(from)
	changed(to)
	return true
end

function Inventory.give(from, slot, to, count)
	return Core.db.atomic(exactly, from, to, give, from, slot, to, count)
end

-- Everything in `from`, each thing whole into the first of `into` that takes it (a bag, then the pockets): all of it, or
-- nothing and why. Tried on copies first, so later things fit beside earlier ones; then moved the usual way, two at a
-- time. Nothing waits in between. The answer: true, and {[inventory] = number of things put there}.
function Inventory.collect(from, into)
	local copies = {}
	for i, inv in into do
		-- No id, as for addAll's trial: what is placed on a copy isn't written down as being anywhere.
		copies[i] = { slots = inv.slots, maxWeight = inv.maxWeight, items = Core.copy(inv.items), frozen = inv.frozen, owner = inv.owner, inBag = inv.inBag, only = inv.only }
	end
	local slots = {}
	for slot in from.items do
		table.insert(slots, slot)
	end
	table.sort(slots)
	if #slots == 0 then
		return nil, "not_enough_items"
	end
	local moves, why = {}, nil
	for _, slot in slots do
		local item = from.items[slot]
		local where = nil
		-- What is worn or carried on them goes there, before any bag.
		local order, def = {}, definition(item.name)
		for i, copy in copies do
			table.insert(order, if room_of(copy, def) then 1 else #order + 1, i)
		end
		for _, i in order do
			local copy = copies[i]
			local steps
			steps, why = plan(copy, item.name, item.count, item.metadata)
			if steps then
				place(copy, item.name, steps)
				where = i
				break
			end
		end
		if not where then
			return nil, why or "no_room"
		end
		table.insert(moves, { slot = slot, count = item.count, to = into[where] })
	end
	local put = {}
	local ok, reason = Core.db.atomic(function()
		for _, m in moves do
			local done, no = exactly(from, m.to, give, from, m.slot, m.to, m.count)
			if not done then
				return nil, no
			end
			put[m.to] = (put[m.to] or 0) + 1
		end
		return true
	end)
	if not ok then
		return nil, reason
	end
	return true, put
end

-- parts = {{inv, slot, count}}, to somebody: into their pockets, and what doesn't fit there into their bag. All of it, or
-- nothing and why. Tried on copies first, as `collect`, then moved the usual way.
local function hand(parts, to)
	local function copy(of)
		return { slots = of.slots, maxWeight = of.maxWeight, items = Core.copy(of.items), frozen = of.frozen, owner = of.owner, inBag = of.inBag }
	end
	local bag = Inventory.inside(to)
	local pockets, inside, moves = copy(to), bag and copy(bag), {}
	for _, part in parts do
		local item = part.inv.items[part.slot]
		local into = inside and loose(definition(item.name)) and inside or nil
		local n = if into then most(pockets, item.name, part.count, item.metadata) else part.count
		for _, way in { { pockets, to, n }, { into, bag, part.count - n } } do
			if way[3] > 0 then
				local steps, why = plan(way[1], item.name, way[3], item.metadata)
				if not steps then
					return nil, why
				end
				place(way[1], item.name, steps)
				table.insert(moves, { from = part.inv, slot = part.slot, to = way[2], count = way[3] })
			end
		end
	end
	return Core.db.atomic(function()
		for _, m in moves do
			local ok, why = exactly(m.from, m.to, give, m.from, m.slot, m.to, m.count)
			if not ok then
				return nil, why
			end
		end
		return true
	end)
end

-- A slot of the pockets to somebody else, as `hand`.
function Inventory.handOver(from, slot, to, count)
	local ok, why = Inventory.give(from, slot, to, count)
	if ok or why ~= "too_heavy" and why ~= "no_room" or not Inventory.inside(to) then
		return ok, why
	end
	return hand({ { inv = from, slot = slot, count = count or from.items[slot].count } }, to)
end

-- By name, from the pockets and then the bag to somebody else, as `hand`.
function Inventory.handAll(from, to, name: any, count: any)
	local ok, why = Inventory.transfer(from, to, name, count)
	if ok or not SHORT[why] or not (Inventory.inside(from) or Inventory.inside(to)) then
		return ok, why
	end
	local parts, left = {}, count
	for _, inv in { from, loose(definition(name)) and Inventory.inside(from) or nil } do
		local slots = {}
		for slot, item in inv.items do
			if item.name == name then
				table.insert(slots, slot)
			end
		end
		table.sort(slots)
		for _, slot in slots do
			local n = math.min(left, inv.items[slot].count)
			if n > 0 then
				table.insert(parts, { inv = inv, slot = slot, count = n })
				left -= n
			end
		end
	end
	if left > 0 then
		return nil, "not_enough_items"
	end
	return hand(parts, to)
end

-- That very thing to somebody else, and no other of the same name: `exact` as for `transfer`, and with `inBag` the slot is one
-- of the bag they carry. It goes where `hand` puts things. Without room there either it stays where it is.
function Inventory.handExact(from, to, name: any, count: any, exact: any)
	local inv = type(exact) == "table" and from or nil
	if inv and exact.inBag then
		inv = loose(definition(name)) and Inventory.inside(from) or nil
	end
	if not inv then
		return nil, "not_enough_items"
	end
	local ok, why = Inventory.transfer(inv, to, name, count, exact)
	if ok or why ~= "too_heavy" and why ~= "no_room" or not Inventory.inside(to) then
		return ok, why
	end
	return hand({ { inv = inv, slot = exact.slot, count = count } }, to)
end

-- By name, from whichever slots have it, each with its own metadata. `exact`: {slot, metadata?}, from that slot alone, and
-- only if what is there still has that.
function Inventory.transfer(from, to, name: any, count: any, exact: any)
	local n = good_count(count)
	if not n then
		return nil, "invalid_amount"
	end
	if type(name) ~= "string" or Inventory.count(from, name) < n then
		return nil, "not_enough_items"
	end
	local list, left = {}, n
	local slots = {}
	if type(exact) == "table" then
		local there = type(exact.slot) == "number" and from.items[exact.slot]
		if not there or exact.metadata ~= nil and not Core.same(there.metadata or {}, exact.metadata) then
			return nil, "not_enough_items"
		end
		slots[1] = exact.slot
	else
		for slot in from.items do
			table.insert(slots, slot) -- also those beyond its size
		end
	end
	table.sort(slots)
	for _, slot in slots do
		local item = from.items[slot]
		if item.name == name and left > 0 then
			local part = math.min(left, item.count)
			table.insert(list, { name = name, count = part, metadata = item.metadata, uid = item.uid, slot = slot })
			left -= part
		end
	end
	if left > 0 then
		return nil, "not_enough_items"
	end
	return Core.db.atomic(exactly, from, to, Inventory.addAll, to, list, function()
		for _, part in list do
			take(from, part.slot, part.count)
		end
		changed(from)
		return true
	end)
end

-- `was`: only a thing that still has that.
function Inventory.setMetadata(inv, slot, metadata, was)
	local item = type(slot) == "number" and inv.items[slot]
	if not item or was ~= nil and not Core.same(item.metadata or {}, was) then
		return nil, "not_enough_items"
	end
	if not good_metadata(metadata) then
		return nil, "invalid_metadata"
	end
	if inv.frozen then
		return nil, "database"
	end
	-- Nothing in it is the same as none: else the two would never share a slot.
	item.metadata = if metadata and next(metadata) ~= nil then metadata else nil
	changed(inv)
	return true
end

-- `but_worn`: what they have on stays.
function Inventory.clear(inv, but_worn: boolean?)
	for slot, item in table.clone(inv.items) do
		if not (but_worn and worn(inv, item)) then
			inv.items[slot] = nil
		end
	end
	changed(inv)
	return true
end

-- Waits. The inventory `id`, from memory or the database. A character's
-- pockets ("player:<citizen id>") are loaded with the character.
function Inventory.acquire(id: string, options)
	local inv = open[id] or alive[id]
	open[id] = inv
	if inv then
		inv.usedAt = now()
		if options and not inv.owner then
			inv.label = options.label or inv.label
			inv.slots = options.slots or inv.slots
			inv.maxWeight = options.maxWeight or inv.maxWeight
			inv.only = options.only or inv.only
		end
		return inv
	end
	if loading[id] then
		return XEL.await(function(resolve)
			table.insert(loading[id], resolve)
		end)
	end
	local waiting = {}
	loading[id] = waiting
	local text, why = Core.db.scalar("SELECT items FROM xel_inventories WHERE id = ?", { id })
	if not why then
		inv = new(id, options or {})
		fill(inv, text)
		tidy(inv)
		open[id], alive[id] = inv, inv
		if inv.cleaned then
			inv.cleaned = nil
			changed(inv) -- or the copy comes back with the next reading
		end
	end
	loading[id] = nil
	for _, resolve in waiting do
		resolve(inv, why)
	end
	return inv, why
end

function Inventory.drop(id: string)
	open[id] = nil
end

-- A thing with its number, as it was written down. Nil when that number is somewhere already: it would be a copy.
function Inventory.back(inv, item): boolean?
	if type(item.uid) ~= "string" or holder_of(item.uid, inv) then
		return nil
	end
	inv.items[1] = { name = item.name, count = 1, metadata = item.metadata, uid = item.uid }
	settle(inv, inv.items[1])
	return true
end

-- What is in it, as plain data with every thing's number: to be written down, and put back by `asItWas`.
function Inventory.list(inv)
	local list = {}
	for slot, item in inv.items do
		table.insert(list, { slot = slot, name = item.name, count = item.count, metadata = Core.copy(item.metadata), uid = item.uid })
	end
	return list
end

-- Exactly that again, and nothing else. What has a number is taken out of wherever it is now.
function Inventory.asItWas(inv, list)
	for _, entry in list do
		local other = entry.uid and holder_of(entry.uid, inv)
		if other then
			for slot, item in other.items do
				if item.uid == entry.uid then
					other.items[slot] = nil
				end
			end
			changed(other)
		end
	end
	inv.items = {}
	for _, entry in list do
		inv.items[entry.slot] = { name = entry.name, count = entry.count, metadata = Core.copy(entry.metadata), uid = entry.uid }
		settle(inv, inv.items[entry.slot])
	end
	changed(inv)
end

-- The bag in somebody's pockets, or nil.
function Inventory.bag(inv)
	for slot, item in inv.items do
		if holds(item.name) then
			return item, slot
		end
	end
	return nil
end

-- Waits. What is in a bag, or nil and why.
function Inventory.contents(item)
	local h = item and holds(item.name)
	if not h or not item.uid then
		return nil, "not_found"
	end
	return Inventory.acquire(IN_BAG .. item.uid, { label = definition(item.name).label, slots = h.slots, maxWeight = h.maxWeight })
end

-- The same without waiting: also nil when it can't be saved, or isn't in memory yet. Then it is read, and what they have is told
-- again. They keep hold of it (`bagged`), so it stays in memory as long as they do.
function Inventory.inside(inv)
	local bag = inv.owner and Inventory.bag(inv)
	local id = bag and bag.uid and IN_BAG .. bag.uid
	local inside = id and (open[id] or alive[id]) or nil
	inv.bagged = inside
	if id and not inside and not loading[id] then
		XEL.thread(function()
			local read = Inventory.contents(bag)
			if read and next(read.items) and Inventory.inside(inv) == read then
				Core.characters.update(inv.owner, "items")
			end
		end)
	end
	return if inside and not inside.frozen then inside else nil
end

-- Every stack of what `counts` counts, as `public` says them: those of the bag have `inBag`.
function Inventory.stacks(inv)
	local list, inside = Inventory.public(inv).items, Inventory.inside(inv)
	for _, item in inside and Inventory.public(inside).items or {} do
		if loose(definition(item.name)) then
			item.inBag = true
			table.insert(list, item)
		end
	end
	return list
end

-- Waits. What is in the bag somebody carries, or nil: none, or it left them meanwhile.
function Inventory.carried(inv)
	local bag = Inventory.bag(inv)
	local inside = bag and Inventory.contents(bag)
	local still = inside and Inventory.bag(inv)
	return if still and still.uid == bag.uid then inside else nil
end

-- It is no more: whoever looked at it goes on with their own pockets.
function Inventory.gone(inv)
	for source in table.clone(inv.viewers) do
		local s = Core.sessions[source]
		if s and s.looking and s.looking.other == inv then
			s.looking.other = nil
			Inventory.show(source)
		elseif s and s.looking and s.looking.bag == inv then
			s.looking.bag = nil
			Inventory.show(source)
		end
	end
	table.clear(inv.viewers)
	open[inv.id] = nil
end

-- Who stands close enough to be given something, and the same as one text to compare.
local function near(source: number): ({ { id: number, name: string } }, string)
	local list, ids = {}, {}
	for _, p in XEL.nearbyPlayers(source, Config.money.giveDistance) do
		table.insert(list, { id = p.source, name = p.fullname })
		table.insert(ids, p.source)
	end
	table.sort(ids)
	return list, table.concat(ids, ",")
end

-- Where things are worn, for the line of what they wear: every part some item is worn as, in the order of a body. "clothes" is all the
-- others at once: an outfit put on as a whole, taken off by the action "fold" of the resource that has it.
local BODY = { "hat", "glasses", "mask", "piercing", "neck", "watch", "bracelet", "ring", "gloves", "vest" }
local function wear_parts(c)
	local found, out = {}, {}
	for _, def in Core.shared.items do
		if def.wear and (not found[def.wear] or def.name < found[def.wear].name) then
			found[def.wear] = def
		end
	end
	for part, def in found do
		if part ~= "clothes" or Core.jobmenu.named(c, "fold") then
			table.insert(out, { part = part, label = def.label, item = def.name, at = if part == "clothes" then 1000 else table.find(BODY, part) or 100 })
		end
	end
	table.sort(out, function(a, b)
		return if a.at ~= b.at then a.at < b.at else a.part < b.part
	end)
	return #out > 0 and out or nil
end

-- What the player has on screen: their pockets, and `other` beside them. Sent once for all that changes at the
-- same moment: a thing moved from one to the other changes both.
local soon = {}
function Inventory.show(source: number)
	if soon[source] then
		return
	end
	soon[source] = true
	set_timeout(0, function()
		soon[source] = nil
		local s = Core.sessions[source]
		if not s or not s.character or not s.looking then
			return
		end
		tidy(s.character.inventory)
		if s.looking.other then
			tidy(s.looking.other)
		end
		local bag = Inventory.beside(s)
		if bag then
			tidy(bag)
		end
		local people, ids = near(source)
		s.looking.near = ids
		net.emit(source, "xel:client:inventory", {
			open = true,
			n = s.looking.n, -- which opening this is about: one they closed meanwhile stays closed
			player = for_screen(s.character.inventory, "pockets"),
			other = s.looking.other and for_screen(s.looking.other, `other-{s.looking.n}`) or nil,
			carried = s.looking.carried ~= nil or nil, -- `other` is the bag they wear
			still = s.looking.on_foot or nil, -- `other` is in a vehicle they stand at: no walking meanwhile
			bag = bag and for_screen(bag, `bag-{s.looking.n}`) or nil, -- the bag they wear, beside a container
			nearby = people,
			drop = Core.drops.enabled() or nil,
			wear = wear_parts(s.character),
		})
	end)
end

local REACH = 8 -- metres from where it was opened, or from the person whose pockets they are

-- Whether they still stand where they may reach into what they look at.
local function within(source: number, looking): boolean
	local me = player(source)
	if not me or not me.pos then
		return false
	end
	if looking.carried then -- their own bag is wherever they are, as long as they have it
		local s = Core.sessions[source]
		local bag = s and s.character and Inventory.bag(s.character.inventory)
		return bag ~= nil and bag.uid == looking.carried
	elseif looking.still and not looking.still() then
		return false -- a bag on the ground that somebody has taken
	end
	local owner = looking.other.owner
	if owner then
		-- Someone's pockets go where they go, and with them when they leave.
		local them = owner.source and player(owner.source)
		return them ~= nil and them.pos ~= nil and them.zone == me.zone and XEL.distance(me.pos, them.pos) <= REACH
	end
	if looking.object then
		-- In a vehicle: it goes where that goes, and with it. Whoever sits in it is there, however fast it goes.
		local inside = type(me.car) == "table"
		if inside and looking.on_foot then
			return false -- a boot isn't reached from the seats
		elseif inside and me.car.object == looking.object then
			return true
		end
		local it = object(looking.object)
		return it ~= nil and it.pos ~= nil and (it.zone == nil or it.zone == me.zone)
			and XEL.distance(me.pos, it.pos) <= REACH
	end
	return me.zone == looking.zone and XEL.distance(me.pos, looking.at) <= (looking.reach or REACH)
end

-- What is in the bag they wear, while they have a container open: as long as it is still on them.
function Inventory.beside(s)
	local looking = s.looking
	if not looking or not looking.bag then
		return nil
	end
	local bag = s.character and Inventory.bag(s.character.inventory)
	return if bag and bag.uid == looking.bagUid then looking.bag else nil
end

local opened = 0
-- `far`: for the staff, who may look from anywhere. They still have to go there to move something.
-- `spot`: {at, zone, reach, still?}, where it is, when that isn't where they stand; {object}, the shared car or prop it is in;
-- or {carried}, the number of their bag.
function Inventory.open(source: number, other, far: boolean?, spot)
	local s = Core.sessions[source]
	if not s or not s.character then
		return nil, "offline"
	end
	opened += 1
	local looking = { other = other, far = far == true or nil, n = opened }
	if other then
		local me = player(source)
		if not me or not me.pos then
			return nil, "offline"
		end
		looking.at, looking.zone = me.pos, me.zone
		if spot then
			looking.at, looking.zone, looking.reach = spot.at or me.pos, spot.zone or me.zone, spot.reach
			looking.still, looking.carried, looking.object = spot.still, spot.carried, spot.object
			local it = spot.object and type(me.car) ~= "table" and object(spot.object)
			looking.on_foot = type(it) == "table" and it.kind == "vehicle" -- a boot, and not a chest somebody put down
		end
		if not far and not within(source, looking) then
			return nil, "too_far"
		end
	end
	Inventory.close(source, true)
	s.looking = looking
	s.character.inventory.viewers[source] = true
	if other then
		other.viewers[source] = true
	end
	Inventory.show(source)
	-- Their bag comes too, a moment later: it may have to be read.
	local worn = other and not looking.carried and Inventory.bag(s.character.inventory)
	if worn then
		XEL.thread(function()
			local inside = Inventory.contents(worn)
			if inside and inside ~= other and s.looking == looking then
				looking.bag, looking.bagUid = inside, worn.uid
				inside.viewers[source] = true
				Inventory.show(source)
			end
		end)
	end
	return true
end

-- Their pockets, and their bag beside them if they have one.
function Inventory.pockets(source: number)
	local s = Core.sessions[source]
	local c = s and s.character
	local bag = c and Inventory.bag(c.inventory)
	if not bag then
		return Inventory.open(source, nil)
	end
	local uid = bag.uid
	XEL.thread(function()
		local inside = Inventory.contents(bag)
		-- After a wait: still them, with their hands, and with that bag?
		local s2, c2 = Inventory.hands(source)
		if not s2 or c2 ~= c then
			return
		end
		local now_ = Inventory.bag(c.inventory)
		if inside and now_ and now_.uid == uid then
			Inventory.open(source, inside, false, { carried = uid })
		else
			Inventory.open(source, nil)
		end
	end)
	return true
end

function Inventory.close(source: number, quiet: boolean?)
	local s = Core.sessions[source]
	if not s or not s.looking then
		return
	end
	local other, bag = s.looking.other, s.looking.bag
	s.looking = nil
	if bag then
		bag.viewers[source] = nil
	end
	if s.character then
		s.character.inventory.viewers[source] = nil
	end
	if other then
		other.viewers[source] = nil
	end
	if not quiet then
		net.emit(source, "xel:client:inventory", { open = false })
	end
end

-- Stashes nobody has touched for a while leave memory; they are in the database.
function Inventory.sweep()
	local t = now()
	local gone = {}
	for id, inv in open do
		if not inv.owner and next(inv.viewers) == nil and t - inv.usedAt > 600 then
			table.insert(gone, id)
		end
	end
	for _, id in gone do
		open[id] = nil
	end
end

---------------------------------------------------------------------------
-- From players' games. Nothing here is believed: the server has the slots.
---------------------------------------------------------------------------

local function session(source: number)
	local s = Core.sessions[source]
	local meta = s and s.character and s.character.metadata
	if meta and not meta.isDead and not meta.cuffed then
		return s, s.character
	end
	return nil
end

-- Their session and character, while they may use their hands.
Inventory.hands = session

-- Once a second: what they have open closes when they walk away from it, go down or are cuffed, and shows who has
-- come near or gone.
function Inventory.look()
	for source, s in Core.sessions do
		local looking = s.looking
		if looking and s.character then
			-- Another weapon in the hand, by the wheel: the mark on it moves along.
			local p = player(source)
			local hand = p and p.weapon or nil
			if looking.hand ~= hand then
				if looking.hand ~= nil then
					Inventory.show(source)
				end
				looking.hand = hand
			end
			local here = not looking.other or looking.far or within(source, looking)
			if not session(source) or (not here and not looking.carried) then
				Inventory.close(source)
			elseif not here then
				-- Their bag is gone; their pockets stay open.
				looking.other.viewers[source] = nil
				looking.other, looking.carried = nil, nil
				Inventory.show(source)
			elseif looking.near then
				local _, ids = near(source)
				if ids ~= looking.near then
					Inventory.show(source)
				end
			end
		end
	end
end

-- More in a second than anyone's hands do. The platform drops the rest before it costs anything.
if type(net.limit) == "function" then
	for name, count in { open = 5, close = 10, move = 20, use = 5, hand = 5, fold = 5, give = 5, destroy = 10, drop = 5 } do
		net.limit("xel:inv:" .. name, count, 1000)
	end
	on("net_limited", function(source, name)
		if type(name) == "string" and name:sub(1, 8) == "xel:inv:" then
			Inventory.show(source) -- their screen may be waiting for it
		end
	end)
end

local function refuse(source: number, why: string?)
	if why then
		Core.tell(source, "error." .. why, nil, "error")
	end
	Inventory.show(source)
end

net.on("xel:inv:open", function(source)
	local s = session(source)
	if s and XEL.cooldown(source, "inventory", 0.3) then
		Inventory.pockets(source)
	end
end)

net.on("xel:inv:close", function(source)
	Inventory.close(source, true)
end)

-- "player", "other" or "bag", for this player, as long as they stand where they opened it.
local function side(s, source: number, which: any)
	if which == "player" then
		return s.character.inventory
	end
	if which == "bag" then
		return Inventory.beside(s)
	end
	local looking = s.looking
	if which ~= "other" or not looking or not looking.other then
		return nil
	end
	if not within(source, looking) then
		if looking.far then
			refuse(source, "too_far")
		else
			Inventory.close(source)
		end
		return nil
	end
	return looking.other
end

net.on("xel:inv:move", function(source, from, from_slot, to, to_slot, count)
	local s = session(source)
	if not s then
		return
	end
	local a, b = side(s, source, from), side(s, source, to)
	if not a or not b then
		return
	end
	local ok, why
	if to_slot == 0 and a ~= b then
		ok, why = Inventory.give(a, from_slot, b, count) -- wherever it fits
	else
		ok, why = Inventory.move(a, from_slot, b, to_slot, count)
	end
	if not ok then
		refuse(source, why)
	elseif a ~= b then
		Core.debug(`inventory: #{source} moved from {a.id} to {b.id}`)
		if (a.inBag or b.inBag) and not s.busyHands then
			-- The hand goes in and out once for all that is moved in a moment.
			s.busyHands = true
			set_timeout(1500, function()
				s.busyHands = nil
			end)
			Core.anims.play(source, if b.inBag then "bag_in" else "bag_out")
		end
	end
end)

net.on("xel:inv:destroy", function(source, slot, count)
	local s, c = session(source)
	if not s then
		return
	end
	local item = type(slot) == "number" and c.inventory.items[slot]
	if item and holds(item.name) then
		-- Never with things in it: they would be gone without a word.
		XEL.thread(function()
			local inside, why = Inventory.contents(item)
			if not inside or next(inside.items) then
				return refuse(source, why or "bag_not_empty")
			end
			if c.inventory.items[slot] == item then
				Inventory.remove(c.inventory, item.name, 1, slot)
			end
		end)
	elseif item then
		local ok, why = Inventory.remove(c.inventory, item.name, count, slot)
		if not ok then
			refuse(source, why)
		end
	end
end)

net.on("xel:inv:drop", function(source, slot, count)
	local s, c = session(source)
	if not s then
		return
	end
	local ok, why = Core.drops.put(source, c, slot, count)
	if not ok then
		refuse(source, why)
	end
end)

net.on("xel:inv:give", function(source, slot, count, target)
	local s, c = session(source)
	local them = type(target) == "number" and Core.sessions[target]
	local other = them and them.character
	if not s or not other or source == target then
		return
	end
	local mine, theirs = player(source), player(target)
	if not mine or not theirs or mine.zone ~= theirs.zone or XEL.distance(mine.pos, theirs.pos) > Config.money.giveDistance + 1 then
		return refuse(source, "too_far")
	end
	local item = type(slot) == "number" and c.inventory.items[slot]
	if not item then
		return
	end
	local label = (definition(item.name) or { label = item.name }).label
	local n = count or item.count
	local ok, why = Inventory.handOver(c.inventory, slot, other.inventory, count)
	if not ok then
		return refuse(source, why)
	end
	Core.tell(source, "item.gave", { count = n, item = label, name = other.fullname }, "success")
	Core.tell(target, "item.got", { count = n, item = label, name = c.fullname }, "info")
end)

-- What using an item does here, at once. `out`: whether a weapon is in the hand, for who knows better than its game says yet.
local function use_item(source: number, s, c, slot: number, item, use, out: boolean?)
	if use then
		if use.ammo then
			XEL.thread(function()
				local used = { name = item.name, slot = slot, count = item.count, metadata = item.metadata }
				local n, why = Core.rounds.load(source, c, slot)
				if not n then
					return refuse(source, why)
				end
				Core.tell(source, "rounds.loaded", { count = n }, "success")
				emit("xel:itemUsed", source, used)
			end)
			return
		end
		if use.weapon then
			if out == nil then
				out = Core.weapons.held(c, use.weapon)
			end
			if out then
				Core.weapons.putAway(source, use.weapon)
				return
			end
			local ok, why = Core.weapons.equip(source, use.weapon)
			if not ok then
				return refuse(source, why)
			end
			-- Of two items of the same weapon, the one used is the one out (`Inventory.public`).
			s.drawnSlot = s.drawnSlot or {}
			s.drawnSlot[use.weapon] = slot
		end
		-- A throwable stays in the pockets until it is thrown: server/rounds.luau takes each one away then.
		local throws = use.weapon ~= nil and Config.weaponHashes[use.weapon] ~= nil and Config.weaponHashes[use.weapon].thrown == true
		if not use.keep and not throws then
			local ok, why = Inventory.remove(c.inventory, item.name, 1, slot)
			if not ok then
				return refuse(source, why)
			end
		end
		if use.anim or use.hunger or use.thirst then
			Core.anims.play(source, use.anim or ((use.hunger or 0) >= (use.thirst or 0) and "eat" or "drink"))
		end
		for _, need in { "hunger", "thirst" } do
			if use[need] then
				Core.characters.addMeta(c, need, use[need], 0, 100)
			end
		end
		if use.health then
			net.emit(source, "xel:body:heal")
		end
	end
	emit("xel:itemUsed", source, { name = item.name, slot = slot, count = item.count, metadata = item.metadata })
end

-- The clothes taken off in the line of what they wear.
net.on("xel:inv:fold", function(source)
	local s, c = session(source)
	local a = s and XEL.cooldown(source, "use", 0.5) and Core.jobmenu.named(c, "fold")
	if a and Core.jobmenu.able(c) then
		emit("xel:jobAction", source, a.resource, a.name, nil, nil)
	end
end)

-- The same for a part of the gun in their hand. The page goes first: there is a bar, and a choice with several parts.
net.on("xel:inv:partoff", function(source)
	local s, c = session(source)
	local a = s and XEL.cooldown(source, "use", 0.5) and Core.jobmenu.named(c, "partoff")
	if a and Core.jobmenu.able(c) then
		Inventory.close(source)
		emit("xel:jobAction", source, a.resource, a.name, nil, nil)
	end
end)

-- The weapon in the hand is put away, or the last one comes back: a short press of a key. Each press counts, quick ones too.
net.on("xel:inv:hand", function(source)
	local s, c = session(source)
	if not s or not XEL.cooldown(source, "hand", 0.1) then
		return
	end
	local slot, out = Core.weapons.toggles(source, c)
	local item = slot and c.inventory.items[slot]
	local def = item and definition(item.name)
	if def and def.usable then
		use_item(source, s, c, slot, item, Core.registry.uses[item.name], out)
	end
end)

net.on("xel:inv:use", function(source, slot)
	local s, c = session(source)
	if not s or not XEL.cooldown(source, "use", 0.5) then
		return
	end
	local item = type(slot) == "number" and c.inventory.items[slot]
	local def = item and definition(item.name)
	if not def or not def.usable then
		return
	end
	local use = Core.registry.uses[item.name]
	if use and (use.hunger or use.thirst) and not use.keep then
		-- Something of the game's own: to the hand first, and only then out of the pockets (server/meals.luau).
		local asked = Core.meals.start(source, item, use, function(held)
			if c.inventory.items[slot] ~= item then
				return held and Core.meals.away(source)
			end
			if not held then
				return use_item(source, s, c, slot, item, use)
			end
			local used = { name = item.name, slot = slot, count = item.count, metadata = item.metadata }
			if not Inventory.remove(c.inventory, item.name, 1, slot) then
				return Core.meals.away(source)
			end
			Core.meals.begin(c, use)
			emit("xel:itemUsed", source, used)
		end)
		if asked then
			return Inventory.close(source)
		end
	end
	use_item(source, s, c, slot, item, use)
end)
