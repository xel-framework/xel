-- Actions of jobs, declared once (XEL.registerAction, or XEL.registerJobAction as before) and shown by two front
-- ends: the job menu here (one key, Config.keys.jobmenu), and the game's own targeting (server/interaction.luau)
-- where the platform has it and Config.interaction is "native". Either way the chosen action is handed back to its
-- resource with what it is done to, as the server sees it. That resource then checks everything again, as its command
-- does: a front end is a way in, never a permission.

local Jobmenu = { actions = {} }
Core.jobmenu = Jobmenu

local REACH = 3 -- metres, when an action names none
local MOST = 15 -- metres: further than that is no longer "next to you"
local KINDS = { player = true, npc = true, car = true, model = true, zone = true, self = true }

local function names(value: any): { string }?
	if type(value) == "string" then
		value = { value }
	end
	if type(value) ~= "table" then
		return nil
	end
	local list = {}
	for _, v in value do
		if type(v) == "string" and #v <= 40 then
			table.insert(list, v)
		end
	end
	return #list > 0 and list or nil
end

local function text(value: any, most: number): string?
	return type(value) == "string" and value ~= "" and utf8.len(value) ~= nil and utf8.len(value) <= most and value or nil
end

local function finite(value: any): number?
	local n = tonumber(value)
	return n and n == n and math.abs(n) < 1e6 and n or nil
end

-- What an action is done to: the old boolean of registerJobAction, or a kind with what it needs.
local function aim(def): (any, string?)
	local kind = def.target
	if kind == true then
		kind = "player"
	elseif kind == nil or kind == false then
		kind = "self"
	end
	if type(kind) ~= "string" or not KINDS[kind] then
		return nil, "target is player, npc, car, model, zone or self"
	end
	local out = { kind = kind }
	if kind == "model" then
		local model = type(def.model) == "string" and def.model:lower() or nil
		if not model or not model:match("^%x+$") or #model > 16 then
			return nil, "a model action needs the model, 1 to 16 hex digits"
		end
		out.model = string.rep("0", 16 - #model) .. model
	elseif kind == "zone" then
		local z = type(def.zone) == "table" and def.zone or {}
		local x, y, h, r = finite(z.x), finite(z.y), finite(z.z), finite(z.radius)
		if not (x and y and h and r) or r <= 0 or r > 50 then
			return nil, "a zone action needs zone = {x, y, z, radius}, the radius up to 50"
		end
		out.zone = { x = x, y = y, z = h, radius = r }
	elseif kind == "npc" then
		out.npc = XEL.int(def.npc, 0)
		if not out.npc then
			return nil, "an npc action needs the npc's id"
		end
	elseif kind == "car" and def.car ~= nil then
		out.car = XEL.int(def.car, 0)
		if not out.car then
			return nil, "car is a shared car's id, or nil for every car"
		end
	end
	return out
end

-- An action of another resource. Registered again with the same name, it replaces the one before (a restart).
function Jobmenu.register(resource: string, name: any, def: any)
	if type(name) ~= "string" or not name:match("^[%w_%-]+$") or #name > 40 or type(def) ~= "table" then
		return nil, "a job action needs a plain name and a description"
	end
	local jobs, types = names(def.jobs), names(def.types)
	local label = text(def.label, 60)
	local everyone = def.everyone == true
	if not label or not (jobs or types or everyone) then
		return nil, "a job action needs a label, and jobs, types or everyone"
	end
	local on, why = aim(def)
	if not on then
		return nil, why
	end
	Jobmenu.actions[resource .. "/" .. name] = {
		resource = resource,
		name = name,
		label = label,
		description = text(def.description, 120),
		icon = text(def.icon, 30),
		jobs = jobs or {},
		types = types or {},
		everyone = everyone, -- any character, whatever the job, its grade or its duty
		grade = XEL.int(def.grade, 0) or 0,
		kind = on.kind,
		target = on.kind == "player", -- what older code of the core read
		-- false: in the job menu the resource chooses whom (fn gets nil), as the nearest one in handcuffs
		nearest = def.nearest ~= false,
		model = on.model,
		zone = on.zone,
		npc = on.npc,
		car = on.car,
		reach = math.clamp(tonumber(def.reach) or REACH, 1, MOST),
		order = tonumber(def.order) or 100,
	}
	if Jobmenu.changed then
		Jobmenu.changed()
	end
	return true
end

function Jobmenu.remove(resource: string, name: any)
	local id = type(name) == "string" and resource .. "/" .. name or nil
	if not id or not Jobmenu.actions[id] then
		return false
	end
	Jobmenu.actions[id] = nil
	if Jobmenu.changed then
		Jobmenu.changed()
	end
	return true
end

local function sorted(list)
	table.sort(list, function(x, y)
		if x.action.order ~= y.action.order then
			return x.action.order < y.action.order
		end
		return x.id < y.id
	end)
	return list
end

-- Every action this character may do, whatever it is done to: those of everyone, and those of their job from its grade.
-- (Whether they are on duty is Jobmenu.ready's: a job's lines stay until it says so.)
function Jobmenu.allowed(c)
	local list = {}
	for id, a in Jobmenu.actions do
		local mine = a.everyone or table.find(a.jobs, c.job.name) or (c.job.type and table.find(a.types, c.job.type))
		if mine and (a.everyone or c.job.grade.level >= a.grade) then
			table.insert(list, { id = id, action = a })
		end
	end
	return sorted(list)
end

-- Whether the action can be done now: an action of a job only on duty, one of everyone always.
function Jobmenu.ready(c, a): boolean
	return a.everyone or c.job.onDuty
end

-- Whether someone stands in an action's zone, with its reach around it.
function Jobmenu.inZone(source: number, a): boolean
	local here = player(source)
	return a.zone ~= nil and here ~= nil and here.pos ~= nil and XEL.distance(here.pos, a.zone) <= a.zone.radius + a.reach
end

-- The lines of the job menu, in their order: what is done to the nearest player, to nobody, or in a zone they stand
-- in. Cars, people of the server and objects need someone to look at them: the game's targeting only.
function Jobmenu.lines(c, source: number?)
	local list = {}
	for _, line in Jobmenu.allowed(c) do
		local k = line.action.kind
		if k == "player" or k == "self" or (k == "zone" and source and Jobmenu.inZone(source, line.action)) then
			table.insert(list, line)
		end
	end
	return list
end

-- The nearest other character within `reach` metres, from where the server sees everyone. Nil: nobody.
function Jobmenu.nearest(source: number, reach: number)
	local here = player(source)
	local best, least = nil, math.huge
	if not here or not here.pos then
		return nil
	end
	for _, p in XEL.nearbyPlayers(source, reach) do
		local other = player(p.source)
		local d = other and other.pos and XEL.distance(here.pos, other.pos) or math.huge
		if d < least then
			best, least = p, d
		end
	end
	return best
end

function Jobmenu.able(c): boolean
	return c.metadata.isDead ~= true and not c.metadata.cuffed
end
local able = Jobmenu.able

-- Their game said the key was pressed. Nothing else comes from it: which line, and who, are the server's.
local function open(source: number)
	local s = Core.sessions[source]
	local c = s and s.character
	if not c or not XEL.cooldown(source, "jobmenu", 0.5) then
		return
	end
	local lines = Jobmenu.lines(c, source)
	if #lines == 0 or not able(c) then
		return -- a job without actions: the key is someone else's to use
	end
	local ready = {}
	for _, line in lines do
		if Jobmenu.ready(c, line.action) then
			table.insert(ready, line)
		end
	end
	if #ready == 0 then
		return Core.tell(source, "jobmenu.off_duty", nil, "error")
	end
	lines = ready
	local p = XEL.getPlayer(source)
	if not p then
		return
	end
	local items = {}
	for i, line in lines do
		local a = line.action
		items[i] = { label = a.label, description = a.description, icon = a.icon, value = line.id }
	end
	local id = p:menu({ title = c.job.label, subtitle = c.job.grade.label, items = items, back = false })
	-- The menu may have stayed open a while: same character, same job, on duty, and the line still theirs.
	local now_c = s.character
	if not id or Core.sessions[source] ~= s or now_c ~= c or not able(now_c) then
		return
	end
	local a = Jobmenu.actions[id]
	local still = false
	for _, line in Jobmenu.lines(now_c, source) do
		still = still or (line.id == id and Jobmenu.ready(now_c, line.action))
	end
	if not a or not still then
		return
	end
	local target = nil
	if a.kind == "player" and a.nearest then
		target = Jobmenu.nearest(source, a.reach)
		if not target then
			return Core.tell(source, "jobmenu.nobody", nil, "warning")
		end
		target = target.source
	elseif a.kind == "zone" then
		target = { kind = "zone", x = a.zone.x, y = a.zone.y, z = a.zone.z }
	end
	emit("xel:jobAction", source, a.resource, a.name, target)
end

net.on("xel:jobmenu", function(source)
	XEL.thread(open, source)
end)
