-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- What can be tried on oneself: gestures, something in the hand, the bag on the back, and how messages and forms look.

local say = Dev.say
local record = Dev.record
Try = {}

local answers = {} -- source -> resolve, for what their game says of a clip

-- Waits. Nil when it plays, else why not. `how`: {once, ms, thing}.
function Try.play(p, dict: string, clip: string, how): string?
	if not Dev.may(p) then
		return "?"
	end
	local real = dict:gsub("{sex}", p.sex == "f" and "female" or "male")
	net.emit(p.source, "xel_dev:play", real, clip, { once = how.once ~= false, ms = how.ms, model = how.model, bone = Config.hand })
	return XEL.await(function(resolve)
		answers[p.source] = resolve
		set_timeout(4000, function()
			resolve("no answer")
		end)
	end)
end
net.on("xel_dev:played", function(source, why)
	local resolve = answers[source]
	answers[source] = nil
	if resolve then
		resolve(type(why) == "string" and why:sub(1, 200) or nil)
	end
end)

function Try.stop(p)
	net.emit(p.source, "xel_dev:stop")
end

-- One clip, and everything that can be changed about it. `list`, `at`: the others, to go on to the next.
function Try.clip(p, list, at: number)
	local how = { once = true, ms = nil, model = nil, thing = nil }
	local function now_() return list[at] end
	local first = now_()
	how.once, how.ms, how.model = first[3] ~= false, first[4], first[5]
	local function play()
		local c = now_()
		local why = Try.play(p, c[1], c[2], how)
		if p.source and why then
			p:notify(say("playsNot", { why = why }), "warning")
		end
	end
	local function kept_at(): number?
		for i, k in Dev.clips do
			if k[1] == now_()[1] and k[2] == now_()[2] then
				return i
			end
		end
		return nil
	end
	play()
	return Dev.loop(p, function() return Dev.cut(now_()[2], 40) end, function()
		local lines = {
			{ label = say("again"), icon = "right", run = play },
			{ label = say("stopIt"), icon = "cross", run = function() Try.stop(p) end },
		}
		if at < #list then
			table.insert(lines, { label = say("next"), right = `{at + 1} / {#list}`, icon = "right", run = function() at += 1 play() end })
		end
		if at > 1 then
			table.insert(lines, { label = say("before"), right = `{at - 1} / {#list}`, icon = "left", run = function() at -= 1 play() end })
		end
		table.insert(lines, { label = say("mode"), right = say(how.once and "once" or "loop"), run = function() how.once = not how.once play() end })
		table.insert(lines, { label = say("length"), right = how.ms and say("seconds", { n = string.format("%.1f", how.ms / 1000) }) or say("whole"), run = function()
			local steps = { 1000, 1500, 2000, 2500, 3000, 4000, 6000 }
			how.ms = if how.ms == nil then steps[1] else steps[(table.find(steps, how.ms) or #steps) + 1]
			play()
		end })
		local thing = nil
		for _, t in Config.things do
			if t[2] == how.model then
				thing = t[1]
			end
		end
		table.insert(lines, { label = say("inHand"), right = how.model and (thing or how.model) or say("nothing"), icon = "bag", run = function()
			local items = { { label = say("nothing"), value = "" } }
			for _, t in Config.things do
				table.insert(items, { label = t[1], right = t[2]:sub(1, 8), value = t[2] })
			end
			table.insert(items, { label = say("model"), value = "type" })
			local choice = p:menu({ title = say("inHand"), items = items })
			if choice == "type" then
				local form = p:input({ title = say("inHand"), fields = { { name = "model", label = say("model"), type = "text", min = 16, max = 16, required = true } } })
				choice = form and form.model:lower():match("^%x+$")
			end
			if choice then
				how.model = choice ~= "" and choice or nil
				play()
			end
		end })
		table.insert(lines, { label = say(kept_at() and "unkeep" or "keep"), icon = "star", run = function()
			local i = kept_at()
			if i then
				table.remove(Dev.clips, i)
			elseif #Dev.clips < 100 then
				local c = now_()
				table.insert(Dev.clips, { c[1], c[2], how.once, how.ms or false, how.model or false })
				p:notify(say("kept"), "success")
			end
			Dev.keep()
		end })
		table.insert(lines, { label = say("line"), description = say("print"), icon = "paper", run = function()
			local c = now_()
			print(string.format('{ dict = "%s", clip = "%s"%s%s%s }', c[1], c[2], how.ms and `, ms = {how.ms}` or "", how.once and ", once = true" or "",
				how.model and `, prop = \{ model = "{how.model}", bone = {Config.hand} }` or ""))
			p:notify(say("printed"), "success")
		end })
		return lines
	end, function() return Dev.cut(now_()[1], 90) end)
end

-- A list of them, and from any the whole list to go through.
local function clips_of(p, title: string, list)
	return Dev.loop(p, title, function()
		local lines = {}
		for i, c in list do
			local short = c[1]:match("([^@]+@[^@]+@[^@]+)$") or c[1]
			table.insert(lines, { label = c[6] or c[2], description = Dev.cut(short, 80), run = function()
				return Try.clip(p, list, i)
			end })
		end
		if #lines == 0 then
			lines[1] = { label = say("keptNone"), disabled = true, run = function() end }
		end
		return lines
	end)
end

-- Where a thing hangs on somebody: only with a platform build that can (props.attach).
local function can_hang(): boolean
	return type(props) == "table" and type(props.attach) == "function" and type(props.detach) == "function"
end
local BONES = { "chest", "neck", "pelvis", "head", "right_hand", "left_hand", "SKEL_Spine3", "SKEL_Spine2" }
local hanging = {} -- source -> prop
local hang = { model = Config.things[1][2], bone = "chest", x = 0, y = -0.2, z = 0, rx = 0, ry = 0, rz = 0 }

local function hang_off(source: number)
	if hanging[source] then
		pcall(props.detach, hanging[source])
		hanging[source] = nil
	end
end
local function hang_on(p)
	hang_off(p.source)
	local called, prop, why = pcall(props.attach, p.source, hang.model, hang.bone, { x = hang.x, y = hang.y, z = hang.z }, { x = hang.rx, y = hang.ry, z = hang.rz })
	if called and prop then
		hanging[p.source] = prop
	else
		p:notify(say("backFailed", { why = tostring(if called then why else prop) }), "error")
	end
end
on("player_left", function(p)
	hanging[p.id], answers[p.id] = nil, nil
end)

local function on_back(p)
	hang_on(p)
	local done = Dev.loop(p, say("back"), function()
		local lines = { { label = say("backOn"), icon = "right", run = function() hang_on(p) end } }
		table.insert(lines, { label = say("bone"), right = hang.bone, run = function()
			hang.bone = BONES[(table.find(BONES, hang.bone) or 0) % #BONES + 1]
			hang_on(p)
		end })
		for _, axis in { { "x", 0.05, 0.5 }, { "y", 0.05, 0.5 }, { "z", 0.05, 0.5 }, { "rx", 15, 180 }, { "ry", 15, 180 }, { "rz", 15, 180 } } do
			local key, by, most = axis[1], axis[2], axis[3]
			local unit = if most == 180 then "°" else " m"
			for _, way in { 1, -1 } do
				table.insert(lines, { label = `{key} {way > 0 and "+" or "-"}`, right = string.format(if most == 180 then "%d" else "%.2f", hang[key]) .. unit, run = function()
					local v = hang[key] + by * way
					hang[key] = if v > most + 0.001 or v < -most - 0.001 then hang[key] else math.floor(v * 100 + 0.5) / 100
					hang_on(p)
				end })
			end
		end
		table.insert(lines, { label = say("line"), description = say("print"), icon = "paper", run = function()
			print(string.format('back = { model = "%s", bone = "%s", offset = { x = %.2f, y = %.2f, z = %.2f }, rotation = { x = %d, y = %d, z = %d } },',
				hang.model, hang.bone, hang.x, hang.y, hang.z, hang.rx, hang.ry, hang.rz))
			p:notify(say("printed"), "success")
		end })
		return lines
	end)
	if p.source then
		hang_off(p.source)
	end
	return done
end

local function screens(p)
	return Dev.loop(p, say("screens"), function()
		local lines = {}
		for _, kind in { "info", "success", "warning", "error" } do
			table.insert(lines, { label = say(kind), run = function() p:notify(say("sample"), kind) end })
		end
		table.insert(lines, { label = say("question"), run = function() p:confirm(say("question"), say("sample")) end })
		table.insert(lines, { label = say("form"), run = function()
			p:input({ title = say("form"), text = say("sample"), fields = {
				{ name = "a", label = "Text", type = "text" }, { name = "b", label = "1 - 10", type = "number", min = 1, max = 10, default = 5 },
				{ name = "c", label = "?", type = "check" }, { name = "d", label = "A / B", type = "select", options = { { value = "a", label = "A" }, { value = "b", label = "B" } } },
			} })
		end })
		table.insert(lines, { label = say("bar"), run = function() p:progress({ label = say("sample"), ms = 4000 }) end })
		return lines
	end)
end

function Try.open(p)
	return Dev.loop(p, say("try"), function()
		local mine = {}
		for _, c in Dev.clips do
			table.insert(mine, { c[1], c[2], c[3], c[4] or nil, c[5] or nil })
		end
		return {
			{ label = say("keptClips"), right = tostring(#mine), icon = "star", disabled = #mine == 0, run = function() return clips_of(p, say("keptClips"), mine) end },
			{ label = say("gestures"), description = say("gesturesAbout"), icon = "person", run = function()
				local list = {}
				for name, a in call("xel_core", "gestures") or {} do
					table.insert(list, { a.dict, a.clip, a.once == true, a.ms, a.prop and a.prop.model or nil, name })
				end
				table.sort(list, function(a, b) return a[6] < b[6] end)
				return clips_of(p, say("gestures"), list)
			end },
			{ label = say("clips"), description = say("clipsAbout"), icon = "bag", run = function()
				return Dev.loop(p, say("clips"), function()
					local lines = {}
					for _, group in Clips do
						table.insert(lines, { label = group[1], right = tostring(#group[2]), run = function() return clips_of(p, group[1], group[2]) end })
					end
					return lines
				end)
			end },
			{ label = say("byName"), icon = "search", run = function()
				local form = p:input({ title = say("byName"), fields = {
					{ name = "dict", label = say("dict"), type = "text", min = 1, max = 200, required = true },
					{ name = "clip", label = say("clip"), type = "text", min = 1, max = 200, required = true },
				} })
				return form and Try.clip(p, { { form.dict, form.clip } }, 1) or nil
			end },
			{ label = say("back"), description = say(can_hang() and "backAbout" or "backNot"), icon = "bag", disabled = not can_hang(), run = function() return on_back(p) end },
			{ label = say("screens"), description = say("screensAbout"), icon = "paper", run = function() return screens(p) end },
		}
	end)
end
