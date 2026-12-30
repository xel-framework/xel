-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Actions of jobs, declared once (XEL.registerAction, or XEL.registerJobAction as before) and shown by two front
-- ends: the menus here, and the game's own targeting (server/interaction.luau)
-- where the platform has it and Config.interaction is "native". Either way the chosen action is handed back to its
-- resource with what it is done to, as the server sees it. That resource then checks everything again, as its command
-- does: a front end is a way in, never a permission.
-- Two menus: the job menu (Config.keys.jobmenu) has the lines of one's job, the actions menu (Config.keys.actions)
-- those of everyone (everyone = true). An older config with both on the same key gets one menu with both.

local Jobmenu = { actions = {} }
Core.jobmenu = Jobmenu

local REACH = 3 -- metres, when an action names none
local MOST = 15 -- metres: further than that is no longer "next to you"
-- What `when` may say of the player an action is done to. Its line is left out of the menu on a person where it isn't so.
-- How they hang on the one who asks: "carry", "shoulder", "escort"... or nil.
local function hold(p, by: number): string?
	if type(attached_to) ~= "function" then
		return nil
	end
	local to, mode = attached_to(p.id)
	return to == by and mode or nil
end
local STATES = {
	carried = function(_, p, by) local how = hold(p, by) return how == "carry" or how == "shoulder" end, -- by the one who asks
	led = function(_, p, by) return hold(p, by) == "escort" end,
	loose = function(_, p, by) return hold(p, by) == nil end,
	cuffed = function(c) return c.metadata.cuffed ~= nil and c.metadata.cuffed ~= false end, -- or tied with a rope
	free = function(c) return c.metadata.cuffed ~= true end, -- handcuffs go over a rope
	down = function(c) return c.metadata.isDead == true end,
	up = function(c) return c.metadata.isDead ~= true end,
	tied = function(c) return (c.metadata.cuffed or c.metadata.isDead) and true or false end, -- can't walk away by themselves
	riding = function(_, p) return type(p.car) == "table" end,
	afoot = function(_, p) return type(p.car) ~= "table" end,
	bag = function(c)
		for _, item in c.inventory.items do
			local def = Core.shared.items[item.name]
			if def and def.holds then
				return true
			end
		end
		return false
	end,
}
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
	local when = names(def.when)
	for _, word in when or {} do
		if not STATES[word] then
			return nil, "when is cuffed, free, down, up, tied, riding, afoot, bag, carried, led or loose, or a list of them"
		end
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
		when = when,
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

-- The first action of that name they may do, whichever resource has it.
function Jobmenu.named(c, name: string)
	for _, line in Jobmenu.allowed(c) do
		if line.action.name == name then
			return line.action
		end
	end
	return nil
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

-- Both keys the same (an older config.luau that names jobmenu = "f5" gets actions = "f5" from the defaults): the job
-- menu then has everyone's lines too, as before the actions menu, and the client sends only its press.
local function one_key(): boolean
	local keys = Config.keys or {}
	return type(keys.actions) == "string" and keys.actions ~= "" and keys.actions == keys.jobmenu
end

-- Which menu a line goes to: "actions" (everyone's) or "jobmenu" (a job's).
local function belongs(a, menu: string): boolean
	if menu == "actions" then
		return a.everyone
	end
	return not a.everyone or one_key()
end

-- The lines of one of the two menus.
function Jobmenu.menuLines(c, source: number?, menu: string)
	local list = {}
	for _, line in Jobmenu.lines(c, source) do
		if belongs(line.action, menu) then
			table.insert(list, line)
		end
	end
	return list
end

-- Their game said a key was pressed. Nothing else comes from it: which line, and who, are the server's.
-- `last`: the action they come back from, one step back from its first menu.
local function open(source: number, menu: string, last: string?)
	local s = Core.sessions[source]
	local c = s and s.character
	if not c or not (last or XEL.cooldown(source, menu, 0.5)) then
		return
	end
	local lines = Jobmenu.menuLines(c, source, menu)
	if #lines == 0 or not able(c) then
		return -- nothing to show: the key is someone else's to use
	end
	local ready = {}
	local job = false -- a line of their job among them: the menu bears the job's name
	for _, line in lines do
		if Jobmenu.ready(c, line.action) then
			table.insert(ready, line)
			job = job or not line.action.everyone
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
	local items, at = {}, nil
	for i, line in lines do
		local a = line.action
		items[i] = { label = a.label, description = a.description, icon = a.icon, value = line.id }
		at = if line.id == last then i else at
	end
	local title, subtitle = L("actions.title"), nil
	if job then
		title, subtitle = c.job.label, c.job.grade.label
	end
	local id = p:menu({ title = title, subtitle = subtitle, items = items, at = at, back = false })
	-- The menu may have stayed open a while: same character, same job, on duty, and the line still theirs.
	local now_c = s.character
	if not id or Core.sessions[source] ~= s or now_c ~= c or not able(now_c) then
		return
	end
	local a = Jobmenu.actions[id]
	local still = false
	for _, line in Jobmenu.menuLines(now_c, source, menu) do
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
	emit("xel:jobAction", source, a.resource, a.name, target, menu)
end

net.on("xel:jobmenu", function(source)
	XEL.thread(open, source, "jobmenu")
end)

net.on("xel:actions", function(source)
	XEL.thread(open, source, "actions")
end)

---------------------------------------------------------------------------
-- The menu on a person (Config.interaction = "native"): the game's button on them, then its list
---------------------------------------------------------------------------

local NEAR = 2 -- metres: their game shows the button from 1.5
local JOB = "job" -- the row that opens those of one's job

-- Whether `a` can be done to `target` now, as far as the core knows. The action's own function checks the rest.
local function possible(a, source: number, target: number): boolean
	local s, p = Core.sessions[target], player(target)
	local c = s and s.character
	if not c or not p then
		return false
	end
	for _, word in a.when or {} do
		if not STATES[word](c, p, source) then
			return false
		end
	end
	return true
end

-- What `c` can do to `target` now: what anyone can, and what their job adds to it.
function Jobmenu.onPerson(c, target: number)
	local general, job = {}, {}
	for _, line in Jobmenu.allowed(c) do
		local a = line.action
		if a.kind == "player" and Jobmenu.ready(c, a) and possible(a, c.source, target) then
			table.insert(if a.everyone then general else job, line)
		end
	end
	return general, job
end

local function rows_of(lines)
	local items = {}
	for i, line in lines do
		items[i] = { label = line.action.label, description = line.action.description, icon = line.action.icon, value = line.id }
	end
	return items
end

local function lying(target: number): boolean
	local s = Core.sessions[target]
	return s ~= nil and s.character ~= nil and s.character.metadata.isDead == true
end

-- Their game is close to someone: whether they lie there, and the word for the game's prompt on them then (nil: nothing
-- can be done). Asked again every second: it is what `person` below would do now.
net.on("xel:near", function(source, target)
	local id = XEL.int(target, 1)
	local s = Core.sessions[source]
	local c = s and s.character
	if not id or not c or not Core.interaction.native() or not XEL.cooldown(source, "near", 0.1) then
		return
	end
	local here, there = player(source), player(id)
	if not here or not there or not here.pos or not there.pos or XEL.distance(here.pos, there.pos) > NEAR + 3 then
		return
	end
	local down, word = lying(id), nil
	if down and able(c) then
		local general, job = Jobmenu.onPerson(c, id)
		local all = #general + #job
		word = if all == 1 then (general[1] or job[1]).action.label elseif all > 1 then L("ui.person") else nil
	end
	net.emit(source, "xel:near", id, down, word)
end)

local function person(source: number, target: number, last: string?)
	local s = Core.sessions[source]
	local c = s and s.character
	if not c or not (last or XEL.cooldown(source, "person", 0.5)) then
		return
	end
	local here = player(source)
	local function still(reach: number): boolean
		if Core.sessions[source] ~= s or s.character ~= c or not able(c) then
			return false
		end
		here = player(source)
		if not here or type(here.car) == "table" then
			return false
		end
		for _, p in XEL.nearbyPlayers(source, reach) do
			if p.source == target then
				return true
			end
		end
		return false
	end
	local p = XEL.getPlayer(source)
	if not p or target == source or not still(NEAR + 1) then
		return
	end
	local from = last and Jobmenu.actions[last]
	local inside = from ~= nil and not from.everyone -- in the list of their job
	local only = lying(target) -- the game's prompt on them bears the name of the one thing to do: no list then
	while true do
		local general, job = Jobmenu.onPerson(c, target)
		inside = #job > 0 and (inside or #general == 0) -- nothing but their job's: its list at once
		local items
		if inside then
			items = rows_of(job)
		else
			items = rows_of(general)
			if #job > 0 then
				table.insert(items, { label = L("person.job", { job = c.job.label }), icon = "id", value = JOB })
			end
		end
		if #items == 0 then
			return Core.tell(source, "person.nothing", nil, "info")
		end
		local at = nil
		for i, item in items do
			at = if item.value == last then i else at
		end
		local id, back
		local asked = true
		if only and #general + #job == 1 then
			if last then
				return -- there was no list to come back to
			end
			id, asked = (general[1] or job[1]).id, false
		else
			local _
			id, _, back = p:menu({
				title = if inside then c.job.label else L("ui.person"),
				items = items,
				at = at,
				back = inside and #general > 0,
				game = true,
			})
		end
		if back and inside and #general > 0 then
			inside, last = false, JOB -- on the row they went in by
		elseif id == JOB then
			inside = true
		else
			local a = type(id) == "string" and Jobmenu.actions[id]
			if not a then
				return
			end
			-- The list may have stayed open a while: the line must still be theirs, on the same person, still there.
			if not still(a.reach + 1) then
				return Core.tell(source, "interaction.far", nil, "warning")
			end
			general, job = Jobmenu.onPerson(c, target)
			for _, line in if a.everyone then general else job do
				if line.id == id then
					return emit("xel:jobAction", source, a.resource, a.name, target, if asked then "person" else nil)
				end
			end
			return
		end
	end
end

-- Who hangs on whom changes what their games offer (client/people.luau).
on("player_attached", function(id, to, mode)
	net.emit(id, "xel:hangs", true)
	if mode == "native" or mode == "shoulder" then -- the game shows its own keys then
		net.emit(to, "xel:hangs", true)
	end
end)
on("player_detached", function(id, to)
	for _, who in { id, to } do
		if player(who) then
			net.emit(who, "xel:hangs", false)
		end
	end
end)

net.on("xel:person", function(source, target)
	local id = XEL.int(target, 1)
	if id and Core.interaction.native() then
		XEL.thread(person, source, id)
	end
end)

-- One step back from the first menu of an action (sdk/xel.luau): the list it was chosen in again, on its row.
on("xel:actionBack", function(source, from, action, target)
	if type(action) ~= "string" then
		return
	elseif from == "person" and type(target) == "number" then
		XEL.thread(person, source, target, action)
	elseif from == "jobmenu" or from == "actions" then
		XEL.thread(open, source, from, action)
	end
end)
