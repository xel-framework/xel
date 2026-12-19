-- The staff's menus: /admin, and /place with nothing after it. A line does what the
-- command of its name does, and only those who may use that command see it.

local Admin = {}
Core.admin = Admin

local function may(p, name: string): boolean
	return p.source ~= nil and p:can("command." .. name)
end

-- Runs a staff command as if they had typed it. Its answers come as notices.
local function run(p, name: string, args)
	if may(p, name) and Core.staff[name] then
		Core.staff[name]({
			source = p.source,
			player = p,
			isConsole = false,
			reply = function(text)
				p:notify(tostring(text), "info", 7000)
			end,
		}, args or {})
	end
end

-- A menu that comes back after each choice, until they close it. lines(): {{label, run, ...}}.
-- A run that says "close" closes it, and the menus it is in: give it back from a line that
-- opens another menu.
local function loop(p, title: string, lines, subtitle): string?
	local at = 1
	while p.source do
		local list, items = lines(), {}
		for i, line in list do
			items[i] = {
				label = line.label, description = line.description, right = line.right, icon = line.icon, blip = line.blip,
				disabled = line.disabled, value = i,
			}
		end
		local choice = p:menu({ title = title, subtitle = type(subtitle) == "function" and subtitle() or subtitle, items = items, at = at })
		at = choice or 1
		local line = choice and list[choice]
		if not line then
			return nil
		end
		if line.run() == "close" then
			return "close"
		end
	end
	return nil
end

-- One thing out of a list: its value, or nil.
local function pick(p, title: string, items)
	local choice = p:menu({ title = title, items = items })
	return choice or nil
end

local function ask(p, title: string, field)
	local form = p:input({ title = title, fields = { field } })
	return form and form[field.name]
end

local function ask_amount(p, title: string)
	return ask(p, title, { name = "n", label = L("admin.amount"), type = "number", min = 1, max = Config.money.max, default = 1, required = true })
end

---------------------------------------------------------------------------
-- People
---------------------------------------------------------------------------

-- A yes or no for what can't be undone.
local function sure(p, title: string, text: string): boolean
	return p:confirm(title, text) == true
end

-- What staff did from here, for the log of /admin and the server's.
local function said(p, text: string)
	Core.staffSaid(`#{p.source} {p.fullname}`, text)
end

-- A right of the menu alone, with no command behind it: "admin.kick".
local function allowed(p, name: string): boolean
	return p.source ~= nil and p:can("admin." .. name)
end

local function pick_item(p, title: string?, only)
	local items = {}
	for name, def in Core.shared.items do
		local count = only and only[name]
		if not only or (count and count > 0) then
			table.insert(items, { label = def.label, right = if count then `x{count}` else name, icon = name, value = name })
		end
	end
	table.sort(items, function(a, b)
		return a.label < b.label
	end)
	return pick(p, title or L("admin.giveitem"), items)
end

-- A job or a gang, then a grade of it.
local function pick_grade(p, title: string, list): (string?, number?)
	local items = {}
	for name, def in list do
		table.insert(items, { label = def.label, right = name, value = name })
	end
	table.sort(items, function(a, b)
		return a.label < b.label
	end)
	while true do
		local name = pick(p, title, items)
		local def = name and list[name]
		if not def then
			return nil
		end
		local grades = {}
		for level = 0, 50 do
			local g = def.grades[level] or def.grades[tostring(level)]
			if g then
				table.insert(grades, { label = g.label, right = tostring(level), value = level })
			end
		end
		if #grades < 2 then
			return name, 0
		end
		local level = pick(p, def.label, grades)
		if level then
			return name, level
		end
	end
end

local function pick_account(p, title: string)
	local items = {}
	for _, account in { "cash", "bank", "dirty" } do
		table.insert(items, { label = L("admin.account_" .. account), value = account })
	end
	return pick(p, title, items)
end

-- A vehicle of config/vehicles.luau: found by a word, picked from the whole list, or typed.
local function pick_vehicle(p, title: string): string?
	local all = {}
	for name, v in Config.vehicleModels do
		table.insert(all, { label = v.label or name, right = name, value = name })
	end
	table.sort(all, function(a, b)
		return a.label < b.label
	end)
	while p.source do
		local way = pick(p, title, {
			{ label = L("admin.search"), value = "search" },
			{ label = L("admin.vehicle_list"), right = tostring(#all), value = "list" },
			{ label = L("admin.vehicle_type"), value = "type" },
		})
		if not way then
			return nil
		elseif way == "type" then
			return ask(p, title, { name = "model", label = L("admin.model"), type = "text", min = 1, max = 40, required = true })
		end
		local items = all
		if way == "search" then
			local word = ask(p, L("admin.search"), { name = "text", label = L("admin.search_text"), type = "text", min = 1, max = 30, required = true })
			if not word then
				continue
			end
			word = string.lower(XEL.trim(word))
			items = {}
			for _, item in all do
				if string.find(string.lower(item.label), word, 1, true) or string.find(item.value, word, 1, true) then
					table.insert(items, item)
				end
			end
			if #items == 0 then
				p:notify(L("admin.not_found"), "warning")
				continue
			end
		end
		local name = pick(p, title, items)
		if name then
			return name
		end
	end
	return nil
end

-- Their money: give, take, or set one account.
local function their_money(p, them, act)
	return loop(p, L("admin.money"), function()
		if not them.source then
			return {}
		end
		local lines = {}
		for _, way in { "addmoney", "removemoney", "setmoney" } do
			if may(p, way) then
				table.insert(lines, { label = L("admin." .. way), run = function()
					local account = pick_account(p, L("admin." .. way))
					local n = account and ask(p, L("admin." .. way), {
						name = "n", label = L("admin.amount"), type = "number", required = true,
						min = if way == "setmoney" then 0 else 1, max = Config.money.max, default = if way == "setmoney" then 0 else 1,
					})
					if n then
						act(way, { account = account, amount = n })()
					end
				end })
			end
		end
		return lines
	end, function()
		return them.source and L("admin.balances", {
			cash = XEL.money(them:getMoney("cash")),
			bank = XEL.money(them:getMoney("bank")),
			dirty = XEL.money(them:getMoney("dirty")),
		}) or nil
	end)
end

-- Their pockets: look in, give, take, empty.
local function their_pockets(p, them, act)
	return loop(p, L("admin.pockets"), function()
		if not them.source then
			return {}
		end
		local lines = {}
		if may(p, "openinv") then
			table.insert(lines, { label = L("admin.openinv"), icon = "bag", run = function()
				act("openinv")()
				return "close" -- the pockets take the screen
			end })
		end
		if may(p, "giveitem") then
			table.insert(lines, { label = L("admin.giveitem"), icon = "plus", run = function()
				local item = pick_item(p)
				local n = item and ask_amount(p, item)
				if n then
					act("giveitem", { item = item, count = n })()
				end
			end })
		end
		if may(p, "removeitem") then
			table.insert(lines, { label = L("admin.removeitem"), icon = "trash", run = function()
				local item = pick_item(p, L("admin.removeitem"), them.items)
				local have = item and them.items[item] or 0
				local def = item and Core.shared.items[item]
				local n = item and ask(p, def and def.label or item, { name = "n", label = L("admin.amount"), type = "number", min = 1, max = math.max(1, have), default = have, required = true })
				if n then
					act("removeitem", { item = item, count = n })()
				end
			end })
		end
		if may(p, "clearinventory") then
			table.insert(lines, { label = L("admin.clearinventory"), icon = "trash", run = function()
				if them.source and sure(p, L("admin.clearinventory"), L("admin.clear_sure", { name = them.fullname })) then
					act("clearinventory")()
				end
			end })
		end
		return lines
	end)
end

-- Their job, gang and staff group.
local function their_work(p, them, act)
	return loop(p, L("admin.work"), function()
		if not them.source then
			return {}
		end
		local lines = {}
		if may(p, "setjob") then
			table.insert(lines, { label = L("admin.setjob"), right = `{them.job.label}, {them.job.grade.label}`, run = function()
				local job, grade = pick_grade(p, L("admin.setjob"), Core.shared.jobs)
				if job then
					act("setjob", { job = job, grade = grade })()
				end
			end })
		end
		if may(p, "setgang") then
			table.insert(lines, { label = L("admin.setgang"), right = them.gang and them.gang.label or "-", run = function()
				local gang, grade = pick_grade(p, L("admin.setgang"), Core.shared.gangs)
				if gang then
					act("setgang", { gang = gang, grade = grade })()
				end
			end })
		end
		if may(p, "setgroup") then
			local group = Core.shared.groups[them.group]
			table.insert(lines, { label = L("admin.setgroup"), right = group and group.label or them.group, run = function()
				local items = {}
				for _, g in Config.groups do
					table.insert(items, { label = g.label or g.name, right = g.name, value = g.name })
				end
				local name = pick(p, L("admin.setgroup"), items)
				if name then
					act("setgroup", { group = name })()
				end
			end })
		end
		return lines
	end)
end

-- What staff can do to one player, the most used first.
local function person(p, them)
	local function act(name: string, args)
		return function()
			if them.source then
				args = args or {}
				args.player = them
				run(p, name, args)
			end
		end
	end
	local function kick_them()
		local form = p:input({ title = L("admin.kick"), text = them.fullname, fields = {
			{ name = "reason", label = L("admin.kick_reason"), type = "text", max = 120 },
		} })
		if not form or not them.source or not allowed(p, "kick") then
			return nil
		end
		if them.source == p.source or not Core.outranks(p.source, them) then
			p:notify(L("error.not_allowed"), "error")
			return nil
		end
		local reason = XEL.trim(form.reason or "")
		local name = them.fullname
		if kick(them.source, if reason ~= "" then reason else L("admin.kicked_by")) then
			said(p, L("done.kicked", { name = name }) .. if reason ~= "" then ": " .. reason else "")
			p:notify(L("admin.kicked", { name = name }), "success")
			return "close"
		end
		return nil
	end
	return loop(p, them.fullname, function()
		if not them.source then
			return {}
		end
		local s = Core.sessions[them.source]
		local lines = {}
		local function add(name: string, line)
			if may(p, name) then
				table.insert(lines, line)
			end
		end
		add("tpto", { label = L("admin.tpto"), icon = "move", run = act("tpto") })
		add("tphere", { label = L("admin.tphere"), icon = "move", run = act("tphere") })
		add("revive", { label = L("admin.revive"), icon = "medkit", run = act("revive") })
		add("heal", { label = L("admin.heal"), icon = "bandage", run = act("heal") })
		add("freeze", { label = L(if s and s.frozen then "admin.unfreeze" else "admin.freeze"), icon = "lock", run = act("freeze") })
		add("dm", { label = L("admin.dm"), icon = "send", run = function()
			local text = ask(p, L("admin.dm"), { name = "text", label = L("admin.text"), type = "text", min = 1, max = 200, required = true })
			if text then
				act("dm", { text = text })()
			end
		end })
		if may(p, "addmoney") or may(p, "removemoney") or may(p, "setmoney") then
			table.insert(lines, { label = L("admin.money"), icon = "cash", right = XEL.money(them:getMoney("cash")), run = function()
				return their_money(p, them, act)
			end })
		end
		if may(p, "openinv") or may(p, "giveitem") or may(p, "removeitem") or may(p, "clearinventory") then
			table.insert(lines, { label = L("admin.pockets"), icon = "bag", run = function()
				return their_pockets(p, them, act)
			end })
		end
		if may(p, "setjob") or may(p, "setgang") or may(p, "setgroup") then
			table.insert(lines, { label = L("admin.work"), icon = "work", right = them.job.label, run = function()
				return their_work(p, them, act)
			end })
		end
		add("givevehicle", { label = L("admin.givevehicle"), icon = "car", run = function()
			local model = pick_vehicle(p, L("admin.givevehicle"))
			if model then
				act("givevehicle", { model = model })()
			end
		end })
		add("kill", { label = L("admin.kill"), icon = "alert", run = act("kill") })
		add("playerinfo", { label = L("admin.playerinfo"), icon = "info", run = act("playerinfo") })
		if allowed(p, "kick") and them.source ~= p.source then
			table.insert(lines, { label = L("admin.kick"), icon = "cross", run = kick_them })
		end
		return lines
	end, function()
		if not them.source then
			return nil
		end
		local found, record = pcall(player, them.source)
		local ping = found and type(record) == "table" and tonumber(record.ping)
		return `#{them.source} {them.name}, {them.job.label}{if ping then string.format(", %d ms", ping) else ""}`
	end)
end

local function people(p)
	return loop(p, L("admin.people"), function()
		local lines = { { label = L("admin.find"), icon = "person", description = L("admin.find_text"), run = function()
			local text = ask(p, L("admin.find"), { name = "text", label = L("admin.find_text"), type = "text", min = 1, max = 40, required = true })
			local them = text and XEL.findPlayer(XEL.trim(text))
			if them then
				return person(p, them)
			elseif text then
				p:notify(L("admin.not_found"), "warning")
			end
		end } }
		local at = p:position()
		local list = XEL.getPlayers()
		table.sort(list, function(a, b)
			return a.source < b.source
		end)
		for _, them in list do
			local far = at and them:position() and XEL.distance(at, them:position())
			local s = Core.sessions[them.source]
			table.insert(lines, {
				label = them.fullname,
				description = `{them.name}, {them.job.label}{if s and s.frozen then ", " .. L("admin.frozen") else ""}`,
				right = if far and far < 10000 and them.source ~= p.source then string.format("#%d, %d m", them.source, far) else `#{them.source}`,
				icon = if them.metadata.isDead then "alert" else nil,
				run = function()
					return person(p, them)
				end,
			})
		end
		return lines
	end)
end

---------------------------------------------------------------------------
-- Vehicles
---------------------------------------------------------------------------

local function vehicles(p)
	return loop(p, L("admin.vehicles"), function()
		local lines = {}
		if may(p, "car") then
			table.insert(lines, { label = L("admin.car"), icon = "car", run = function()
				local model = pick_vehicle(p, L("admin.car"))
				if model then
					run(p, "car", { model = model })
				end
			end })
		end
		if may(p, "repair") then
			table.insert(lines, { label = L("admin.repair"), icon = "toolbox", run = function()
				run(p, "repair")
			end })
		end
		if may(p, "dv") then
			table.insert(lines, { label = L("admin.dv"), icon = "trash", run = function()
				run(p, "dv")
			end })
			table.insert(lines, { label = L("admin.dv_radius"), icon = "trash", run = function()
				local radius = ask(p, L("admin.dv_radius"), { name = "n", label = L("admin.metres"), type = "number", min = 1, max = 500, default = 20, required = true })
				if radius then
					run(p, "dv", { radius = radius })
				end
			end })
		end
		for _, name in { "vehicleinfo", "impound" } do
			if may(p, name) then
				table.insert(lines, { label = L("admin." .. name), icon = if name == "impound" then "lock" else "paper", run = function()
					run(p, name)
				end })
			end
		end
		if may(p, "deletevehicle") then
			table.insert(lines, { label = L("admin.deletevehicle"), icon = "cross", run = function()
				local number = ask(p, L("admin.deletevehicle"), { name = "n", label = L("admin.vehicle_number"), type = "number", min = 1, required = true })
				if number and sure(p, L("admin.deletevehicle"), L("admin.delete_sure", { number = number })) then
					run(p, "deletevehicle", { number = number })
				end
			end })
		end
		return lines
	end)
end

---------------------------------------------------------------------------
-- Me: what staff do for themselves
---------------------------------------------------------------------------

local ME = { "wp", "revive", "heal", "coords", "ped" }

local function me(p)
	return loop(p, L("admin.me"), function()
		local lines = {}
		if may(p, "wp") then
			table.insert(lines, { label = L("admin.wp"), icon = "pin", run = function()
				run(p, "wp")
			end })
		end
		if may(p, "revive") then
			table.insert(lines, { label = L("admin.revive_me"), icon = "medkit", run = function()
				run(p, "revive", { player = p })
			end })
		end
		if may(p, "heal") then
			table.insert(lines, { label = L("admin.heal_me"), icon = "bandage", run = function()
				run(p, "heal", { player = p })
			end })
		end
		if may(p, "coords") then
			table.insert(lines, { label = L("admin.coords"), icon = "pin", run = function()
				run(p, "coords")
			end })
		end
		if may(p, "ped") then
			table.insert(lines, { label = L("admin.ped"), icon = "person", run = function()
				local model = ask(p, L("admin.ped"), { name = "model", label = L("admin.ped_model"), type = "text", min = 1, max = 40, required = true })
				if model then
					run(p, "ped", { name = model })
				end
			end })
			table.insert(lines, { label = L("admin.ped_back"), icon = "person", run = function()
				run(p, "ped")
			end })
		end
		return lines
	end)
end

---------------------------------------------------------------------------
-- Places
---------------------------------------------------------------------------

local function type_label(type_: string): string
	local t = Core.places.types[type_]
	return t and t.label or type_
end

-- Who a place or a blip is for: everyone, or one job.
local function job_options()
	local jobs = { { value = "", label = L("admin.everyone") } }
	for name, def in Core.shared.jobs do
		if name ~= "unemployed" then
			table.insert(jobs, { value = name, label = def.label })
		end
	end
	table.sort(jobs, function(a, b)
		return a.value == "" or (b.value ~= "" and a.label < b.label)
	end)
	return jobs
end

-- The settings every place may have, then those of its type.
local function place_fields(type_: string, place)
	local data = place and place.data or {}
	local jobs = job_options()
	local fields = {
		{ name = "label", label = L("admin.place_label"), type = "text", max = 60, default = place and place.ownLabel or "" },
		{ name = "job", label = L("admin.place_job"), type = "select", options = jobs, default = data.job or "" },
		{ name = "radius", label = L("admin.place_radius"), type = "text", max = 5, default = data.radius and tostring(data.radius) or "" },
		{ name = "ped", label = L("admin.place_ped"), type = "text", max = 80, default = data.ped or "" },
	}
	local own = {}
	for name, help in Core.places.types[type_] and Core.places.types[type_].fields or {} do
		if name ~= "job" and name ~= "radius" and name ~= "ped" then
			table.insert(own, { name = name, label = `{name}: {help}`, type = "text", max = 60, default = data[name] ~= nil and tostring(data[name]) or "" })
		end
	end
	table.sort(own, function(a, b)
		return a.name < b.name
	end)
	return table.move(own, 1, #own, #fields + 1, fields)
end

local function value_of(text: any)
	if type(text) ~= "string" then
		return text
	end
	text = XEL.trim(text)
	if text == "" then
		return nil
	end
	return tonumber(text) or (if text == "true" then true elseif text == "false" then false else text)
end

local function settle(p, id: number, fields, form)
	for _, field in fields do
		if field.name ~= "label" and field.name ~= "name" then
			local ok, why = Core.places.setData(id, field.name, value_of(form[field.name]))
			if not ok then
				p:notify(L("error." .. tostring(why)), "error")
			end
		end
	end
end

local function free_name(type_: string): string
	local taken = {}
	for _, place in Core.places.list(type_) do
		taken[place.name] = true
	end
	local n = 1
	while taken[tostring(n)] do
		n += 1
	end
	return tostring(n)
end

-- Which way they look: only their own game knows. Waits; 0 without an answer.
local waiting = {}
local function heading_of(p): number
	local source = p.source
	return XEL.await(function(resolve)
		local id = tostring(now()) .. "-" .. source
		waiting[source] = { id = id, resolve = resolve }
		net.emit(source, "xel:body:heading", id)
		set_timeout(2000, function()
			if waiting[source] and waiting[source].id == id then
				waiting[source] = nil
				resolve(0)
			end
		end)
	end)
end
net.on("xel:heading", function(source, id, heading)
	local w = waiting[source]
	if w and w.id == id then
		waiting[source] = nil
		w.resolve(type(heading) == "number" and heading == heading and heading % 360 or 0)
	end
end)

local function new_place(p)
	local items = {}
	for type_, t in Core.places.types do
		if type_ ~= "blip" then
			table.insert(items, { label = t.label, right = type_, value = type_ })
		end
	end
	table.sort(items, function(a, b)
		return a.label < b.label
	end)
	local type_ = pick(p, L("admin.place_new"), items)
	if not type_ then
		return
	end
	local fields = place_fields(type_, nil)
	table.insert(fields, 1, { name = "name", label = L("admin.place_name"), type = "text", min = 1, max = 40, default = free_name(type_), required = true })
	local form = p:input({ title = type_label(type_), text = L("admin.place_here"), fields = fields, confirm = L("admin.place_create") })
	local at = form and may(p, "place") and p:position()
	if not at then
		return
	end
	local place, why = Core.places.add({ type = type_, name = form.name, label = form.label, x = at.x, y = at.y, z = at.z, heading = heading_of(p) })
	if not place then
		return p:notify(L("error." .. tostring(why)), "error")
	end
	settle(p, place.id, fields, form)
	said(p, L("done.place", { id = place.id, type = type_, label = place.label }))
	p:notify(L("admin.place_made", { label = place.label }), "success")
end

local function one_place(p, id: number)
	local function find()
		for _, place in Core.places.list() do
			if place.id == id then
				return place
			end
		end
		return nil
	end
	local first = find()
	if not first then
		return
	end
	local function tell(ok, why, done: string)
		if ok then
			said(p, done)
			return p:notify(L("admin.place_saved"), "success")
		end
		p:notify(L("error." .. tostring(why)), "error")
	end
	loop(p, first.label, function()
		local lines = { { label = L("admin.place_goto"), run = function()
			local place = find()
			if place and may(p, "place") then
				Core.life.teleport(p.source, place)
			end
		end } }
		if id > 0 then
			table.insert(lines, { label = L("admin.place_edit"), run = function()
				local place = find()
				if not place then
					return "close"
				end
				local fields = place_fields(place.type, place)
				local form = p:input({ title = place.label, fields = fields })
				if form and may(p, "place") then
					local ok, why = Core.places.change(id, nil, form.label)
					settle(p, id, fields, form)
					tell(ok, why, L("done.place_changed", { id = id }))
				end
				return nil
			end })
			table.insert(lines, { label = L("admin.place_move"), run = function()
				local at = may(p, "place") and p:position()
				if at then
					local ok, why = Core.places.change(id, at, nil)
					if ok then
						ok, why = Core.places.turn(id, heading_of(p))
					end
					tell(ok, why, L("done.place_moved", { id = id }))
				end
			end })
			table.insert(lines, { label = L("admin.place_remove"), run = function()
				if p:confirm(L("admin.place_remove"), `{first.label} ({first.type} {first.name})`) and may(p, "place") then
					local ok, why = Core.places.remove(id)
					tell(ok, why, L("done.place_removed", { id = id }))
					return "close"
				end
				return nil
			end })
		end
		return lines
	end, `{type_label(first.type)}, {first.name}`)
end

function Admin.places(p)
	if not may(p, "place") then
		return
	end
	loop(p, L("admin.places"), function()
		local at = p:position()
		local lines = {}
		for _, place in Core.places.list() do
			-- Blips have their own menu.
			if place.type ~= "blip" then
				local far = at and XEL.distance(place, at) or 0
				table.insert(lines, {
					far = far,
					label = place.label,
					description = `{type_label(place.type)}, {place.name}`,
					right = far < 10000 and string.format("%d m", far) or "",
					run = function()
						one_place(p, place.id)
					end,
				})
			end
		end
		table.sort(lines, function(a, b)
			return a.far < b.far
		end)
		table.insert(lines, 1, { label = L("admin.place_new"), icon = "plus", run = function()
			new_place(p)
		end })
		return lines
	end)
end

---------------------------------------------------------------------------
-- Blips: marks on the map that staff make here. They are places of the core's
-- type "blip" (server/main.luau): only on the map, for everyone or one job.
---------------------------------------------------------------------------

-- The game's own colours: one list for the icons on a pin, one for those without.
local ON_PIN = { "white", "black", "blue", "green", "pink", "purple", "red", "teal", "yellow" }
local BARE = { "white", "grey", "blue", "green", "pink", "purple", "red", "teal", "yellow" }

local function colours_of(icon: string?)
	return if Core.places.onPin(icon) == false then BARE else ON_PIN
end

-- What an icon is called in the menu: what it shows, else its name without "blip_".
local function icon_label(b): string
	if b[4] ~= "" then
		return b[4]
	end
	local name = b[1]:gsub("^blip_", ""):gsub("_", " ")
	return name
end

-- One of the game's icons: a family, then an icon of it, with their pictures. Nil when
-- they went back out.
local function pick_icon(p): string?
	local families = {}
	for i = 1, Core.blips.families do
		families[i] = { label = L("blip.family_" .. i), value = i, n = 0 }
	end
	for _, b in Core.blips.list do
		local family = families[b[2]]
		family.n += 1
		family.blip = family.blip or b[1] -- the family shows its first one
	end
	for _, family in families do
		family.right = tostring(family.n)
	end
	while p.source do
		local family = pick(p, L("admin.blip_icon"), families)
		if not family then
			return nil
		end
		local items = {}
		for _, b in Core.blips.list do
			if b[2] == family then
				table.insert(items, { label = icon_label(b), description = b[1], blip = b[1], value = b[1] })
			end
		end
		local icon = pick(p, L("blip.family_" .. family), items)
		if icon then
			return icon
		end
	end
	return nil
end

-- A colour this icon takes.
local function pick_colour(p, icon: string): string?
	local items = {}
	for _, colour in colours_of(icon) do
		table.insert(items, { label = L("colour." .. colour), value = colour })
	end
	return pick(p, L("admin.blip_colour"), items)
end

local function blip_fields(place)
	return {
		{ name = "label", label = L("admin.blip_name"), type = "text", min = 1, max = 32, default = place and place.ownLabel or "", required = true },
		{ name = "job", label = L("admin.blip_who"), type = "select", options = job_options(), default = place and place.data.job or "" },
	}
end

-- Whom a blip is for, and its colour, in a few words.
local function blip_about(place): string
	local job = place.data.job and Core.shared.jobs[place.data.job]
	local who = place.data.job and (job and job.label or place.data.job) or L("admin.everyone")
	local colour = place.data.colour
	return colour and `{who}, {L("colour." .. colour)}` or who
end

local function new_blip(p)
	local icon = pick_icon(p)
	local colour = icon and pick_colour(p, icon)
	if not colour then
		return
	end
	local form = p:input({ title = L("admin.blip_new"), text = L("admin.blip_here"), fields = blip_fields(nil), confirm = L("admin.place_create") })
	-- A wait: still allowed, and where are they now?
	local at = form and may(p, "place") and p:position()
	if not at then
		return
	end
	local place, why = Core.places.add({
		type = "blip",
		name = free_name("blip"),
		label = form.label,
		x = at.x,
		y = at.y,
		z = at.z,
		data = { icon = icon, colour = colour, job = value_of(form.job) },
	})
	if not place then
		return p:notify(L("error." .. tostring(why)), "error")
	end
	said(p, L("done.blip", { id = place.id, label = place.label, icon = icon, colour = L("colour." .. colour) }))
	p:notify(L("admin.place_made", { label = place.label }), "success")
end

local function one_blip(p, id: number)
	local function find()
		for _, place in Core.places.list("blip") do
			if place.id == id then
				return place
			end
		end
		return nil
	end
	local function tell(ok, why, done: string)
		if ok then
			said(p, done)
			return p:notify(L("admin.place_saved"), "success")
		end
		p:notify(L("error." .. tostring(why)), "error")
	end
	local first = find()
	if not first then
		return
	end
	loop(p, first.label, function()
		local place = find()
		if not place then
			return {}
		end
		local lines = { { label = L("admin.place_goto"), run = function()
			if find() and may(p, "place") then
				Core.life.teleport(p.source, find())
			end
		end } }
		if id < 0 then
			return lines -- in config/places.luau: changed there
		end
		table.insert(lines, { label = L("admin.blip_edit"), description = blip_about(place), run = function()
			local form = p:input({ title = place.label, fields = blip_fields(place) })
			if form and find() and may(p, "place") then
				local ok, why = Core.places.change(id, nil, form.label)
				if ok then
					ok, why = Core.places.setData(id, "job", value_of(form.job))
				end
				tell(ok, why, L("done.blip_about", { id = id, label = form.label, who = if form.job ~= "" then form.job else L("admin.everyone") }))
			end
		end })
		table.insert(lines, { label = L("admin.blip_icon"), blip = place.data.icon, right = place.data.icon and "" or "-", run = function()
			local icon = pick_icon(p)
			if icon and find() and may(p, "place") then
				local ok, why = Core.places.setData(id, "icon", icon)
				-- A colour of the other kind of icon: the nearest the game has is white.
				if ok and not table.find(colours_of(icon), find().data.colour) then
					ok, why = Core.places.setData(id, "colour", "white")
				end
				tell(ok, why, L("done.blip_icon", { id = id, icon = icon }))
			end
		end })
		table.insert(lines, { label = L("admin.blip_colour"), right = place.data.colour and L("colour." .. place.data.colour) or "", run = function()
			local colour = pick_colour(p, place.data.icon)
			if colour and find() and may(p, "place") then
				local ok, why = Core.places.setData(id, "colour", colour)
				tell(ok, why, L("done.blip_colour", { id = id, colour = L("colour." .. colour) }))
			end
		end })
		table.insert(lines, { label = L("admin.place_move"), run = function()
			local at = may(p, "place") and p:position()
			if at and find() then
				local ok, why = Core.places.change(id, at, nil)
				tell(ok, why, L("done.blip_moved", { id = id }))
			end
		end })
		table.insert(lines, { label = L("admin.place_remove"), run = function()
			if p:confirm(L("admin.place_remove"), place.label) and may(p, "place") then
				local ok, why = Core.places.remove(id)
				tell(ok, why, L("done.blip_removed", { id = id }))
				return "close"
			end
			return nil
		end })
		return lines
	end, function()
		local place = find()
		return place and blip_about(place) or nil
	end)
end

function Admin.blips(p)
	if not may(p, "place") then
		return
	end
	loop(p, L("admin.blips"), function()
		local at = p:position()
		local lines = {}
		for _, place in Core.places.list("blip") do
			local far = at and XEL.distance(place, at) or 0
			table.insert(lines, {
				far = far,
				label = place.label,
				description = blip_about(place),
				right = far < 10000 and string.format("%d m", far) or "",
				blip = place.data.icon,
				run = function()
					one_blip(p, place.id)
				end,
			})
		end
		table.sort(lines, function(a, b)
			return a.far < b.far
		end)
		table.insert(lines, 1, { label = L("admin.blip_new"), icon = "plus", run = function()
			new_blip(p)
		end })
		return lines
	end)
end

---------------------------------------------------------------------------
-- Map: places, blips, and where people start
---------------------------------------------------------------------------

local MAP = { "place", "setspawn", "startspot", "startwait" }

local function map(p)
	return loop(p, L("admin.map"), function()
		local lines = {}
		if may(p, "place") then
			local blips = #Core.places.list("blip")
			table.insert(lines, { label = L("admin.places"), icon = "shop", right = tostring(#Core.places.list() - blips), run = function()
				Admin.places(p)
			end })
			table.insert(lines, { label = L("admin.blips"), icon = "pin", right = tostring(blips), run = function()
				Admin.blips(p)
			end })
		end
		if may(p, "setspawn") then
			table.insert(lines, { label = L("admin.setspawn"), description = L("admin.setspawn_about"), icon = "home", run = function()
				if sure(p, L("admin.setspawn"), L("admin.setspawn_about")) then
					run(p, "setspawn")
				end
			end })
		end
		if may(p, "startspot") then
			table.insert(lines, { label = L("admin.startspot"), description = L("admin.startspot_about"), icon = "person", run = function()
				run(p, "startspot")
			end })
		end
		if may(p, "startwait") then
			table.insert(lines, { label = L("admin.startwait"), description = L("admin.startwait_about"), icon = "people", run = function()
				run(p, "startwait")
			end })
			table.insert(lines, { label = L("admin.startwait_clear"), icon = "people", run = function()
				run(p, "startwait", { clear = "clear" })
			end })
		end
		return lines
	end)
end

---------------------------------------------------------------------------
-- World: the time, the weather and the streets, for everyone, until the server
-- restarts (server.toml decides then).
---------------------------------------------------------------------------

local WEATHERS = { "sunny", "clear", "clouds", "overcast", "fog", "drizzle", "rain", "thunder", "hurricane", "cycle", "none" }
local TIMES = { "06:00", "09:00", "12:00", "15:00", "18:00", "21:00", "00:00", "03:00" }
local clock_was = 2000 -- what a minute lasted before the clock was stopped here

local function world_ok(): boolean
	return type(world) == "table" and type(world.get) == "function"
end

-- One change of the world: what it says when it can't, and when it can the log, with `what`.
local function change(p, what: string, fn, ...)
	if not allowed(p, "world") then
		return
	end
	local called, ok, why = pcall(fn, ...)
	if not called or ok == false then
		return p:notify(L("admin.world_no", { why = tostring(if called then why else ok) }), "error")
	end
	said(p, what)
	p:notify(L("admin.world_done"), "success")
end

local function share(n: any): string
	return `{math.floor((tonumber(n) or 0) * 100 + 0.5)}%`
end

local function pick_share(p, title: string): number?
	local items = {}
	for _, n in { 0, 25, 50, 75, 100 } do
		table.insert(items, { label = `{n}%`, value = n })
	end
	local n = pick(p, title, items)
	return n and n / 100
end

local function weather_name(w): string
	if w.cycle then
		return L("weather.cycle")
	end
	local key = "weather." .. tostring(w.weather)
	local text = L(key)
	return if text == key then tostring(w.weather) else text
end

local function world_menu(p)
	return loop(p, L("admin.world"), function()
		if not allowed(p, "world") or not world_ok() then
			return {}
		end
		local w = world.get()
		local on_off = function(v)
			return L(if v then "admin.on" else "admin.off")
		end
		return {
			{ label = L("admin.time"), icon = "clock", right = string.format("%02d:%02d", w.hour or 0, w.minute or 0), run = function()
				local items = {}
				for _, t in TIMES do
					table.insert(items, { label = t, value = t })
				end
				table.insert(items, { label = L("admin.time_other"), value = "other" })
				local t = pick(p, L("admin.time"), items)
				if t == "other" then
					t = ask(p, L("admin.time"), { name = "t", label = "HH:MM", type = "text", min = 4, max = 5, required = true })
					if not t then
						return nil -- closed
					end
					local h, m = tonumber(t:match("^(%d%d?):%d%d$")), tonumber(t:match(":(%d%d)$"))
					if not h or h > 23 or m > 59 then
						return p:notify(L("admin.time_bad"), "warning")
					end
					t = string.format("%02d:%02d", h, m)
				end
				if t then
					change(p, L("done.time", { time = t }), world.set_time, t)
				end
			end },
			{ label = L("admin.clock"), icon = "clock", right = L(if (w.minute_ms or 0) > 0 then "admin.clock_running" else "admin.clock_stopped"), run = function()
				local now_ = world.get()
				if (now_.minute_ms or 0) > 0 then
					clock_was = now_.minute_ms
					change(p, L("done.clock_off"), world.set_minute_ms, 0)
				else
					change(p, L("done.clock_on"), world.set_minute_ms, clock_was)
				end
			end },
			{ label = L("admin.weather"), icon = "light", right = weather_name(w), run = function()
				local items = {}
				for _, name in WEATHERS do
					table.insert(items, { label = L("weather." .. name), value = name })
				end
				local name = pick(p, L("admin.weather"), items)
				if name then
					change(p, L("done.weather", { name = L("weather." .. name) }), world.set_weather, name)
				end
			end },
			{ label = L("admin.traffic"), icon = "car", right = share(w.traffic), run = function()
				local n = pick_share(p, L("admin.traffic"))
				if n then
					change(p, L("done.traffic", { share = share(n) }), world.set_traffic, n)
				end
			end },
			{ label = L("admin.walkers"), icon = "people", right = share(w.people), run = function()
				local n = pick_share(p, L("admin.walkers"))
				if n then
					change(p, L("done.walkers", { share = share(n) }), world.set_people, n)
				end
			end },
			{ label = L("admin.nameplates"), icon = "person", right = on_off(w.nameplates ~= false), run = function()
				local on_ = world.get().nameplates == false
				change(p, L(if on_ then "done.names_on" else "done.names_off"), world.set_nameplates, on_)
			end },
			{ label = L("admin.wanted"), icon = "star", right = on_off(w.wanted), run = function()
				local on_ = not world.get().wanted
				change(p, L(if on_ then "done.wanted_on" else "done.wanted_off"), world.set_wanted_ai, on_)
			end },
		}
	end, L("admin.world_note"))
end

---------------------------------------------------------------------------
-- Server
---------------------------------------------------------------------------

local SERVER = { "broadcast", "saveall", "xel" }

local function staff_log(p)
	return loop(p, L("admin.log"), function()
		local lines = {}
		for i = #Core.staffDone, 1, -1 do
			local d = Core.staffDone[i]
			table.insert(lines, { label = d.text, description = `{d.who}, {os.date("%d/%m %H:%M", d.at)}`, disabled = true, run = function() end })
		end
		if #lines == 0 then
			lines[1] = { label = L("admin.log_empty"), disabled = true, run = function() end }
		end
		return lines
	end)
end

local function server(p)
	return loop(p, L("admin.server"), function()
		local lines = {}
		if may(p, "broadcast") then
			table.insert(lines, { label = L("admin.broadcast"), icon = "send", run = function()
				local text = ask(p, L("admin.broadcast"), { name = "text", label = L("admin.text"), type = "text", min = 1, max = 200, required = true })
				if text then
					run(p, "broadcast", { text = text })
				end
			end })
		end
		if may(p, "saveall") then
			table.insert(lines, { label = L("admin.saveall"), icon = "check", run = function()
				run(p, "saveall")
			end })
		end
		if may(p, "xel") then
			table.insert(lines, { label = L("admin.xel"), icon = "info", run = function()
				run(p, "xel")
			end })
		end
		if allowed(p, "log") then
			table.insert(lines, { label = L("admin.log"), icon = "paper", right = tostring(#Core.staffDone), run = function()
				return staff_log(p)
			end })
		end
		return lines
	end)
end

---------------------------------------------------------------------------
-- Other tools: the staff commands of other resources that need nothing typed after
-- them (/reports, /bugs, the platform's /god). Their game runs the one chosen as if it
-- had been typed, so it asks the command's own rights again.
---------------------------------------------------------------------------

-- What each command asks for, as XEL resources announce it (xel_chat keeps the same).
local needs = {}
on("xel:command", function(name, permission, group)
	if type(name) == "string" then
		needs[name] = { permission = permission or nil, group = group or nil }
	end
end)
emit("xel:commands") -- after a restart of the core: every resource says it again

local function may_tool(p, c): boolean
	if c.restricted then
		return is_admin(p.source)
	end
	local need = needs[c.name]
	if not need or not (need.permission or need.group) then
		return false -- everyone's: not a tool of the staff
	end
	return is_admin(p.source)
		or (need.permission ~= nil and p:can(need.permission))
		or (need.group ~= nil and p:isAtLeast(need.group))
end

local function tool_list(p)
	local list = {}
	if type(commands) ~= "function" then
		return list
	end
	for _, c in commands() do
		local typed = type(c.usage) == "string" and string.find(c.usage, "<", 1, true)
		if c.resource ~= "xel_core" and type(c.name) == "string" and not typed and may_tool(p, c) then
			table.insert(list, c)
		end
	end
	table.sort(list, function(a, b)
		return a.name < b.name
	end)
	return list
end

local function tools(p)
	return loop(p, L("admin.tools"), function()
		local lines = {}
		for _, c in tool_list(p) do
			table.insert(lines, { label = "/" .. c.name, description = type(c.help) == "string" and c.help or nil, right = c.resource, run = function()
				if may_tool(p, c) then
					said(p, "/" .. c.name)
					net.emit(p.source, "xel:client:run", c.name)
					return "close" -- what it opens takes the screen
				end
				return nil
			end })
		end
		if #lines == 0 then
			lines[1] = { label = L("admin.tools_none"), disabled = true, run = function() end }
		end
		return lines
	end)
end

---------------------------------------------------------------------------

-- What a part of /admin needs: any of these commands.
local function any(p, names): boolean
	for _, name in names do
		if may(p, name) then
			return true
		end
	end
	return false
end

local PEOPLE = { "playerinfo", "tpto", "tphere", "revive", "heal", "kill", "freeze", "dm", "openinv", "giveitem", "removeitem",
	"clearinventory", "addmoney", "removemoney", "setmoney", "setjob", "setgang", "setgroup", "givevehicle" }
local VEHICLES = { "car", "repair", "dv", "vehicleinfo", "impound", "deletevehicle" }

function Admin.open(p)
	loop(p, L("admin.title"), function()
		local lines = {}
		local function part(shown: boolean, key: string, icon: string, fn, right: string?)
			if shown then
				table.insert(lines, { label = L("admin." .. key), description = L("admin." .. key .. "_about"), icon = icon, right = right, run = function()
					return fn(p)
				end })
			end
		end
		part(any(p, ME), "me", "person", me)
		part(any(p, PEOPLE) or allowed(p, "kick"), "people", "people", people, tostring(#XEL.getPlayers()))
		part(any(p, VEHICLES), "vehicles", "car", vehicles)
		part(any(p, MAP), "map", "pin", map)
		part(allowed(p, "world") and world_ok(), "world", "light", world_menu)
		part(any(p, SERVER) or allowed(p, "log"), "server", "gear", server)
		local n = #tool_list(p)
		part(n > 0, "tools", "tool", tools, tostring(n))
		return lines
	end, function()
		local group = Core.shared.groups[p.group]
		return `#{p.source} {p.fullname}, {group and group.label or p.group}`
	end)
end
