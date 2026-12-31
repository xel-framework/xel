-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- What exists on this server: staff groups, jobs, gangs, items. Read from
-- config/ and added to by other resources while the server runs.

local Registry = {}
Core.registry = Registry
local shared = Core.shared

local function name_ok(name: any): boolean
	return type(name) == "string" and #name <= 40 and name:match("^[%w_-]+$") ~= nil
end

-- Several additions in one go are told once.
local changed = {}
local function tell(key: string)
	if next(changed) == nil then
		set_timeout(0, function()
			for k in changed do
				emit("xel:sharedUpdated", k, shared[k])
				for source, s in Core.sessions do
					if s.character then
						net.emit(source, "xel:client:shared", k, shared[k])
					end
				end
			end
			table.clear(changed)
		end)
	end
	changed[key] = true
end
Registry.tell = tell

local function grades(list, with_salary: boolean)
	if type(list) ~= "table" or #list == 0 then
		return nil
	end
	local out = {}
	for i, g in list do
		if type(g) ~= "table" or type(g.label) ~= "string" then
			return nil
		end
		out[i] = {
			level = i - 1,
			name = type(g.name) == "string" and g.name or g.label:lower(),
			label = Core.name(g.label),
			isBoss = g.isBoss == true,
			salary = with_salary and (XEL.int(g.salary, 0) or 0) or nil,
		}
	end
	return out
end

function Registry.job(name: string, def)
	local list = type(def) == "table" and grades(def.grades, true)
	if not name_ok(name) or not list or type(def.label) ~= "string" then
		return nil, "a job needs a plain name, a label and a list of grades"
	end
	shared.jobs[name] = {
		name = name,
		label = Core.name(def.label),
		type = def.type,
		society = def.society == true,
		defaultDuty = def.defaultDuty == true,
		offDutyPay = def.offDutyPay == true,
		duty = def.duty ~= false, -- false: no duty at all, always at work while in the job
		grades = list,
	}
	tell("jobs")
	Core.characters.reconsider("job", name)
	return true
end

function Registry.gang(name: string, def)
	local list = type(def) == "table" and grades(def.grades, false)
	if not name_ok(name) or not list or type(def.label) ~= "string" then
		return nil, "a gang needs a plain name, a label and a list of grades"
	end
	shared.gangs[name] = { name = name, label = Core.name(def.label), grades = list }
	tell("gangs")
	Core.characters.reconsider("gang", name)
	return true
end

-- What using an item does in the core itself, by item name.
Registry.uses = {}

function Registry.item(name: string, def)
	if not name_ok(name) or type(def) ~= "table" or type(def.label) ~= "string" then
		return nil, "an item needs a plain name and a label"
	end
	local weight = tonumber(def.weight) or 0
	if weight < 0 or weight ~= weight or weight == math.huge then
		return nil, "an item's weight is in grams, from 0"
	end
	-- Something other things go into, such as a bag: {slots, maxWeight}.
	local holds = nil
	if def.holds ~= nil then
		local slots = type(def.holds) == "table" and XEL.int(def.holds.slots, 1, 200)
		local most = type(def.holds) == "table" and XEL.int(def.holds.maxWeight, 1, 1000000000)
		if not slots or not most then
			return nil, "what an item holds is { slots = 20, maxWeight = 25000 }"
		end
		holds = { slots = slots, maxWeight = most }
	end
	local use = type(def.use) == "table" and def.use or nil
	if use and use.weapon and not Config.weaponHashes[use.weapon] then
		return nil, `unknown weapon {use.weapon} (see config/weapons.luau)`
	elseif use and use.ammo and not Config.ammo[use.ammo] then
		return nil, `unknown rounds {use.ammo} (see config/guns.luau)`
	end
	local w = use and use.weapon and Config.weaponHashes[use.weapon]
	local old = shared.items[name]
	Registry.uses[name] = use
	shared.items[name] = {
		name = name,
		label = Core.name(def.label),
		weight = weight,
		description = Core.name(def.description),
		stack = def.stack ~= false and holds == nil, -- each bag is its own
		holds = holds,
		image = Core.images.of(name, def.image), -- a picture of the owner's own, once it is known to be good
		arms = def.arms == true or (use and (use.weapon or use.ammo) ~= nil) or nil, -- goes in a weapon locker
		wear = type(def.wear) == "string" and name_ok(def.wear) and def.wear or nil, -- the part of a look it is worn as
		usable = use ~= nil or (old ~= nil and old.usable) or false,
		weapon = use and use.weapon or nil,
		gun = w and w.ammo and w.hash or nil, -- a gun that takes rounds: what the platform calls it in the hand
		soon = use and use.weapon and Config.weaponHashes[use.weapon].untested and not Core.moreGuns or nil, -- can't be held yet: not for sale
	}
	tell("items")
	return true
end

-- Another resource handles using this item.
function Registry.usable(name: string)
	local item = shared.items[name]
	if not item then
		return nil, "no such item: register it first"
	end
	if not item.usable then
		item.usable = true
		tell("items")
	end
	return true
end

function Registry.grade(list, level: any)
	local n = XEL.int(level or 0, 0)
	return n and list[n + 1]
end

-- The whole job as a player carries it.
function Registry.jobOf(name: string, level: number, on_duty: boolean)
	local job = shared.jobs[name]
	local grade = job and Registry.grade(job.grades, level)
	if not grade then
		return nil
	end
	return { name = name, label = job.label, type = job.type, onDuty = on_duty or job.duty == false, grade = table.clone(grade) }
end

function Registry.gangOf(name: string, level: number)
	local gang = shared.gangs[name]
	local grade = gang and Registry.grade(gang.grades, level)
	if not grade then
		return nil
	end
	return { name = name, label = gang.label, grade = table.clone(grade) }
end

function Registry.load()
	local below = {}
	for i, g in Config.groups do
		for _, node in g.permissions do
			table.insert(below, node)
		end
		shared.groups[g.name] = { name = g.name, label = g.label, level = i, permissions = table.clone(below) }
	end
	Registry.lowest = Config.groups[1].name
	Registry.highest = Config.groups[#Config.groups].name

	for kind, list in { job = Config.jobs, gang = Config.gangs, item = Config.items } do
		for name, def in list do
			local ok, reason = Registry[kind](name, def)
			if not ok then
				print(`config: {kind} "{name}" left out: {reason}`)
			end
		end
	end
	assert(shared.jobs[Config.start.job.name], "config: the starting job doesn't exist")
	assert(shared.gangs.none, "config: the gang \"none\" must stay")

	shared.config = {
		currency = Config.currency,
		locale = Config.locale,
		accounts = { "cash", "bank", "dirty" },
		gameMoney = Config.money.game == true, -- the game's own cash is the character's
		keys = Config.keys,
		theme = Config.theme, -- for other resources' pages to look the same
		markers = Config.markers, -- and their marks on the ground
		interaction = Config.interaction == "menus" and "menus" or "native", -- what shows the actions of jobs and others
		people = Config.interaction ~= "menus", -- the menu on a person
	}
end
