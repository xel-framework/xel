-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The native front end of the actions of server/jobmenu.luau: the game's own targeting (hold the target key, look,
-- pick in the game's list), where the platform has it and Config.interaction is "native". Their game adds the
-- actions its job may use and says which one was picked on what; nothing of that is believed. Here the server asks
-- again what the job menu asks (character, job, grade, duty, able to act), and whether the thing is there and in
-- reach as far as the server can know, before the action's own function runs and checks the rest.

local Interaction = {}
Core.interaction = Interaction

-- Metres more than the action's reach: where the server sees someone comes a moment late.
local SLACK = 1
-- A car is longer than a person: someone at its boot looks at it from further than its middle.
local CAR = 3

function Interaction.native(): boolean
	return Config.interaction ~= "menus"
end

-- The game's buttons a server can name in `hidePrompts`: the ids of their words, the same in every language. "type:": a kind of
-- hint the game draws by itself, as the inventory's key in front of a weapon locker.
local PROMPTS = {
	tactical_rifles = { "e87f1d88" },
	assault_rifles = { "5e35092a" },
	hunting_rifles = { "6b2ba932" },
	sniper_rifles = { "e74a1d30" },
	gun_finishes = { "81832aea" },
	weapon_locker = { "06389a90", "4fb2e1ee", "f104c6d7", "456e294d", "aad66496", "42081a61", "37179f01", "type:e7298c29" },
	-- "Take the ammunition", on the shelf where rounds are sold, once the seller of a gun shop was attacked. The one that sells
	-- them has other words.
	shop_ammo = { "47b0704e" },
	-- "Take the outfit", in a clothes shop whose people were attacked: the same thing for nothing.
	shop_outfits = { "9bc56c37" },
}
-- A garment's button has the garment's name, no id: those go by where they are, in the city's shops that sell some.
local AROUND = { clothes = { kinds = { "clothes", "guns" }, r = 12 } }
local MOST_PROMPTS = 512 -- what the platform takes

local function around(name: string): { any }?
	local what = AROUND[name]
	if not what then
		return nil
	end
	local list = {}
	for _, shop in if type(Config.cityShops) == "table" then Config.cityShops else {} do
		for _, at in if type(shop) == "table" and table.find(what.kinds, shop.id) and type(shop.at) == "table" then shop.at else {} do
			table.insert(list, { x = at[1], y = at[2], z = at[3], r = what.r })
		end
	end
	return list
end

-- The buttons hidden in every player's game: the ids of their words, or places. A name nobody knows is left out, said once.
local hidden
function Interaction.hidden(): { any }
	if hidden then
		return hidden
	end
	hidden = {}
	local seen = {}
	local names = if type(Config.hidePrompts) == "table" then table.clone(Config.hidePrompts) else {}
	-- Whatever the list says: nothing for free in the game's shops.
	table.insert(names, "shop_outfits")
	if Config.weapons.groundRounds ~= true then
		table.insert(names, "shop_ammo")
	end
	for _, name in names do
		local id = string.lower(tostring(name))
		local ids: { any }? = PROMPTS[id] or around(id) or ((string.match(id, "^%x%x%x%x%x%x%x%x$") or string.match(id, "^type:%x%x%x%x%x%x%x%x$")) and { id })
		if not ids then
			print(`config: hidePrompts: "{name}" is no button this version knows, nor 8 hex digits: left out`)
		end
		for _, one in ids or {} do
			if not seen[one] and #hidden < MOST_PROMPTS then
				seen[one] = true
				table.insert(hidden, one)
			end
		end
	end
	return hidden
end

-- Without the game's buttons on the clothes and without a place of ours, a clothes shop is of no use: said once, when
-- the resources have had the time to come up. (`kinds` has those with a place type: nothing without xel_clothing.)
set_timeout(15000, function()
	local hides = type(Config.hidePrompts) == "table" and table.find(Config.hidePrompts, "clothes") ~= nil
	for _, kind in hides and Core.cityShops.kinds() or {} do
		if kind.type == "clothing" and #Core.places.list("clothing") == 0 then
			print(`the game's own buttons on clothes are hidden (hidePrompts) and no clothes shop has a place: "place city {kind.id}" puts them down`)
		end
	end
end)

-- What their game needs to add the actions: what each is done to, and who may use it. Never the function.
local function for_clients()
	local list = {}
	for id, a in Core.jobmenu.actions do
		if a.kind ~= "self" then
			table.insert(list, {
				id = id,
				label = a.label,
				icon = a.icon,
				kind = a.kind,
				jobs = a.jobs,
				types = a.types,
				everyone = a.everyone,
				grade = a.grade,
				reach = math.clamp(a.reach, 0.5, 10), -- the platform's own bounds
				model = a.model,
				zone = a.zone,
				npc = a.npc,
				car = a.car,
				order = a.order,
			})
		end
	end
	table.sort(list, function(x, y)
		if x.order ~= y.order then
			return x.order < y.order
		end
		return x.id < y.id
	end)
	return list
end

function Interaction.sendTo(source: number)
	if Interaction.native() then
		net.emit(source, "xel:client:actions", for_clients())
	end
end

-- An action came or changed: once for all, a moment later, as resources register several at once.
local planned = false
Core.jobmenu.changed = function()
	if planned or not Interaction.native() then
		return
	end
	planned = true
	set_timeout(200, function()
		planned = false
		local list = for_clients()
		for source, s in Core.sessions do
			if s.character then
				net.emit(source, "xel:client:actions", list)
			end
		end
	end)
end

local function point(what)
	return Core.point({ x = what.x, y = what.y, z = what.z })
end

-- What the action is done to, as the server sees it, or nil and the text to tell them (nil: say nothing).
local function check(source: number, a, what): (any, string?)
	local here = player(source)
	if not here or not here.pos then
		return nil
	end
	local reach = a.reach + SLACK
	if a.kind == "player" then
		local id = XEL.int(what.player, 1)
		if not id or id == source then
			return nil
		end
		for _, p in XEL.nearbyPlayers(source, reach) do
			if p.source == id then
				return id
			end
		end
		return nil, XEL.getPlayer(id) and "interaction.far" or nil
	elseif a.kind == "car" then
		local car = what.car ~= nil and XEL.int(what.car, 0) or nil
		if (what.car ~= nil and not car) or (a.car and car ~= a.car) then
			return nil
		end
		-- The game's own traffic: only where their game says it stands.
		local at, zone = nil, nil
		if car then
			at, zone = Core.vehicles.where(car)
		end
		at = at or point(what)
		if not at or (zone and zone ~= here.zone) then
			return nil
		end
		if XEL.distance(here.pos, at) > reach + CAR then
			return nil, "interaction.far"
		end
		return { kind = "car", car = car, x = at.x, y = at.y, z = at.z }
	elseif a.kind == "npc" then
		if XEL.int(what.npc, 0) ~= a.npc or type(npc) ~= "table" or type(npc.get) ~= "function" then
			return nil
		end
		local n = npc.get(a.npc)
		if type(n) ~= "table" or (n.zone ~= nil and here.zone ~= nil and n.zone ~= here.zone) then
			return nil
		end
		local at = point(n)
		if not at then
			return nil
		end
		if XEL.distance(here.pos, at) > reach then
			return nil, "interaction.far"
		end
		return { kind = "npc", npc = a.npc, x = at.x, y = at.y, z = at.z }
	elseif a.kind == "model" then
		-- The server doesn't know where objects stand: where their game says, if it is next to them.
		local model = type(what.model) == "string" and what.model:lower() or ""
		if not model:match("^%x+$") or #model > 16 or string.rep("0", 16 - #model) .. model ~= a.model then
			return nil
		end
		local at = point(what)
		if not at then
			return nil
		end
		if XEL.distance(here.pos, at) > reach then
			return nil, "interaction.far"
		end
		return { kind = "model", model = a.model, x = at.x, y = at.y, z = at.z }
	elseif a.kind == "zone" then
		if XEL.distance(here.pos, a.zone) > a.zone.radius + reach then
			return nil, "interaction.far"
		end
		return { kind = "zone", x = a.zone.x, y = a.zone.y, z = a.zone.z }
	end
	return nil
end

-- Their game says they picked action `id` on `what`.
local function pick(source: number, id: any, what: any)
	local s = Core.sessions[source]
	local c = s and s.character
	if not c or not Interaction.native() or type(id) ~= "string" or type(what) ~= "table" then
		return
	end
	-- The platform allows four picks a second; an action that waits on the player is asked once.
	if not XEL.cooldown(source, "target", 0.25) then
		return
	end
	local a = Core.jobmenu.actions[id]
	if not a or a.kind == "self" or what.kind ~= a.kind then
		return
	end
	local mine = false
	for _, line in Core.jobmenu.allowed(c) do
		mine = mine or line.id == id
	end
	if not mine or not Core.jobmenu.able(c) then
		return
	end
	if not Core.jobmenu.ready(c, a) then
		return Core.tell(source, "jobmenu.off_duty", nil, "error")
	end
	local target, why = check(source, a, what)
	if target == nil then
		if why then
			Core.tell(source, why, nil, "warning")
		end
		return
	end
	emit("xel:jobAction", source, a.resource, a.name, target)
end

net.on("xel:target", function(source, id, what)
	XEL.thread(pick, source, id, what)
end)
