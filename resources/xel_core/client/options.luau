-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Settings of other resources in /ui. A resource puts a tab of its own there, with its title and fields, and hears what
-- the player chose: call("xel_core", "screenOptions", owner, title, fields) answers with the values now, and xel_core
-- calls the owner's own "screenChosen" (values) when they change, also while the player tries them. Said again every few
-- seconds, gone after 10, as blipKinds is. A field: {id, label, kind = "range" | "check", min?, max?, step?, now, unit?}:
-- `now` is how it is without a choice. What the player chose is kept with the rest of /ui (server/ui.luau).

Options = {}

local MOST_TABS, MOST_FIELDS = 10, 20

local tabs = {} -- owner -> {title, fields, till}
local trial = nil -- owner -> values, while they choose and before it is kept

local function valid(f, v): boolean
	if f.kind == "check" then
		return type(v) == "boolean"
	end
	return type(v) == "number" and v == v and v >= f.min and v <= f.max
end

local function kept(owner: string)
	local ui = Page.settings and Page.settings.ui
	local all = type(ui) == "table" and ui.options
	local mine = type(all) == "table" and all[owner]
	return type(mine) == "table" and mine or {}
end

-- What counts for one tab: what they try, else what they kept, else how the resource has it.
local function values(owner: string)
	local tab, out = tabs[owner], {}
	local from = trial and type(trial[owner]) == "table" and trial[owner] or kept(owner)
	for _, f in tab.fields do
		local v = from[f.id]
		out[f.id] = if valid(f, v) then v else f.now
	end
	return out
end

local function live(owner: string): boolean
	return tabs[owner] ~= nil and now() < tabs[owner].till
end

-- The tabs there are, for the page: {{owner, title, fields}}, by the name of their resource.
function Options.list()
	local owners = {}
	for owner in tabs do
		if live(owner) then
			table.insert(owners, owner)
		end
	end
	table.sort(owners)
	local out = {}
	for _, owner in owners do
		table.insert(out, { owner = owner, title = tabs[owner].title, fields = tabs[owner].fields })
	end
	return out
end

-- What they try, before it is kept: {[owner] = {[id] = value}}. nil: what is kept counts again. Each owner hears it.
function Options.try(wanted: any)
	trial = type(wanted) == "table" and wanted or nil
	if type(call) ~= "function" then
		return
	end
	for owner in tabs do
		if live(owner) then
			call(owner, "screenChosen", values(owner))
		end
	end
end

-- One field as it may be: words and numbers in their bounds. Nil: not one.
local function field_of(f)
	if type(f) ~= "table" or type(f.id) ~= "string" or not f.id:match("^[%w_]+$") or #f.id > 30 or type(f.label) ~= "string" then
		return nil
	end
	local out = { id = f.id, label = f.label:sub(1, 60), kind = if f.kind == "check" then "check" else "range" }
	if out.kind == "check" then
		out.now = f.now == true
		return out
	end
	local low, high = tonumber(f.min), tonumber(f.max)
	if not low or not high or low >= high or math.abs(low) > 100000 or math.abs(high) > 100000 then
		return nil
	end
	out.min, out.max = low, high
	out.step = math.max(tonumber(f.step) or 1, (high - low) / 100)
	out.unit = if type(f.unit) == "string" then f.unit:sub(1, 12) else nil
	out.now = math.clamp(tonumber(f.now) or low, low, high)
	return out
end

if type(provide) == "function" then
	provide("screenOptions", function(owner, title, fields)
		if type(owner) ~= "string" or not owner:match("^[%w_%-]+$") or #owner > 40 or type(fields) ~= "table" then
			return nil
		end
		local list = {}
		for i, f in ipairs(fields) do
			local one = i <= MOST_FIELDS and field_of(f)
			if one then
				table.insert(list, one)
			end
		end
		if #list == 0 then
			return nil
		end
		local count = 0
		for other in tabs do
			if other ~= owner and live(other) then
				count += 1
			end
		end
		if count >= MOST_TABS then
			return nil
		end
		tabs[owner] = { title = if type(title) == "string" then title:sub(1, 40) else owner, fields = list, till = now() + 10 }
		return values(owner)
	end)
end
