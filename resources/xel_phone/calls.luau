-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Calls, on this side: the one there is, as the server says it, and its sounds. The game has no call screen a script can open,
-- so it is shown on the messages screen (messages.luau) and on the card of the home screen (home.luau). While it rings the
-- phone comes out straight on the messages, where the first row answers.
--
-- PHONE_CALL(): {id, state, number, name, since}?   the call there is: "calling", "incoming" or "talking"; `since`: when that began
-- PHONE_CALL_TO(number)                             waits; rings it
-- PHONE_CALL_ANSWER(yes)                            waits; takes the one that rings, or refuses it
-- PHONE_CALL_END()                                  waits; hangs up
-- PHONE_CALL_WORDS(who): string                     a line about it: who calls, or how long it has lasted
-- PHONE_CALL_HEARS                                  each is called when it changes

local say = PHONE_SAY
local SCREEN = "messages" -- our app that shows it
local ENDS = { hung_up = "callEnded", refused = "callRefused", no_answer = "callNoAnswer", unavailable = "callUnavailable", lost = "callLost" }
local LONG = 60 -- seconds a call can ring here, whatever is heard or not: the server ends it well before

local ask = call -- the platform's, whose name is the call's below
local call = nil
local sounding = false
local skin = false

PHONE_CALL_HEARS = {}

function PHONE_CALL()
	return call
end

function PHONE_CALL_WORDS(who: string): string
	if not call then
		return who
	elseif call.state == "talking" then
		local seconds = math.floor(now() - call.since)
		return string.format("%s, %d:%02d", who, seconds // 60, seconds % 60)
	end
	return (say(if call.state == "incoming" then "callIncoming" else "calling"):gsub("{name}", function() return who end))
end

local function tell(why)
	XEL.notify(PHONE_WORDS and PHONE_WORDS[why] or say("failed"))
end

-- The phone rings for whoever is called, and gives the tone to whoever calls. XEL's page plays it, as long as it is asked again
-- every moment: it stops by itself if this script does.
local function sounds()
	local state = call and call.state
	local volume = if state == "incoming" then Config.sounds.ring elseif state == "calling" then Config.sounds.tone else 0
	local wanted = type(volume) == "number" and volume > 0
	if wanted then
		pcall(ask, "xel_core", "sound", "xel_phone", if state == "incoming" then "ring" else "tone", volume)
	elseif sounding then
		pcall(ask, "xel_core", "sound", "xel_phone", false)
	end
	sounding = wanted
end

local function straight()
	local wanted = call ~= nil and call.state == "incoming"
	if wanted == skin or type(phone) ~= "table" or type(phone.skin) ~= "function" then
		return
	end
	local ok = pcall(phone.skin, if wanted then SCREEN else nil)
	skin = wanted and ok
end

local function changed()
	sounds()
	straight()
	for _, hears in PHONE_CALL_HEARS do
		hears()
	end
end

local function set(got)
	if type(got) ~= "table" or type(got.id) ~= "string" then
		return
	elseif got.state == "ended" then
		if call and call.id == got.id then
			call = nil
			XEL.notify(say(ENDS[got.why] or "callEnded"))
			changed()
		end
		return
	end
	local since = if call and call.id == got.id and call.state == got.state then call.since else now()
	call = { id = got.id, state = got.state, number = tostring(got.number), name = PHONE_CLEAN(got.name), since = since }
	changed()
end
net.on("xel_phone:call", set)

function PHONE_CALL_TO(number: string)
	if call then
		return tell("busy")
	end
	local got, why = XEL.callback("calls.start", number)
	if not got then
		tell(why)
	end
end

function PHONE_CALL_ANSWER(yes: boolean)
	local mine = call
	if mine and mine.state == "incoming" then
		local done, why = XEL.callback("calls.answer", mine.id, yes)
		if not done and why ~= "not_found" then -- it ended meanwhile, and that was said
			tell(why)
		end
	end
end

function PHONE_CALL_END()
	if call then
		local done, why = XEL.callback("calls.hangup")
		if not done and why ~= "not_found" then
			tell(why)
		end
	end
end

-- The server half has just started, perhaps while it rang: it knows of no call.
XEL.onStart(function()
	if call then
		call = nil
		changed()
	end
end)

table.insert(PHONE_STATES, function(got)
	if not got and call then
		call = nil
		changed()
	end
end)

set_interval(1000, function()
	if call and call.state ~= "talking" and now() - call.since > LONG then
		call = nil -- its end was never heard
		changed()
	elseif call then
		sounds()
		straight()
	end
end)
