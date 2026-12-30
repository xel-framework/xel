-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- How each player has arranged their own screen, with /ui or the gear of their pockets. The page does the work
-- (ui/edit.js); here it is kept for the player, whichever character they play, and given back when they join. It is
-- for nobody else's eyes and decides nothing, so what it has to be is small and plain: only what is known is kept.

local Ui = {}
Core.ui = Ui

local PIECES = { "pockets", "container", "card", "status", "money", "drive", "prompt", "notes", "news" }
local NEEDS = { "health", "hunger", "thirst" }

local function one_of(value: any, all: { string }): string?
	return type(value) == "string" and table.find(all, value) and value or nil
end

local function number(value: any, low: number, high: number): number?
	if type(value) ~= "number" or value ~= value then
		return nil
	end
	return math.floor(math.clamp(value, low, high) * 10000 + 0.5) / 10000
end

local function from(value: any)
	return type(value) == "table" and value or {}
end

local function unless_empty(t)
	return next(t) ~= nil and t or nil
end

-- Which blips they want on their map, by kind (client/places.luau): a name and one of three words.
local function map_of(raw)
	local kinds, count = {}, 0
	for key, value in from(raw.kinds) do
		local word = one_of(value, { "off", "on", "always" })
		if word and type(key) == "string" and #key <= 80 and utf8.len(key) and not key:match("%c") and count < 150 then
			kinds[key] = word
			count += 1
		end
	end
	-- `false` would be lost between "not chosen" and "no": only the no is kept.
	return unless_empty({ kinds = unless_empty(kinds), nearest = if raw.nearest == false then false else nil })
end

-- What they chose in the tabs other resources put in /ui (client/options.luau): by resource, a few numbers and switches.
local function options_of(raw)
	local out, owners = {}, 0
	for owner, values in raw do
		if type(owner) == "string" and owner:match("^[%w_%-]+$") and #owner <= 40 and type(values) == "table" and owners < 10 then
			local mine, count = {}, 0
			for id, v in values do
				local plain = (type(v) == "number" and v == v and math.abs(v) <= 100000) or type(v) == "boolean"
				if type(id) == "string" and id:match("^[%w_]+$") and #id <= 30 and plain and count < 20 then
					mine[id] = v
					count += 1
				end
			end
			if next(mine) then
				out[owner] = mine
				owners += 1
			end
		end
	end
	return unless_empty(out)
end

-- The choices that make sense, in a table of our own; nil when there are none.
function Ui.clean(raw: any)
	raw = from(raw)
	local at, fade, show, colours = {}, {}, {}, {}
	for _, piece in PIECES do
		local p = from(from(raw.at)[piece])
		local x, y, s = number(p[1], 0, 1), number(p[2], 0, 1), number(p[3], 0.6, 1.5)
		if x and y and s then
			at[piece] = { x, y, s }
		end
		fade[piece] = number(from(raw.fade)[piece], 20, 100)
		show[piece] = one_of(from(raw.show)[piece], { "auto", "always", "never" })
	end
	local status, drive = from(raw.status), from(raw.drive)
	for _, need in NEEDS do
		local colour = from(status.colours)[need]
		if type(colour) == "string" and colour:match("^#%x%x%x%x%x%x$") then
			colours[need] = colour:lower()
		end
	end
	return unless_empty({
		layout = one_of(raw.layout, { "stacked", "belt", "sides" }),
		at = unless_empty(at),
		fade = unless_empty(fade),
		show = unless_empty(show),
		status = unless_empty({
			look = one_of(status.look, { "bars", "rings" }),
			row = status.row == true or nil,
			health = status.health == true or nil,
			colours = unless_empty(colours),
		}),
		drive = unless_empty({ style = one_of(drive.style, { "dial", "bars" }), unit = one_of(drive.unit, { "kmh", "mph" }) }),
		map = map_of(from(raw.map)),
		options = options_of(from(raw.options)),
	})
end

function Ui.allowed(): boolean
	return Config.ui == nil or Config.ui.customize ~= false
end

local function key(s): string
	return "ui:" .. s.user.id
end

-- Waits. What they chose, or nil.
function Ui.load(s)
	if Ui.allowed() then
		s.ui = Ui.clean(Core.getSetting(key(s)))
	end
end

if type(net.limit) == "function" then
	net.limit("xel:ui:save", 3, 5000)
end
net.on("xel:ui:save", function(source, raw)
	local s = Core.sessions[source]
	if s and s.user and s.init and Ui.allowed() and XEL.cooldown(source, "ui", 1) then
		s.ui = Ui.clean(raw)
		Core.setSetting(key(s), s.ui)
	end
end)

XEL.registerCommand("ui", {
	help = "Arrange your own screen: the inventory, the bars, the money, the speedometer, the map",
	playersOnly = true,
}, function(ctx)
	if not Ui.allowed() then
		return ctx.reply(L("ui.off"))
	end
	net.emit(ctx.source, "xel:client:edit")
end)

XEL.registerCommand("blips", {
	help = "Choose which blips you see on your map",
	playersOnly = true,
}, function(ctx)
	if not Ui.allowed() then
		return ctx.reply(L("ui.off"))
	end
	net.emit(ctx.source, "xel:client:edit", "map")
end)

---------------------------------------------------------------------------
-- A page that didn't load in a player's game (client/page.luau). The platform refuses to start a
-- resource with a missing file, but not one cut short, and no script here can read its own files: a
-- player's game is where it shows. Said in this console, so that the staff learn of it without asking.
---------------------------------------------------------------------------

local function who(source: number): string
	local s = Core.sessions[source]
	local p = s and s.info or player(source)
	return `#{source} {p and p.name or "?"}`
end

if type(net.limit) == "function" then
	net.limit("xel:page:failed", 2, 60000)
	net.limit("xel:page:files", 2, 60000)
end

net.on("xel:page:failed", function(source)
	if type(source) ~= "number" or not XEL.cooldown(source, "page_failed", 600) then
		return
	end
	print(`xel_core: its page did not load in {who(source)}'s game (no word from ui/main.js). Check that every file of resources/xel_core/ui is on the server, whole: a hosting panel may have stopped an upload. Their menus go through the chat meanwhile.`)
end)

-- One line for each file that came missing or short, once a run: a player's game may say anything,
-- so only the page's own files, and only once each.
local short_said = {}
net.on("xel:page:files", function(source, list)
	if type(source) ~= "number" or type(list) ~= "table" or not XEL.cooldown(source, "page_files", 600) then
		return
	end
	for i, f in list do
		if i > 32 then
			break
		end
		local want = type(f) == "table" and type(f.file) == "string" and UiFiles[f.file]
		local size = want and tonumber(f.size)
		if not want or not size or short_said[f.file] or size >= want then
			continue
		end
		short_said[f.file] = true
		local got = if size < 0 then `didn't reach {who(source)}'s game` else `reached {who(source)}'s game with {math.floor(size)} bytes instead of {want}`
		print(`xel_core: resources/xel_core/{f.file} {got}. Upload that file again, whole: a hosting panel may have cut it short.`)
	end
end)
