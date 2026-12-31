-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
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

-- The guns and their rounds of config/guns.luau are many: each sort is one line, which opens its own list.
local function sort_of(name: string, def): string?
	local use = Core.registry.uses[name]
	if use and use.ammo then
		return "rounds"
	end
	local w = def.weapon and Config.weaponHashes[def.weapon]
	return w and (w.ammo or w.untested) and "guns" or nil
end

local function pick_item(p, title: string?, only)
	local items, sorts = {}, { guns = {}, rounds = {} }
	for name, def in Core.shared.items do
		local count = only and only[name]
		if not only or (count and count > 0) then
			local line = { label = def.label, right = if count then `x{count}` else name, icon = name, item = name, value = name }
			table.insert(sorts[sort_of(name, def)] or items, line)
		end
	end
	local function by_label(a, b)
		return a.label < b.label
	end
	table.sort(items, by_label)
	title = title or L("admin.giveitem")
	-- A sort with a few things only stays in the list.
	local first = {}
	for _, sort in { "guns", "rounds" } do
		local list = sorts[sort]
		table.sort(list, by_label)
		if #list > 3 then
			table.insert(first, { label = L("admin." .. sort), right = tostring(#list), icon = if sort == "guns" then "pistol" else "ammo_pistol", value = ":" .. sort })
		else
			table.move(list, 1, #list, #items + 1, items)
		end
	end
	table.sort(items, by_label)
	table.move(items, 1, #items, #first + 1, first)
	while true do
		local name = pick(p, title, first)
		local sort = type(name) == "string" and name:match("^:(%a+)$")
		if not sort then
			return name
		end
		local picked = pick(p, L("admin." .. sort), sorts[sort])
		if picked then
			return picked
		end
	end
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
		add("suicide", { label = L("admin.kill"), icon = "alert", run = act("suicide") })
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

local ME = { "wp", "tpcoords", "revive", "heal", "coords", "ped" }

local function me(p)
	return loop(p, L("admin.me"), function()
		local lines = {}
		if may(p, "wp") then
			table.insert(lines, { label = L("admin.wp"), icon = "pin", run = function()
				run(p, "wp")
			end })
		end
		if may(p, "tpcoords") then
			table.insert(lines, { label = L("admin.tpcoords"), icon = "pin", run = function()
				local place = ask(p, L("admin.tpcoords"), { name = "place", label = L("admin.tpcoords_place"), type = "text", min = 3, max = 100, required = true })
				if place then
					run(p, "tpcoords", { place = place })
				end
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

-- What players do there: the type's own words, else the core's for XEL's types.
local function type_about(type_: string): string
	local t = Core.places.types[type_]
	if t and t.description then
		return t.description
	end
	local key = "place.about." .. type_
	local text = L(key)
	return text ~= key and text or ""
end

-- A setting whose help ends in a list ("what it sells: general, hardware") is a choice.
local function choices_of(help: string, current: any)
	-- Ending with a type in brackets, as in "where vehicles go: <garage>": the places of that type, by name.
	local kind = help:match(":%s*<([%w_%-]+)>$")
	if kind then
		local options, seen = { { value = "", label = "-" } }, {}
		for _, place in Core.places.list(kind) do
			if not seen[place.name] then
				seen[place.name] = true
				table.insert(options, { value = place.name, label = place.label ~= "" and place.label ~= place.name and `{place.label} ({place.name})` or place.name })
			end
		end
		if current ~= nil and current ~= "" and not seen[tostring(current)] then
			table.insert(options, { value = tostring(current), label = tostring(current) })
		end
		return options
	end
	local list = help:match(":%s*([%w_%-, ]+)$")
	if not list then
		return nil
	end
	local options, seen = { { value = "", label = "-" } }, {}
	for word in list:gmatch("[^,]+") do
		word = XEL.trim(word)
		if not word:match("^[%w_%-]+$") then
			return nil
		end
		seen[word] = true
		table.insert(options, { value = word, label = word })
	end
	if #options < 3 then
		return nil
	end
	if current ~= nil and current ~= "" and not seen[tostring(current)] then
		table.insert(options, { value = tostring(current), label = tostring(current) })
	end
	return options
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

local function job_field(data)
	return { name = "job", label = L("admin.place_job"), type = "select", options = job_options(), default = data.job or "" }
end

-- The settings of a type of its own. A new one gets the next `step` after those already there.
local function own_fields(type_: string, data, fresh: boolean)
	local own = {}
	for name, help in Core.places.types[type_] and Core.places.types[type_].fields or {} do
		if name ~= "job" and name ~= "radius" and name ~= "ped" and type(name) == "string" then
			help = tostring(help)
			local value = data[name]
			if fresh and name == "step" and value == nil then
				local most = 0
				for _, place in Core.places.list(type_) do
					most = math.max(most, tonumber(place.data.step) or 0)
				end
				value = most + 1
			end
			local options = choices_of(help, value)
			if options then
				table.insert(own, { name = name, label = `{name}: {help:match("^(.-):") or help}`, type = "select", options = options, default = value ~= nil and tostring(value) or "" })
			else
				table.insert(own, { name = name, label = `{name}: {help}`, type = "text", max = 60, default = value ~= nil and tostring(value) or "" })
			end
		end
	end
	table.sort(own, function(a, b)
		return a.name < b.name
	end)
	return own
end

local function shows(t): boolean
	return t ~= nil and not t.hidden
end

-- Who stands there: as its type says, nobody, or someone; their model, empty for one chosen at random.
-- Both go in the setting `ped`: nil, "none", "random" or a model.
local function people_fields(data)
	local ped = data.ped
	local mode = if ped == nil then "" elseif ped == "none" or ped == false then "none" else "yes"
	local options = { { value = "", label = L("admin.place_default") }, { value = "none", label = L("admin.people.none") }, { value = "yes", label = L("admin.people.yes") } }
	return {
		{ name = "people", label = L("admin.place_people"), type = "select", options = options, default = mode },
		{ name = "pedModel", label = L("admin.place_ped_model"), type = "text", max = 80, default = if mode == "yes" and ped ~= "random" then tostring(ped) else "" },
	}
end

local function set_people(p, id: number, form)
	if form.people == nil and form.pedModel == nil then
		return true
	end
	local model = type(form.pedModel) == "string" and XEL.trim(form.pedModel) or ""
	local value = nil
	if form.people == "none" then
		value = "none"
	elseif form.people == "yes" or model ~= "" then
		value = if model ~= "" then model else "random"
	end
	local ok, why = Core.places.setData(id, "ped", value)
	if not ok then
		p:notify(L("error." .. tostring(why)), "error")
	end
	return ok
end

-- The settings every place may have, then those of its type.
local function place_fields(type_: string, place)
	local data = place and place.data or {}
	local fields = {
		{ name = "label", label = L("admin.place_label"), type = "text", max = 60, default = place and place.ownLabel or "" },
		job_field(data),
		{ name = "radius", label = L("admin.place_radius"), type = "text", max = 5, default = data.radius and tostring(data.radius) or "" },
	}
	if shows(Core.places.types[type_]) then
		local people = people_fields(data)
		table.move(people, 1, #people, #fields + 1, fields)
	end
	local own = own_fields(type_, data, false)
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
		if field.name ~= "label" and field.name ~= "name" and field.name ~= "mapicon" and field.name ~= "people" and field.name ~= "pedModel" then
			local ok, why = Core.places.setData(id, field.name, value_of(form[field.name]))
			if not ok then
				p:notify(L("error." .. tostring(why)), "error")
			end
		end
	end
	set_people(p, id, form)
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

-- The places of a type that belong to one of another type by its name: "north", then "north-2", "north-3".
local function series_of(type_: string, base: string)
	local list, start = {}, base .. "-"
	for _, place in Core.places.list(type_) do
		if place.name == base or (place.name:sub(1, #start) == start and place.name:sub(#start + 1):match("^%d+$")) then
			table.insert(list, place)
		end
	end
	return list
end

-- The name of one more of them.
local function series_name(type_: string, base: string): string
	local taken = {}
	for _, place in series_of(type_, base) do
		taken[place.name] = true
	end
	local name, n = base, 1
	while taken[name] do
		n += 1
		name = `{base}-{n}`
	end
	return name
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

-- How a place shows: its icon on the map and its mark on the ground. Kept in its settings.
-- An icon an admin types: a name of the game's list (server/blips.luau), or a code, named or not, as
-- docs/xel_core/blips.md gives them. Its tidy form, or nil.
local function icon_of(text: any): string?
	if type(text) ~= "string" then
		return nil
	end
	text = XEL.trim(text)
	local code = text:match("^0[xX](%x%x%x%x%x%x%x%x)$")
	if code then
		return "0x" .. code:upper()
	end
	text = text:lower()
	if Core.blips.byName[text] then
		return text
	end
	-- A picture of the owner's own (xel_decor), before a name typed without its "blip_" in front
	for _, o in Core.places.offered("icons") do
		if o.name == text then
			return text
		end
	end
	return if Core.blips.byName["blip_" .. text] then "blip_" .. text else nil
end
local MAP_COLOURS = { "white", "black", "grey", "blue", "green", "pink", "purple", "red", "teal", "yellow" }
-- The marks on the ground. The platform lists more than were seen in the game: those come last.
local MARKER_KINDS = { { "cylinder", true }, { "chevron", true }, { "pink_cylinder", false } }
local MARKER_COLOURS = {
	{ "red", true }, { "blue", true }, { "green", true }, { "yellow", true }, { "white", true },
	{ "orange", false }, { "purple", false }, { "pink", false }, { "black", false }, { "grey", false },
}

local function untried(label: string, seen: boolean): string
	return seen and label or L("admin.place_untried", { label = label })
end

local function colour_options(list)
	local options = { { value = "", label = L("admin.place_default") } }
	for _, c in list do
		local name, seen = if type(c) == "table" then c[1] else c, if type(c) == "table" then c[2] else true
		table.insert(options, { value = name, label = untried(L("admin.colour." .. name), seen) })
	end
	return options
end

-- The fields of the ground mark, as they are.
local function marker_fields(data)
	local kinds = { { value = "", label = L("admin.place_default") }, { value = "none", label = L("admin.marker.none") } }
	for _, k in MARKER_KINDS do
		table.insert(kinds, { value = k[1], label = untried(L("admin.marker." .. k[1]), k[2]) })
	end
	local sizes = { { value = "", label = L("admin.place_default") } }
	for _, s in { "small", "normal", "large" } do
		table.insert(sizes, { value = s, label = L("admin.size." .. s) })
	end
	return {
		{ name = "marker", label = L("admin.place_marker"), type = "select", options = kinds, default = data.marker or "" },
		{ name = "markerColour", label = L("admin.place_marker_colour"), type = "select", options = colour_options(MARKER_COLOURS), default = data.markerColour or "" },
		{ name = "markerSize", label = L("admin.place_marker_size"), type = "select", options = sizes, default = data.markerSize or "" },
	}
end

-- Who sees its icon: as usual (everyone, or its job when it has one), everyone, or staff only.
local function seen_options()
	local options = { { value = "", label = L("admin.seen.usual") } }
	for _, v in { "everyone", "job", "staff" } do
		table.insert(options, { value = v, label = L("admin.seen." .. v) })
	end
	return options
end

-- The fields of the map icon, for a new place: empty for its type's, none, or a name or code typed in.
local function map_fields(type_: string)
	return {
		{ name = "seen", label = L("admin.place_seen"), type = "select", options = seen_options(), default = "" },
		{ name = "mapicon", label = L("admin.place_icon_field"), type = "text", max = 60, default = "" },
		{ name = "colour", label = L("admin.place_colour"), type = "select", options = colour_options(MAP_COLOURS), default = "" },
	}
end

-- "" or "default": as its type; "none": off the map; else a name.
local function set_icon(id: number, icon: string)
	local own = icon ~= "none" and icon ~= "" and icon ~= "default"
	Core.places.setData(id, "blip", if icon == "none" then "none" else nil)
	return Core.places.setData(id, "icon", if own then icon else nil)
end

-- What an icon or a decor of another resource is called, or its name when nobody brings it any more.
local function offered_label(kind: string, name: string): string
	for _, o in Core.places.offered(kind) do
		if o.name == name then
			return o.label
		end
	end
	return name
end

local function icon_now(place): string
	if not place then
		return ""
	elseif place.data.blip == "none" or place.data.blip == false then
		return L("admin.place_icon_off")
	end
	local icon = type(place.data.icon) == "string" and place.data.icon
	return icon and offered_label("icons", icon) or L("admin.place_default")
end

-- What stands around a place: the objects of a map file, by the name of the decor. "": nothing.
local function decor_options()
	local options = { { value = "", label = L("admin.place_decor_none") } }
	for _, o in Core.places.offered("decors") do
		table.insert(options, { value = o.name, label = o.label })
	end
	return options
end

local function decor_field()
	return { name = "decor", label = L("admin.place_decor"), type = "select", options = decor_options(), default = "" }
end

local function place_decor(p, id: number, tell)
	local items = {}
	for _, o in decor_options() do
		table.insert(items, { label = o.label, value = o.value == "" and "-" or o.value })
	end
	local choice = pick(p, L("admin.place_decor"), items)
	if choice and may(p, "place") then
		local ok, why = Core.places.setData(id, "decor", if choice == "-" then nil else choice)
		tell(ok, why, "decor")
	end
end

local function marker_now(place): string
	local kind = place and place.data.marker
	if kind == "none" or kind == false then
		return L("admin.marker.none")
	end
	return kind and L("admin.marker." .. tostring(kind)) or L("admin.place_default")
end

-- Further down, with the blips: one of the game's icons, picked by its picture.
local pick_icon

-- Its icon on the map: as its type, none, one picked by its picture, or a name or code they type;
-- then its colour.
local function place_icon(p, id: number, tell)
	local choice = pick(p, L("admin.place_mapicon"), {
		{ label = L("admin.place_default"), value = "default" },
		{ label = L("admin.place_icon_none"), value = "none" },
		{ label = L("admin.place_icon_pick"), icon = "pin", value = "pick" },
		{ label = L("admin.place_icon_type"), value = "type" },
		{ label = L("admin.place_colour"), value = "colour" },
	})
	if choice == "pick" then
		choice = pick_icon(p)
	elseif choice == "type" then
		local text = ask(p, L("admin.place_mapicon"), { name = "icon", label = L("admin.place_icon_field"), type = "text", min = 1, max = 60, required = true })
		if text == nil then
			return
		end
		choice = icon_of(text)
		if not choice then
			return p:notify(L("admin.place_icon_bad", { text = tostring(text) }), "error", 9000)
		end
	elseif choice == "colour" then
		local items = {}
		for _, o in colour_options(MAP_COLOURS) do
			table.insert(items, { label = o.label, value = o.value == "" and "-" or o.value })
		end
		local colour = pick(p, L("admin.place_colour"), items)
		if colour and may(p, "place") then
			local ok, why = Core.places.setData(id, "colour", if colour == "-" then nil else colour)
			tell(ok, why, "colour")
		end
		return
	end
	if choice ~= nil and may(p, "place") then
		local ok, why = set_icon(id, choice)
		tell(ok, why, "icon")
	end
end

-- Further down: what comes after a place of a type that has a `next`.
local then_next

-- The next `step` of a type that has steps, after those there are.
local function next_step(type_: string): number
	local most = 0
	for _, place in Core.places.list(type_) do
		most = math.max(most, tonumber(place.data.step) or 0)
	end
	return most + 1
end

-- A copy of a place where they stand and face: its type, label and every setting. Its name is the next free
-- number, as for one put down; someone standing beside it stands beside the copy the same way. Waits.
local function copy_here(p, place)
	local at = p:position()
	if not at then
		return nil
	end
	local heading = heading_of(p)
	if not p.source or not may(p, "place") then
		return nil
	end
	local data = json.decode(json.encode(place.data))
	data.pedAt = Core.places.carry(Core.places.standOf(place), place, { x = at.x, y = at.y, z = at.z, heading = heading })
	local t = Core.places.types[place.type]
	if t and t.fields and t.fields.step then
		data.step = next_step(place.type)
	end
	local made, why = Core.places.add({
		type = place.type,
		name = if t and t.series then series_name(place.type, place.name:match("^(.+)%-%d+$") or place.name) else free_name(place.type),
		label = place.ownLabel ~= "" and place.ownLabel or nil,
		x = at.x,
		y = at.y,
		z = at.z,
		heading = heading,
		data = data,
	})
	if not made then
		p:notify(L("error." .. tostring(why)), "error")
		return nil
	end
	said(p, L("done.place", { id = made.id, type = made.type, label = made.name }))
	p:notify(L("admin.place_copied", { label = made.label, name = made.name }), "success")
	return made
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
		local mine = Core.places.types[first.type]
		local after = mine and mine.next and Core.places.types[mine.next]
		local lines = { { label = L("admin.place_goto"), run = function()
			local place = find()
			if place and may(p, "place") then
				Core.life.teleport(p.source, place)
			end
		end } }
		-- The parking spots of a garage: how many it has, and more of them.
		if after and after.series then
			table.insert(lines, { label = type_label(mine.next), right = tostring(#series_of(mine.next, first.name)), description = L("admin.place_series_about"), icon = "plus", run = function()
				local place = find()
				if place and may(p, "place") then
					then_next(p, place, { job = place.data.job })
				end
			end })
		end
		-- Many of the same (fuel pumps, ATMs): walk on with the menu open, and choose again at each.
		table.insert(lines, { label = L("admin.place_copy"), description = L("admin.place_copy_about"), icon = "plus", run = function()
			local place = find()
			local made = place and may(p, "place") and copy_here(p, place)
			if made then
				then_next(p, made, { job = made.data.job })
			end
			return nil
		end })
		if id > 0 then
			-- What the map and the prompt show: the owner's own words, else the type's.
			local now_ = find()
			table.insert(lines, { label = L("admin.place_mapname", { name = now_ and now_.label or "" }), run = function()
				local place = find()
				if not place then
					return "close"
				end
				local form = p:input({ title = place.label, fields = { { name = "label", label = L("admin.place_label"), type = "text", max = 32, default = place.label } } })
				if form and may(p, "place") then
					-- The type's own name, kept as it came, stays in whatever language the server has.
					local text = type(form.label) == "string" and XEL.trim(form.label) or ""
					local ok, why = Core.places.change(id, nil, text == type_label(place.type) and "" or text)
					tell(ok, why, "renamed")
				end
				return nil
			end })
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
			if shows(Core.places.types[first.type]) then
				-- Where its person stands: on the point, or where the staff stand now, facing their way.
				local own_spot = now_ and type(now_.data.pedAt) == "table"
				table.insert(lines, { label = L("admin.place_stand"), right = L(own_spot and "admin.place_stand_own" or "admin.place_stand_point"), run = function()
					local choice = pick(p, L("admin.place_stand"), {
						{ label = L("admin.place_stand_here"), icon = "plus", value = "here" },
						{ label = L("admin.place_stand_back"), value = "point" },
					})
					local place = find()
					if not choice or not place or not may(p, "place") then
						return nil
					end
					if choice == "point" then
						local ok, why = Core.places.setData(id, "pedAt", nil)
						tell(ok, why, "person on the point")
						return nil
					end
					local at = p:position()
					if not at then
						return nil
					end
					local ok, why = Core.places.setData(id, "pedAt", { x = at.x, y = at.y, z = at.z, heading = heading_of(p) })
					-- Nobody stood there: someone does now, chosen at random.
					local t = Core.places.types[place.type]
					if ok and (place.data.ped == "none" or (place.data.ped == nil and not t.ped)) then
						ok, why = Core.places.setData(id, "ped", "random")
					end
					tell(ok, why, "person placed")
					return nil
				end })
				local seen = now_ and now_.data.seen
				table.insert(lines, { label = L("admin.place_seen"), right = L("admin.seen." .. (if seen == "everyone" or seen == "job" or seen == "staff" then seen else "usual")), run = function()
					local items = {}
					for _, o in seen_options() do
						table.insert(items, { label = o.label, value = o.value == "" and "usual" or o.value })
					end
					local choice = pick(p, L("admin.place_seen"), items)
					if choice and may(p, "place") then
						local ok, why = Core.places.setData(id, "seen", if choice == "usual" then nil else choice)
						tell(ok, why, "seen")
					end
				end })
				table.insert(lines, { label = L("admin.place_mapicon"), right = icon_now(find()), run = function()
					place_icon(p, id, tell)
				end })
				table.insert(lines, { label = L("admin.place_marker"), right = marker_now(find()), run = function()
					local place = find()
					if not place then
						return "close"
					end
					local fields = marker_fields(place.data)
					local form = p:input({ title = place.label, fields = fields })
					if form and may(p, "place") then
						settle(p, id, fields, form)
						tell(true, nil, "marker")
					end
					return nil
				end })
			end
			-- Only where somebody brings decors, or for a place that has one.
			local decor = now_ and now_.data.decor
			if not (Core.places.types[first.type] or {}).mapOnly and (decor ~= nil or #Core.places.offered("decors") > 0) then
				local right = if decor ~= nil then offered_label("decors", tostring(decor)) else L("admin.place_decor_none")
				table.insert(lines, { label = L("admin.place_decor"), description = L("admin.place_decor_about"), right = right, run = function()
					place_decor(p, id, tell)
				end })
			end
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

-- Places as lines, nearest first. `with_type`: say which type each is.
local function place_lines(p, list, with_type: boolean)
	local at = p:position()
	local lines = {}
	for _, place in list do
		local far = at and XEL.distance(place, at) or 0
		local about = { place.name }
		if with_type then
			table.insert(about, 1, type_label(place.type))
		end
		local keys = {}
		for key in place.data do
			table.insert(keys, key)
		end
		table.sort(keys)
		for _, key in keys do
			local value = place.data[key]
			table.insert(about, if type(value) == "table" then key else `{key} {tostring(value)}`)
		end
		table.insert(lines, {
			far = far,
			label = place.label,
			description = table.concat(about, ", "),
			right = far < 10000 and string.format("%d m", far) or "",
			run = function()
				one_place(p, place.id)
			end,
		})
	end
	table.sort(lines, function(a, b)
		return a.far < b.far
	end)
	return lines
end

---------------------------------------------------------------------------
-- /place alone: what a server owner knows. Each job, then each service, with
-- what it needs and what is missing. Scripts say where their types go: `group`,
-- `need`, `jobs`, `next` (see docs/xel_core/places.md).
---------------------------------------------------------------------------

-- The services, in this order. A group a script names that isn't here comes after them.
local GROUPS = { "banks", "garages", "fuel", "repair", "shops", "clothes", "hospital", "prison", "school", "fishing", "delivery", "casino", "jobcenter", "farm" }

-- The service a type shows under: "" for none (a type only for jobs).
local function group_of(t): string
	return t.group or (t.jobs and "" or "other")
end

local function group_label(group: string): string
	local key = "place.group." .. group
	local text = L(key)
	return text ~= key and text or group
end

-- Whether a job needs a type: true, false when it may have some, nil when it isn't for that job.
local function for_job(t, job: string): boolean?
	local def = Core.shared.jobs[job]
	if not t.jobs or job == "unemployed" or (t.except and table.find(t.except, job)) or (t.duty and def and def.duty == false) then
		return nil
	elseif t.jobs == true then
		return true
	elseif t.jobs == "optional" then
		return false
	end
	return if table.find(t.jobs, job) then true else nil
end

local function scope_label(scope): string
	if scope.job then
		local job = Core.shared.jobs[scope.job]
		return job and job.label or scope.job
	end
	return group_label(scope.group)
end

-- The places of a type that count for a job or a service. In a job: those set for it, and what comes
-- after one of them, by its name (where the vehicles of the police garage appear).
local function places_in(type_: string, scope, all, depth: number?)
	local t = Core.places.types[type_]
	local out = {}
	if not t then
		return out
	end
	if scope.job and not t.jobs then
		local names = {}
		for parent, pt in Core.places.types do
			if pt.next == type_ and parent ~= type_ and (depth or 0) < 5 then
				for _, place in places_in(parent, scope, all, (depth or 0) + 1) do
					names[place.name] = true
				end
			end
		end
		for _, place in all do
			if place.type == type_ and (names[place.name] or t.series and names[place.name:match("^(.+)%-%d+$") or ""]) then
				table.insert(out, place)
			end
		end
	else
		for _, place in all do
			-- In a service, a job's own garage isn't one for everyone.
			-- A job's own place open to everyone (its showroom) is that job's whatever its settings.
			local mine = if scope.job then (t.public or place.data.job == scope.job) else (t.public or not (t.jobs and place.data.job))
			if place.type == type_ and mine then
				table.insert(out, place)
			end
		end
	end
	return out
end

-- The lines of a job or a service: {type, need, list}, each followed by what comes after it.
-- What comes after is needed once there is one before it.
local function entries(scope, all)
	local mine = {}
	for type_, t in Core.places.types do
		local need
		if scope.job then
			need = for_job(t, scope.job)
		elseif group_of(t) == scope.group then
			need = t.need
		end
		-- One nobody should put down any more is there for the places a server has already.
		if need ~= nil and not (t.retired and #places_in(type_, scope, all) == 0) then
			mine[type_] = need
		end
	end
	local roots = {}
	for type_ in mine do
		local after = false
		for other in mine do
			if other ~= type_ and Core.places.types[other].next == type_ then
				after = true
			end
		end
		if not after then
			table.insert(roots, type_)
		end
	end
	table.sort(roots, function(a, b)
		if mine[a] ~= mine[b] then
			return mine[a]
		end
		return type_label(a) < type_label(b)
	end)
	local out, seen = {}, {}
	local function add(type_: string, need: boolean)
		seen[type_] = true
		local e = { type = type_, need = need, list = places_in(type_, scope, all) }
		table.insert(out, e)
		local next_ = Core.places.types[type_].next
		if next_ and Core.places.types[next_] and not seen[next_] and (scope.job or mine[next_] ~= nil) then
			-- Needed once any type that comes before it has one here (a garage, or the service vehicles).
			local need_it = false
			for parent, pt in Core.places.types do
				if pt.next == next_ and parent ~= next_ and (mine[parent] ~= nil or not scope.job) then
					need_it = need_it or #places_in(parent, scope, all) > 0
				end
			end
			add(next_, need_it and not Core.places.types[next_].optional)
		end
	end
	for _, type_ in roots do
		if not seen[type_] then
			add(type_, mine[type_])
		end
	end
	for type_, need in mine do -- in a loop of types, if a script made one
		if not seen[type_] then
			add(type_, need)
		end
	end
	return out
end

-- Every job of the server that needs a place, then every service there are types for.
local function scopes()
	local list = {}
	local jobs = {}
	for name, def in Core.shared.jobs do
		if name ~= "unemployed" then
			table.insert(jobs, { job = name, label = def.label or name })
		end
	end
	table.sort(jobs, function(a, b)
		return a.label < b.label
	end)
	for _, scope in jobs do
		local needs = false
		for _, t in Core.places.types do
			needs = needs or for_job(t, scope.job) == true
		end
		if needs then
			table.insert(list, scope)
		end
	end
	local groups = {}
	for _, t in Core.places.types do
		local g = group_of(t)
		if g ~= "" then
			groups[g] = true
		end
	end
	for _, g in GROUPS do
		if groups[g] then
			table.insert(list, { group = g })
			groups[g] = nil
		end
	end
	local rest = {}
	for g in groups do
		if g ~= "other" then
			table.insert(rest, g)
		end
	end
	table.sort(rest, function(a, b)
		return group_label(a) < group_label(b)
	end)
	for _, g in rest do
		table.insert(list, { group = g })
	end
	if groups.other then
		table.insert(list, { group = "other" })
	end
	return list
end

-- The name a new one starts with: after a place of the type before it that has none yet, its name.
local function name_for(type_: string, scope, all): string
	local taken = {}
	for _, place in Core.places.list(type_) do
		taken[place.name] = true
	end
	for parent, pt in Core.places.types do
		if pt.next == type_ and parent ~= type_ then
			for _, place in places_in(parent, scope, all) do
				if not taken[place.name] then
					return place.name
				end
			end
		end
	end
	return free_name(type_)
end

-- After a place, the one its type says comes next: they walk there with the menu open, then choose.
-- Then the one after that, and so on (each point on the way of a driving test).
function then_next(p, place, scope)
	local more, count = nil, 0 -- of a series: the place they all belong to, and how many were put down
	for _ = 1, 50 do
		local t = Core.places.types[place.type]
		local next_ = if more then more.next else t and t.next
		local nt = next_ and Core.places.types[next_]
		if not nt then
			return
		end
		local choice = p:menu({
			title = type_label(next_),
			subtitle = more and L("admin.place_series", { label = more.place.label, count = count })
				or L("admin.place_next", { label = place.label, next = type_label(next_), about = type_about(next_) }),
			items = {
				{ label = L(more and "admin.place_series_here" or "admin.place_next_here"), icon = "plus", value = "here" },
				{ label = L(more and "admin.place_series_done" or "admin.place_next_later"), icon = more and "check" or nil, value = "later" },
			},
		})
		local at = choice == "here" and may(p, "place") and p:position()
		if not at then
			return
		end
		local name = more and more.place.name or place.name
		if nt.series then
			name = series_name(next_, name)
		else
			for _, other in Core.places.list(next_) do
				if other.name == name then
					name = free_name(next_)
					break
				end
			end
		end
		local made, why = Core.places.add({ type = next_, name = name, x = at.x, y = at.y, z = at.z, heading = heading_of(p) })
		if not made then
			return p:notify(L("error." .. tostring(why)), "error")
		end
		if nt.fields and nt.fields.step then
			Core.places.setData(made.id, "step", next_step(next_) )
		end
		if scope and scope.job and nt.jobs then
			Core.places.setData(made.id, "job", scope.job)
		end
		said(p, L("done.place", { id = made.id, type = next_, label = made.name }))
		p:notify(L("admin.place_made", { label = made.label }), "success")
		if nt.series then -- they walk to the next spot, the menu still open
			more, count = more or { place = place, next = next_ }, count + 1
		else
			place = made
		end
	end
end

-- One more of a type, where they stand and face: a short form, every answer filled in already.
-- In a job, it is that job's: nothing to ask about it.
local function put_here(p, type_: string, scope)
	scope = scope or {}
	local t = Core.places.types[type_]
	local all = Core.places.list()
	local fields = {
		{ name = "label", label = L("admin.place_label"), type = "text", max = 32, default = type_label(type_) },
		{ name = "name", label = L("admin.place_name"), type = "text", min = 1, max = 40, default = name_for(type_, scope, all), required = true },
	}
	local own_job = scope.job and t and t.jobs and not t.public and scope.job
	if not scope.job then
		table.insert(fields, job_field({}))
	end
	for _, field in own_fields(type_, {}, true) do
		table.insert(fields, field)
	end
	if shows(t) then
		for _, list in { people_fields({}), map_fields(type_), marker_fields({}) } do
			table.move(list, 1, #list, #fields + 1, fields)
		end
	end
	if not (t and t.mapOnly) and #Core.places.offered("decors") > 0 then
		table.insert(fields, decor_field())
	end
	local text = scope.job and L("admin.place_here_for", { job = scope_label(scope) }) or L("admin.place_here")
	local form = p:input({ title = type_label(type_), text = text, fields = fields, confirm = L("admin.place_create") })
	local at = form and may(p, "place") and p:position()
	if not at then
		return
	end
	-- Kept as it came, the label stays the type's own, in whatever language the server has then.
	local label = form.label ~= type_label(type_) and form.label or nil
	local place, why = Core.places.add({ type = type_, name = form.name, label = label, x = at.x, y = at.y, z = at.z, heading = heading_of(p) })
	if not place then
		return p:notify(L("error." .. tostring(why)), "error")
	end
	settle(p, place.id, fields, form)
	if own_job then
		Core.places.setData(place.id, "job", own_job)
	end
	local typed = type(form.mapicon) == "string" and XEL.trim(form.mapicon) or ""
	if typed ~= "" then
		local icon = if typed:lower() == "none" then "none" else icon_of(typed)
		if icon then
			set_icon(place.id, icon)
		else
			p:notify(L("admin.place_icon_bad", { text = typed }), "error", 9000)
		end
	end
	said(p, L("done.place", { id = place.id, type = type_, label = place.label }))
	p:notify(L("admin.place_made", { label = place.label }), "success")
	then_next(p, place, scope)
end

-- A type in a job or a service: one more here, or one of those there already.
local function one_type(p, type_: string, scope)
	loop(p, type_label(type_), function()
		local lines = place_lines(p, places_in(type_, scope, Core.places.list()), false)
		table.insert(lines, 1, { label = L("admin.place_put"), description = type_about(type_), icon = "plus", run = function()
			if may(p, "place") then
				put_here(p, type_, scope)
			end
		end })
		return lines
	end, `{scope_label(scope)}: {type_about(type_)}`)
end

-- What a type is called in the menu: the core's words for it when the type's own name says too little.
local function line_label(type_: string): string
	local key = "place.line." .. type_
	local text = L(key)
	return text ~= key and text or type_label(type_)
end

-- One line of a checklist: how many there are and the nearest, or MISSING.
local function entry_line(p, e, scope, at)
	local n, right = #e.list, nil
	if n == 0 then
		right = e.need and L("admin.place_missing") or "0"
	else
		local least = math.huge
		for _, place in e.list do
			least = math.min(least, at and XEL.distance(place, at) or math.huge)
		end
		right = least < 10000 and `{n} · {string.format("%d m", least)}` or tostring(n)
	end
	return {
		label = line_label(e.type),
		description = e.need and type_about(e.type) or L("admin.place_optional", { about = type_about(e.type) }),
		right = right,
		icon = if e.need then (if n > 0 then "check" else "alert") else nil,
		run = function()
			one_type(p, e.type, scope)
		end,
	}
end

local function one_scope(p, scope)
	loop(p, scope_label(scope), function()
		local at, lines = p:position(), {}
		for _, e in entries(scope, Core.places.list()) do
			table.insert(lines, entry_line(p, e, scope, at))
		end
		return lines
	end, L(scope.job and "admin.place_job_sub" or "admin.place_group_sub"))
end

-- Every point still missing, everywhere: picking one puts it here.
local function missing_lines(p)
	local all, lines = Core.places.list(), {}
	for _, scope in scopes() do
		for _, e in entries(scope, all) do
			if e.need and #e.list == 0 then
				table.insert(lines, {
					label = `{scope_label(scope)}: {line_label(e.type)}`,
					description = type_about(e.type),
					icon = "alert",
					run = function()
						if may(p, "place") then
							put_here(p, e.type, scope)
						end
					end,
				})
			end
		end
	end
	return lines
end

-- The world's own shops, all of a kind at once (server/cityshops.luau).
local function city_kind(p, kind)
	loop(p, Core.cityShops.label(kind), function()
		local missing, put = Core.cityShops.look(kind)
		return {
			{ label = L("admin.city_put", { count = #missing }), icon = "plus", disabled = #missing == 0, run = function()
				if may(p, "place") and sure(p, Core.cityShops.label(kind), L("admin.city_put_sure", { count = #missing })) and may(p, "place") then
					local n = Core.cityShops.put(kind)
					said(p, L("done.city_put", { count = n, kind = kind.id }))
					p:notify(L("admin.city_done", { count = n }), "success")
				end
			end },
			{ label = L("admin.city_remove", { count = put }), icon = "trash", disabled = put == 0, run = function()
				if may(p, "place") and sure(p, Core.cityShops.label(kind), L("admin.city_remove_sure", { count = put })) and may(p, "place") then
					local n = Core.cityShops.remove(kind)
					said(p, L("done.city_removed", { count = n, kind = kind.id }))
					p:notify(L("admin.city_gone", { count = n }), "success")
				end
			end },
		}
	end, L("admin.city_kind_sub"))
end

local function city(p)
	loop(p, L("admin.city"), function()
		local lines = {}
		for _, kind in Core.cityShops.kinds() do
			local missing = Core.cityShops.look(kind)
			table.insert(lines, {
				label = Core.cityShops.label(kind),
				right = `{#kind.at - #missing}/{#kind.at}`,
				icon = #missing == 0 and "check" or nil,
				run = function()
					city_kind(p, kind)
				end,
			})
		end
		return lines
	end, L("admin.city_sub"))
end

function Admin.places(p)
	if not may(p, "place") then
		return
	end
	loop(p, L("admin.places"), function()
		local all, lines, missing = Core.places.list(), {}, 0
		for _, scope in scopes() do
			local need, done, count, lacks = 0, 0, 0, {}
			for _, e in entries(scope, all) do
				count += #e.list
				if e.need then
					need += 1
					if #e.list > 0 then
						done += 1
					else
						table.insert(lacks, line_label(e.type))
					end
				end
			end
			missing += need - done
			table.insert(lines, {
				label = scope_label(scope),
				description = #lacks > 0 and L("admin.place_lacks", { list = table.concat(lacks, ", ") }) or nil,
				right = need > 0 and `{done}/{need}` or tostring(count),
				icon = if need == 0 then nil elseif done == need then "check" else "alert",
				run = function()
					one_scope(p, scope)
				end,
			})
		end
		table.insert(lines, 1, {
			label = L("admin.place_whats_missing"),
			right = tostring(missing),
			icon = missing > 0 and "alert" or "check",
			run = function()
				loop(p, L("admin.place_whats_missing"), function()
					local list = missing_lines(p)
					if #list == 0 then
						return { { label = L("admin.place_none_missing"), icon = "check", run = function()
							return "close"
						end } }
					end
					return list
				end)
			end,
		})
		if #Core.cityShops.kinds() > 0 then
			table.insert(lines, { label = L("admin.city"), description = L("admin.city_about"), icon = "shop", run = function()
				city(p)
			end })
		end
		table.insert(lines, { label = L("admin.place_near"), right = tostring(#all - #Core.places.list("blip")), run = function()
			loop(p, L("admin.place_near"), function()
				local list = {}
				for _, place in Core.places.list() do
					if place.type ~= "blip" then -- blips have their own menu
						table.insert(list, place)
					end
				end
				return place_lines(p, list, true)
			end)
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
-- they went back out. For blips and for the icon of a place (place_icon).
function pick_icon(p): string?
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
	-- The pictures of the owner's own (xel_decor), before the game's.
	local own = Core.places.offered("icons")
	if #own > 0 then
		table.insert(families, 1, { label = L("admin.own_icons"), value = "own", right = tostring(#own) })
	end
	while p.source do
		local family = pick(p, L("admin.blip_icon"), families)
		if not family then
			return nil
		end
		local items = {}
		for _, o in family == "own" and own or {} do
			table.insert(items, { label = o.label, description = o.name, value = o.name })
		end
		for _, b in Core.blips.list do
			if b[2] == family then
				table.insert(items, { label = icon_label(b), description = b[1], blip = b[1], value = b[1] })
			end
		end
		local icon = pick(p, family == "own" and L("admin.own_icons") or L("blip.family_" .. family), items)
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
		table.insert(lines, { label = L("admin.blip_icon"), blip = place.data.icon, right = if Core.places.ownIcon(place.data.icon) then offered_label("icons", place.data.icon) else (place.data.icon and "" or "-"), run = function()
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
-- Zones: areas drawn by walking round them, with this menu open. Kept by server/zones.luau, used by scripts
-- (XEL.zones.named). Who may use /place may use this.
---------------------------------------------------------------------------

-- What someone is drawing: {kind, points, radius?, below, above, redo?}, kept when the menu closes by accident.
-- `points`: where they stood, two at most for a box, the centre alone for a sphere. `redo`: the zone it is for.
local drafts = {}
on("xel:playerUnloaded", function(source)
	drafts[source] = nil
end)

local ZONE_KINDS = { "poly", "box", "sphere" }
local ZONE_CORNERS = { poly = 64, box = 2, sphere = 1 }

-- What is drawn so far as a zone, or nil and why it isn't one yet.
local function zone_of(d)
	if #d.points < (if d.kind == "poly" then 3 else ZONE_CORNERS[d.kind]) then
		return nil, "zone_unfinished"
	end
	local first = d.points[1]
	if d.kind == "sphere" then
		return XEL.zones.sphere({ x = first.x, y = first.y, z = first.z, radius = d.radius })
	end
	local low, high = math.huge, -math.huge
	for _, at in d.points do
		low, high = math.min(low, at.z), math.max(high, at.z)
	end
	return XEL.zones[d.kind]({ points = d.points, from = first, to = d.points[2], bottom = low - d.below, top = high + d.above })
end

local function zone_about(zone): string
	if zone.kind == "sphere" then
		return L("admin.zone_sphere_is", { radius = string.format("%.0f", zone.radius) })
	end
	local box = zone._box
	return L("admin.zone_poly_is", {
		count = #zone.points,
		size = string.format("%.0f × %.0f", box[2] - box[1], box[4] - box[3]),
		height = string.format("%.0f", zone.top - zone.bottom),
	})
end

local function ask_height(p, below: number, above: number)
	return p:input({ title = L("admin.zone_height"), text = L("admin.zone_height_about"), fields = {
		{ name = "below", label = L("admin.zone_below"), type = "number", decimals = true, min = 0, max = 500, default = below, required = true },
		{ name = "above", label = L("admin.zone_above"), type = "number", decimals = true, min = 0, max = 500, default = above, required = true },
	} })
end

local function ask_radius(p, radius: number)
	return ask(p, L("admin.zone_radius"), { name = "radius", label = L("admin.zone_radius"), type = "number", decimals = true, min = 1, max = 1000, default = radius, required = true })
end

local function ask_zone_name(p, name: string?)
	return ask(p, L("admin.zone_name"), { name = "name", label = L("admin.zone_name_field"), type = "text", min = 1, max = 40, default = name or "", required = true })
end

local function zone_said(p, ok, why, done: string)
	if ok then
		said(p, done)
		return p:notify(L("admin.place_saved"), "success")
	end
	p:notify(L("error." .. tostring(why)), "error")
end

local function draw_zone(p, d)
	local source = p.source
	local sphere = d.kind == "sphere"
	-- Still theirs to change, after a wait?
	local function mine(): boolean
		return drafts[source] == d and may(p, "place")
	end
	loop(p, L("admin.zone_" .. d.kind), function()
		if not mine() then
			return {}
		end
		local zone, why = zone_of(d)
		Core.zones.show(source, "draft", zone and { points = zone.points, bottom = zone.bottom, top = zone.top, x = zone.x, y = zone.y, z = zone.z, radius = zone.radius } or { points = d.points })
		local lines = {}
		table.insert(lines, {
			label = L(if sphere then "admin.zone_centre" else "admin.zone_corner"), icon = "plus", right = not sphere and tostring(#d.points) or nil,
			disabled = not sphere and #d.points >= ZONE_CORNERS[d.kind],
			run = function()
				local at = mine() and p:position()
				if not at then
					return
				end
				if sphere then
					d.points = { at }
					return
				end
				local points = table.clone(d.points)
				table.insert(points, at)
				if XEL.zones.crosses(points, true) then
					return p:notify(L("error.crossing_sides"), "error")
				end
				d.points = points
			end,
		})
		if sphere then
			table.insert(lines, { label = L("admin.zone_edge"), disabled = #d.points == 0, run = function()
				local at = mine() and p:position()
				if at then
					d.radius = math.clamp(XEL.distance(at, d.points[1]), 1, 1000)
				end
			end })
			table.insert(lines, { label = L("admin.zone_radius"), right = string.format("%.0f m", d.radius), run = function()
				d.radius = ask_radius(p, d.radius) or d.radius
			end })
		else
			table.insert(lines, { label = L("admin.zone_undo"), icon = "left", disabled = #d.points == 0, run = function()
				table.remove(d.points)
			end })
			table.insert(lines, { label = L("admin.zone_height"), right = string.format("-%g / +%g m", d.below, d.above), run = function()
				local form = ask_height(p, d.below, d.above)
				if form then
					d.below, d.above = form.below, form.above
				end
			end })
		end
		table.insert(lines, {
			label = L("admin.zone_save"), icon = "check", disabled = zone == nil,
			description = if zone then zone_about(zone) else L("error." .. tostring(why)),
			run = function()
				local old = d.redo and Core.zones.get(d.redo)
				local name = d.redo == nil and ask_zone_name(p)
				if not mine() or (d.redo == nil and not name) then
					return nil
				end
				local ready, no = zone_of(d)
				local ok = ready
				if ready and d.redo then
					ok, no = Core.zones.change(d.redo, ready)
				elseif ready then
					ok, no = Core.zones.add(name, ready)
				end
				local kept = if d.redo then old else ok
				zone_said(p, ok, no, L("done.zone", { name = kept and kept.name }))
				if not ok then
					return nil
				end
				drafts[source] = nil
				return "close"
			end,
		})
		table.insert(lines, { label = L("admin.zone_give_up"), icon = "cross", run = function()
			if drafts[source] == d then
				drafts[source] = nil
			end
			return "close"
		end })
		return lines
	end, L(if sphere then "admin.zone_sphere_sub" else "admin.zone_sub"))
	-- Out of the menu: nothing stays on the ground.
	if p.source and not Core.zones.shown(source) then
		Core.zones.show(source, nil)
	end
end

local function new_zone(p, redo: number?)
	local items = {}
	for i, kind in ZONE_KINDS do
		items[i] = { label = L("admin.zone_" .. kind), description = L("admin.zone_" .. kind .. "_about"), value = kind }
	end
	local kind = pick(p, L("admin.zone_new"), items)
	if kind and may(p, "place") then
		local d = { kind = kind, points = {}, radius = 10, below = 2, above = 4, redo = redo }
		drafts[p.source] = d
		draw_zone(p, d)
	end
end

local function one_zone(p, id: number)
	local first = Core.zones.get(id)
	if not first then
		return
	end
	local function change(zone, why, done: string)
		local ok = zone
		if zone then
			ok, why = Core.zones.change(id, zone)
		end
		zone_said(p, ok, why, L(done, { name = first.name }))
	end
	loop(p, first.name, function()
		local z = Core.zones.get(id)
		if not z or not may(p, "place") then
			return {}
		end
		local zone = z.zone
		local looking = Core.zones.shown(p.source) == z
		local lines = {
			{ label = L(if looking then "admin.zone_hide" else "admin.zone_show"), description = zone_about(zone), icon = "search", run = function()
				Core.zones.show(p.source, if looking then nil else Core.zones.get(id))
			end },
			{ label = L("admin.place_goto"), run = function()
				if may(p, "place") then
					-- A corner is where someone stood: the middle may be inside a wall.
					Core.life.teleport(p.source, if zone.kind == "sphere" then Core.zones.middle(zone) else zone.points[1])
				end
			end },
			{ label = L("admin.zone_rename"), description = L("admin.zone_rename_about"), run = function()
				local name = ask_zone_name(p, z.name)
				if name and may(p, "place") then
					local old = z.name
					local ok, why = Core.zones.rename(id, name)
					zone_said(p, ok, why, L("done.zone_renamed", { old = old, name = z.name }))
				end
			end },
			{ label = L("admin.place_move"), description = L("admin.zone_move_about"), run = function()
				local at = may(p, "place") and p:position()
				if at then
					local moved, why = Core.zones.moved(zone, at)
					change(moved, why, "done.zone_changed")
				end
			end },
		}
		if zone.kind == "sphere" then
			table.insert(lines, { label = L("admin.zone_radius"), right = string.format("%.0f m", zone.radius), run = function()
				local radius = ask_radius(p, zone.radius)
				if radius and may(p, "place") then
					local new, why = XEL.zones.sphere({ x = zone.x, y = zone.y, z = zone.z, radius = radius })
					change(new, why, "done.zone_changed")
				end
			end })
		else
			local low, high = math.huge, -math.huge
			for _, at in zone.points do
				low, high = math.min(low, at.z), math.max(high, at.z)
			end
			local below, above = math.round((low - zone.bottom) * 10) / 10, math.round((zone.top - high) * 10) / 10
			table.insert(lines, { label = L("admin.zone_height"), right = string.format("-%g / +%g m", below, above), run = function()
				local form = ask_height(p, below, above)
				if form and may(p, "place") then
					local new, why = XEL.zones.poly({ points = zone.points, bottom = low - form.below, top = high + form.above })
					change(new, why, "done.zone_changed")
				end
			end })
		end
		table.insert(lines, { label = L("admin.zone_redo"), description = L("admin.zone_redo_about"), run = function()
			new_zone(p, id)
		end })
		table.insert(lines, { label = L("admin.place_remove"), run = function()
			if p:confirm(L("admin.place_remove"), z.name) and may(p, "place") then
				local ok, why = Core.zones.remove(id)
				zone_said(p, ok, why, L("done.zone_removed", { name = z.name }))
				return "close"
			end
			return nil
		end })
		return lines
	end)
end

function Admin.zones(p)
	if not may(p, "place") then
		return
	end
	loop(p, L("admin.zones"), function()
		local at, lines = p:position(), {}
		for _, z in Core.zones.list() do
			local far = at and XEL.distance(Core.zones.middle(z.zone), at) or 0
			table.insert(lines, { far = far, label = z.name, description = zone_about(z.zone), right = far < 10000 and string.format("%d m", far) or "", run = function()
				one_zone(p, z.id)
			end })
		end
		table.sort(lines, function(a, b)
			return a.far < b.far
		end)
		local looking = p.source and Core.zones.shown(p.source)
		if looking then
			table.insert(lines, 1, { label = L("admin.zone_hide_name", { name = looking.name }), icon = "search", run = function()
				Core.zones.show(p.source, nil)
			end })
		end
		table.insert(lines, 1, { label = L("admin.zone_new"), description = L("admin.zone_new_about"), icon = "plus", run = function()
			new_zone(p)
		end })
		local d = drafts[p.source]
		if d then
			table.insert(lines, 1, { label = L("admin.zone_go_on"), description = L("admin.zone_" .. d.kind), icon = "move", run = function()
				if drafts[p.source] == d then
					draw_zone(p, d)
				end
			end })
		end
		return lines
	end)
end

---------------------------------------------------------------------------
-- Map: places, blips, zones, and where people start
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
			table.insert(lines, { label = L("admin.zones"), icon = "move", right = tostring(#Core.zones.list()), run = function()
				Admin.zones(p)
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
		if c.resource ~= "xel_core" and c.resource ~= "xel_dev" and type(c.name) == "string" and not typed and may_tool(p, c) then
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

local PEOPLE = { "playerinfo", "tpto", "tphere", "revive", "heal", "suicide", "freeze", "dm", "openinv", "giveitem", "removeitem",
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
		-- The resource xel_dev, where it runs: it says who may, and what is worth a number on the line.
		local dev = call("xel_dev", "line", p.source)
		part(type(dev) == "string", "dev", "toolbox", function()
			said(p, "/dev")
			net.emit(p.source, "xel:client:run", "dev")
			return "close"
		end, dev)
		return lines
	end, function()
		local group = Core.shared.groups[p.group]
		return `#{p.source} {p.fullname}, {group and group.label or p.group}`
	end)
end
