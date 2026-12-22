-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- What a job is. One description of its fields serves for everything that comes in: what the database gives back, what
-- the forms of /farm send, the templates, and a text someone pasted. `Jobs.check` makes a clean copy or says what is wrong.

Jobs = { all = {} } -- id -> job
local FORMAT = "XELFARM1:"
local MOST_TEXT = 24000 -- bytes of a job as text

Colours = { "white", "grey", "black", "blue", "green", "pink", "purple", "red", "teal", "yellow" }

-- The mark on the ground at the points: "" is as usual (the server's marks of places for a job, the job's for a step).
-- The platform lists more than were seen in the game: `untried` says which.
MarkerKinds = { "", "cylinder", "chevron", "pink_cylinder", "none" }
MarkerColours = { "", "red", "blue", "green", "yellow", "white", "orange", "purple", "pink", "black", "grey" }
MarkerSizes = { "", "small", "normal", "large" }
MarkerUntried = { pink_cylinder = true, orange = true, purple = true, pink = true, black = true, grey = true }

-- type: text, number, check, select (one of `options`), item (a name of an item), job (a name of a job), hex, icon, or a
-- function that checks the value itself.
local function number(min: number, max: number, default: number, decimals: boolean?)
	return { type = "number", min = min, max = max, default = default, decimals = decimals }
end
local function text(max: number, default: string?)
	return { type = "text", max = max, default = default or "" }
end
local function select(options, default: string)
	return { type = "select", options = options, default = default }
end
-- `usual`: the word that names "" in the form.
local function marks(usual: string)
	return {
		marker = { type = "select", options = MarkerKinds, default = "", usual = usual },
		markerColour = { type = "select", options = MarkerColours, default = "", usual = usual },
		markerSize = { type = "select", options = MarkerSizes, default = "", usual = usual },
	}
end

local function finite(n: any, most: number): boolean
	return type(n) == "number" and n == n and math.abs(n) <= most
end

-- {{x, y, z, heading?}}, a tenth of a metre is enough.
local function spots(most: number)
	return { type = function(value: any)
		if type(value) ~= "table" or #value > most then
			return nil
		end
		local out = {}
		for i, s in value do
			if type(i) ~= "number" or type(s) ~= "table" or not (finite(s[1], 99999) and finite(s[2], 99999) and finite(s[3], 99999)) then
				return nil
			end
			out[i] = { math.round(s[1] * 10) / 10, math.round(s[2] * 10) / 10, math.round(s[3] * 10) / 10 }
			if finite(s[4], 720) then
				out[i][4] = math.round(s[4] % 360)
			end
		end
		return out
	end, default = {} }
end

local check_fields

-- A list of small tables, each with the same fields.
local function list(most: number, fields)
	return { fields = fields, most = most, type = function(value: any)
		if type(value) ~= "table" or #value > most then
			return nil
		end
		local out = {}
		for i, entry in value do
			local clean = type(i) == "number" and check_fields(entry, fields)
			if not clean then
				return nil
			end
			out[i] = clean
		end
		return out
	end, default = {} }
end

local ITEM = { type = "item", default = "" }
local SOME = { type = "item", needed = true }
local STACK = { name = SOME, count = number(1, 1000, 1) }

-- Clothes as the platform reads them: {m = {items = {hex}, variants = {{hex, hex}}}, f = ...}.
local function hexes(value: any, pairs_: boolean)
	local out = {}
	for i, v in type(value) == "table" and #value <= 32 and value or {} do
		if pairs_ then
			if type(v) ~= "table" then
				return nil
			end
			out[i] = hexes(v, false)
			if not out[i] or #out[i] ~= 2 then
				return nil
			end
		elseif type(v) == "string" and #v <= 16 and v:match("^%x+$") then
			out[i] = v:lower()
		else
			return nil
		end
	end
	return out
end
local OUTFIT = { type = function(value: any)
	local out = {}
	for _, sex in { "m", "f" } do
		local look = type(value) == "table" and value[sex]
		if type(look) == "table" then
			local items, variants = hexes(look.items, false), hexes(look.variants, true)
			if not items or not variants then
				return nil
			end
			out[sex] = #items > 0 and { items = items, variants = variants } or nil
		end
	end
	return out
end, default = {} }

Fields = {
	label = text(40),
	about = text(200),
	icon = { type = "icon", default = "blip_ambient_toolbox" },
	colour = select(Colours, "white"),
	account = select({ "cash", "bank" }, "cash"),
	start = spots(1),
	crew = number(1, 8, 1),
	loops = number(0, 100, 0),
	cooldown = number(0, 1440, 0),
	minutes = number(0, 240, 0),
	bonus = number(0, 100000, 0),
	job = { type = "job", default = "" },
	grade = number(0, 30, 0),
	company = { type = "job", default = "" },
	percent = number(0, 100, 10),
	levelXp = number(0, 100000, 0),
	levelMax = number(1, 50, 10),
	levelPay = number(0, 100, 5),
	car = { type = "hex", default = "" },
	carLabel = text(40),
	deposit = number(0, 100000, 0),
	garage = spots(8),
	outfit = OUTFIT,
	shop = list(8, { name = SOME, price = number(0, 100000, 10) }),
}
for key, f in marks("usualServer") do
	Fields[key] = f
end

-- What a step can have, whatever its kind. Each kind says which ones it uses (steps.luau).
StepFields = {
	label = text(60),
	prompt = text(60),
	spots = spots(40),
	map = { type = "check", default = false },
	by = select({ "foot", "vehicle", "both" }, "foot"), -- how one is at a point to do it there; a kind says its own default
	pick = select({ "free", "order", "random" }, "order"),
	count = number(0, 100, 0),
	radius = number(1, 50, 6),
	seconds = number(1, 120, 4),
	gesture = { type = "gesture", default = "" },
	prop = { type = "hex", default = "" },
	tool = ITEM,
	wear = number(0, 100, 0, true),
	level = number(0, 50, 0),
	xp = number(0, 1000, 1),
	pay = number(0, 100000, 0),
	perKm = number(0, 10000, 0),
	tip = number(0, 100000, 0),
	limit = number(0, 7200, 0),
	late = number(0, 100, 50),
	damage = number(0, 100, 0),
	items = list(6, STACK),
	draw = list(12, { name = ITEM, count = number(1, 100, 1), weight = number(1, 1000, 10), level = number(0, 50, 0) }),
	stock = number(0, 100, 0),
	back = number(1, 1440, 5),
	recipes = list(8, { take = list(3, STACK), give = list(3, STACK) }),
	batch = number(1, 100, 1),
	cargo = text(30),
	per = number(1, 100, 1),
	into = select({ "hands", "car" }, "hands"),
	item = ITEM,
	prices = list(12, { name = SOME, min = number(0, 100000, 5), max = number(1, 100000, 10), drop = number(0, 50, 1, true), back = number(0, 1000, 2, true) }),
}
for key, f in marks("usualJob") do
	StepFields[key] = f
end

-- Metres within which two marks on the ground read as one point doubled: a point placed beside a place, not on it.
local function close(a, b): boolean
	return math.abs(a[1] - b[1]) < 1.5 and math.abs(a[2] - b[2]) < 1.5 and math.abs(a[3] - b[3]) < 2
end

-- Whether a point is where the job's place on the map stands, which has its mark on the ground already.
function Jobs.atStart(job, s): boolean
	local at = job.live and job.start[1]
	return at ~= nil and at ~= false and close(at, s)
end

-- Where the core draws the mark of a place for everyone: {{x, y, z}}. Looked up now and then, so that nothing that
-- shows points waits for it.
local placeMarks = {}
local looking = false
function Jobs.lookAtPlaces()
	if looking then
		return
	end
	looking = true
	XEL.thread(function()
		local ok, list = pcall(XEL.getPlaces)
		looking = false
		if not ok or type(list) ~= "table" then
			return
		end
		local out = {}
		for _, p in list do
			-- A place of one job or gang shows only to them: the others would see no mark at all.
			if p.marked and not p.data.job and not p.data.gang then
				table.insert(out, { p.x, p.y, p.z })
			end
		end
		placeMarks = out
	end)
end
set_interval(20000, Jobs.lookAtPlaces)

-- Whether a place of the map (the job's start among them) has its mark on the ground at point `s`: the job draws none
-- there, or a second one would come up beside it as one walks closer.
function Jobs.marked(job, s): boolean
	if Jobs.atStart(job, s) then
		return true
	end
	for _, m in placeMarks do
		if close(m, s) then
			return true
		end
	end
	return false
end

-- The mark of a step's points as players' games want it: what the step says, else the job; nil where it is as usual.
function Jobs.markOf(job, step)
	local out = {}
	for key, name in { marker = "kind", markerColour = "colour", markerSize = "size" } do
		local value = step and step[key] ~= "" and step[key] or job[key]
		out[name] = value ~= "" and value or nil
	end
	return out
end

local function check_text(value: any, max: number): string?
	if type(value) ~= "string" or #value > max * 4 or value:find("%c") then
		return nil
	end
	value = XEL.trim(value)
	local length = utf8.len(value)
	return length and length <= max and value or nil
end

-- A value as field `f` wants it, or nil.
function Jobs.value(f, value: any)
	local kind = f.type
	if type(kind) == "function" then
		return kind(value)
	elseif kind == "number" then
		if not finite(value, 1e9) or value < f.min or value > f.max or (not f.decimals and value % 1 ~= 0) then
			return nil
		end
		return value
	elseif kind == "check" then
		return if type(value) == "boolean" then value else nil
	elseif kind == "select" then
		return table.find(f.options, value) and value or nil
	end
	local out = check_text(value, kind == "text" and f.max or 160)
	if not out or (kind == "text") or (out == "" and not f.needed) then
		return out
	elseif kind == "hex" then
		out = out:lower():gsub("^0x", "")
		return #out <= 16 and out:match("^%x+$") and out or nil
	elseif kind == "icon" then
		return (out:match("^blip_[%l%d_]+$") or out:match("^0x%x+$")) and #out <= 64 and out or nil
	elseif kind == "gesture" then
		return out:match("^[%w_]+$") or out:match("^[%w_@%-{}]+:[%w_@%-]+$")
	end
	return #out <= 40 and out:match("^[%w_-]+$") or nil -- item, job
end

-- Every field of `fields`: what is missing gets its default. Nil and the name of the first that is wrong.
check_fields = function(raw: any, fields): (any, string?)
	if type(raw) ~= "table" then
		return nil, "?"
	end
	local out = {}
	for key, f in fields do
		local value = raw[key]
		if value == nil then
			if f.needed then
				return nil, key
			end
			out[key] = if type(f.default) == "table" then {} else f.default
		else
			out[key] = Jobs.value(f, value)
			if out[key] == nil then
				return nil, key
			end
		end
	end
	return out
end

-- The fields of a kind of step, with its defaults. A kind of another resource has the common ones.
function Jobs.stepFields(kind: string)
	local def = Kinds[kind]
	local fields = {}
	for _, key in (def or Kinds["do"]).fields do
		local f = StepFields[key]
		if def and def.defaults and def.defaults[key] ~= nil then
			f = table.clone(f)
			f.default = def.defaults[key]
		end
		fields[key] = f
	end
	return fields
end

function Jobs.checkStep(raw: any): (any, string?)
	local kind = type(raw) == "table" and raw.kind
	if type(kind) ~= "string" or not (Kinds[kind] or (#kind <= 60 and kind:match("^[%w_-]+:[%w_-]+$"))) then
		return nil, "kind"
	end
	local step, wrong = check_fields(raw, Jobs.stepFields(kind))
	if not step then
		return nil, wrong
	end
	step.kind = kind
	if not Kinds[kind] or Kinds[kind].resource then
		-- What another resource asked to keep for its step: a few plain values.
		step.own = {}
		local n = 0
		for key, value in type(raw.own) == "table" and raw.own or {} do
			local plain = type(value) == "boolean" or finite(value, 1e9) or (type(value) == "string" and check_text(value, 100) ~= nil)
			n += 1
			if type(key) ~= "string" or #key > 30 or not plain or n > 12 then
				return nil, "own"
			end
			step.own[key] = value
		end
	end
	return step
end

-- A clean job made of anything at all, or nil and the name of the first field that is wrong.
function Jobs.check(raw: any): (any, string?)
	local job, wrong = check_fields(raw, Fields)
	if not job then
		return nil, wrong
	elseif job.label == "" then
		return nil, "label"
	elseif job.levelMax < 1 or (raw.steps ~= nil and type(raw.steps) ~= "table") or #(raw.steps or {}) > 20 then
		return nil, "steps"
	end
	job.steps = {}
	for i, s in raw.steps or {} do
		local step
		step, wrong = Jobs.checkStep(s)
		if not step or type(i) ~= "number" then
			return nil, `steps.{i}.{wrong}`
		end
		for _, price in step.prices or {} do
			price.max = math.max(price.min, price.max)
		end
		job.steps[i] = step
	end
	return job
end

-- What keeps it from being switched on, as a word of words.luau, or nil.
function Jobs.missing(job): (string?, string?)
	if #job.start == 0 then
		return "noStart"
	elseif #job.steps == 0 then
		return "noSteps"
	end
	for _, step in job.steps do
		local def = Kinds[step.kind]
		if not def then
			return "noKind", step.kind
		end
		local key, what = nil, nil
		if def.missing then
			key, what = def.missing(step)
		end
		if key then
			return key, what or step.label
		end
		for _, list_ in { step.items or {}, step.draw or {}, step.prices or {}, { { name = step.tool or "" }, { name = step.item or "" } } } do
			for _, entry in list_ do
				if entry.name ~= "" and not XEL.shared.items[entry.name] then
					return "noItem", entry.name
				end
			end
		end
		for _, r in step.recipes or {} do
			for _, side in { r.take, r.give } do
				for _, entry in side do
					if not XEL.shared.items[entry.name] then
						return "noItem", entry.name
					end
				end
			end
		end
	end
	return nil
end

---------------------------------------------------------------------------
-- As text, from one server to another
---------------------------------------------------------------------------

local function plain(job)
	local out = table.clone(job)
	out.id, out.live = nil, nil
	return out
end

function Jobs.export(job): string
	return FORMAT .. json.encode(plain(job))
end

-- A job, or nil and what is wrong with it. The size is looked at before anything reads it.
function Jobs.import(code: any): (any, string?)
	if type(code) ~= "string" or #code > MOST_TEXT then
		return nil, "?"
	end
	code = XEL.trim(code)
	if code:sub(1, #FORMAT) ~= FORMAT then
		return nil, "?"
	end
	local ok, raw = pcall(json.decode, code:sub(#FORMAT + 1))
	if not ok then
		return nil, "?"
	end
	return Jobs.check(raw)
end

---------------------------------------------------------------------------
-- The database: one row a job
---------------------------------------------------------------------------

local function write(sql: string, values)
	db.run(sql, values, function(_, problem)
		if problem then
			print(`database: a job is not saved: {problem}`)
		end
	end)
end

-- Its place on the map: one of the core's, of type "farm", with the job's id for a name. Staff never see the two apart.
-- One change after another, or two edits in a row would leave two of them.
local queue, working = {}, false
local function place_now(id: string)
	local job = Jobs.all[id]
	local at = job and job.live and job.start[1]
	local want = at and {
		type = "farm", name = id, label = job.label, x = at[1], y = at[2], z = at[3], heading = at[4] or 0,
		data = { icon = job.icon ~= "" and job.icon or nil, colour = job.colour, job = job.job ~= "" and job.job or nil },
	}
	local there = false
	for _, p in XEL.getPlaces("farm") or {} do
		if p.name == id then
			local same = want and p.id > 0 and p.label == want.label and XEL.distance(p, want) < 0.05
				and p.data.icon == want.data.icon and p.data.colour == want.data.colour and p.data.job == want.data.job
			-- One place a job: a second one of the same name (two changes that crossed) goes too, mark and all.
			if same and not there then
				there = true
			else
				XEL.removePlace(p.id)
			end
		end
	end
	if want and not there then
		local ok, why = XEL.addPlace(want)
		if not ok then
			print(`job {id}: no place on the map: {why}`)
		end
	end
end

function Jobs.place(id: string)
	if not table.find(queue, id) then
		table.insert(queue, id)
	end
	if working then
		return
	end
	working = true
	XEL.thread(function()
		while #queue > 0 do
			local ok, why = pcall(place_now, table.remove(queue, 1))
			if not ok then
				print(`places: {why}`)
			end
		end
		working = false
		Jobs.lookAtPlaces() -- the marks of the places as they are now
	end)
end

-- Keeps a job that was checked. From this moment it is the one that counts, for everyone.
function Jobs.save(job)
	Jobs.all[job.id] = job
	if job.live and Jobs.missing(job) then
		job.live = false
	end
	write(
		"INSERT INTO farm_jobs(id, live, data) VALUES(?, ?, ?) ON CONFLICT(id) DO UPDATE SET live = excluded.live, data = excluded.data",
		{ job.id, job.live and 1 or 0, json.encode(plain(job)) }
	)
	Rounds.changed(job.id)
	Jobs.place(job.id)
end

function Jobs.remove(id: string)
	Jobs.all[id] = nil
	write("DELETE FROM farm_jobs WHERE id = ?", { id })
	Rounds.changed(id)
	Jobs.place(id)
end

-- An id nobody has, from a name: "Pizza delivery" -> "pizza_delivery".
function Jobs.newId(label: string): string
	local base = label:lower():gsub("[^%w]+", "_"):gsub("^_+", ""):gsub("_+$", ""):sub(1, 24)
	if base == "" then
		base = "job"
	end
	local id, n = base, 1
	while Jobs.all[id] do
		n += 1
		id = `{base}_{n}`
	end
	return id
end

function Jobs.sorted()
	local out = {}
	for _, job in Jobs.all do
		table.insert(out, job)
	end
	table.sort(out, function(a, b)
		return if a.label ~= b.label then a.label < b.label else a.id < b.id
	end)
	return out
end

-- Reads them all. A row that can't be read stays in the database as it is, and is told.
Jobs.loaded = false
function Jobs.load()
	db.run("CREATE TABLE IF NOT EXISTS farm_jobs(id TEXT PRIMARY KEY, live INTEGER NOT NULL, data TEXT NOT NULL)", {}, function(_, problem)
		if problem then
			return print(`no jobs until a restart: {problem}`)
		end
		db.all("SELECT id, live, data FROM farm_jobs ORDER BY id LIMIT 500", {}, function(rows, why)
			if not rows then
				return print(`no jobs until a restart: {why}`)
			end
			for _, row in rows do
				local ok, raw = pcall(json.decode, row.data)
				local job, wrong = Jobs.check(ok and raw)
				if job then
					job.id, job.live = row.id, tonumber(row.live) == 1
					Jobs.all[row.id] = job
				else
					print(`job {row.id} can't be read ({wrong}): left out`)
				end
			end
			Jobs.loaded = true
			Jobs.settle()
		end)
	end)
end

-- The map as the jobs say. Once the core and the database have both answered, and again when the core restarts.
function Jobs.settle()
	if not Jobs.loaded or not XEL.isReady then
		return
	end
	XEL.thread(function()
		for _, p in XEL.getPlaces("farm") or {} do
			if not Jobs.all[p.name] then
				Jobs.place(p.name)
			end
		end
		for id in Jobs.all do
			Jobs.place(id)
		end
	end)
end
