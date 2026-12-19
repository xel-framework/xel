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
local function loop(p, title: string, lines, subtitle)
	local at = 1
	while p.source do
		local list, items = lines(), {}
		for i, line in list do
			items[i] = { label = line.label, description = line.description, right = line.right, icon = line.icon, blip = line.blip, value = i }
		end
		local choice = p:menu({ title = title, subtitle = type(subtitle) == "function" and subtitle() or subtitle, items = items, at = at })
		at = choice or 1
		local line = choice and list[choice]
		if not line then
			return
		end
		if line.run() == "close" then
			return
		end
	end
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

local function pick_item(p)
	local items = {}
	for name, def in Core.shared.items do
		table.insert(items, { label = def.label, right = name, icon = name, value = name })
	end
	table.sort(items, function(a, b)
		return a.label < b.label
	end)
	return pick(p, L("admin.giveitem"), items)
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
	local all = {
		{ "playerinfo", act("playerinfo") },
		{ "tpto", act("tpto") },
		{ "tphere", act("tphere") },
		{ "revive", act("revive") },
		{ "heal", act("heal") },
		{ "kill", act("kill") },
		{ "openinv", function()
			act("openinv")()
			return "close" -- the pockets take the screen
		end },
		{ "giveitem", function()
			local item = pick_item(p)
			local n = item and ask_amount(p, item)
			if n then
				act("giveitem", { item = item, count = n })()
			end
		end },
		{ "addmoney", function()
			local account = pick_account(p, L("admin.addmoney"))
			local n = account and ask_amount(p, L("admin.addmoney"))
			if n then
				act("addmoney", { account = account, amount = n })()
			end
		end },
		{ "removemoney", function()
			local account = pick_account(p, L("admin.removemoney"))
			local n = account and ask_amount(p, L("admin.removemoney"))
			if n then
				act("removemoney", { account = account, amount = n })()
			end
		end },
		{ "setjob", function()
			local job, grade = pick_grade(p, L("admin.setjob"), Core.shared.jobs)
			if job then
				act("setjob", { job = job, grade = grade })()
			end
		end },
		{ "setgang", function()
			local gang, grade = pick_grade(p, L("admin.setgang"), Core.shared.gangs)
			if gang then
				act("setgang", { gang = gang, grade = grade })()
			end
		end },
		{ "givevehicle", function()
			local model = ask(p, L("admin.givevehicle"), { name = "model", label = L("admin.model"), type = "text", min = 1, max = 40, required = true })
			if model then
				act("givevehicle", { model = model })()
			end
		end },
		{ "setgroup", function()
			local items = {}
			for _, g in Config.groups do
				table.insert(items, { label = g.label or g.name, right = g.name, value = g.name })
			end
			local group = pick(p, L("admin.setgroup"), items)
			if group then
				act("setgroup", { group = group })()
			end
		end },
	}
	loop(p, them.fullname, function()
		local lines = {}
		if them.source then
			for _, a in all do
				if may(p, a[1]) then
					table.insert(lines, { label = L("admin." .. a[1]), run = a[2] })
				end
			end
		end
		return lines
	end, function()
		return them.source and `#{them.source} {them.name}, {them.job.label}` or nil
	end)
end

local function people(p)
	loop(p, L("admin.people"), function()
		local lines = {}
		for _, them in XEL.getPlayers() do
			table.insert(lines, {
				label = them.fullname,
				description = them.name,
				right = `#{them.source}`,
				run = function()
					person(p, them)
				end,
			})
		end
		table.sort(lines, function(a, b)
			return a.label < b.label
		end)
		return lines
	end)
end

---------------------------------------------------------------------------
-- Vehicles
---------------------------------------------------------------------------

local function vehicles(p)
	loop(p, L("admin.vehicles"), function()
		local lines = {}
		if may(p, "car") then
			table.insert(lines, { label = L("admin.car"), run = function()
				local model = ask(p, L("admin.car"), { name = "model", label = L("admin.model"), type = "text", min = 1, max = 40, required = true })
				if model then
					run(p, "car", { model = model })
				end
			end })
		end
		if may(p, "dv") then
			table.insert(lines, { label = L("admin.dv"), run = function()
				run(p, "dv")
			end })
			table.insert(lines, { label = L("admin.dv_radius"), run = function()
				local radius = ask(p, L("admin.dv_radius"), { name = "n", label = L("admin.metres"), type = "number", min = 1, max = 500, default = 20, required = true })
				if radius then
					run(p, "dv", { radius = radius })
				end
			end })
		end
		for _, name in { "vehicleinfo", "impound" } do
			if may(p, name) then
				table.insert(lines, { label = L("admin." .. name), run = function()
					run(p, name)
				end })
			end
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
	print(`[staff] #{p.source} {p.fullname}: place {place.id}: {type_} "{place.label}"`)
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
			print(`[staff] #{p.source} {p.fullname}: place {id}: {done}`)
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
					tell(ok, why, "changed")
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
					tell(ok, why, "moved")
				end
			end })
			table.insert(lines, { label = L("admin.place_remove"), run = function()
				if p:confirm(L("admin.place_remove"), `{first.label} ({first.type} {first.name})`) and may(p, "place") then
					local ok, why = Core.places.remove(id)
					tell(ok, why, "removed")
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
	print(`[staff] #{p.source} {p.fullname}: blip {place.id}: "{place.label}" {icon} {colour}`)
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
			print(`[staff] #{p.source} {p.fullname}: blip {id}: {done}`)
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
				tell(ok, why, `"{form.label}", for {form.job ~= "" and form.job or "everyone"}`)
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
				tell(ok, why, `icon {icon}`)
			end
		end })
		table.insert(lines, { label = L("admin.blip_colour"), right = place.data.colour and L("colour." .. place.data.colour) or "", run = function()
			local colour = pick_colour(p, place.data.icon)
			if colour and find() and may(p, "place") then
				local ok, why = Core.places.setData(id, "colour", colour)
				tell(ok, why, `colour {colour}`)
			end
		end })
		table.insert(lines, { label = L("admin.place_move"), run = function()
			local at = may(p, "place") and p:position()
			if at and find() then
				local ok, why = Core.places.change(id, at, nil)
				tell(ok, why, "moved")
			end
		end })
		table.insert(lines, { label = L("admin.place_remove"), run = function()
			if p:confirm(L("admin.place_remove"), place.label) and may(p, "place") then
				local ok, why = Core.places.remove(id)
				tell(ok, why, "removed")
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

function Admin.open(p)
	loop(p, L("admin.title"), function()
		local lines = {}
		if may(p, "playerinfo") then
			table.insert(lines, { label = L("admin.people"), right = tostring(#XEL.getPlayers()), run = function()
				people(p)
			end })
		end
		if may(p, "car") or may(p, "dv") then
			table.insert(lines, { label = L("admin.vehicles"), run = function()
				vehicles(p)
			end })
		end
		if may(p, "place") then
			local blips = #Core.places.list("blip")
			table.insert(lines, { label = L("admin.places"), right = tostring(#Core.places.list() - blips), run = function()
				Admin.places(p)
			end })
			table.insert(lines, { label = L("admin.blips"), right = tostring(blips), run = function()
				Admin.blips(p)
			end })
		end
		if may(p, "broadcast") then
			table.insert(lines, { label = L("admin.broadcast"), run = function()
				local text = ask(p, L("admin.broadcast"), { name = "text", label = L("admin.text"), type = "text", min = 1, max = 200, required = true })
				if text then
					run(p, "broadcast", { text = text })
				end
			end })
		end
		for _, name in { "coords", "xel", "saveall" } do
			if may(p, name) then
				table.insert(lines, { label = L("admin." .. name), run = function()
					run(p, name)
				end })
			end
		end
		return lines
	end)
end
