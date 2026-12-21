-- For the dev menu (the resource xel_dev): what a character is at one moment, written down, and put back after a test.
-- Nothing else may ask for it.

local Dev = {}
Core.dev = Dev

local LEFT_ALONE = { weapons = true, isDead = true } -- the wheel is filled again; being down has its own way back

local function key(c): string
	return "dev:" .. c.citizenid
end

-- {since}, when something is written down for them.
function Dev.state(c)
	local shot = Core.getSetting(key(c))
	return type(shot) == "table" and { since = shot.since } or nil
end

-- Waits. Their pockets and their bag with every thing's own number, money, work, what is known of them, where they stand.
function Dev.remember(c)
	local bag = Core.inventory.bag(c.inventory)
	local inside, why = nil, nil
	if bag then
		inside, why = Core.inventory.contents(bag)
		if not inside then
			return nil, why
		end
	end
	local p = c.source and player(c.source)
	local pos = p and p.pos
	Core.setSetting(key(c), {
		since = os.time(),
		items = Core.inventory.list(c.inventory),
		bag = inside and { name = bag.name, uid = bag.uid, items = Core.inventory.list(inside) } or nil,
		money = Core.copy(c.money),
		metadata = Core.copy(c.metadata),
		job = { name = c.job.name, level = c.job.grade.level, onDuty = c.job.onDuty },
		gang = { name = c.gang.name, level = c.gang.grade.level },
		at = pos and { x = pos.x, y = pos.y, z = pos.z } or nil,
	})
	return true
end

function Dev.forget(c)
	Core.setSetting(key(c), nil)
	return true
end

-- Waits. All of it as it was. A thing with a number of its own comes back from wherever it went meanwhile, so nothing is
-- there twice. Of things without one (food, rounds), what was given away stays given away.
function Dev.restore(c)
	local shot = Core.getSetting(key(c))
	if type(shot) ~= "table" or type(shot.items) ~= "table" then
		return nil, "not_found"
	end
	local inside, why = nil, nil
	if shot.bag then
		inside, why = Core.inventory.contents(shot.bag)
		if not inside then
			return nil, why
		end
	end
	if c.source and c.metadata.isDead then
		Core.life.revive(c.source)
	end
	Core.db.atomic(function()
		Core.inventory.asItWas(c.inventory, shot.items)
		if inside then
			Core.inventory.asItWas(inside, shot.bag.items)
		end
		for account, amount in shot.money or {} do
			Core.money.set(c, account, amount, "Dev: put back", "xel_dev")
		end
		Core.setSetting(key(c), nil)
	end)
	local before = shot.metadata or {}
	local keys = {}
	for k in c.metadata do
		keys[k] = true
	end
	for k in before do
		keys[k] = true
	end
	for k in keys do
		if not LEFT_ALONE[k] then
			Core.characters.setMeta(c, k, before[k])
		end
	end
	if shot.job then
		Core.characters.setJob(c, shot.job.name, shot.job.level)
		Core.characters.setDuty(c, shot.job.onDuty)
	end
	if shot.gang then
		Core.characters.setGang(c, shot.gang.name, shot.gang.level)
	end
	if c.source then
		if shot.at then
			Core.life.teleport(c.source, shot.at)
		end
		Core.weapons.again(c.source)
	end
	return true
end
