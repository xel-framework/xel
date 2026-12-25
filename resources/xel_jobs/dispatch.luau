-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Who is told when help is needed. `kinds` are job types.

local say = Jobs.say

-- To everyone on duty in those jobs, each with their own distance. How many heard.
-- Someone who goes down isn't told about themselves; someone who calls while on duty is.
local function alert(kinds, about, key: string, values): number
	local heard = 0
	for _, p in XEL.getPlayers() do
		if (p ~= about or key == "call") and p.job.onDuty and table.find(kinds, p.job.type) then
			values.where = Jobs.where(p, about)
			local text = say(key, values)
			p:notify(text, "warning", Config.dispatch.ms)
			-- The notice fades; the line in the chat can be read again.
			net.emit(p.source, "chat:add", { kind = "system", text = text })
			heard += 1
		end
	end
	return heard
end

XEL.on("playerDown", function(player)
	-- Going down again and again doesn't ring every time.
	if XEL.cooldown(player.source, "down", Config.dispatch.pause) then
		alert(Config.dispatch.down, player, "down", {})
	end
end)

-- What they say, to those on duty in the job types `kinds`.
local function send(player, kinds, words: string)
	local rule = Config.dispatch
	if not XEL.cooldown(player.source, "call", rule.pause) then
		return player:notify(say("slowDown"), "warning")
	end
	local text = XEL.trim((words:gsub("%c", " ")))
	if (utf8.len(text) or math.huge) > rule.length then
		return player:notify(say("tooLong", { max = rule.length }), "error")
	end
	local heard = alert(kinds, player, "call", { name = player.fullname, id = player.source, text = text })
	player:notify(say(heard > 0 and "callSent" or "callNobody"), heard > 0 and "success" or "warning")
end

-- For anyone, and above all for someone who is down.
XEL.registerCommand(Config.dispatch.command, {
	help = function() return say("helpCall") end,
	playersOnly = true,
	args = { { name = "text", type = "text" } },
}, function(ctx, args)
	send(ctx.player, Config.dispatch.call, args.text)
end)

-- The app in the game's phone (xel_phone): the reasons people call for most, and one of their own words.
local REASONS = { { "phoneHurt", "medical" }, { "phoneCrash", "medical", "law" }, { "phoneTheft", "law" }, { "phoneDanger", "law" } }

local function phone_home()
	local rows = {}
	for i, reason in REASONS do
		table.insert(rows, { text = say(reason[1]), go = tostring(i) })
	end
	-- Not how many are on duty: that would tell a robber when to go.
	return {
		name = say("phoneApp"),
		head = say("phoneApp"),
		under = say("phoneUnder"),
		first = { text = say("phoneOther"), go = "other" },
		list = say("phoneQuick"),
		rows = rows,
	}
end

XEL.registerCallback("phone", function(player, go)
	local reason = type(go) == "string" and REASONS[tonumber(go) or 0]
	if reason then
		send(player, { table.unpack(reason, 2) }, say(reason[1]))
	elseif go == "other" then
		XEL.thread(function() -- the form stays while they write: the phone isn't kept waiting
			local form = player:input({ title = say("phoneOther"), fields = { { name = "text", label = say("phoneText"), type = "text", max = Config.dispatch.length, required = true } } })
			if form and Jobs.here(player) then
				send(player, Config.dispatch.call, tostring(form.text))
			end
		end)
	end
	return phone_home()
end)
