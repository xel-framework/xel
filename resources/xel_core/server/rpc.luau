-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- What other resources can ask of the core. The SDK wraps each of these; their
-- names and arguments stay as they are once released.
--
-- A method gets the asking resource's name, then its arguments. It returns its
-- results, or nil and a short reason. It may wait.

local Methods = {}
Core.methods = Methods

-- Most methods are about one character, connected or not.
local function with_character(fn)
	return function(from, citizenid, ...)
		local c, why = Core.characters.acquire(citizenid)
		if not c then
			return nil, why
		end
		return fn(from, c, ...)
	end
end

Methods["character.get"] = with_character(function(_, c)
	return Core.characters.mirror(c)
end)

-- Money
Methods["money.add"] = with_character(function(from, c, account, amount, reason)
	return Core.money.add(c, account, amount, reason, from)
end)
Methods["money.remove"] = with_character(function(from, c, account, amount, reason)
	return Core.money.remove(c, account, amount, reason, from)
end)
Methods["money.set"] = with_character(function(from, c, account, amount, reason)
	return Core.money.set(c, account, amount, reason, from)
end)
Methods["money.move"] = with_character(function(from, c, a, b, amount, reason)
	return Core.money.move(c, a, b, amount, reason, from)
end)
Methods["money.transfer"] = function(from, payer, payee, account, amount, reason)
	local a, why = Core.characters.acquire(payer)
	if not a then
		return nil, why
	end
	local b
	b, why = Core.characters.acquire(payee)
	if not b then
		return nil, why
	end
	return Core.money.transfer(a, b, account, amount, reason, from)
end
Methods["money.history"] = with_character(function(_, c, account, limit)
	return Core.money.history(c.citizenid, account, limit)
end)

-- Job, gang, group, data
Methods["job.set"] = with_character(function(_, c, name, grade)
	return Core.characters.setJob(c, name, grade)
end)
Methods["job.duty"] = with_character(function(_, c, on_duty)
	return Core.characters.setDuty(c, on_duty)
end)
Methods["job.members"] = function(_, job)
	return Core.characters.members(job)
end
Methods["gang.set"] = with_character(function(_, c, name, grade)
	return Core.characters.setGang(c, name, grade)
end)
Methods["group.set"] = with_character(function(_, c, group)
	return Core.characters.setGroup(c, group)
end)
Methods["model.set"] = with_character(function(_, c, model)
	return Core.characters.setModel(c, model)
end)
Methods["meta.set"] = with_character(function(_, c, key, value)
	return Core.characters.setMeta(c, key, value)
end)
Methods["meta.add"] = with_character(function(_, c, key, delta, min, max)
	return Core.characters.addMeta(c, key, delta, min, max)
end)

-- Items
-- Waits. The bag a character carries (nil: none, or it can't be saved), and whether they are still there after the wait.
local function bag_of(c)
	Core.inventory.carried(c.inventory)
	local there = Core.characters.acquire(c.citizenid) == c
	return Core.inventory.inside(c.inventory), there
end
-- What `fn` answers. It never waits, and changes nothing when it refuses. When the pockets of one of `who` weren't enough
-- and their bag wasn't in memory yet, that is read first and `fn` asked again, for things as they are then.
local function with_bags(who, fn)
	local ok, why = fn()
	if ok or not Core.inventory.SHORT[why] then
		return ok, why
	end
	local waited = false
	for _, c in who do
		if Core.inventory.bag(c.inventory) and not Core.inventory.inside(c.inventory) then
			waited = true
			bag_of(c)
		end
	end
	if not waited then
		return ok, why
	end
	for _, c in who do
		if Core.characters.acquire(c.citizenid) ~= c then
			return nil, "not_found"
		end
	end
	return fn()
end

local function put(c, name, count, metadata)
	return with_bags({ c }, function()
		return Core.inventory.put(c.inventory, name, count, metadata)
	end)
end
local function take_out(c, name, count, slot)
	return with_bags({ c }, function()
		return Core.inventory.takeOut(c.inventory, name, count, slot)
	end)
end
Methods["item.add"] = with_character(function(_, c, name, count, metadata)
	return put(c, name, count, metadata)
end)
-- What a script took a moment ago and gives back: it goes in even where there is no room any more.
Methods["item.giveBack"] = with_character(function(_, c, name, count, metadata)
	return with_bags({ c }, function()
		return Core.inventory.giveBack(c.inventory, name, count, metadata)
	end)
end)
Methods["item.remove"] = with_character(function(_, c, name, count, slot)
	return take_out(c, name, count, slot)
end)
Methods["item.stow"] = with_character(function(_, c, name, count)
	local bag, there = bag_of(c)
	if not there then
		return nil, "not_found"
	end
	return Core.inventory.stow(if bag then { bag, c.inventory } else { c.inventory }, name, count)
end)
Methods["bag.get"] = with_character(function(_, c)
	local bag = Core.inventory.carried(c.inventory)
	if not bag then
		return nil, "not_found"
	end
	return Core.inventory.public(bag)
end)
Methods["item.canCarry"] = with_character(function(_, c, name, count)
	return with_bags({ c }, function()
		return Core.inventory.fits(c.inventory, name, count)
	end)
end)
Methods["item.list"] = with_character(function(_, c)
	local _, there = bag_of(c)
	if not there then
		return nil, "not_found"
	end
	return Core.inventory.stacks(c.inventory)
end)

-- `exact`: {slot, metadata?, inBag?}, that very thing and no other of the same name. Either way: into their pockets, else into
-- the bag they carry, and without room there nothing moves.
Methods["item.transfer"] = function(_, giver, taker, name, count, exact)
	local a, why = Core.characters.acquire(giver)
	if not a then
		return nil, why
	end
	local b
	b, why = Core.characters.acquire(taker)
	if not b then
		return nil, why
	end
	if a == b then
		return nil, "same_person"
	end
	return with_bags({ a, b }, function()
		if exact ~= nil then
			return Core.inventory.handExact(a.inventory, b.inventory, name, count, exact)
		end
		return Core.inventory.handAll(a.inventory, b.inventory, name, count)
	end)
end

-- An inventory by id: "player:<citizen id>" or a stash's own name.
local function any_inventory(id: any)
	if type(id) ~= "string" or #id < 1 or #id > 80 then
		return nil, "not_found"
	end
	local citizenid = id:match("^player:(.+)$")
	if citizenid then
		local c, why = Core.characters.acquire(citizenid)
		return c and c.inventory, why
	end
	return Core.inventory.acquire(id)
end

Methods["inventory.get"] = function(_, id)
	local inv, why = any_inventory(id)
	if not inv then
		return nil, why
	end
	return Core.inventory.public(inv)
end
Methods["inventory.add"] = function(_, id, name, count, metadata)
	local inv, why = any_inventory(id)
	if not inv then
		return nil, why
	end
	if inv.owner then
		return put(inv.owner, name, count, metadata)
	end
	return Core.inventory.add(inv, name, count, metadata)
end
Methods["inventory.remove"] = function(_, id, name, count, slot)
	local inv, why = any_inventory(id)
	if not inv then
		return nil, why
	end
	if inv.owner then
		return take_out(inv.owner, name, count, slot)
	end
	return Core.inventory.remove(inv, name, count, slot)
end
-- `in_bag`: `id` is somebody's pockets, and the slot is one of the bag they carry.
Methods["inventory.setMetadata"] = function(_, id, slot, metadata, was, in_bag)
	local inv, why = any_inventory(id)
	if inv and in_bag then
		inv, why = if inv.owner then bag_of(inv.owner) else nil, "not_enough_items"
	end
	if not inv then
		return nil, why
	end
	return Core.inventory.setMetadata(inv, slot, metadata, was)
end
Methods["inventory.clear"] = function(_, id)
	local inv, why = any_inventory(id)
	if not inv then
		return nil, why
	end
	return Core.inventory.clear(inv)
end
Methods["inventory.openStash"] = function(_, source, id, options)
	if type(source) ~= "number" then
		return nil, "offline"
	end
	options = type(options) == "table" and options or {}
	local inv, why = any_inventory(id)
	if not inv then
		return nil, why
	end
	if not inv.owner then
		inv.label = Core.cleanText(options.label, 1, 60) or inv.label
		inv.slots = XEL.int(options.slots, 1, 200) or inv.slots
		inv.maxWeight = XEL.int(options.maxWeight, 1, 1000000000) or inv.maxWeight
		inv.only = if options.only == "weapons" then "weapons" else nil
	end
	local s = Core.sessions[source]
	if s and s.character and s.character.inventory == inv then
		return nil, "same_person"
	end
	if inv.owner and not inv.owner.source then
		return nil, "offline" -- nobody goes through the pockets of someone who isn't there
	end
	local thing = not inv.owner and XEL.int(options.object, 1) or nil
	return Core.inventory.open(source, inv, false, thing and { object = thing } or nil)
end

-- Whoever has it open has it open no longer: everyone, or only `source`.
Methods["inventory.closeStash"] = function(_, id, source)
	local inv, why = any_inventory(id)
	if not inv then
		return nil, why
	end
	for viewer in table.clone(inv.viewers) do
		local s = Core.sessions[viewer]
		if (source == nil or viewer == source) and s and s.looking and s.looking.other == inv then
			Core.inventory.close(viewer)
		end
	end
	return true
end

-- Goods for money. The goods are known to fit before the money moves, and both
-- are saved together.
Methods["shop.buy"] = with_character(function(from, c, cart, account, reason)
	if type(cart) ~= "table" or #cart == 0 or #cart > 50 then
		return nil, "invalid_amount"
	end
	local total = 0
	for _, line in cart do
		local count = type(line) == "table" and type(line.count) == "number" and XEL.int(line.count, 1, 10000)
		local price = count and type(line.price) == "number" and XEL.int(line.price, 0, Config.money.max)
		if not price then
			return nil, "invalid_amount"
		end
		total += count * price
	end
	if total > Config.money.max then
		return nil, "invalid_amount"
	end
	local function pay()
		if total == 0 then
			return true
		end
		return Core.money.remove(c, account, total, reason, from)
	end
	local ok, why = with_bags({ c }, function()
		local bought, no = Core.db.atomic(Core.inventory.addAll, c.inventory, cart, pay)
		local bag = Core.inventory.SHORT[no] and Core.inventory.inside(c.inventory)
		if not bag then
			return bought, no
		end
		return Core.db.atomic(function()
			local fits, reason_ = Core.inventory.exchange(c.inventory, {}, cart, bag, false, function()
				if total == 0 then
					return true
				end
				return Core.money.check(c, account, -total)
			end)
			if not fits then
				return nil, reason_
			end
			return pay()
		end)
	end)
	if not ok then
		return nil, why
	end
	return total
end)

-- Several changes to one character, all or nothing: things out and in, money, what is kept
-- with them, a company's part. All of it is checked first, then nothing can refuse.
-- deal = {take?, give?, bag?, money?, account?, meta?, society?}
Methods["exchange"] = with_character(function(from, c, deal, reason)
	if type(deal) ~= "table" then
		return nil, "invalid_amount"
	end
	local takes, gives = deal.take or {}, deal.give or {}
	for _, list in { takes, gives } do
		if type(list) ~= "table" or #list > 50 then
			return nil, "invalid_amount"
		end
		for _, entry in list do
			if type(entry) ~= "table" then
				return nil, "invalid_amount"
			end
		end
	end
	-- The only wait: everything below is checked and done in one go.
	local bag, there = nil, true
	if #takes + #gives > 0 then
		bag, there = bag_of(c)
	end
	if not there then
		return nil, "not_found"
	end
	local money, account = deal.money or 0, deal.account or "cash"
	if money ~= 0 then
		if type(money) ~= "number" or not Core.amount(math.abs(money)) then
			return nil, "invalid_amount"
		end
		local ok, why = Core.money.check(c, account, money)
		if not ok then
			return nil, why
		end
	end
	local part = deal.society
	if part ~= nil then
		local amount = type(part) == "table" and Core.amount(part.amount)
		if not amount then
			return nil, "invalid_amount"
		end
		local ok, why = Core.society.check(part.name, amount)
		if not ok then
			return nil, why
		end
	end
	if deal.meta ~= nil then
		if type(deal.meta) ~= "table" then
			return nil, "invalid_metadata"
		end
		for key, value in deal.meta do
			local ok, why = Core.characters.checkMeta(key, value)
			if not ok then
				return nil, why
			end
		end
	end
	return Core.db.atomic(function()
		if #takes + #gives > 0 then
			local ok, why = Core.inventory.exchange(c.inventory, takes, gives, bag, deal.bag == true)
			if not ok then
				return nil, why
			end
		end
		if money > 0 then
			Core.money.add(c, account, money, reason, from)
		elseif money < 0 then
			Core.money.remove(c, account, -money, reason, from)
		end
		if part then
			Core.society.change(part.name, part.amount, 1, reason, from)
		end
		for key, value in deal.meta or {} do
			Core.characters.setMeta(c, key, value)
		end
		return true
	end)
end)

-- Shared accounts
Methods["society.balance"] = function(_, name)
	return Core.society.balance(name)
end
Methods["society.add"] = function(from, name, amount, reason)
	return Core.society.change(name, amount, 1, reason, from)
end
Methods["society.remove"] = function(from, name, amount, reason)
	return Core.society.change(name, amount, -1, reason, from)
end
Methods["society.deposit"] = function(from, name, citizenid, account, amount, reason)
	local c, why = Core.characters.acquire(citizenid)
	if not c then
		return nil, why
	end
	return Core.society.exchange(name, c, account, amount, true, reason, from)
end
Methods["society.withdraw"] = function(from, name, citizenid, account, amount, reason)
	local c, why = Core.characters.acquire(citizenid)
	if not c then
		return nil, why
	end
	return Core.society.exchange(name, c, account, amount, false, reason, from)
end
Methods["society.history"] = function(_, name, limit)
	if type(name) ~= "string" then
		return nil, "unknown_society"
	end
	return Core.money.history("society:" .. name, nil, limit)
end

-- Vehicles
Methods["vehicle.list"] = with_character(function(_, c)
	return Core.vehicles.list(c.citizenid)
end)
Methods["vehicle.create"] = with_character(function(_, c, model, options)
	return Core.vehicles.create(c, model, options)
end)
Methods["vehicle.buy"] = with_character(function(from, c, model, price, account, options)
	local n = type(price) == "number" and XEL.int(price, 0, Config.money.max)
	if not n then
		return nil, "invalid_amount"
	end
	return Core.vehicles.create(c, model, options, n, account, from)
end)
Methods["vehicle.recall"] = function(_, id, garage)
	return Core.vehicles.recall(id, garage)
end
Methods["vehicle.get"] = function(_, id)
	return Core.vehicles.get(id)
end
Methods["vehicle.byPlate"] = function(_, plate)
	return Core.vehicles.byPlate(plate)
end
Methods["vehicle.takeOut"] = function(_, source, id, options)
	if type(source) ~= "number" then
		return nil, "offline"
	end
	return Core.vehicles.takeOut(source, id, options)
end
Methods["vehicle.store"] = function(_, source, garage, id)
	if type(source) ~= "number" then
		return nil, "offline"
	end
	return Core.vehicles.store(source, garage, id)
end
Methods["vehicle.impound"] = function(_, id, fee, note)
	return Core.vehicles.impound(id, fee, note)
end
Methods["vehicle.release"] = function(_, id, garage)
	return Core.vehicles.release(id, garage)
end
Methods["vehicle.transfer"] = function(_, id, to)
	local c, why = Core.characters.acquire(to)
	if not c then
		return nil, why
	end
	return Core.vehicles.transfer(id, c.citizenid)
end
Methods["vehicle.delete"] = function(_, id)
	return Core.vehicles.delete(id)
end

-- Body
-- For the dev menu alone.
local function for_dev(fn)
	local with = with_character(fn)
	return function(from, ...)
		if from ~= "xel_dev" then
			return nil, "not_allowed"
		end
		return with(from, ...)
	end
end
Methods["dev.state"] = for_dev(function(_, c)
	return Core.dev.state(c) or false
end)
Methods["dev.remember"] = for_dev(function(_, c)
	return Core.dev.remember(c)
end)
Methods["dev.restore"] = for_dev(function(_, c)
	return Core.dev.restore(c)
end)
Methods["dev.forget"] = for_dev(function(_, c)
	return Core.dev.forget(c)
end)
Methods["dev.down"] = for_dev(function(_, c)
	if not c.source then
		return nil, "offline"
	end
	net.emit(c.source, "xel:body:kill")
	return true
end)
Methods["dev.hand"] = for_dev(function(_, c)
	if not c.source then
		return nil, "offline"
	end
	Core.weapons.emptyHand(c.source)
	return true
end)

Methods["body.revive"] = function(_, source, position)
	return Core.life.revive(source, position)
end
Methods["body.heal"] = function(_, source)
	return Core.life.heal(source)
end
Methods["body.teleport"] = function(_, source, position)
	return Core.life.teleport(source, position)
end

-- Registering
Methods["registry.item"] = function(_, name, def)
	return Core.registry.item(name, def)
end
Methods["registry.job"] = function(_, name, def)
	return Core.registry.job(name, def)
end
Methods["registry.gang"] = function(_, name, def)
	return Core.registry.gang(name, def)
end
Methods["registry.usable"] = function(_, name)
	return Core.registry.usable(name)
end
Methods["place.type"] = function(from, type_, def)
	return Core.places.register(type_, def, from)
end
-- jobmenu.action: XEL.registerJobAction of a copy of the SDK from before XEL.registerAction.
Methods["jobmenu.action"] = function(from, name, def)
	return Core.jobmenu.register(from, name, def)
end
Methods["action.register"] = function(from, name, def)
	return Core.jobmenu.register(from, name, def)
end
Methods["action.remove"] = function(from, name)
	return Core.jobmenu.remove(from, name)
end
Methods["place.add"] = function(_, def)
	return Core.places.add(def)
end
Methods["place.remove"] = function(_, id)
	return Core.places.remove(id)
end
Methods["place.list"] = function(_, type_)
	return Core.places.list(type_)
end
Methods["zone.get"] = function(_, name)
	return Core.zones.shape(name)
end
Methods["zone.names"] = function()
	return Core.zones.names()
end
Methods["place.pose"] = function(_, id, act)
	return Core.places.pose(id, act)
end

---------------------------------------------------------------------------

-- Runs a method in a thread of its own, and gives `deliver` the answer as the event carries it: ok, then the
-- results; or false and a short reason.
local function start(from: any, method: any, args, deliver)
	if not Core.ready then
		return deliver({ n = 2, false, "not_ready" })
	end
	local fn = type(method) == "string" and Methods[method]
	if not fn then
		print(`{from} asked for "{tostring(method)}", which this version of the core doesn't have`)
		return deliver({ n = 2, false, "unknown_method" })
	end
	XEL.thread(function()
		local r = table.pack(pcall(fn, from, table.unpack(args, 1, args.n)))
		if not r[1] then
			print(`error in {method}, asked by {from}: {r[2]}`)
			deliver({ n = 2, false, "failed" })
		elseif r[2] == nil and r.n > 2 and r[3] ~= nil then
			deliver({ n = 2, false, r[3] })
		else
			deliver(table.pack(true, table.unpack(r, 2, r.n)))
		end
	end)
end

on("xel:rpc", function(from, id, method, ...)
	local reply = "xel:rpc:" .. tostring(from)
	start(from, method, table.pack(...), function(answer)
		emit(reply, id, table.unpack(answer, 1, answer.n))
	end)
end)

-- The same through the platform's calls between resources (build 196 and later), what the SDK uses when it can: no
-- event to wait for. `call("xel_core", "rpc", resource, id, method, ...)` gives
--   "done", changes, ok, ...   the method ended without waiting. `changes` are the mirror's changes it made,
--                              {source, key, value, number}, which the events bring again later;
--   "later"                    it waits (the database, a player's game): the answer comes as the event does.
-- A call can't wait, so a method that does goes on in its thread here. If an answer can't go back through the call
-- (too many values), "rpc.resend" sends it as the event instead: the method is never run twice.
if type(provide) == "function" then
	local last = nil -- the last answer given at once: {from, id, answer}

	provide("rpc", function(from, id, method, ...)
		if type(from) ~= "string" or type(id) ~= "string" or #id > 40 then
			return nil
		end
		local changes = {}
		local outer = Core.characters.capture
		local now_, answer = true, nil
		Core.characters.capture = changes
		start(from, method, table.pack(...), function(a)
			if now_ then
				answer = a
			else
				emit("xel:rpc:" .. from, id, table.unpack(a, 1, a.n))
			end
		end)
		now_ = false
		Core.characters.capture = outer
		if not answer then
			return "later"
		end
		last = { from = from, id = id, answer = answer }
		return "done", changes, table.unpack(answer, 1, answer.n)
	end)

	provide("rpc.resend", function(from, id)
		local l = last
		if not l or l.from ~= from or l.id ~= id then
			return false
		end
		last = nil
		emit("xel:rpc:" .. from, id, table.unpack(l.answer, 1, l.answer.n))
		return true
	end)
end

on("xel:hello", function(from)
	if not Core.ready then
		return -- it will hear `xel:ready`
	end
	local list = {}
	for _, s in Core.sessions do
		if s.character then
			table.insert(list, Core.characters.mirror(s.character))
		end
	end
	emit("xel:sync:" .. tostring(from), Core.version, list, Core.shared)
end)
