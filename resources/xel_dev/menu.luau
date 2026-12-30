-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The dev menu: /dev, or /admin, Dev mode.

local say = Dev.say
local record = Dev.record

-- A menu that comes back after each choice, until they close it. lines(): {{label, run, ...}}. A run that gives "close"
-- closes it, and the menus it is in; "back" closes this one.
function Dev.loop(p, title, lines, subtitle): string?
	local at = 1
	while Dev.may(p) do
		local list, items = lines(), {}
		for i, line in list do
			items[i] = { label = line.label, description = line.description, right = line.right, icon = line.icon, disabled = line.disabled, value = i }
		end
		local choice = p:menu({
			title = if type(title) == "function" then title() else title,
			subtitle = if type(subtitle) == "function" then subtitle() else subtitle,
			items = items, at = math.min(at, #items),
		})
		local line = choice and list[choice]
		if not line then
			return nil
		end
		at = choice
		local then_ = if Dev.may(p) then line.run() else "close"
		if then_ == "close" then
			return "close"
		elseif then_ == "back" then
			return nil -- what this menu was about is gone
		end
	end
	return "close"
end
local loop = Dev.loop

local function nothing() end
local function sure(p, title: string, text: string): boolean
	return p:confirm(title, text) == true and Dev.may(p)
end

---------------------------------------------------------------------------

local function tests(p)
	return loop(p, say("tests"), function()
		local lines = {}
		for _, t in Dev.tests() do
			table.insert(lines, { label = t.label, description = t.about, right = t.script ~= "xel_dev_tests" and t.script or nil, icon = "right", run = function()
				Dev.run(p, t)
			end })
		end
		if #lines == 0 then
			table.insert(lines, { label = say("testsNone"), disabled = true, run = nothing })
		end
		table.insert(lines, { label = say("testsAgain"), description = say("testsAgainAbout"), icon = "gear", run = function()
			p:notify(Dev.turn(p, "restart", "xel_dev_tests"))
		end })
		return lines
	end)
end

local function one_error(p, e)
	return loop(p, e.name, function()
		return {
			{ label = Dev.cut(e.text, 200), description = `{e.side}, {say("times", { n = e.count, t = Dev.clock(e.last) })}`, disabled = true, run = nothing },
			{ label = say("print"), icon = "paper", run = function()
				print(`[{e.name}, {e.side}] {e.count}x, {Dev.clock(e.first)} - {Dev.clock(e.last)}\n{e.text}`)
				p:notify(say("printed"), "success")
			end },
			{ label = `{say("restart")}: {e.name}`, icon = "gear", disabled = e.name == "xel_core" or e.name == "xel_dev", run = function()
				p:notify(Dev.turn(p, "restart", e.name))
			end },
			{ label = say("forget"), icon = "trash", run = function()
				Dev.forget(e)
				return "back"
			end },
		}
	end, e.side)
end

local function errors(p)
	return loop(p, say("errors"), function()
		local list, lines = Dev.errors(), {}
		for i = #list, math.max(1, #list - 39), -1 do
			local e = list[i]
			table.insert(lines, { label = e.name, description = Dev.cut(e.text, 110), right = e.count > 1 and `{e.count}x` or Dev.clock(e.last), icon = "alert", run = function()
				return one_error(p, e)
			end })
		end
		if #lines == 0 then
			lines[1] = { label = say("errorsNone"), icon = "check", disabled = true, run = nothing }
		else
			table.insert(lines, { label = say("forgetAll"), icon = "trash", run = function()
				for _, e in table.clone(list) do
					Dev.forget(e)
				end
			end })
		end
		if Dev.runs("xel_bug") then
			table.insert(lines, { label = say("bugs"), description = say("bugsAbout"), icon = "paper", run = function()
				net.emit(p.source, "xel:client:run", "bugs")
				return "close"
			end })
		end
		return lines
	end, function() return `{say("errorsAbout")} ({Dev.clock(Dev.began)})` end)
end

-- What comes with the platform.
local PLATFORM = {}
for name in string.gmatch("bug car car-tools chat crash crews dialogs events flight god moderation passive peds playerblips race radio roster save "
	.. "sprint stats target traffic traffic-cleanup voice waypoint weapons world", "%S+") do
	PLATFORM[name] = true
end

-- Scripts can be turned as one likes; the core takes everyone's character with it, and the platform's own may be needed.
local function agreed(p, name: string, verb: string): boolean
	if name == "xel_core" then
		return sure(p, say("sure", { name = `{say(verb)}: {name}` }), say("sureCore"))
	elseif PLATFORM[name] and verb ~= "start" then
		return sure(p, say("sure", { name = `{say(verb)}: {name}` }), say("sureOther"))
	end
	return true
end

local function turn(p, verb: string, name: string): string?
	if not agreed(p, name, verb) then
		return nil
	elseif name == "xel_core" or name == "xel_dev" then
		-- This menu goes with it.
		Dev.log(p, `{verb} {name}`)
		execute(`{verb == "start" and "ensure" or verb} {name}`)
		return "close"
	end
	p:notify(Dev.turn(p, verb, name))
	return nil
end

local function one_script(p, name: string)
	return loop(p, name, function()
		local up, lines = Dev.runs(name), {}
		if up then
			table.insert(lines, { label = say("restart"), icon = "gear", run = function() return turn(p, "restart", name) end })
			table.insert(lines, { label = say("stop"), icon = "cross", run = function() return turn(p, "stop", name) end })
		else
			table.insert(lines, { label = say("start"), icon = "right", run = function() return turn(p, "start", name) end })
		end
		for _, e in Dev.errors() do
			if e.name == name then
				table.insert(lines, { label = Dev.cut(e.text, 80), right = `{e.count}x`, icon = "alert", run = function() return one_error(p, e) end })
			end
		end
		return lines
	end, function() return say(Dev.runs(name) and "runs" or "stopped") end)
end

local function scripts(p)
	return loop(p, say("scripts"), function()
		local lines = { { label = say("another"), description = say("anotherAbout"), icon = "plus", run = function()
			local form = p:input({ title = say("another"), fields = { { name = "name", label = say("name"), type = "text", min = 1, max = 64, required = true } } })
			local name = form and form.name
			if name and not Dev.goodName(name) then
				return p:notify(say("badName"), "error")
			end
			return name and turn(p, "start", name) or nil
		end } }
		for _, r in Dev.scripts() do
			local bad = Dev.errorsOf(r.name, 0)
			table.insert(lines, { label = r.name, right = say(r.runs and "runs" or "stopped"), icon = if bad > 0 then "alert" elseif r.runs then "check" else "cross",
				run = function() return one_script(p, r.name) end })
		end
		return lines
	end)
end

---------------------------------------------------------------------------

local function me(p)
	return loop(p, say("me"), function()
		local lines = {}
		local function line(label: string, icon: string?, run, about: string?, right: string?)
			table.insert(lines, { label = label, icon = icon, run = run, description = about, right = right })
		end
		local held = XEL.call("dev.state", p.citizenid)
		if held then
			line(say("putBack"), "check", function()
				local ok, why = XEL.call("dev.restore", p.citizenid)
				Dev.log(p, "everything put back")
				p:notify(if ok then say("putDone") else say("putFailed", { why = tostring(why) }), if ok then "success" else "error")
			end, say("putBackAbout", { t = Dev.clock(held.since) }))
			line(say("dontPut"), "trash", function()
				XEL.call("dev.forget", p.citizenid)
			end, say("dontPutAbout"))
		else
			line(say("remember"), "star", function()
				local ok, why = XEL.call("dev.remember", p.citizenid)
				Dev.log(p, "remembered as they are")
				p:notify(if ok then say("remembered") else say("putFailed", { why = tostring(why) }), if ok then "success" else "error")
			end, say("rememberAbout"))
		end
		line(say("kit"), "bag", function()
			local got = {}
			for _, thing in Config.kit do
				if p:addItem(thing[1], thing[2]) then
					table.insert(got, thing[1])
				end
			end
			if Config.cash > 0 and p:addMoney("cash", Config.cash, "Dev: test kit") then
				table.insert(got, XEL.money(Config.cash))
			end
			Dev.log(p, "took the test kit")
			p:notify(say("kitDone", { list = #got > 0 and table.concat(got, ", ") or say("nothing") }), "success")
		end)
		line(say("hungry"), "food", function()
			p:setMeta("hunger", 5)
			p:setMeta("thirst", 5)
		end)
		line(say("fed"), "water", function()
			p:setMeta("hunger", 100)
			p:setMeta("thirst", 100)
		end)
		if p.metadata.isDead then
			line(say("up"), "medkit", function() p:revive() end)
		else
			line(say("downNow"), "bandage", function() XEL.call("dev.down", p.citizenid) end)
		end
		line(say("cuffs"), "cuffs", function() p:setMeta("cuffed", not p.metadata.cuffed) end, nil, say(p.metadata.cuffed and "on" or "off"))
		line(say("fillWheel"), "gun", function() call("xel_core", "fillWheel", p.source) end)
		line(say("emptyHand"), "cross", function() XEL.call("dev.hand", p.citizenid) end)
		return lines
	end)
end

---------------------------------------------------------------------------

local function plain(value): string
	if type(value) == "table" then
		local ok, text = pcall(json.encode, value)
		return ok and text or "?"
	end
	return tostring(value)
end

local function sorted_lines(t): { any }
	local lines = {}
	for k, v in t do
		table.insert(lines, { label = tostring(k), right = Dev.cut(plain(v), 40), description = type(v) == "table" and Dev.cut(plain(v), 160) or nil, disabled = true, run = nothing })
	end
	table.sort(lines, function(a, b) return a.label < b.label end)
	return lines
end

local function person(p, them)
	local function part(key: string, rows)
		return { label = say(key), icon = "right", run = function()
			return loop(p, `{them.fullname}: {say(key)}`, function()
				local lines = rows()
				if #lines == 0 then
					lines[1] = { label = say("empty"), disabled = true, run = nothing }
				end
				return lines
			end)
		end }
	end
	return loop(p, them.fullname, function()
		return {
			part("who", function()
				local at = them.source and record(them.source) or {}
				return sorted_lines({ source = them.source or "-", name = them.name, citizenid = them.citizenid, group = them.group, sex = them.sex, zone = at.zone, ping = at.ping,
					job = them.job.name, grade = them.job.grade.level, duty = them.job.onDuty, gang = them.gang.name, position = at.pos and string.format("%.1f %.1f %.1f", at.pos.x, at.pos.y, at.pos.z) })
			end),
			part("money", function() return sorted_lines(them.money) end),
			part("metadata", function() return sorted_lines(them.metadata) end),
			part("pockets", function()
				local lines, inv = {}, them:getInventory()
				for _, item in inv and inv.items or {} do
					table.insert(lines, { label = `{item.slot}. {item.name}`, right = `{item.count}x`, description = item.metadata and Dev.cut(plain(item.metadata), 160) or nil, disabled = true, run = nothing })
				end
				return lines
			end),
			{ label = say("all"), icon = "paper", run = function()
				print(`{them.fullname}: {plain({ job = them.job, gang = them.gang, group = them.group, money = them.money, metadata = them.metadata })}`)
				print(`{them.fullname}, pockets: {plain((them:getInventory()))}`)
				p:notify(say("printed"), "success")
			end },
		}
	end, them.source and `#{them.source}` or nil)
end

local function look(p)
	return loop(p, say("look"), function()
		return {
			{ label = say("mine"), icon = "person", run = function() return person(p, p) end },
			{ label = say("nearestPlayer"), icon = "people", run = function()
				local near = XEL.nearbyPlayers(p.source, 50)
				local best, least = nil, math.huge
				for _, other in near do
					local d = XEL.distance(other:position(), p:position())
					if d < least then
						best, least = other, d
					end
				end
				if not best then
					return p:notify(say("nobody"))
				end
				return person(p, best)
			end },
			{ label = say("places"), icon = "pin", run = function()
				return loop(p, say("places"), function()
					local lines = {}
					for _, near in Dev.placesNear(p:position() or { x = 0, y = 0, z = 0 }, 20) do
						local place = near.place
						table.insert(lines, { label = `{place.type} #{place.id}`, right = say("metres", { n = math.floor(near.d + 0.5) }), description = Dev.cut(plain(place.data), 160), icon = "pin", run = function()
							print(plain(place))
							p:teleport({ x = place.x, y = place.y, z = place.z })
						end })
					end
					if #lines == 0 then
						lines[1] = { label = say("empty"), disabled = true, run = nothing }
					end
					return lines
				end, say("go"))
			end },
		}
	end)
end

---------------------------------------------------------------------------

function Dev.open(p)
	local function switch(key: string, what: string, icon: string)
		return { label = say(key), description = say(key .. "About"), right = say(Dev.switched(p, what) and "on" or "off"), icon = icon, run = function()
			Dev.switch(p, what)
		end }
	end
	return loop(p, say("title"), function()
		local held = XEL.call("dev.state", p.citizenid)
		return {
			{ label = say("tests"), description = say("testsAbout"), right = tostring(#Dev.tests()), icon = "check", run = function() return tests(p) end },
			{ label = say("errors"), description = say("errorsAbout"), right = tostring(#Dev.errors()), icon = #Dev.errors() > 0 and "alert" or "check", run = function() return errors(p) end },
			{ label = say("scripts"), description = say("scriptsAbout"), icon = "gear", run = function() return scripts(p) end },
			{ label = say("try"), description = say("tryAbout"), icon = "star", run = function() return Try.open(p) end },
			{ label = say("me"), description = held and say("putBackAbout", { t = Dev.clock(held.since) }) or say("meAbout"), right = held and Dev.clock(held.since) or nil, icon = "person", run = function() return me(p) end },
			{ label = say("look"), description = say("lookAbout"), icon = "search", run = function() return look(p) end },
			switch("panel", "panel", "info"),
			switch("tellErrors", "errors", "alert"),
			switch("watch", "watch", "watch"),
		}
	end, function()
		local n = 0
		for _, r in Dev.scripts() do
			n += r.runs and 1 or 0
		end
		return say("running", { n = n, e = #Dev.errors(), t = Dev.clock(Dev.began) })
	end)
end

-- For /admin: what stands on its line, for who may; nil for everyone else.
provide("line", function(source)
	local p = type(source) == "number" and XEL.getPlayer(source)
	if not p or not Dev.may(p) then
		return nil
	end
	local n = #Dev.errors()
	return if n > 0 then say("errors") .. " " .. n else say(Dev.switched(p, "panel") and "on" or "off")
end)

XEL.registerCommand("dev", {
	help = function() return say("help") end,
	permission = Config.permission,
	playersOnly = true,
	args = { { name = "what", type = "string", optional = true, help = "panel, errors, watch, restart, anim" }, { name = "script", type = "string", optional = true }, { name = "clip", type = "string", optional = true } },
}, function(ctx, args)
	local p = ctx.player
	if not Dev.may(p) then
		return p:notify(say("notNow"), "error")
	elseif args.what == "restart" and args.script then
		if Dev.goodName(args.script) then
			turn(p, "restart", args.script)
		else
			p:notify(say("badName"), "error")
		end
	elseif args.what == "anim" and args.script and args.clip then
		Try.clip(p, { { args.script, args.clip } }, 1)
	elseif args.what == "panel" or args.what == "errors" or args.what == "watch" then
		Dev.switch(p, args.what)
		p:notify(`{say(if args.what == "errors" then "tellErrors" else args.what)}: {say(Dev.switched(p, args.what) and "on" or "off")}`)
	else
		Dev.open(p)
	end
end)
