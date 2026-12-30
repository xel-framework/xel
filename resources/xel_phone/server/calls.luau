-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Calls. Who rings whom, who answers and when it ends is decided here; the voices go over a channel of the platform's
-- `voice` resource, one for each call, with the sound of a phone.

local Store, say = Phone.store, Phone.say
local RULES = Config.calls

table.insert(Phone.tables, [[CREATE TABLE IF NOT EXISTS xel_phone_calls(number TEXT NOT NULL, other TEXT NOT NULL, at BIGINT NOT NULL,
	mine INTEGER NOT NULL, answered INTEGER NOT NULL, seconds INTEGER NOT NULL, missed INTEGER NOT NULL, PRIMARY KEY(number, at))]])
table.insert(Phone.tables, "CREATE INDEX IF NOT EXISTS xel_phone_calls_missed ON xel_phone_calls(number) WHERE missed = 1")

-- {id, from, to?, fromNumber, toNumber, fromName, toName, state = "ringing" or "talking", at, began?, channel?}
-- from and to are players; no `to`: it rings nowhere, and the caller isn't told why.
local calls = {}
local busy = {} -- citizen id -> their call
local channels = {} -- channel -> true

local function tell(call, player, state: string, why: string?)
	local caller = player == call.from
	Phone.push(player, "call", {
		id = call.id,
		state = state,
		number = if caller then call.toNumber else call.fromNumber,
		name = if caller then call.toName else call.fromName,
		why = why,
	})
end

local function log(call, number: string, other: string, mine: boolean, answered: boolean, seconds: number)
	Store.run(
		"INSERT INTO xel_phone_calls(number, other, at, mine, answered, seconds, missed) VALUES(?, ?, ?, ?, ?, ?, ?)",
		{ number, other, call.at, mine and 1 or 0, answered and 1 or 0, seconds, (not mine and not answered) and 1 or 0 }
	)
end

-- why: hung_up, refused, no_answer, unavailable, lost
local function finish(call, why: string)
	if not calls[call.id] then
		return
	end
	calls[call.id] = nil
	local answered = call.state == "talking"
	local seconds = if answered then math.floor(now() - call.began) else 0
	for _, player in { call.from, call.to } do
		if busy[player.citizenid] == call then
			busy[player.citizenid] = nil
		end
	end
	if call.channel then
		for _, source in call.sources do
			emit("voice:leave", source, call.channel)
		end
		channels[call.channel] = nil
	end
	for _, player in { call.from, call.to } do
		if player.source then
			tell(call, player, "ended", why)
		end
	end
	XEL.thread(function()
		log(call, call.fromNumber, call.toNumber, true, answered, seconds)
		if not call.blocked then
			log(call, call.toNumber, call.fromNumber, false, answered, seconds)
		end
		Phone.changed(call.from, "calls")
		if call.to then
			Phone.changed(call.to, "calls")
			if not answered and why ~= "refused" and call.to.source then
				Phone.toast(call.to, say("missedCall", { name = call.fromName or call.fromNumber }))
			end
		end
	end)
end

-- Whether two people can hear each other: voices don't go from one world to another in every game.
local function reach(a, b): boolean
	local one, two = player(a.source), player(b.source)
	if not one or not two then
		return false
	elseif one.zone == two.zone then
		return true
	end
	local cross = type(voice) == "table" and voice.cross_zone
	return type(cross) == "function" and cross(a.source) == true and cross(b.source) == true
end

Phone.answer("calls.start", { sim = "write", rate = RULES.rate }, function(player, line, value)
	if not RULES.enabled then
		return nil, "disabled"
	elseif line.off then
		return nil, "off"
	end
	local other, why = Phone.number(value)
	if not other then
		return nil, why
	elseif other == line.number then
		return nil, "yourself"
	end
	local name = Phone.nameFor(line.number, other)
	local blocked = Phone.blocks(other, line.number)
	local to = nil
	if not blocked then
		local their
		to, their = Phone.holder(other)
		if to and not their.mine then
			to = nil -- somebody else's card doesn't ring: its holder finds a missed call
		end
	end
	local theirName = to and Phone.nameFor(other, line.number)
	-- Nothing waits from here on.
	if busy[player.citizenid] or not player:isStillHere() then
		return nil, "busy"
	end
	if to and (to == player or not Phone.able(to) or busy[to.citizenid] or not reach(player, to)) then
		to = nil
	end
	local call = {
		id = Phone.id(),
		from = player,
		to = to,
		fromNumber = line.number,
		toNumber = other,
		fromName = theirName,
		toName = name,
		state = "ringing",
		at = Phone.stamp(),
		blocked = blocked,
	}
	calls[call.id] = call
	busy[player.citizenid] = call
	tell(call, player, "calling")
	if to then
		busy[to.citizenid] = call
		tell(call, to, "incoming")
		Phone.toast(to, say("callFrom", { name = theirName or line.number }))
	end
	-- Nobody there rings for a while too, less long: whether they blocked the number, are away or busy looks the same.
	set_timeout((if to then RULES.ring else math.min(RULES.ring, 8)) * 1000, function()
		if calls[call.id] and call.state == "ringing" then
			finish(call, if to then "no_answer" else "unavailable")
		end
	end)
	return { id = call.id, number = other, name = name }
end)

local function join(call)
	for _, source in call.sources do
		emit("voice:join", source, call.channel, RULES.how)
	end
end

Phone.answer("calls.answer", { sim = "write" }, function(player, line, id, yes)
	local call = type(id) == "string" and calls[id]
	if not call or call.to ~= player or call.state ~= "ringing" then
		return nil, "not_found"
	elseif yes ~= true then
		finish(call, "refused")
		return true
	elseif line.number ~= call.toNumber or not call.from.source or not reach(call.from, player) then
		finish(call, "lost")
		return nil, "unavailable"
	end
	local channel = RULES.channel
	while channels[channel] do
		channel += 1
	end
	channels[channel] = true
	call.channel, call.state, call.began = channel, "talking", now()
	call.sources = { call.from.source, player.source }
	join(call)
	tell(call, call.from, "talking")
	tell(call, player, "talking")
	return true
end)

-- Not through Phone.answer: whoever has just lost their phone can still end it.
XEL.registerCallback("calls.hangup", function(player)
	local call = busy[player.citizenid]
	if not call then
		return nil, "not_found"
	end
	finish(call, if call.to == player and call.state == "ringing" then "refused" else "hung_up")
	return true
end)

-- What they carry has changed: a call goes with the phone and the number.
function Phone.checkCall(player, line)
	local call = busy[player.citizenid]
	if call then
		local number = if call.from == player then call.fromNumber else call.toNumber
		if not line.item or line.number ~= number or not line.mine or line.off then
			finish(call, "lost")
		end
	end
end

local function lost(player)
	local call = busy[player.citizenid]
	if call then
		finish(call, "lost")
	end
end
-- They have no `source` any more, and their game is still there when it is the core that restarts: it is told by hand.
XEL.on("playerUnloaded", function(player, _, source)
	local call = busy[player.citizenid]
	if call and source then
		net.emit(source, "xel_phone:call", { id = call.id, state = "ended", why = "lost" })
	end
	lost(player)
end)
XEL.on("playerDown", lost)
XEL.on("playerUpdated", function(player, key)
	if key == "metadata" and busy[player.citizenid] and not Phone.able(player) then
		lost(player)
	end
end)
-- Two who come to be in different worlds. The others are put on their channel again: once there, it changes nothing, and the
-- voice resource forgets everybody when it is restarted.
set_interval(2000, function()
	for _, call in table.clone(calls) do
		if call.state == "talking" and not (call.from.source and call.to.source and reach(call.from, call.to)) then
			finish(call, "lost")
		elseif call.state == "talking" then
			join(call)
		end
	end
end)
on("resource_stopping", function()
	for _, call in calls do
		for _, source in call.sources or {} do
			emit("voice:leave", source, call.channel)
		end
	end
end)

Phone.answer("calls.log", { sim = "read" }, function(player, line, before)
	if before ~= nil and not Phone.isStamp(before) then
		return nil, "invalid"
	end
	local rows, why = Store.all(
		[[SELECT l.*, c.name FROM xel_phone_calls l LEFT JOIN xel_phone_book c ON c.number = l.number AND c.other = l.other
		WHERE l.number = ? AND l.at < ? ORDER BY l.at DESC LIMIT ?]],
		{ line.number, before or Store.LAST, Store.PAGE + 1 }
	)
	if not rows then
		return nil, why
	end
	local out = {}
	out.calls, out.more = Store.page(rows, Store.PAGE, function(row)
		return {
			number = row.other,
			name = row.name,
			at = tonumber(row.at),
			mine = tonumber(row.mine) == 1,
			answered = tonumber(row.answered) == 1,
			seconds = tonumber(row.seconds),
		}
	end)
	-- Not one that came meanwhile; and for its holder a missed call stays one until they look themselves.
	if before == nil and rows[1] and line.mine
		and Store.run("UPDATE xel_phone_calls SET missed = 0 WHERE number = ? AND missed = 1 AND at <= ?", { line.number, rows[1].at }) then
		Phone.sendState(player)
	end
	return out
end)
