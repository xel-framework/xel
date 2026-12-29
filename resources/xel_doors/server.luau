-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Doors: which ones are locked, and who opens them. The platform locks a door of the game's for everyone, by its number, which
-- is the same in every game. The rest is here: a lock has a name, one or two leaves, and a list of who opens it (jobs,
-- gangs, an item, a code). A player's game only says "that one": where they stand and what they may do is looked up here.

local record = player -- the platform's player(id): below, `player` is a character
local now = os.clock
local english = Config.text.en
local PERMISSION = "command.door"
local MOST = 256 -- the platform's own limit, in leaves
local AROUND = 25 -- metres: the doors a game is told of
local TOLD = 12 -- and how many
local GRACE = 1.5 -- metres more: positions come a moment late

local function say(key: string, values): string
	local text = (Config.text[XEL.language(Config.locale)] or english)[key] or english[key]
	return (text:gsub("{(%w+)}", values or {}))
end

local api = type(SixM) == "table" and SixM or {}
-- Without empty_world in server.toml the platform refuses every rule about doors.
local works = type(api.SetDoorLocked) == "function" and pcall(api.IsDoorLocked, "0000000000000001")

---------------------------------------------------------------------------
-- The locks
---------------------------------------------------------------------------

-- id -> {id, name, leaves = {{id, x, y, z}}, locked, who = {{kind = "job" | "gang", name, grade}}, item?, code?, auto, reach}
local all = {}
local due = {} -- id -> when it locks itself
local last_id = 0

local function run(sql: string, values)
	db.run(sql, values, function(_, problem)
		if problem then
			print(`database: a door is not saved: {problem}`)
		end
	end)
end

local function save(d)
	run("INSERT INTO xel_doors(id, data) VALUES(?, ?) ON CONFLICT(id) DO UPDATE SET data = excluded.data", { d.id, json.encode(d) })
end

local function owner_of(leaf: string)
	for _, d in all do
		for _, l in d.leaves do
			if l.id == leaf then
				return d
			end
		end
	end
	return nil
end

local function count(): number
	local n = 0
	for _, d in all do
		n += #d.leaves
	end
	return n
end

local function sorted()
	local list = {}
	for _, d in all do
		table.insert(list, d)
	end
	table.sort(list, function(a, b)
		return a.name:lower() < b.name:lower() or (a.name:lower() == b.name:lower() and a.id < b.id)
	end)
	return list
end

-- true, false, or nil to give the door back to the game.
local function rule(d, locked: boolean?)
	for _, leaf in d.leaves do
		local ok, problem = pcall(api.SetDoorLocked, leaf.id, locked)
		if not ok then
			print(`{d.name}: the platform refused the door {leaf.id}: {problem}`)
		end
	end
end

-- A lock keeps a door the way it stands, wide open too, and the game then offers no prompt to shut it. So it is swung
-- shut first, and locked once it is; `nil` gives the leaf back. An older platform can't: it locks at once.
local SWING = 900 -- thousandths of a second a door takes to shut
local function swing(d, ratio: number?): boolean
	local ok = type(api.SetDoorOpen) == "function"
	for _, leaf in d.leaves do
		ok = ok and pcall(api.SetDoorOpen, leaf.id, ratio)
	end
	return ok
end

---------------------------------------------------------------------------
-- Who may
---------------------------------------------------------------------------

local known = {} -- citizenid -> {[id of a door] = the code they typed right}
local wrong = {} -- citizenid -> {n, till}

local function free(player): boolean
	return player.source ~= nil and XEL.getPlayer(player.source) == player and not player.metadata.isDead and not player.metadata.cuffed
end

local function reach_of(d): number
	return d.reach or Config.reach
end

local function close(player, d): boolean
	for _, leaf in d.leaves do
		if player:isNear(leaf, reach_of(d) + GRACE) then
			return true
		end
	end
	return false
end

local function may(player, d): boolean
	for _, w in d.who do
		if w.kind == "gang" then
			if player:hasGang(w.name, w.grade) then
				return true
			end
		elseif player:hasJob(w.name, w.grade) and (not Config.duty or player.job.onDuty) then
			return true
		end
	end
	if d.item and player:hasItem(d.item) then
		return true
	end
	-- The owner of a property whose door it is, and those with its key.
	if type(call) == "function" and call("xel_housing", "opens", player.citizenid, d.id) == true then
		return true
	end
	local mine = known[player.citizenid]
	return d.code ~= nil and mine ~= nil and mine[d.id] == d.code
end

---------------------------------------------------------------------------
-- What their games show: a prompt at the doors they may do something with
---------------------------------------------------------------------------

local shown = {} -- source -> what they were told last

local function words(player, d): string?
	if may(player, d) then
		return say(d.locked and "unlock" or "lock", { name = d.name })
	end
	return d.locked and d.code and say("type", { name = d.name }) or nil
end

local function tell(player)
	local source = player.source
	local who = source and record(source)
	local at = who and who.pos
	local list = {}
	if at and free(player) then
		for _, d in all do
			local text = nil
			for _, leaf in d.leaves do
				local far = XEL.distance(leaf, at)
				if far <= AROUND then
					text = text or words(player, d) or ""
					if text ~= "" then
						table.insert(list, { far = far, id = d.id, x = leaf.x, y = leaf.y, z = leaf.z, reach = reach_of(d), text = text })
					end
				end
			end
		end
	end
	table.sort(list, function(a, b)
		return a.far < b.far
	end)
	local out, key = {}, ""
	for i = 1, math.min(#list, TOLD) do
		local d = list[i]
		d.far = nil
		out[i] = d
	end
	-- The order changes as they walk; what is shown doesn't.
	table.sort(out, function(a, b)
		return a.id < b.id or (a.id == b.id and a.x + a.y < b.x + b.y)
	end)
	for _, d in out do
		key ..= `{d.id},{d.x},{d.y},{d.reach},{d.text}|`
	end
	if source and shown[source] ~= key then
		shown[source] = key
		net.emit(source, "xel_doors:near", out)
	end
end

local function tell_all()
	for _, player in XEL.getPlayers() do
		tell(player)
	end
end

local function set(d, locked: boolean, source: number?)
	d.locked = locked
	due[d.id] = if not locked and d.auto > 0 then now() + d.auto else nil
	if locked and swing(d, 0) then
		set_timeout(SWING, function()
			if all[d.id] == d and d.locked then
				rule(d, true)
			end
		end)
	else
		rule(d, locked)
		swing(d, nil)
	end
	save(d)
	tell_all()
	emit("xel_doors:changed", d.id, d.name, locked, source)
end

---------------------------------------------------------------------------
-- A player at a door
---------------------------------------------------------------------------

local typing = {} -- source -> true: the code is being asked

-- Asks for the code. True once it is right.
local function code(player, d): boolean
	local who = player.citizenid
	local w = wrong[who]
	if w and w.till > now() then
		player:notify(say("pause", { seconds = tostring(math.ceil(w.till - now())) }), "error")
		return false
	end
	local form = player:input({ title = d.name, fields = { { name = "code", label = say("code"), required = true, max = 12 } } })
	if not form or all[d.id] ~= d or not d.code then
		return false
	end
	if XEL.trim(form.code) == d.code then
		wrong[who] = nil
		if Config.code.remember then
			known[who] = known[who] or {}
			known[who][d.id] = d.code
		end
		return true
	end
	w = w or { n = 0, till = 0 }
	w.n += 1
	if w.n >= Config.code.tries then
		w.n, w.till = 0, now() + Config.code.wait
	end
	wrong[who] = w
	player:notify(say("wrong"), "error")
	return false
end

net.on("xel_doors:use", function(source, id)
	local player = XEL.getPlayer(source)
	local d = type(id) == "number" and all[id]
	if not player or not d or typing[source] or not XEL.cooldown(source, "door", 0.4) then
		return
	end
	if not free(player) then
		return player:notify(say("unable"), "error")
	elseif not close(player, d) then
		return
	end
	XEL.thread(function()
		local to = not d.locked
		if not may(player, d) then
			if not d.locked or not d.code then
				return player:notify(say("cant"), "error")
			end
			typing[source] = true
			local ok, right = pcall(code, player, d)
			typing[source] = nil
			-- They took their time: look again.
			if not ok or not right or all[d.id] ~= d or not free(player) or not close(player, d) then
				return
			end
			to = false
		end
		if d.locked ~= to then
			set(d, to, source)
		end
		player:notify(say(to and "locked" or "unlocked", { name = d.name }), "info")
	end)
end)

---------------------------------------------------------------------------
-- The staff: /door and /doors
---------------------------------------------------------------------------

local looking = {} -- source -> {ticket, resolve}
local ticket = 0

local function leaf_of(raw, at)
	if type(raw) ~= "table" or type(raw.id) ~= "string" then
		return nil
	end
	local id, x, y, z = raw.id:lower(), tonumber(raw.x), tonumber(raw.y), tonumber(raw.z)
	if #id ~= 16 or not id:match("^%x+$") or id == "0000000000000000" or not x or not y or not z then
		return nil
	end
	local leaf = { id = id, x = x, y = y, z = z }
	return if XEL.distance(leaf, at) <= 8 then leaf else nil -- not a number: no distance, so not this one either
end

net.on("xel_doors:seen", function(source, n, list)
	local l = looking[source]
	if l and l.ticket == n then
		looking[source] = nil
		l.resolve(list)
	end
end)

-- The doors in front of them, nearest first. Or nil and why.
local function look(player)
	local source = player.source
	ticket += 1
	local list = XEL.await(function(resolve)
		looking[source] = { ticket = ticket, resolve = resolve }
		net.emit(source, "xel_doors:look", ticket)
		local mine = looking[source]
		set_timeout(4000, function()
			if looking[source] == mine then
				looking[source] = nil
				resolve(nil)
			end
		end)
	end)
	if list == false then
		return nil, "old"
	end
	local who = player.source and record(player.source)
	if type(list) ~= "table" or not who or not who.pos then
		return nil, "silent"
	end
	local out = {}
	for i = 1, math.min(#list, 8) do
		local leaf = leaf_of(list[i], who.pos)
		if leaf then
			table.insert(out, leaf)
		end
	end
	table.sort(out, function(a, b)
		return XEL.distance(a, who.pos) < XEL.distance(b, who.pos)
	end)
	return out
end

local function label_of(w): string
	local list = w.kind == "gang" and XEL.shared.gangs or XEL.shared.jobs
	local it = list[w.name]
	return say(w.kind, { name = it and it.label or w.name })
end

local function choose(player, kind: string): any
	local options = {}
	for name, it in (kind == "gang" and XEL.shared.gangs or XEL.shared.jobs) do
		table.insert(options, { value = name, label = it.label or name })
	end
	table.sort(options, function(a, b)
		return a.label < b.label
	end)
	if #options == 0 then
		return nil
	end
	local form = player:input({
		title = say(kind == "gang" and "addGang" or "addJob"),
		fields = {
			{ name = "name", label = say("who"), type = "select", options = options, required = true },
			{ name = "grade", label = say("grade"), type = "number", min = 0, max = 100, default = 0, required = true },
		},
	})
	return form and { kind = kind, name = form.name, grade = form.grade } or nil
end

local function ask(player, title: string, field)
	field.name = "value"
	local form = player:input({ title = title, fields = { field } })
	if not form then
		return nil
	end
	return if type(form.value) == "string" then XEL.trim(form.value) else form.value or ""
end

local change = {} -- what a line of the menu does: fn(player, d, line)

-- What the line said: someone may have locked it since.
function change.flip(player, d, line)
	if d.locked ~= line.to then
		set(d, line.to, player.source)
	end
end

function change.job(player, d, line)
	local w = choose(player, line.value)
	if w and all[d.id] == d then
		for i = #d.who, 1, -1 do
			if d.who[i].kind == w.kind and d.who[i].name == w.name then
				table.remove(d.who, i)
			end
		end
		table.insert(d.who, w)
	end
end
change.gang = change.job

function change.who(_, d, line)
	local i = table.find(d.who, line.entry)
	if i then
		table.remove(d.who, i)
	end
end

function change.item(player, d)
	local name = ask(player, say("item"), { label = say("itemName"), max = 60, default = d.item or "" })
	if name == "" then
		d.item = nil
	elseif name and XEL.shared.items[name] then
		d.item = name
	elseif name then
		player:notify(say("noItem"), "error")
	end
end

function change.code(player, d)
	local value = ask(player, say("code"), { label = say("code"), max = 12, default = d.code or "" })
	if value == "" then
		d.code = nil
	elseif value and value:match("^%w+$") then
		d.code = value
	elseif value then
		player:notify(say("codeRule"), "error")
	end
end

function change.auto(player, d)
	local value = ask(player, say("auto"), { label = say("autoHelp"), type = "number", min = 0, max = 3600, default = d.auto, required = true })
	if type(value) == "number" then
		d.auto = value
		due[d.id] = if not d.locked and value > 0 then now() + value else nil
	end
end

function change.reach(player, d)
	local value = ask(player, say("far"), { label = say("farHelp"), type = "number", min = 1, max = 15, default = reach_of(d), required = true })
	if type(value) == "number" then
		d.reach = value
	end
end

function change.name(player, d)
	local value = ask(player, say("name"), { label = say("name"), max = 40, default = d.name, required = true })
	if value and value ~= "" then
		d.name = value
	end
end

function change.go(player, d)
	player:teleport(d.leaves[1])
end

function change.remove(player, d)
	if player:confirm(say("removeAsk", { name = d.name }), say("removeText")) and all[d.id] == d then
		all[d.id], due[d.id] = nil, nil
		rule(d, nil)
		swing(d, nil)
		run("DELETE FROM xel_doors WHERE id = ?", { d.id })
		emit("xel_doors:removed", d.id, d.name)
		tell_all()
		player:notify(say("removed", { name = d.name }), "success")
	end
end

local function edit(player, d)
	while all[d.id] == d do
		local items = {
			{ label = say(d.locked and "unlockNow" or "lockNow"), right = say(d.locked and "stateLocked" or "stateOpen"), icon = "lock", act = "flip", to = not d.locked },
		}
		for _, w in d.who do
			table.insert(items, {
				label = label_of(w), right = w.grade > 0 and say("fromGrade", { n = tostring(w.grade) }) or nil,
				description = say("takeOff"), icon = w.kind == "gang" and "people" or "work", act = "who", entry = w,
			})
		end
		local item = d.item and XEL.shared.items[d.item]
		for _, line in {
			{ label = say("addJob"), icon = "plus", act = "job", value = "job" },
			{ label = say("addGang"), icon = "plus", act = "gang", value = "gang", disabled = next(XEL.shared.gangs) == nil },
			{ label = say("item"), description = say("itemHelp"), right = item and item.label or d.item, icon = "key", act = "item" },
			{ label = say("code"), description = say("codeHelp"), right = d.code, icon = "id", act = "code" },
			{ label = say("auto"), right = if d.auto > 0 then say("seconds", { n = tostring(d.auto) }) else say("never"), icon = "clock", act = "auto" },
			{ label = say("far"), description = say("farHelp"), right = say("metres", { n = tostring(reach_of(d)) }), icon = "move", act = "reach" },
			{ label = say("name"), right = d.name, icon = "paper", act = "name" },
			{ label = say("goThere"), icon = "pin", act = "go" },
			{ label = say("remove"), icon = "trash", act = "remove" },
		} do
			table.insert(items, line)
		end
		local anyone = #d.who > 0 or d.item or d.code
		for i, line in items do
			line.value = line.value or i
		end
		local _, line = player:menu({ title = d.name, subtitle = not anyone and say("nobody") or nil, items = items, near = false })
		if not line or all[d.id] ~= d or not player.source or not player:can(PERMISSION) then
			return
		end
		change[line.act](player, d, line)
		if all[d.id] == d then
			save(d)
			tell_all()
		end
		if line.act == "go" then
			return
		end
	end
end

local function make(player, list)
	local first, second = list[1], nil
	for i = 2, #list do
		if not second and not owner_of(list[i].id) and XEL.distance(first, list[i]) <= Config.pair then
			second = list[i]
		end
	end
	if count() >= MOST then
		return player:notify(say("full", { most = tostring(MOST) }), "error")
	end
	local fields = { { name = "name", label = say("name"), required = true, max = 40 } }
	if second then
		table.insert(fields, { name = "both", label = say("both"), type = "check", default = true })
	end
	local form = player:input({ title = say("newTitle"), fields = fields })
	-- Another one of the staff may have been quicker.
	if not form or owner_of(first.id) or (second and owner_of(second.id)) or not player:can(PERMISSION) then
		return
	end
	local both = second ~= nil and form.both == true
	if count() + (both and 2 or 1) > MOST then
		return player:notify(say("full", { most = tostring(MOST) }), "error")
	end
	last_id += 1
	local d = { id = last_id, name = XEL.trim(form.name), leaves = { first, both and second or nil }, locked = true, who = {}, auto = 0 }
	all[d.id] = d
	set(d, true, player.source)
	player:notify(say("made", { name = d.name }), "success")
	edit(player, d)
end

XEL.registerCommand("door", { help = function() return say("help") end, permission = PERMISSION, playersOnly = true }, function(ctx)
	local player = ctx.player
	if not works then
		return player:notify(say("off"), "error")
	end
	local list, why = look(player)
	if not list then
		return player:notify(say(why), "error")
	elseif not list[1] then
		return player:notify(say("none"), "warning")
	end
	local d = owner_of(list[1].id)
	if d then
		edit(player, d)
	else
		make(player, list)
	end
end)

XEL.registerCommand("doors", { help = function() return say("helpAll") end, permission = PERMISSION, playersOnly = true }, function(ctx)
	local player = ctx.player
	while player.source and player:can(PERMISSION) do
		local items = {}
		local who = record(player.source)
		for _, d in sorted() do
			local far = who and who.pos and XEL.distance(d.leaves[1], who.pos)
			table.insert(items, {
				label = d.name, value = d.id, icon = "lock", description = say(d.locked and "stateLocked" or "stateOpen"),
				right = far and say("metres", { n = tostring(math.floor(far + 0.5)) }) or nil,
			})
			if #items == 150 then
				break -- the page takes no more
			end
		end
		if #items == 0 then
			return player:notify(say(works and "empty" or "off"), "info")
		end
		local id = player:menu({ title = say("all"), subtitle = say("allText", { count = tostring(#sorted()) }), items = items, near = false })
		if not id then
			return
		elseif not all[id] then
			player:notify(say("gone"), "warning")
		else
			edit(player, all[id])
		end
	end
end)

---------------------------------------------------------------------------
-- For other scripts
---------------------------------------------------------------------------

-- call("xel_doors", "setDoor", "Vault", false): by its name or its number. True, or nil and why.
provide("setDoor", function(which, locked)
	if type(locked) ~= "boolean" then
		return nil, "invalid"
	end
	for _, d in all do
		if d.id == which or d.name == which then
			set(d, locked)
			return true
		end
	end
	return nil, "unknown"
end)

provide("doors", function()
	local list = {}
	for i, d in sorted() do
		list[i] = { id = d.id, name = d.name, locked = d.locked, x = d.leaves[1].x, y = d.leaves[1].y, z = d.leaves[1].z }
	end
	return list
end)

---------------------------------------------------------------------------
-- Loading, and the clock
---------------------------------------------------------------------------

XEL.thread(function()
	run("CREATE TABLE IF NOT EXISTS xel_doors(id INTEGER PRIMARY KEY, data TEXT NOT NULL)", {})
	local rows, problem = XEL.await(function(resolve)
		db.all("SELECT id, data FROM xel_doors", {}, resolve)
	end)
	if not rows then
		return print(`no doors until a restart: the database can't be read ({problem})`)
	end
	local n = 0
	for _, row in rows do
		local ok, d = pcall(json.decode, row.data)
		local id = tonumber(row.id)
		if ok and type(d) == "table" and id and type(d.leaves) == "table" and d.leaves[1] then
			d.id, d.who, d.auto = id, d.who or {}, tonumber(d.auto) or 0
			d.locked = d.locked ~= false or d.auto > 0 -- one that locks itself was only open for a moment
			last_id = math.max(last_id, id)
			all[id] = d
			n += 1
			if works then
				rule(d, d.locked)
			end
		end
	end
	if n > 0 and not works then
		print(say("off"))
	end
	tell_all()
end)

set_interval(1000, function()
	for id, at in due do
		local d = all[id]
		if not d or d.locked then
			due[id] = nil
		elseif now() >= at then
			set(d, true)
		end
	end
	tell_all()
end)

on("player_left", function(p)
	shown[p.id], typing[p.id], looking[p.id] = nil, nil, nil
end)

-- Their game starts anew with another character: it is told again.
XEL.on("playerLoaded", function(player)
	shown[player.source] = nil
end)
