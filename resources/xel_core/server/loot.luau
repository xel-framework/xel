-- The companion reports a pose, never an item or a reward.
if not Config.worldLoot.pedestrians then return end

local pending, bags, humans = {}, {}, {}
for name, hash in Config.peds do
	if not name:match("^cr%a_") and not name:match("^a_c_") then
		-- The compatibility client only preserves the low 53 bits.
		humans[hash] = (tonumber(hash:sub(3, 3), 16) % 2) * 2^52 + tonumber(hash:sub(4), 16)
	end
end

local function close(a, b, radius)
	return a and b and (a.x-b.x)^2 + (a.y-b.y)^2 + (a.z-b.z)^2 <= radius^2
end

local function active(id)
	local s, p = Core.sessions[id], player(id)
	local c = s and s.settled and s.character
	if c and p and p.pos and not p.car and not s.looking and Core.ready and Core.db.healthy
		and not c.metadata.isDead and not c.metadata.cuffed and c.inventory and not c.inventory.frozen then
		return c, p
	end
end

local function matches(o, p, model, pos)
	return o and o.kind == "ped" and o.ambient and not o.driving and o.zone == p.zone
		and humans[o.model] == model and close(o.pos, pos, 0.8) and close(o.pos, p.pos, 2.35)
end

local function roll()
	local list = {}
	for _, drop in Config.worldLoot.drops do
		local item = Core.shared.items[drop.name]
		if item and (not item.weapon or Core.weapons.isMelee(item.weapon)) and math.random(1000) <= drop.chance then
			table.insert(list, { name = drop.name, count = math.random(drop.max) })
		end
	end
	return list
end

local function finish(id, attempt)
	if pending[id] ~= attempt then return end
	pending[id] = nil
	local c, p = active(id)
	if c ~= attempt.character or not attempt.confirmed then return end
	local o = object(attempt.target)
	if not matches(o, p, attempt.model, attempt.pos) or o.model ~= attempt.hash then return end
	local bag = bags[o.id]
	if not bag then
		bag = { items = roll() }
		bags[o.id] = bag
	end
	if #bag.items == 0 then
		Core.tell(id, "loot.empty", nil, "info")
		return
	end
	local list = bag.items
	bag.items = {}
	if not Core.inventory.addAll(c.inventory, list) then
		bag.items = list
		Core.tell(id, "loot.full", nil, "warning")
		return
	end
	Core.tell(id, "loot.found", nil, "info")
end

if type(net.limit) == "function" then
	net.limit("xel:loot:start", 2, 1000)
	net.limit("xel:loot:body", 4, 1000)
end

net.on("xel:loot:start", function(id)
	if pending[id] or not XEL.cooldown(id, "pedSearch", 2) then return end
	local c = active(id)
	if not c then return end
	local attempt = { character = c }
	pending[id] = attempt
	set_timeout(1300, function()
		if pending[id] ~= attempt or not attempt.target then return end
		attempt.retry = true
		net.emit(id, "xel:loot:probe", true)
	end)
	set_timeout(1900, function() finish(id, attempt) end)
	net.emit(id, "xel:loot:probe")
end)

local snapshot, refresh = {}, 0
net.on("xel:loot:body", function(id, model, x, y, z)
	local a = pending[id]
	if not a or type(model) ~= "number" or type(x) ~= "number" or type(y) ~= "number" or type(z) ~= "number" then return end
	local c, p = active(id)
	local pos = { x = x, y = y, z = z }
	if c ~= a.character or not close(p.pos, pos, 2.35) then return end
	if a.target then
		if a.retry and a.model == model and close(a.pos, pos, 0.8) then
			a.confirmed = matches(object(a.target), p, model, pos)
		end
		return
	end
	if now() >= refresh then
		snapshot, refresh = objects(), now() + 2
	end
	for _, o in snapshot do
		if matches(o, p, model, pos) then
			a.target, a.model, a.pos, a.hash = o.id, model, pos, o.model
			break
		end
	end
end)

on("player_left", function(p) pending[p.id] = nil end)
set_interval(30000, function()
	for id in bags do
		if not object(id) then bags[id] = nil end
	end
end)
