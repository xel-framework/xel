-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- A mechanic on duty takes charge of the vehicle in the bay, with a yes from whoever drives it. Parts are tried on
-- the vehicle itself, a quote is shown, the client pays, the parts stay. In every other case they come off.
--
-- The game at the wheel is the only one that can read and change a car, so it is asked, and what it says is
-- checked as far as it can be. Which parts exist, what they cost, who pays and who is paid is decided here.

local record = player -- the platform's player(id): below, `player` is a character
local english = Config.text.en

local function texts()
	return Config.text[XEL.language(Config.locale)] or english
end

local function say(key: string, values): string
	return ((texts()[key] or english[key]):gsub("{(%w+)}", values or {}))
end

-- A name of one of the lists of Config.text: parts, colours, drawers, page.
local function name_of(list: string, key: string): string
	return (texts()[list] or {})[key] or english[list][key] or key
end

-- A hash as the platform writes it: lower case, no zeros in front. Nil for anything else.
local function plain(hash: any): string?
	if type(hash) ~= "string" or #hash > 10 then
		return nil
	end
	local hex = hash:lower():gsub("^0x", ""):gsub("^0+(%x)", "%1")
	return #hex <= 8 and hex:match("^%x+$") and hex ~= "0" and hex or nil
end

---------------------------------------------------------------------------
-- What there is to fit
---------------------------------------------------------------------------

-- The game numbers everything by its name.
local function joaat(text: string): string
	local h = 0
	for i = 1, #text do
		h = bit32.band(h + text:byte(i), 0xFFFFFFFF)
		h = bit32.band(h + bit32.lshift(h, 10), 0xFFFFFFFF)
		h = bit32.bxor(h, bit32.rshift(h, 6))
	end
	h = bit32.band(h + bit32.lshift(h, 3), 0xFFFFFFFF)
	h = bit32.bxor(h, bit32.rshift(h, 11))
	return string.format("%x", bit32.band(h + bit32.lshift(h, 15), 0xFFFFFFFF))
end

-- Every colour and material, once, as the page gets them: {id, hex, group}. The place in it is what an option says.
local swatches, place_of = {}, {}
for _, group in Colours do
	for _, c in group.colours do
		table.insert(swatches, { id = c[1], hex = Measured[c[1]] or c[2], group = group.id, fr = c[3] })
		place_of[c[1]] = #swatches
	end
end
local PAINTS = #swatches
for _, f in Finishes do
	table.insert(swatches, { id = f[1], hex = f[2], fr = f[3], en = f[4] })
	place_of[f[1]] = #swatches
end

local function colour_name(at: number): string
	local s = swatches[at]
	if XEL.language(Config.locale) == "fr" then
		return s.fr
	end
	return s.en or (s.id:gsub("_", " "):gsub("^%l", string.upper))
end

-- The options of a line that are the same for every car, made the first time they are needed. {h, x, c, hex, tag, n, label}:
-- the part, the one that goes with it, its swatch or colour, its style, its number in that style, its name.
local everywhere = {} -- line -> options
local lines_by_id = {}
for _, drawer in Drawers do
	for _, def in drawer.lines do
		def.key = joaat(def.slot)
		def.extraKey = def.extra and joaat(def.extra[1]) or nil
		lines_by_id[def.id] = def
	end
end

local function add_parts(options, groups)
	local counts = {}
	for _, o in options do
		counts[o.tag] = (counts[o.tag] or 0) + 1
	end
	for _, group in groups or {} do
		for h in group[2]:gmatch("%x+") do
			counts[group[1]] = (counts[group[1]] or 0) + 1
			table.insert(options, { h = h, tag = group[1], n = counts[group[1]] })
		end
	end
end

local function options_everywhere(def)
	local options = everywhere[def.id]
	if options then
		return options
	end
	options = {}
	if def.colours then
		for at = 1, PAINTS do
			local id = swatches[at].id
			table.insert(options, { h = joaat(def.name .. id), x = def.extra and joaat(def.extra[2] .. id) or nil, c = at })
		end
	elseif def.made then
		local have = {}
		for id in (Made[def.made] or ""):gmatch("[%w_]+") do
			have[id] = true
		end
		for at = PAINTS + 1, #swatches do
			if have[swatches[at].id] then
				table.insert(options, { h = joaat(def.name .. swatches[at].id), c = at })
			end
		end
	elseif def.wraps then
		for _, finish in { "gloss", "matte", "met", "chrome", "flip" } do
			for id in (Wraps[finish] or ""):gmatch("[%w_]+") do
				if place_of[id] then
					table.insert(options, { h = joaat(`{def.name}{finish}_{id}`), c = place_of[id], tag = finish })
				end
			end
		end
	elseif def.choices then
		for i, choice in def.choices do
			table.insert(options, { h = joaat(def.name .. choice[1]), hex = choice[2], n = i, label = not def.numbered and not choice[2] and name_of("choices", choice[1]) or nil })
		end
	else
		add_parts(options, Common[def.parts])
	end
	everywhere[def.id] = options
	return options
end

-- kit -> part -> {citizen id -> true}: whose game said that a vehicle of that kit didn't take it. One player's word isn't
-- enough to take a part off everybody's sheet.
local refused = {}
local not_for = {} -- kit -> part -> true, from measured.luau
for kit, list in Refused do
	not_for[kit] = {}
	for h in list:gmatch("%x+") do
		not_for[kit][h] = true
	end
end
local function hopeless(kit: string, h: string): boolean
	local who = refused[kit] and refused[kit][h]
	return not_for[kit] ~= nil and not_for[kit][h] == true or who ~= nil and next(who, next(who)) ~= nil
end

-- {kit, parts = {slot -> part}} of looks as the platform gives them; nil for rubbish.
local function read_looks(looks: any)
	local kit = type(looks) == "table" and plain(looks.kit)
	if not kit or type(looks.parts) ~= "table" or #looks.parts == 0 or #looks.parts > 256 then
		return nil
	end
	local parts = {}
	for _, pair in looks.parts do
		local slot = type(pair) == "table" and plain(pair[1])
		local item = slot and plain(pair[2])
		if not slot or not item then
			return nil
		end
		parts[slot] = parts[slot] or item
	end
	return { kit = kit, parts = parts }
end

---------------------------------------------------------------------------
-- Who and where
---------------------------------------------------------------------------

local jobs = {} -- citizen id of the mechanic -> job
local clients = {} -- citizen id of the client -> true while they are asked, then the job
local cars = {} -- shared number of the vehicle -> the same
local pages = {} -- player number -> true: their game has our page
local papers = {} -- shared number of an owned vehicle -> {label, plate}

local function here(player): boolean
	return player.source ~= nil and XEL.getPlayer(player.source) == player and not player.metadata.isDead
end

local function at_work(player, place): boolean
	local job = player.job
	return here(player)
		and not player.metadata.cuffed
		and job.type == Config.jobs
		and job.onDuty == true
		and (place.data.company == nil or place.data.company == job.name)
		and player:isNear(place, Config.distance)
		and record(player.source).zone == 0 -- places are in the common world
end

local function in_bay(pos, place): boolean
	return pos ~= nil and XEL.distance(pos, place) <= math.max(Config.bay, (tonumber(place.data.radius) or 0) + 3)
end

-- Who sits at the wheel of a shared vehicle, as the platform sees it, and whether anyone is inside.
local function wheel(object: number): (any, boolean)
	local inside = false
	for _, p in players() do
		if type(p.car) == "table" and p.car.object == object then
			inside = true
			if p.car.driver == true then
				return p, true
			end
		end
	end
	return nil, inside
end

-- The number of the player whose game does the work: the client or the mechanic, at the wheel. Else nil and why.
local function hands(job): (number?, string?)
	local p = wheel(job.object)
	if not p then
		return nil, "needDriver"
	elseif p.id ~= job.client.source and p.id ~= job.m.source then
		return nil, "other"
	end
	return p.id
end

---------------------------------------------------------------------------
-- The game at the wheel
---------------------------------------------------------------------------

local SAID = { ok = true, old = true, noCar = true, moving = true, cant = true }
local asked = {} -- id -> {source, resolve}
local last_id = 0

-- Waits, 6 seconds at most. "ok" and what they sent, or why not: a key of Config.text.
local function their_game(source: number, order): (string, any)
	return XEL.await(function(resolve)
		last_id += 1
		local id = last_id
		asked[id] = { source = source, resolve = resolve }
		net.emit(source, "xel_mechanic:car", id, order)
		set_timeout(6000, function()
			if asked[id] then
				asked[id] = nil
				resolve("cant")
			end
		end)
	end)
end

net.on("xel_mechanic:done", function(source, id, said, data)
	local a = type(id) == "number" and asked[id]
	if a and a.source == source then
		asked[id] = nil
		a.resolve(type(said) == "string" and SAID[said] and said or "cant", data)
	end
end)

-- The repair is xel_repair's work. Waits. Whether it was done.
local repairs = {} -- id -> resolve
local function repair(source: number): boolean
	local id = call("xel_repair", "repair", source)
	if type(id) ~= "number" then
		return false
	end
	return (XEL.await(function(resolve)
		repairs[id] = resolve
		set_timeout(9000, function()
			if repairs[id] == resolve then
				repairs[id] = nil
				resolve("cant")
			end
		end)
	end)) == "ok"
end
on("xel_repair:answer", function(id, said)
	local resolve = repairs[id]
	if resolve then
		repairs[id] = nil
		resolve(said)
	end
end)

---------------------------------------------------------------------------
-- The job sheet
---------------------------------------------------------------------------

local function word(key: string): string
	return name_of("page", key)
end

-- "blue_50", "black_05": a colour, and how much light goes through.
local function hue(id: string): string
	local name, much = id:match("^(.-)_(%d+)$")
	return name and `{name_of("hues", name)} {tonumber(much)} %` or name_of("hues", id)
end

local function option_name(line, at: number): string
	local o = line.options[at]
	if o.first then
		return word(o.h == nil and line.def.parts and "none" or "own")
	elseif o.c then
		return o.tag and `{colour_name(o.c)}, {name_of("styles", o.tag):lower()}` or colour_name(o.c)
	elseif o.hex then
		return hue(line.def.choices[o.n][1])
	elseif o.tag then
		return `{name_of("styles", o.tag)} {o.n}`
	end
	return o.label or (word("option"):gsub("{n}", tostring(o.n)))
end

-- What is chosen and differs from what the vehicle came with, and the sum.
local function bill(job): (any, number)
	local lines, sum = {}, 0
	if job.repair then
		table.insert(lines, { label = say("repair"), price = job.repairPrice })
		sum += job.repairPrice
	end
	for i, line in job.lines do
		if job.at[i] ~= line.own then
			table.insert(lines, { line = i, label = say("line", { part = line.full, what = option_name(line, job.at[i]) }), price = line.def.price })
			sum += line.def.price
		end
	end
	return lines, sum
end

local function send(job, message)
	if job.m.source and not job.over then
		net.emit(job.m.source, "xel_mechanic:page", message)
	end
end

local function wheel_text(job): string
	local p, inside = wheel(job.object)
	if not p then
		return inside and say("needDriver", { name = job.client.fullname }) or word("wheelNone")
	elseif p.id == job.m.source then
		return word("wheelYou")
	elseif p.id == job.client.source then
		return (word("wheel"):gsub("{(name)}", { name = job.client.fullname }))
	end
	return say("other", { name = job.client.fullname })
end

local function state(job)
	local lines, sum = bill(job)
	local shown = {}
	for i, line in lines do
		shown[i] = { line = line.line, label = line.label, price = XEL.money(line.price) }
	end
	job.wheelText = wheel_text(job)
	local p = wheel(job.object)
	return {
		at = job.at,
		repair = job.repair,
		bill = shown,
		labour = job.labour,
		labourText = XEL.money(job.labour),
		total = XEL.money(#lines > 0 and sum + job.labour or 0),
		ready = #lines > 0,
		fitting = job.fitting == true,
		waiting = job.quote ~= nil,
		wheel = job.wheelText,
		driver = p and p.id or nil,
		told = job.told,
	}
end

local function update(job)
	send(job, { state = state(job) })
end

-- What the page needs of a line, small enough for one message: "3-250" for swatches that follow each other.
local function public_line(line)
	local def, options = line.def, line.options
	local out = {
		drawer = line.drawer,
		label = line.label,
		price = XEL.money(def.price),
		own = line.own,
		count = #options,
		named = def.made ~= nil or nil, -- these look alike: their names are shown
		under = def.under,
		id = def.id,
		view = def.view,
		first = options[1].first and option_name(line, 1) or nil,
	}
	local start = options[1].first and 2 or 1
	local o = options[start]
	if o.c then
		local runs, from, last = {}, nil, nil
		for i = start, #options do
			local c = options[i].c
			if last and c == last + 1 then
				last = c
			else
				if from then
					table.insert(runs, `{from}-{last}`)
				end
				from, last = c, c
			end
		end
		table.insert(runs, `{from}-{last}`)
		out.swatches = table.concat(runs, " ")
	elseif def.choices then
		out.steps = def.numbered
		out.names, out.hex = {}, o.hex and {} or nil
		for i = start, #options do
			table.insert(out.names, option_name(line, i))
			if o.hex then
				table.insert(out.hex, options[i].hex)
			end
		end
	end
	if o.tag then
		out.tags = {}
		local before
		for i = start, #options do
			local tag = options[i].tag
			if tag ~= before then
				table.insert(out.tags, { label = name_of("styles", tag), count = 0 })
				before = tag
			end
			out.tags[#out.tags].count += 1
		end
	end
	return out
end

local function show(job)
	local words = table.clone(english.page)
	for key, text in texts().page or {} do
		words[key] = text
	end
	words.waiting = words.waiting:gsub("{(name)}", { name = job.client.fullname })
	local drawers, lines = { { id = "repair", icon = "repair", label = name_of("drawers", "repair") } }, {}
	for _, d in Drawers do
		table.insert(drawers, { id = d.id, icon = d.icon, view = d.view, label = name_of("drawers", d.id) })
	end
	for i, line in job.lines do
		lines[i] = public_line(line)
	end
	local names, hexes, groups = {}, {}, {}
	for i, s in swatches do
		names[i], hexes[i] = colour_name(i), s.hex:sub(2)
		if s.group and (#groups == 0 or groups[#groups].id ~= s.group) then
			table.insert(groups, { id = s.group, label = name_of("groups", s.group), from = i })
		end
	end
	send(job, {
		sheet = {
			id = job.id,
			words = words,
			theme = XEL.shared.config.theme,
			vehicle = job.label,
			papers = job.papers,
			client = if job.client == job.m then words.self else (words.client:gsub("{(name)}", { name = job.client.fullname })),
			body = job.body and math.floor(job.body * 100 + 0.5) or nil,
			windows = job.windows,
			doors = job.doors,
			repairPrice = job.repairPrice > 0 and XEL.money(job.repairPrice) or nil,
			readable = job.kit ~= nil,
			spot = job.spot,
			drawers = drawers,
			lines = lines,
			swatches = { names = table.concat(names, "|"), hexes = table.concat(hexes, "|"), groups = groups, paints = PAINTS },
			labour = Config.labour,
		},
		state = state(job),
	})
end

-- On the bill, a line stands alone: "Main paint, finish".
local function full_name(def, drawer: string): string
	local id = def.under or def.id
	local name = (texts().full or english.full)[id] or name_of("parts", id)
	if def.under then
		return `{name}, {name_of("parts", def.id):lower()}`
	end
	return drawer == "materials" and `{name}, {name_of("drawers", drawer):lower()}` or name
end

-- The lines of the sheet for this vehicle: `worn`: slot -> part. Colours, materials and finishes need a place that is there already;
-- a part can go where there is none.
local function lines_of(kit: string, worn)
	local lines = {}
	for _, drawer in Drawers do
		for _, def in drawer.lines do
			local mine = worn[def.key]
			if mine or not (def.colours or def.made or def.under) then
				local all = options_everywhere(def)
				local own = def.parts and Models[kit] and Models[kit][def.parts]
				if own then
					-- Its own parts first.
					local list = {}
					add_parts(list, own)
					if #all > 0 then
						local more = {}
						for _, o in list do
							more[o.tag] = (more[o.tag] or 0) + 1
						end
						for _, o in all do
							o = table.clone(o)
							o.n += more[o.tag] or 0
							table.insert(list, o)
						end
					end
					all = list
				end
				local options, at = {}, nil
				for _, o in all do
					if o.h == mine or not hopeless(kit, o.h) then
						table.insert(options, o)
						at = o.h == mine and #options or at
					end
				end
				if #options > 0 and not at then
					table.insert(options, 1, { first = true, h = mine })
					at = 1
				end
				if #options > 1 then
					local label = name_of("parts", def.id)
					table.insert(lines, {
						def = def,
						drawer = drawer.id,
						label = label,
						full = full_name(def, drawer.id),
						options = options,
						own = at,
						tried = {}, -- part -> true
					})
				end
			end
		end
	end
	return lines
end

---------------------------------------------------------------------------
-- On the vehicle, and off it again
---------------------------------------------------------------------------

-- What the vehicle should wear now, of everything that was touched: the parts to put on, {slot, part}, those to take off, and
-- those that have to be on it for what was chosen to be sold.
local function wanted(job)
	local put, off, must = {}, table.clone(job.off), {}
	local taken = {} -- spots that have what they should
	for i, line in job.lines do
		if job.at[i] ~= line.own then
			local o = line.options[job.at[i]]
			local slot = line.real or line.def.key
			taken[slot] = true
			table.insert(put, { slot, o.h })
			table.insert(must, o.h)
			if o.x then
				table.insert(put, { line.def.extraKey, o.x })
			end
		end
	end
	local back = {}
	for i in job.touched do
		local line = job.lines[i]
		local slot = line.real or line.def.key
		-- Two lines can be about the same spot, as a wrap and a design: the one that was chosen counts.
		if not taken[slot] then
			if not job.worn[slot] then
				for h in line.tried do
					table.insert(off, h)
				end
			elseif not back[slot] then
				back[slot] = true
				table.insert(put, { slot, job.worn[slot] })
				local x = line.def.extraKey
				if x and job.worn[x] then
					table.insert(put, { x, job.worn[x] })
				end
			end
		end
	end
	return { what = "fit", kit = job.kit, put = put, off = off }, must
end

-- What their game found on the vehicle: the spot each part really has, and what is missing of `must`.
local function heard(job, must, worn): any
	local slots, missing = {}, {}
	for _, pair in type(worn) == "table" and worn or {} do
		local slot, h = type(pair) == "table" and plain(pair[1]), type(pair) == "table" and plain(pair[2])
		if slot and h then
			slots[h] = slot
		end
	end
	for i in job.touched do
		local line = job.lines[i]
		local h = line.options[job.at[i]].h
		if h and slots[h] and job.at[i] ~= line.own then
			line.real = slots[h]
		end
	end
	for _, h in must do
		if not slots[h] then
			missing[h] = true
		end
	end
	return missing
end

-- What didn't take is off the bill, and its line is back at the vehicle's own.
local function take_back(job, missing)
	for i in job.touched do
		local line = job.lines[i]
		local h = line.options[job.at[i]].h
		if h and missing[h] and job.at[i] ~= line.own then
			refused[job.kit] = refused[job.kit] or {}
			refused[job.kit][h] = refused[job.kit][h] or {}
			refused[job.kit][h][job.client.citizenid] = true
			job.at[i] = line.own
			job.told, job.again = say("refusedPart"), true
		end
	end
end

-- What is chosen goes on the vehicle; only the last choice, if several came meanwhile.
local function put_on(job)
	if job.fitting then
		job.again = true
		return
	end
	job.fitting = true
	update(job)
	XEL.thread(function()
		repeat
			job.again = false
			local order, must = wanted(job)
			local source, no = hands(job)
			if source then
				local said, worn = their_game(source, order)
				if job.over then
					return
				elseif said == "ok" then
					take_back(job, heard(job, must, worn))
				else
					job.told = say(said)
				end
			elseif select(2, wheel(job.object)) or #order.put == 0 then
				job.told = say(no, { name = job.client.fullname })
			elseif not set_car_looks(job.object, { kit = job.kit, parts = order.put }) then
				-- With nobody inside, the platform shows it to everyone by itself.
				job.told = say("cant")
			end
		until not job.again
		job.fitting = false
		update(job)
	end)
end

-- While parts are tried, the core keeps the looks the vehicle had.
local function hold(object: number, on_: boolean): boolean
	return call("xel_core", "holdLooks", object, on_) == true
end

-- Vehicles that get their own parts back: object -> {order, clean}. Asked again until the server has seen it done for a
-- while: the game at the wheel may have been about to tell it what it wore a moment ago. Only then the core looks at them again.
local restoring = {}

local function put_back(object: number, order)
	local p = wheel(object)
	if p then
		net.emit(p.id, "xel_mechanic:back", order)
	end
	if #order.put > 0 then
		set_car_looks(object, { kit = order.kit, parts = order.put })
	end
end

local function restored(object: number, order): boolean
	local looks = read_looks(car_looks(object))
	if not looks then
		return true
	end
	for _, pair in order.put do
		if looks.parts[pair[1]] ~= pair[2] then
			return false
		end
	end
	for _, item in looks.parts do
		if table.find(order.off, item) then
			return false
		end
	end
	return true
end

set_interval(3000, function()
	for object, r in table.clone(restoring) do
		if not car_model(object) then
			restoring[object] = nil
		elseif restored(object, r.order) then
			r.clean += 1
			if r.clean >= 4 then
				restoring[object] = nil
				hold(object, false)
			end
		else
			r.clean = 0
			put_back(object, r.order)
		end
	end
end)

local function undo(job)
	if next(job.touched) == nil and #job.off == 0 then
		hold(job.object, false)
		return
	end
	for i, line in job.lines do
		job.at[i] = line.own
	end
	local order = wanted(job)
	restoring[job.object] = { order = order, clean = 0 }
	put_back(job.object, order)
end

-- The bonnet, while the engine is on the screen. Only the game that runs the vehicle can open it: that of whoever is at the
-- wheel, or else of the mechanic, if they were the last there. It shuts it again, unless it was open before.
local function bonnet(job, on_: boolean)
	if on_ and not job.hood then
		local p = wheel(job.object)
		job.hood = p and p.id or job.m.source
		if job.hood then
			net.emit(job.hood, "xel_mechanic:hood", job.object, true)
		end
	elseif not on_ and job.hood then
		net.emit(job.hood, "xel_mechanic:hood", job.object, false)
		job.hood = nil
	end
end

local function let_go(job)
	bonnet(job, false)
	job.over = true
	jobs[job.m.citizenid] = nil
	clients[job.client.citizenid] = nil
	cars[job.object] = nil
	if job.m.source then
		net.emit(job.m.source, "xel_mechanic:page", false)
	end
end

-- Over without anybody paying. The keys are what each of them is told, if anything.
local function finish(job, for_mechanic: string?, for_client: string?)
	if job.over then
		return
	elseif job.paying then
		job.leaving = { m = for_mechanic, client = for_client } -- never between the money and the parts
		return
	end
	let_go(job)
	undo(job)
	if for_mechanic and job.m.source then
		job.m:notify(say(for_mechanic, { name = job.client.fullname }), "warning")
	end
	if for_client and job.client ~= job.m and job.client.source then
		job.client:notify(say(for_client), "warning")
	end
end

set_interval(1000, function()
	for _, job in table.clone(jobs) do
		local p = wheel(job.object)
		if not at_work(job.m, job.place) then
			finish(job, "overSelf", "overMechanic")
		elseif not here(job.client) or not job.client:isNear(job.place, Config.distance) then
			finish(job, "overClient", "overClientSelf")
		elseif not car_model(job.object) or (p and not in_bay(p.pos, job.place)) then
			finish(job, "overCar", "overCarClient")
		elseif not job.working and job.wheelText ~= wheel_text(job) then
			update(job)
		end
	end
end)

---------------------------------------------------------------------------
-- The quote, the work, the money
---------------------------------------------------------------------------

-- Given back or paid out: what can't be is a line in the console, for the owner to settle.
local function give(player, amount: number, account: string, reason: string): boolean
	if amount <= 0 then
		return false
	end
	local ok, problem = player:addMoney(account, amount, reason)
	if not ok then
		print(`owed: {amount} ({account}) to {player.fullname} {player.citizenid}, {reason}: {problem}`)
	end
	return ok == true
end

-- Never more than the client paid: the supplier's part is gone, the company and the mechanic share the rest.
local function share_out(job, parts: number, labour: number)
	local rule = Config.money
	local rest = parts - math.floor(parts * math.clamp(rule.supplier, 0, 100) / 100) + labour
	local def = XEL.shared.jobs[job.company]
	local company = if def and def.society then math.floor(rest * math.clamp(rule.company, 0, 100) / 100) else 0
	if company > 0 then
		local ok, problem = XEL.society.add(job.company, company, say("companyReason", { name = job.m.fullname }))
		if not ok then
			print(`owed: {company} to the company {job.company}, work by {job.m.fullname}: {problem}`)
		end
	end
	local wage = rest - company
	if give(job.m, wage, rule.account, say("reason")) then
		job.m:notify(say("earned", { amount = XEL.money(wage) }), "success")
	end
end

-- The quote is dropped, the job goes on.
local function resume(job)
	job.quote, job.working = nil, nil
	local leaving = job.leaving
	if leaving then
		return finish(job, leaving.m, leaving.client)
	end
	show(job)
end

-- Waits. The client has agreed to `q`: nothing of it can change any more.
local function work(job, q, account: string)
	local m, client = job.m, job.client
	local function both(text: string)
		m:notify(text, "warning")
		if client ~= m then
			client:notify(text, "warning")
		end
	end
	job.working = true
	if client ~= m then
		net.emit(m.source, "xel_mechanic:page", false)
		m:notify(say("agreed", { name = client.fullname }), "info")
	end
	local done = m:progress({
		label = say("working"),
		ms = Config.ms,
		stop = function()
			return job.over == true
		end,
	})
	if job.over then
		return
	elseif not done then
		both(say("stopped"))
		return resume(job)
	end
	-- On the vehicle for sure, before anybody pays.
	local source, no = hands(job)
	if source and #q.must > 0 then
		local said, worn = their_game(source, q.order)
		if said ~= "ok" then
			no = said
		elseif next(heard(job, q.must, worn)) then
			no = "refusedPart"
		else
			source, no = hands(job)
		end
	end
	if job.over then
		return
	elseif no then
		both(say("failed") .. " " .. say(no, { name = client.fullname }))
		return resume(job)
	end
	job.paying = true
	local ok, reason = client:removeMoney(account, q.total, say("reason"))
	job.paying = nil
	if not ok then
		if reason == "timeout" then
			print(`no answer: {q.total} ({account}) of {client.fullname} {client.citizenid} for work by {m.fullname} may have been taken`)
		end
		client:notify(say(reason == "timeout" and "unsure" or "noMoney"), "error")
		if client ~= m then
			m:notify(say("cantPay", { name = client.fullname }), "warning")
		end
		return resume(job)
	end
	-- Paid. Whatever happens from here on, the parts are theirs.
	let_go(job)
	local order = wanted(job) -- with the spots their game named
	if #order.put > 0 then
		set_car_looks(job.object, { kit = job.kit, parts = order.put })
	end
	hold(job.object, false)
	local parts, total = q.sum, q.total
	if q.repair > 0 and not repair(source) then
		parts, total = parts - q.repair, total - q.repair
		if give(client, q.repair, account, say("backReason")) then
			client:notify(say("repairBack", { price = XEL.money(q.repair) }), "warning")
		end
	end
	client:notify(say("paid", { price = XEL.money(total) }), "success")
	if client ~= m then
		m:notify(say("done", { price = XEL.money(total) }), "success")
	end
	share_out(job, parts, q.labour)
end

-- Waits. Shows the client what it comes to, and does the work if they agree.
local function quote(job)
	local lines, sum = bill(job)
	local source, no = hands(job)
	local client = job.client
	job.told = if #lines == 0 then say("nothing") elseif job.fitting then say("again") elseif not source then say(no, { name = client.fullname }) else nil
	if job.told then
		return update(job)
	end
	local order, must = wanted(job)
	local q = { total = sum + job.labour, sum = sum, labour = job.labour, repair = job.repair and job.repairPrice or 0, order = order, must = must }
	job.quote = q
	local items = {}
	if q.labour > 0 then
		table.insert(lines, { label = say("labour"), price = q.labour })
	end
	for i, line in lines do
		items[i] = { label = line.label, right = XEL.money(line.price), disabled = true }
	end
	for _, account in Config.accounts do
		table.insert(items, { label = say(account), description = XEL.money(client:getMoney(account)), right = XEL.money(q.total), disabled = client:getMoney(account) < q.total, value = account })
	end
	if client == job.m then
		net.emit(client.source, "xel_mechanic:page", false) -- both are on the same screen
	else
		update(job)
	end
	local account = client:menu({
		title = say("quoteTitle", { name = job.m.fullname, price = XEL.money(q.total) }),
		subtitle = say("quoteHelp"),
		items = items,
		at = #lines + 1,
		timeout = Config.wait,
		back = false, -- the menus they had before have nothing to do with it
		hold = true, -- or they drive off with the mechanic's parts on
	})
	if job.over or job.quote ~= q then
		if account and client.source then
			client:notify(say("gone"), "warning")
		end
	elseif not account then
		job.told = say("no", { name = client.fullname })
		resume(job)
	else
		work(job, q, account)
	end
end

---------------------------------------------------------------------------
-- Taking charge
---------------------------------------------------------------------------

local offering = {} -- citizen id of a mechanic -> true while they choose or wait for a yes
local serial = 0

-- Waits. The vehicles in the bay with someone at the wheel: the one they mean, or nil.
local function choose(m, place)
	local bays = {}
	for _, p in players() do
		local client = type(p.car) == "table" and p.car.driver == true and p.zone == 0 and in_bay(p.pos, place) and XEL.getPlayer(p.id)
		if client and here(client) then
			local paper = papers[p.car.object]
			table.insert(bays, { label = client.fullname, right = paper and paper.label or nil, value = { client = client, object = p.car.object } })
		end
	end
	if #bays == 0 then
		m:notify(say("empty"), "info")
		return nil
	end
	return if #bays == 1 then bays[1].value else (m:menu({ title = say("which"), items = bays, game = true }))
end

local function open(m, client, place, object: number)
	local said, data = "noCar", nil
	if client.source then
		said, data = their_game(client.source, { what = "read" })
	end
	if not here(client) or not at_work(m, place) then
		return
	elseif said ~= "ok" or type(data) ~= "table" then
		return m:notify(say(said == "ok" and "cant" or said), "warning")
	end
	local p = wheel(object)
	if not p or p.id ~= client.source or not in_bay(p.pos, place) then
		return m:notify(say("empty"), "warning")
	end
	-- What the server has of it counts more than what their game says now.
	local looks, kept = read_looks(data.looks), read_looks(car_looks(object))
	if looks and kept and kept.kit == looks.kit then
		for slot in looks.parts do
			looks.parts[slot] = kept.parts[slot] or looks.parts[slot]
		end
	end
	-- Parts of another job that are still to come off aren't its own.
	local off, before = {}, restoring[object]
	if looks and before and before.order.kit == looks.kit then
		off = before.order.off
		for _, pair in before.order.put do
			looks.parts[pair[1]] = pair[2]
		end
		for slot, item in looks.parts do
			if table.find(off, item) then
				looks.parts[slot] = nil
			end
		end
	end
	restoring[object] = nil
	-- Where it stands and which way, for the mechanic's camera: what their game says, if it is where the server sees them.
	local spot = { x = p.pos.x, y = p.pos.y, z = p.pos.z, heading = tonumber(data.heading) or 0 }
	local rule = Config.repair
	local body = tonumber(data.body)
	body = body and body == body and math.clamp(body, 0, 1) or nil
	local broken = XEL.int(data.broken, 0, 0xFFFF) or 0
	broken = call("xel_repair", "broken", object, broken) or broken -- without the windows this model doesn't have
	local windows, doors = 0, 0 -- a bit for each: windows first, doors from the ninth
	for i = 0, 7 do
		windows += bit32.extract(broken, i)
		doors += bit32.extract(broken, i + 8)
	end
	local _, missing = call("xel_repair", "repair", 0) -- only to see whether it runs: nobody is player 0
	local damaged = body ~= nil and missing == nil and (body < 0.999 or broken > 0)
	local paper, held = papers[object], hold(object, true)
	serial += 1
	local job = {
		id = serial,
		m = m,
		client = client,
		place = place,
		company = m.job.name,
		object = object,
		kit = looks and looks.kit or nil,
		worn = looks and looks.parts or {}, -- what it came with: slot -> part
		off = off,
		spot = spot,
		lines = looks and lines_of(looks.kit, looks.parts) or {},
		at = {}, -- line -> which of its options is chosen
		touched = {}, -- line -> true once it was changed
		label = held and paper and paper.label or nil,
		papers = if not held then say("noPapers") elseif paper then say("papers", { plate = paper.plate }) else nil,
		body = body,
		windows = windows,
		doors = doors,
		repairPrice = damaged and math.floor(rule.base + rule.body * (1 - body) + rule.window * windows + rule.door * doors) or 0,
		repair = false,
		labour = math.clamp(Config.labour.usual, Config.labour.min, Config.labour.max),
	}
	for i, line in job.lines do
		job.at[i] = line.own
	end
	jobs[m.citizenid], clients[client.citizenid], cars[object] = job, job, job
	if client ~= m then
		client:notify(say("accepted", { name = m.fullname }), "info")
	end
	show(job)
end

local function desk(m, place)
	local choice = choose(m, place)
	if not choice or not at_work(m, place) then
		return
	end
	local client, object = choice.client, choice.object
	if cars[object] then
		return m:notify(say("busyCar"), "warning")
	elseif clients[client.citizenid] then
		return m:notify(say("busyClient", { name = client.fullname }), "warning")
	end
	clients[client.citizenid], cars[object] = true, true
	local ok, problem = pcall(function()
		if client ~= m then
			m:notify(say("asking", { name = client.fullname }), "info")
			if not client:confirm(say("offerTitle", { name = m.fullname }), say("offer")) then
				return m:notify(say("declined", { name = client.fullname }), "warning")
			end
		end
		open(m, client, place, object)
	end)
	if clients[client.citizenid] == true then
		clients[client.citizenid] = nil
	end
	if cars[object] == true then
		cars[object] = nil
	end
	if not ok then
		error(problem, 0)
	end
end

-- xel_repair asks this when a mechanic on duty uses their workshop. True: it is taken care of here.
provide("atWork", function(source, place)
	local m = XEL.getPlayer(source)
	if not m or type(place) ~= "table" or not at_work(m, place) then
		return false
	elseif not pages[source] then
		m:notify(say("noPage"), "warning")
		return false
	end
	local job = jobs[m.citizenid]
	if job then
		if not job.working and not (job.quote and job.client == m) then
			show(job)
		end
		return true
	elseif offering[m.citizenid] or not XEL.cooldown(source, "desk", 2) then
		m:notify(say("slowDown"), "warning")
		return true
	end
	offering[m.citizenid] = true
	XEL.thread(function()
		local ok, problem = pcall(desk, m, place)
		offering[m.citizenid] = nil
		if not ok then
			error(problem, 0)
		end
	end)
	return true
end)

---------------------------------------------------------------------------
-- What the mechanic presses
---------------------------------------------------------------------------

local press = {}

function press.pick(job, i, at)
	local line = type(i) == "number" and job.lines[i]
	if not line or not XEL.int(at, 1, #line.options) or job.at[i] == at then
		return
	end
	job.at[i], job.touched[i], job.told = at, true, nil
	local h = line.options[at].h
	if at ~= line.own then
		line.tried[h] = true
		-- One spot, one part: another line about it goes back to what was there.
		for k, other in job.lines do
			if k ~= i and (other.real or other.def.key) == (line.real or line.def.key) then
				job.at[k] = other.own
			end
		end
	end
	put_on(job)
end

function press.repair(job, on_)
	job.repair, job.told = on_ == true and job.repairPrice > 0, nil
	update(job)
end

function press.labour(job, amount)
	local n = XEL.int(amount, Config.labour.min, Config.labour.max)
	if n then
		job.labour, job.told = n, nil
		update(job)
	end
end

function press.quote(job)
	XEL.thread(quote, job)
end

net.on("xel_mechanic:do", function(source, id, what, a, b)
	local m = XEL.getPlayer(source)
	local job = m and jobs[m.citizenid]
	if not job or job.id ~= id or type(what) ~= "string" then
		return
	elseif what == "hood" then
		return bonnet(job, a == true and not job.working)
	elseif job.working then
		return
	elseif what == "end" then
		return finish(job, nil, "overEnd")
	elseif what == "withdraw" then
		if job.quote and job.client ~= m then
			job.quote = nil
			update(job)
		end
	elseif press[what] and not job.quote and at_work(m, job.place) then
		-- Not while the client reads the quote: nothing changes under their eyes.
		press[what](job, a, b)
	end
end)

net.on("xel_mechanic:ready", function(source)
	pages[source] = true
end)

on("player_left", function(p)
	pages[p.id] = nil
	for id, a in table.clone(asked) do
		if a.source == p.id then
			asked[id] = nil
			a.resolve("noCar")
		end
	end
end)

XEL.on("playerUnloaded", function(player)
	for _, job in table.clone(jobs) do
		if job.m.citizenid == player.citizenid then
			finish(job, nil, "overMechanic")
		elseif job.client.citizenid == player.citizenid then
			finish(job, "overClient")
		end
	end
end)

XEL.on("vehicleEntered", function(_, vehicle)
	if vehicle.object then
		papers[vehicle.object] = { label = vehicle.label, plate = vehicle.plate }
	end
end)

on("resource_stopping", function()
	for _, job in table.clone(jobs) do
		if not job.paying then
			finish(job)
			hold(job.object, false)
		end
	end
end)
