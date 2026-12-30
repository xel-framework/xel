-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The core's own commands. Staff ones need the permission "command.<name>".

local PLAYER = { name = "player", type = "player" }
local AMOUNT = { name = "amount", type = "int", min = 1 }
local ACCOUNT = { name = "account", type = "string", help = "cash, bank or dirty" }

-- What each staff command does, for the menus (admin.luau): name -> fn(ctx, args).
Core.staff = {}

local function staff(name: string, help: string, args, fn)
	Core.staff[name] = fn
	XEL.registerCommand(name, { help = help, permission = "command." .. name, args = args }, function(ctx, a)
		if not Core.ready then
			return ctx.reply("The database isn't ready yet.")
		end
		fn(ctx, a)
	end)
end

-- What staff did, for the server's log and for /admin (Server, Staff log): the last 100.
Core.staffDone = {}
function Core.staffSaid(who: string, text: string)
	print(`[staff] {who}: {text}`)
	table.insert(Core.staffDone, { at = os.time(), who = who, text = text })
	if #Core.staffDone > 100 then
		table.remove(Core.staffDone, 1)
	end
end

-- What was done, and who did it.
local function log(ctx, text: string)
	Core.staffSaid(ctx.isConsole and "console" or `#{ctx.source} {ctx.player and ctx.player.fullname or "?"}`, text)
end

-- Whether someone may do this to them: nobody acts on someone of a higher group, or on
-- one of the server's own admins, unless they are one too.
function Core.outranks(source: number, them): boolean
	if source == 0 or is_admin(source) then
		return true
	end
	local me = XEL.getPlayer(source)
	local groups = Core.shared.groups
	local mine, theirs = me and groups[me.group], groups[them.group]
	return mine ~= nil and not is_admin(them.source) and (theirs == nil or theirs.level <= mine.level)
end


-- "Done", or the reason in words.
local function answer(ctx, ok, why, done: string)
	if ok then
		log(ctx, done)
		return ctx.reply(done)
	end
	ctx.reply(L("error." .. tostring(why)))
end

local function character(p)
	return Core.characters.acquire(p.citizenid)
end

---------------------------------------------------------------------------
-- Everyone
---------------------------------------------------------------------------

XEL.registerCommand("whoami", { help = "Who you are, your job and your money", playersOnly = true }, function(ctx)
	local p = ctx.player
	ctx.reply(`{p.fullname} ({p.citizenid}), {p.job.label}: {p.job.grade.label}{p.job.onDuty and "" or " (off duty)"}`)
	ctx.reply(`Cash {XEL.money(p.money.cash)}, bank {XEL.money(p.money.bank)}`)
end)

-- `reply` hears why not.
local function give_cash(from, to, amount: number, reply: (string) -> ())
	if to == from then
		return reply(L("error.same_person"))
	end
	if from.metadata.cuffed then
		return reply(L("error.cuffed"))
	end
	if from.metadata.isDead or not XEL.cooldown(from.source, "givecash", 1) then
		return
	end
	if not from:isNear(to, Config.money.giveDistance) then
		return reply(L("error.too_far"))
	end
	local ok, why = from:transferMoney(to, "cash", amount, "handed over")
	if not ok then
		return reply(L("error." .. tostring(why)))
	end
	from:notify(L("cash.gave", { amount = XEL.money(amount), name = to.fullname }), "success")
	to:notify(L("cash.got", { amount = XEL.money(amount), name = from.fullname }), "info")
end

XEL.registerCommand("givecash", {
	help = "Hand cash to someone next to you",
	playersOnly = true,
	args = { PLAYER, AMOUNT },
}, function(ctx, a)
	give_cash(ctx.player, a.player, a.amount, ctx.reply)
end)

-- The same from the menu on a person. An item is given from the inventory.
XEL.registerAction("givecash", {
	label = function() return L("cash.give") end,
	icon = "cash",
	everyone = true,
	target = "player",
	when = "up",
	reach = Config.money.giveDistance,
	order = 20,
}, function(from, to)
	local function reply(text: string)
		from:notify(text, "error")
	end
	local has = from:getMoney("cash")
	if has < 1 then
		return reply(L("error.not_enough_money"))
	end
	local form = from:input({
		title = L("cash.give"),
		fields = { { name = "amount", label = L("cash.amount", { cash = XEL.money(has) }), type = "number", min = 1, max = has, required = true } },
	})
	if form and to.source then
		give_cash(from, to, form.amount, reply)
	end
end)

-- Back to the list, standing still for a few seconds first: nobody leaves a fight,
-- a car or an arrest with a word.
local logging_out = {}

XEL.registerCommand("logout", { help = "Back to your characters", playersOnly = true }, function(ctx)
	local source, me = ctx.source, ctx.player
	local s = Core.sessions[source]
	local c = s and s.character
	if not c or logging_out[source] then
		return
	end
	local function why_not(): string?
		local p, held = player(source), Core.sessionsApi.held(s)
		if held == "down" then
			return L("error.is_down")
		elseif held == "cuffed" then
			return L("error.cuffed")
		elseif p and type(p.car) == "table" then
			return L("error.not_in_car")
		elseif held == "fight" then
			return L("logout.fight", { seconds = Core.sessionsApi.fightLeft(s) })
		end
		return nil
	end
	local no = why_not()
	if no then
		return ctx.reply(no)
	end
	local seconds = math.max(0, tonumber(Config.characters.logoutSeconds) or 0)
	if seconds > 0 then
		local from = me:position()
		-- Standing still is the only way: no key stops it, a step does, at once.
		local function moved()
			local at = me:position()
			return from ~= nil and at ~= nil and XEL.distance(from, at) > 0.5
		end
		logging_out[source] = true
		local done
		if Config.characters.logoutBar == false then
			local till = now() + seconds
			repeat
				XEL.wait(200)
				done = now() >= till
			until done or moved() or Core.sessions[source] ~= s or s.character ~= c
		else
			done = me:progress({ label = L("logout.progress"), ms = seconds * 1000, cancel = false, stop = moved })
		end
		logging_out[source] = nil
		-- A long wait: still them, still the same character, still where they were?
		if Core.sessions[source] ~= s or s.character ~= c then
			return
		end
		if not done or moved() then
			return
		end
		no = why_not()
		if no then
			return me:notify(no, "warning")
		end
	end
	Core.sessionsApi.logout(source)
end)

XEL.registerCommand("hudzone", {
	help = "Moves the HUD in from the edges, to match your game's own safe zone setting",
	playersOnly = true,
	args = { { name = "percent", type = "int", min = 0, max = 100 } },
}, function(ctx, a)
	ctx.player:setMeta("hudZone", a.percent / 100)
end)

-- For games without the page (no WebView2, or Linux without it): the same choices in chat.
XEL.registerCommand("char", {
	help = "Choose or make a character without the page",
	playersOnly = true,
	allowUnloaded = true,
	args = {
		{ name = "action", type = "string", optional = true, help = "a number from the list, or new" },
		{ name = "details", type = "text", optional = true, help = "for new: First Last YYYY-MM-DD m|f" },
	},
}, function(ctx, a)
	local s = Core.sessions[ctx.source]
	if not s or s.stage ~= "choosing" then
		return ctx.reply(L("char.not_now"))
	end
	local n = XEL.int(a.action)
	if n and s.list[n] then
		return Core.sessionsApi.choose(ctx.source, s.list[n].citizenid)
	end
	if a.action == "new" and a.details then
		local first, last, dob, sex = a.details:match("^(%S+)%s+(%S+)%s+(%d+%-%d+%-%d+)%s+([mf])$")
		if not first then
			return ctx.reply("/char new First Last YYYY-MM-DD m|f")
		end
		local model -- one that is whole as it is: nobody chooses a face in a chat
		for _, m in Config.models[sex] do
			model = model or (not m.made and m.id) or nil
		end
		return Core.sessionsApi.create(ctx.source, {
			firstname = first,
			lastname = last,
			dob = dob,
			sex = sex,
			nationality = "American",
			model = model or Config.models[sex][1].id,
		})
	end
	for i, c in s.list do
		ctx.reply(`{i}. {c.fullname}, {c.job}`)
	end
	ctx.reply(L("char.help"))
end)

---------------------------------------------------------------------------
-- Staff: people
---------------------------------------------------------------------------

staff("playerinfo", "Everything about a player", { PLAYER }, function(ctx, a)
	local p = a.player
	ctx.reply(`#{p.source} {p.name}: {p.fullname} ({p.citizenid}), born {p.dob}, group {p.group}{is_admin(p.source) and " (admin of the server)" or ""}`)
	ctx.reply(`Job {p.job.name} {p.job.grade.level} ({p.job.onDuty and "on" or "off"} duty), gang {p.gang.name} {p.gang.grade.level}`)
	ctx.reply(`Cash {XEL.money(p.money.cash)}, bank {XEL.money(p.money.bank)}, dirty {XEL.money(p.money.dirty)}`)
end)

staff("setgroup", "Set a player's staff group", { PLAYER, { name = "group", type = "string" } }, function(ctx, a)
	-- Nobody hands out a group above their own.
	local groups = Core.shared.groups
	local wanted = groups[a.group]
	if not ctx.isConsole and not is_admin(ctx.source) then
		local mine = groups[ctx.player.group]
		local theirs = groups[a.player.group]
		if not wanted or not mine or wanted.level > mine.level or (theirs and theirs.level > mine.level) or is_admin(a.player.source) then
			return ctx.reply(L("error.not_allowed"))
		end
	end
	local ok, why = Core.characters.setGroup(character(a.player), a.group)
	answer(ctx, ok, why, L("done.group", { name = a.player.fullname, group = a.group }))
end)

staff("setjob", "Give a job", { PLAYER, { name = "job", type = "string" }, { name = "grade", type = "int", min = 0, optional = true } }, function(ctx, a)
	local ok, why = Core.characters.setJob(character(a.player), a.job, a.grade or 0)
	answer(ctx, ok, why, L("done.job", { name = a.player.fullname, job = a.job, grade = a.grade or 0 }))
end)

staff("setgang", "Put someone in a gang", { PLAYER, { name = "gang", type = "string" }, { name = "grade", type = "int", min = 0, optional = true } }, function(ctx, a)
	local ok, why = Core.characters.setGang(character(a.player), a.gang, a.grade or 0)
	answer(ctx, ok, why, L("done.gang", { name = a.player.fullname, gang = a.gang, grade = a.grade or 0 }))
end)

staff("addmoney", "Give money", { PLAYER, ACCOUNT, AMOUNT }, function(ctx, a)
	local ok, why = Core.money.add(character(a.player), a.account, a.amount, "staff", "command")
	answer(ctx, ok, why, `{a.player.fullname}: +{XEL.money(a.amount)} {a.account}`)
end)

staff("removemoney", "Take money", { PLAYER, ACCOUNT, AMOUNT }, function(ctx, a)
	local ok, why = Core.money.remove(character(a.player), a.account, a.amount, "staff", "command")
	answer(ctx, ok, why, `{a.player.fullname}: -{XEL.money(a.amount)} {a.account}`)
end)

staff("setmoney", "Set an account to an amount", { PLAYER, ACCOUNT, { name = "amount", type = "int", min = 0 } }, function(ctx, a)
	local ok, why = Core.money.set(character(a.player), a.account, a.amount, "staff", "command")
	answer(ctx, ok, why, L("done.money", { name = a.player.fullname, account = a.account, amount = XEL.money(a.amount) }))
end)

---------------------------------------------------------------------------
-- Staff: items and vehicles
---------------------------------------------------------------------------

staff("giveitem", "Give items", { PLAYER, { name = "item", type = "string" }, { name = "count", type = "int", min = 1, optional = true } }, function(ctx, a)
	local ok, why = Core.inventory.put(character(a.player).inventory, a.item, a.count or 1)
	answer(ctx, ok, why, `{a.player.fullname}: +{a.count or 1} {a.item}`)
end)

staff("removeitem", "Take items", { PLAYER, { name = "item", type = "string" }, { name = "count", type = "int", min = 1, optional = true } }, function(ctx, a)
	local ok, why = Core.inventory.takeOut(character(a.player).inventory, a.item, a.count or 1)
	answer(ctx, ok, why, `{a.player.fullname}: -{a.count or 1} {a.item}`)
end)

staff("clearinventory", "Empty someone's pockets", { PLAYER }, function(ctx, a)
	local ok, why = Core.inventory.clear(character(a.player).inventory)
	answer(ctx, ok, why, L("done.emptied", { name = a.player.fullname }))
end)

staff("openinv", "Look into someone's pockets", { PLAYER }, function(ctx, a)
	if ctx.isConsole then
		return ctx.reply("Only in the game: it opens on your screen.")
	end
	-- Your own are simply your inventory.
	local ok, why = Core.inventory.open(ctx.source, a.player ~= ctx.player and character(a.player).inventory or nil, true)
	answer(ctx, ok, why, L("done.pockets", { name = a.player.fullname }))
end)

local function unknown_model(name: string): string
	local close = Core.vehicles.like(name)
	return L(#close > 0 and "vehicle.close" or "vehicle.unknown", { name = name:sub(1, 40), list = table.concat(close, ", ") })
end

staff("givevehicle", "Give a vehicle, parked in a garage", {
	PLAYER,
	{ name = "model", type = "string", help = "a name such as tulip, or a hash" },
	{ name = "label", type = "text", optional = true },
}, function(ctx, a)
	local v, why = Core.vehicles.create(character(a.player), a.model, { label = a.label })
	if why == "unknown_model" then
		return ctx.reply(unknown_model(a.model))
	end
	answer(ctx, v, why, v and L("done.owns", { name = a.player.fullname, label = v.label, plate = v.plate, id = v.id, garage = v.garage }))
end)

staff("vehicleinfo", "The papers of the vehicle you are in, or of a plate", { { name = "plate", type = "text", optional = true } }, function(ctx, a)
	local v
	if a.plate then
		v = Core.vehicles.byPlate(a.plate)
	elseif not ctx.isConsole then
		v = Core.vehicles.of(ctx.source)
	end
	if not v then
		return ctx.reply(L("error.not_found"))
	end
	ctx.reply(`Number {v.id}: {v.label}, plate {v.plate}, owner {v.citizenid}, {v.state}, garage {v.garage}`)
end)

staff("impound", "Impound the vehicle you are in, or a number", { { name = "number", type = "int", min = 1, optional = true } }, function(ctx, a)
	local v = not ctx.isConsole and Core.vehicles.of(ctx.source)
	local id = a.number or (v and v.id)
	if not id then
		return ctx.reply(L("error.not_found"))
	end
	local ok, why = Core.vehicles.impound(id, nil, "staff")
	answer(ctx, ok, why, L("done.impounded", { id = id }))
end)

staff("car", "Bring any vehicle of the game here: car, boat, plane, helicopter", {
	{ name = "model", type = "string", help = "a name such as thrax or maverick, or a hash" },
}, function(ctx, a)
	if ctx.isConsole then
		return
	end
	local v, why = Core.vehicles.spawn(ctx.source, a.model)
	if why == "unknown_model" then
		return ctx.reply(unknown_model(a.model))
	end
	answer(ctx, v, why, v and L("done.car", { label = v.label }))
end)

staff("dv", "Take cars away: yours or the nearest one, or all of them around you", {
	{ name = "radius", type = "int", min = 1, max = 500, optional = true, help = "metres" },
}, function(ctx, a)
	if ctx.isConsole then
		return
	end
	local count, last = Core.vehicles.takeAway(ctx.source, a.radius)
	if a.radius then
		-- The game's own traffic and parked cars, where the platform can (build 193).
		local street = Core.life.clearStreet(ctx.source, a.radius)
		if street > 0 then
			count = (count or 0) + street
		end
	end
	if not count then
		return ctx.reply(L("error." .. tostring(last)))
	end
	if a.radius then
		ctx.reply(L("dv.many", { count = count }))
	else
		ctx.reply(last and L("dv.garage", last) or L("dv.gone"))
	end
	log(ctx, L("done.taken", { count = count }))
end)

staff("deletevehicle", "Take a vehicle from its owner for good", { { name = "number", type = "int", min = 1 } }, function(ctx, a)
	local ok, why = Core.vehicles.delete(a.number)
	answer(ctx, ok, why, L("done.deleted", { id = a.number }))
end)

---------------------------------------------------------------------------
-- Staff: the body and the map
---------------------------------------------------------------------------

staff("revive", "Bring someone back", { { name = "player", type = "player", optional = true } }, function(ctx, a)
	local p = a.player or ctx.player
	if p then
		local ok, why = Core.life.revive(p.source)
		answer(ctx, ok, why, L("done.revived", { name = p.fullname }))
	end
end)

staff("suicide", "Put someone down, to try what happens then", { { name = "player", type = "player", optional = true } }, function(ctx, a)
	local p = a.player or ctx.player
	if p then
		net.emit(p.source, "xel:body:kill")
		answer(ctx, true, nil, L("done.down", { name = p.fullname }))
	end
end)

staff("heal", "Full health, no hunger or thirst", { { name = "player", type = "player", optional = true } }, function(ctx, a)
	local p = a.player or ctx.player
	if not p then
		return
	end
	local ok, why = Core.life.heal(p.source)
	if ok then
		local c = character(p)
		Core.characters.setMeta(c, "hunger", 100)
		Core.characters.setMeta(c, "thirst", 100)
	end
	answer(ctx, ok, why, L("done.healed", { name = p.fullname }))
end)

-- Only their game knows where they put it.
staff("wp", "Go to the waypoint on your map", {}, function(ctx)
	if not ctx.player then
		return ctx.reply(L("error.offline"))
	end
	net.emit(ctx.source, "xel:body:waypoint", L("error.no_waypoint"))
end)

-- "2,188" as maps write it, for 2188. No coordinate has more than five digits before the point.
local function coordinate(word: string): number?
	return tonumber((word:gsub("^([-+]?%d%d?),(%d%d%d%.?%d*)$", "%1%2")))
end

-- Coordinates as people have them: "1200 -350", "1200, -350, 12", "vector3(1200, -350, 12)", what /coords says
-- ("x = 1200.00, y = -350.00, z = 12.00") or a map on the web ("X: 1,200, Y: -350"). The point, and whether its height
-- was given.
local function read_point(text: string): (any, boolean)
	text = text:lower():gsub("\u{2212}", "-"):gsub("vec%a*%d", " "):gsub("[%(%)%[%]{};]", " ")
	if text:find("[xyz]%s*[:=]") then
		local at = {}
		for axis, value in text:gmatch("([xyz])%s*[:=]%s*([^xyz:=]*)") do
			at[axis] = coordinate(value:match("^(.-)[%s,]*$")) or false
		end
		return Core.point({ x = at.x, y = at.y, z = if at.z == nil then 0 else at.z }), at.z ~= nil
	end
	-- Between spaces first: a comma inside a word can be the one of "2,188". Else every comma is between two numbers.
	for _, between in { "%S+", "[^%s,]+" } do
		local n = {}
		for word in text:gmatch(between) do
			word = word:match("^,*(.-),*$")
			if word ~= "" then
				table.insert(n, coordinate(word) or false)
			end
		end
		local at = (#n == 2 or #n == 3) and Core.point({ x = n[1], y = n[2], z = if #n == 3 then n[3] else 0 })
		if at then
			return at, #n == 3
		end
	end
	return nil, false
end

staff("tpcoords", "Go to coordinates: x y, or x y z", { { name = "place", type = "text", max = 100 } }, function(ctx, a)
	if not ctx.player then
		return ctx.reply(L("error.offline"))
	end
	local at, high = read_point(a.place)
	if not at then
		return ctx.reply(L("error.bad_coords"))
	end
	local go = if high then Core.life.teleport else Core.life.toGround
	local ok, why = go(ctx.source, at)
	answer(ctx, ok, why, L("done.coords", { x = string.format("%.1f", at.x), y = string.format("%.1f", at.y) }))
end)

staff("repair", "Repair the vehicle you drive", {}, function(ctx)
	if not ctx.player then
		return ctx.reply(L("error.offline"))
	end
	net.emit(ctx.source, "xel:body:repair", { done = L("repair.done"), no = L("repair.no") })
	log(ctx, L("done.repair"))
end)

local function go_to(ctx, a)
	local at = a.player:position()
	if not ctx.isConsole and at then
		local ok, why = Core.life.teleport(ctx.source, at)
		answer(ctx, ok, why, L("done.went", { name = a.player.fullname }))
	end
end
staff("tpto", "Go to a player", { PLAYER }, go_to)
staff("goto", "Go to a player (/tpto)", { PLAYER }, go_to)

-- The server keeps whether it turned it on (`s.noclip`), so that a game can't log anything it didn't ask for,
-- and the next /noclip after the game stopped it by itself turns it on again.
staff("noclip", "Fly through everything; again to land", {}, function(ctx)
	local s = not ctx.isConsole and Core.sessions[ctx.source]
	if not s or not ctx.player then
		return ctx.reply("Only in the game, as a character.")
	end
	s.noclip = if s.noclip then nil else true
	log(ctx, L(if s.noclip then "done.noclip_on" else "done.noclip_off"))
	local words = {}
	for _, k in { "on", "off", "none", "refused", "stuck" } do
		words[k] = L("noclip." .. k)
	end
	net.emit(ctx.source, "xel:body:noclip", s.noclip == true, { speeds = Config.noclip, words = words })
end)

-- Their game put noclip off by itself: stuck in the air, the platform took it back, none there, back to the characters.
local NOCLIP_STOPS = { stuck = true, lost = true, refused = true, none = true, unloaded = true }
net.on("xel:body:noclipStopped", function(source, why)
	local s = Core.sessions[source]
	if not s or not s.noclip or not NOCLIP_STOPS[why] then
		return
	end
	s.noclip = nil
	local p = XEL.getPlayer(source)
	Core.staffSaid(`#{source} {p and p.fullname or "?"}`, L("done.noclip_stopped", { why = why }))
end)

staff("tphere", "Bring a player to you", { PLAYER }, function(ctx, a)
	local at = not ctx.isConsole and ctx.player:position()
	if at then
		local ok, why = Core.life.teleport(a.player.source, at)
		answer(ctx, ok, why, L("done.brought", { name = a.player.fullname }))
	end
end)

staff("coords", "Where you stand, ready to paste in a config", {}, function(ctx)
	local at = not ctx.isConsole and ctx.player:position()
	if at then
		ctx.reply(string.format("x = %.2f, y = %.2f, z = %.2f", at.x, at.y, at.z))
	end
end)

-- The server knows where they stand, their game the way they face: asked for it.
local spot_asked = {} -- source -> until when the answer is taken

staff("startspot", "Players choosing a character stand where you stand, facing your way", {}, function(ctx)
	if not ctx.isConsole then
		spot_asked[ctx.source] = now() + 10
		net.emit(ctx.source, "xel:body:askHeading")
	end
end)

net.on("xel:body:heading", function(source, heading)
	local until_ = spot_asked[source]
	spot_asked[source] = nil
	local p = player(source)
	local at = p and Core.point(p.pos)
	local me = XEL.getPlayer(source)
	heading = tonumber(heading)
	if not until_ or now() > until_ or not at or not me or not me:can("command.startspot") then
		return
	end
	if not heading or heading ~= heading or math.abs(heading) > 720 then
		return
	end
	Core.startSpot = { at = at, heading = heading % 360 }
	Core.setSetting("startspot", Core.startSpot)
	print(string.format("#%d %s put the character screen at %.2f, %.2f, %.2f facing %.1f", source, me.name, at.x, at.y, at.z, heading % 360))
	me:notify("The character screen is here now.", "success")
end)

staff("startwait", "Players choosing a character wait where you stand, out of the camera's picture; /startwait clear: behind the camera again", {
	{ name = "clear", type = "string", optional = true, help = "clear" },
}, function(ctx, a)
	if a.clear == "clear" then
		Core.startWait = nil
		Core.setSetting("startwait", nil)
		return answer(ctx, true, nil, L("done.wait_off"))
	end
	local at = not ctx.isConsole and ctx.player:position()
	if at then
		Core.startWait = { x = at.x, y = at.y, z = at.z }
		Core.setSetting("startwait", Core.startWait)
		answer(ctx, true, nil, L("done.wait_on"))
	end
end)

staff("setspawn", "New characters start where you stand", {}, function(ctx)
	local at = not ctx.isConsole and ctx.player:position()
	if at then
		Core.spawnPoint = { x = at.x, y = at.y, z = at.z }
		Core.setSetting("spawn", Core.spawnPoint)
		answer(ctx, true, nil, L("done.start"))
	end
end)

staff("broadcast", "A notice to everyone", { { name = "text", type = "text" } }, function(ctx, a)
	net.emit(-1, "xel:ui:notify", { text = a.text, type = "info", title = L("announce"), ms = 12000 })
	log(ctx, L("done.announced", { text = a.text }))
end)

-- Kept where they stand, until said again: they talk, write and use their phone, they
-- don't walk or fight. It ends when they leave or go back to their characters.
staff("freeze", "Keep someone where they stand; again to let them go", { PLAYER }, function(ctx, a)
	local s = Core.sessions[a.player.source]
	if not s then
		return
	end
	if not Core.outranks(ctx.source, a.player) then
		return ctx.reply(L("error.not_allowed"))
	end
	s.frozen = if s.frozen then nil else true
	net.emit(a.player.source, "xel:body:freeze", s.frozen == true)
	Core.tell(a.player.source, if s.frozen then "freeze.on" else "freeze.off", nil, if s.frozen then "warning" else "info")
	answer(ctx, true, nil, L(if s.frozen then "done.frozen" else "done.unfrozen", { name = a.player.fullname }))
end)

-- A word from the staff to one player: a notice, and a line in their chat to read again.
staff("dm", "A private message from the staff", { PLAYER, { name = "text", type = "text", max = 200 } }, function(ctx, a)
	local text = XEL.trim(a.text)
	if text == "" then
		return
	end
	local line = L("dm.from", { text = text })
	XEL.notify(a.player.source, line, "info", 12000)
	net.emit(a.player.source, "chat:add", { kind = "system", text = line })
	answer(ctx, true, nil, L("done.message", { name = a.player.fullname, text = text }))
end)

---------------------------------------------------------------------------
-- Staff: places
---------------------------------------------------------------------------

local function list_types(): string
	local list = {}
	for type_, t in Core.places.types do
		if not t.retired or #Core.places.list(type_) > 0 then
			table.insert(list, type_)
		end
	end
	table.sort(list)
	return table.concat(list, ", ")
end

local place_help = {
	"/place alone, in the game: a menu for all of this",
	"/place add <type> <name> [label]: a place where you stand",
	"/place set <number> <setting> <value>: e.g. job police, radius 3, stock general (no value: removes it)",
	"/place city [kind] [remove]: the city's own shops of a kind, all at once",
	"/place list [type], /place remove <number>, /place goto <number>",
}

XEL.registerCommand("place", {
	help = "Put banks, garages, shops... on the map",
	permission = "command.place",
	args = {
		{ name = "action", type = "string", optional = true, help = "add, set, list, remove, goto or city" },
		{ name = "what", type = "string", optional = true },
		{ name = "name", type = "string", optional = true },
		{ name = "rest", type = "text", optional = true },
	},
}, function(ctx, a)
	if not Core.ready then
		return
	end
	if not a.action and ctx.player then
		return Core.admin.places(ctx.player)
	end
	if a.action == "add" and a.what and a.name then
		if not Core.places.types[a.what] then
			return ctx.reply(`No resource uses the type "{a.what}". Types: {list_types()}`)
		end
		local at = not ctx.isConsole and ctx.player:position()
		if not at then
			return ctx.reply("Stand where you want it.")
		end
		local name, heading, dealer, spot = a.name, nil, nil, 1
		if a.what == "vehiclespawn" or a.what == "showroom" then
			-- A spot keeps the way they face: vehicles appear pointing there.
			local me = player(ctx.source)
			heading = me and tonumber(me.heading)
			-- "dealer": a spot of the nearest dealership, the first or the second of its two.
			if name == "dealer" then
				local least = 100
				for _, d in Core.places.list("dealership") do
					local far = XEL.distance(d, at)
					if far <= least then
						dealer, least = d.name, far
					end
				end
				if not dealer then
					return ctx.reply(L("error.no_dealer"))
				end
				local taken = {}
				for _, s in Core.places.list("vehiclespawn") do
					taken[s.name] = true
				end
				if a.what == "showroom" or not taken[dealer] then
					name = dealer
				elseif not taken[dealer .. "-2"] then
					name, spot = dealer .. "-2", 2
				else
					return ctx.reply(L("error.spots_full", { name = dealer }))
				end
			end
		end
		local p, why = Core.places.add({ type = a.what, name = name, label = a.rest, x = at.x, y = at.y, z = at.z, heading = heading })
		if p and dealer and a.what == "vehiclespawn" then
			ctx.reply(L("done.dealer_spot", { spot = spot, name = dealer }))
		end
		if p then
			local fields = Core.places.types[a.what].fields
			if fields then
				for name, help in fields do
					ctx.reply(`Setting: /place set {p.id} {name} <value> ({help})`)
				end
			end
		end
		return answer(ctx, p, why, p and L("done.place", { id = p.id, type = p.type, label = p.label }))
	end
	local id = XEL.int(a.what)
	if a.action == "set" and id and a.name then
		local value: any = a.rest
		if value ~= nil then
			value = tonumber(value) or (if value == "true" then true elseif value == "false" then false else value)
		end
		local ok, why = Core.places.setData(id, a.name, value)
		return answer(ctx, ok, why, L("done.place_set", { id = id, key = a.name, value = tostring(value) }))
	elseif a.action == "remove" and id then
		local ok, why = Core.places.remove(id)
		return answer(ctx, ok, why, L("done.place_removed", { id = id }))
	elseif a.action == "goto" and id and not ctx.isConsole then
		for _, p in Core.places.list() do
			if p.id == id then
				return answer(ctx, Core.life.teleport(ctx.source, p), nil, L("done.place_went", { id = id }))
			end
		end
		return ctx.reply(L("error.not_found"))
	elseif a.action == "list" then
		local list = Core.places.list(a.what)
		for i, p in list do
			if i > 40 then
				ctx.reply(`... and {#list - 40} more: give a type`)
				break
			end
			ctx.reply(string.format("%d %s %s \"%s\" at %.0f, %.0f, %.0f", p.id, p.type, p.name, p.label, p.x, p.y, p.z))
		end
		return ctx.reply(`{#list} places. Types: {list_types()}`)
	end
	if a.action == "city" then
		for _, kind in Core.cityShops.kinds() do
			if kind.id == a.what then
				if a.name == "remove" then
					return answer(ctx, true, nil, L("done.city_removed", { count = Core.cityShops.remove(kind), kind = kind.id }))
				end
				return answer(ctx, true, nil, L("done.city_put", { count = Core.cityShops.put(kind), kind = kind.id }))
			end
		end
		for _, kind in Core.cityShops.kinds() do
			ctx.reply(`{kind.id}: {#kind.at - #Core.cityShops.look(kind)} of {#kind.at} have a place`)
		end
		return
	end
	for _, line in place_help do
		ctx.reply(line)
	end
	ctx.reply("Types: " .. list_types())
end)

local zone_help = {
	"/zone alone, in the game: a menu to draw zones and for all of this",
	"/zone list, /zone show <name>, /zone hide",
	"/zone rename <name> <new name>, /zone remove <name>",
}

XEL.registerCommand("zone", {
	help = "Draw areas on the ground for scripts",
	permission = "command.place", -- whoever puts places down draws zones
	args = {
		{ name = "action", type = "string", optional = true, help = "list, show, hide, rename or remove" },
		{ name = "name", type = "string", optional = true },
		{ name = "new", type = "string", optional = true },
	},
}, function(ctx, a)
	if not Core.ready then
		return
	end
	if not a.action and ctx.player then
		return Core.admin.zones(ctx.player)
	end
	local z = a.name and Core.zones.byName(a.name:lower())
	if a.action == "list" then
		local list = Core.zones.list()
		for i, one in list do
			if i > 40 then
				ctx.reply(`... and {#list - 40} more`)
				break
			end
			local at = Core.zones.middle(one.zone)
			ctx.reply(string.format("%s (%s) at %.0f, %.0f, %.0f", one.name, one.zone.kind, at.x, at.y, at.z))
		end
		return ctx.reply(`{#list} zones`)
	elseif a.action == "hide" and not ctx.isConsole then
		return Core.zones.show(ctx.source, nil)
	elseif (a.action == "show" and not ctx.isConsole or a.action == "remove" or a.action == "rename" and a.new) and a.name then
		if not z then
			return ctx.reply(L("error.not_found"))
		elseif a.action == "show" then
			return Core.zones.show(ctx.source, z)
		elseif a.action == "remove" then
			local ok, why = Core.zones.remove(z.id)
			return answer(ctx, ok, why, L("done.zone_removed", { name = z.name }))
		end
		local old = z.name
		local ok, why = Core.zones.rename(z.id, a.new)
		return answer(ctx, ok, why, L("done.zone_renamed", { old = old, name = z.name }))
	end
	for _, line in zone_help do
		ctx.reply(line)
	end
end)

---------------------------------------------------------------------------
-- The server's owner
---------------------------------------------------------------------------

staff("ped", "Look like anyone in the game; with nothing, like yourself again", {
	{ name = "name", type = "string", optional = true, help = "a name of config/peds.luau, or a hash" },
}, function(ctx, a)
	if ctx.isConsole then
		return
	end
	local own = character(ctx.player)
	local model, preset = own.model, own.preset
	if a.name then
		preset = nil
		local hex = a.name:lower():gsub("^0x", "")
		model = Config.peds[a.name:lower()] or (#hex == 16 and hex:match("^%x+$"))
	end
	if not model then
		return ctx.reply(L("ped.unknown", { name = (a.name or ""):sub(1, 60) }))
	end
	net.emit(ctx.source, "xel:body:look", model, preset)
	set_timeout(8000, function()
		Core.weapons.again(ctx.source)
	end)
end)

XEL.registerCommand("admin", {
	help = "The staff's menu",
	permission = "command.admin",
	playersOnly = true,
}, function(ctx)
	if Core.ready then
		Core.admin.open(ctx.player)
	end
end)

staff("saveall", "Save every character now", {}, function(ctx)
	answer(ctx, true, nil, L("done.saved", { count = Core.life.saveAll() }))
end)

staff("xel", "The state of the framework", {}, function(ctx)
	local playing, choosing = 0, 0
	for _, s in Core.sessions do
		if s.character then
			playing += 1
		else
			choosing += 1
		end
	end
	ctx.reply(`XEL {Core.version}: {playing} playing, {choosing} joining or choosing`)
	ctx.reply(`Database: {Core.db.healthy and "working" or "NOT SAVING"}, {Core.db.waiting()} changes waiting, {Core.db.lost} given up`)
	ctx.reply(`{#Core.places.list()} places. Place types: {list_types()}`)
	for _, line in Core.versions.news() do
		ctx.reply(line)
	end
	for _, line in Platform.lines() do
		ctx.reply(line)
	end
end)
