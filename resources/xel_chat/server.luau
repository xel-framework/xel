-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Who hears what. Lines go out as `chat:add`, the platform's own event: whatever answers
-- in the chat on this server (other resources, the platform's) is shown by it too.

local english = Config.text.en
-- The server's language, unless this config names another. Known once the core has
-- answered, so it is looked up each time.
local mine = setmetatable({}, {
	__index = function(_, key)
		return (Config.text[XEL.language(Config.locale)] or english)[key]
	end,
})

local function say(key: string, values): string
	local text = mine[key] or english[key] or key
	if values then
		text = text:gsub("{(%w+)}", values)
	end
	return text
end

local function tell(source: number, key: string, values)
	net.emit(source, "chat:add", { kind = "system", text = say(key, values) })
end

local function log(kind: string, p, text: string)
	if Config.log then
		print(`[{kind}] #{p.source} {p.fullname}: {text}`)
	end
end

-- What somebody typed, ready to send: the length is looked at before anything walks it.
local function clean(p, text: any): string?
	if type(text) ~= "string" then
		return nil
	end
	if #text <= Config.length * 4 then
		text = XEL.trim((text:gsub("%c", " ")))
		local length = utf8.len(text)
		if length and length <= Config.length then
			return text ~= "" and text or nil
		end
	end
	tell(p.source, "tooLong", { max = Config.length })
	return nil
end

-- True when they may speak now.
local function ready(p): boolean
	if XEL.cooldown(p.source, "chat", Config.pause) then
		return true
	end
	tell(p.source, "slowDown")
	return false
end

---------------------------------------------------------------------------
-- Speech
---------------------------------------------------------------------------

local function near(kind: string, p, text: string)
	local line = { kind = kind, author = p.fullname, author_id = p.source, text = text }
	net.emit(p.source, "chat:add", line)
	for _, other in XEL.nearbyPlayers(p.source, Config.range) do
		if other ~= p then
			net.emit(other.source, "chat:add", line)
		end
	end
	log(kind, p, text)
end

local ROSE = { 255, 147, 178 }

-- The staff group, for those above the first one.
local function tag_of(p)
	local group = Config.tags and XEL.shared.groups[p.group]
	return group and group.level > 1 and { text = group.label, color = ROSE } or nil
end

local function ooc(p, text: string)
	net.emit(-1, "chat:add", { kind = "say", author = p.fullname, author_id = p.source, text = text, tag = tag_of(p) })
	log("ooc", p, text)
end

net.on("xel_chat:say", function(source, text)
	local p = XEL.getPlayer(source)
	if not p then
		if XEL.cooldown(source, "chat", 2) then
			tell(source, "choose")
		end
		return
	end
	text = ready(p) and clean(p, text)
	if text then
		if Config.plain == "ooc" then
			ooc(p, text)
		else
			near("near", p, text)
		end
	end
end)

-- /me, /do and /ooc: one line of text each.
local function speech(name: string, help: string, fn)
	XEL.registerCommand(name, {
		help = function() return say(help) end,
		playersOnly = true,
		args = { { name = "text", type = "text", max = Config.length * 4 } },
	}, function(ctx, args)
		local text = ready(ctx.player) and clean(ctx.player, args.text)
		if text then
			fn(ctx.player, text)
		end
	end)
end

speech("me", "helpMe", function(p, text)
	near("me", p, text)
end)
speech("do", "helpDo", function(p, text)
	near("do", p, text)
end)
speech("ooc", "helpOoc", ooc)

---------------------------------------------------------------------------
-- Whispers
---------------------------------------------------------------------------

local last = {} -- player number -> the citizen id of who whispered to them last

local function whisper(p, to, text: any)
	if to == p then
		return tell(p.source, "yourself")
	end
	text = ready(p) and clean(p, text)
	if not text then
		return
	end
	net.emit(to.source, "chat:add", { kind = "whisper", author = p.fullname, author_id = p.source, text = text })
	net.emit(p.source, "chat:add", { kind = "whisper", to = to.fullname, text = text })
	last[to.source] = p.citizenid
	log(`to #{to.source}`, p, text)
end

XEL.registerCommand("w", {
	help = function() return say("helpWhisper") end,
	playersOnly = true,
	args = { { name = "player", type = "player" }, { name = "text", type = "text", max = Config.length * 4 } },
}, function(ctx, args)
	whisper(ctx.player, args.player, args.text)
end)

XEL.registerCommand("r", {
	help = function() return say("helpReply") end,
	playersOnly = true,
	args = { { name = "text", type = "text", max = Config.length * 4 } },
}, function(ctx, args)
	local citizenid = last[ctx.source]
	if not citizenid then
		return tell(ctx.source, "nobody")
	end
	local to = XEL.getPlayerByCitizenId(citizenid)
	if not to then
		return tell(ctx.source, "gone")
	end
	whisper(ctx.player, to, args.text)
end)

---------------------------------------------------------------------------
-- The rest
---------------------------------------------------------------------------

XEL.registerCommand("players", { help = function() return say("helpPlayers") end }, function(ctx)
	local names = {}
	for _, p in XEL.getPlayers() do
		table.insert(names, p)
	end
	table.sort(names, function(a, b)
		return a.source < b.source
	end)
	for i, p in names do
		names[i] = `#{p.source} {p.fullname}`
	end
	ctx.reply(say("online", { count = #names, list = table.concat(names, ", ") }))
end)

-- From the console, or for those who may /broadcast.
XEL.registerCommand("say", {
	help = function() return say("helpSay") end,
	permission = "command.broadcast",
	args = { { name = "text", type = "text", max = Config.length * 4 } },
}, function(ctx, args)
	net.emit(-1, "chat:add", { kind = "server", text = XEL.trim((args.text:gsub("%c", " "))) })
	if Config.log then
		print(`[say] {ctx.player and ctx.player.fullname or "console"}: {args.text}`)
	end
end)

if Config.joinLeave then
	XEL.on("playerLoaded", function(p)
		net.emit(-1, "chat:add", { kind = "system", text = say("joined", { name = p.fullname }) })
	end)
	XEL.on("playerUnloaded", function(p)
		net.emit(-1, "chat:add", { kind = "system", text = say("left", { name = p.fullname }) })
	end)
end

---------------------------------------------------------------------------
-- What each player may type
---------------------------------------------------------------------------

local needs = {} -- command -> {permission, group}, as their resources announced them
local told = {} -- player number -> whether they were an admin when last told

on("xel:command", function(name, permission, group)
	needs[name] = { permission = permission or nil, group = group or nil }
end)

local function may(source: number, command): boolean
	if is_admin(source) then
		return true
	elseif command.restricted then
		return false
	end
	local need = needs[command.name]
	if not need or not (need.permission or need.group) then
		return true
	end
	local p = XEL.getPlayer(source)
	return p ~= nil
		and ((need.permission ~= nil and p:can(need.permission)) or (need.group ~= nil and p:isAtLeast(need.group)))
end

local function suggest(source: number)
	told[source] = is_admin(source)
	local list = {}
	for _, c in commands() do
		if may(source, c) then
			table.insert(list, { name = c.name, help = c.help, usage = c.usage, details = c.details })
		end
	end
	net.emit(source, "chat:suggestions", list)
end

-- Their game has the chat: the look and the words, then the commands.
net.on("xel_chat:hello", function(source)
	if not XEL.isReady or not XEL.cooldown(source, "hello", 1) then
		return -- it asks again
	end
	net.emit(source, "xel_chat:init", {
		theme = XEL.shared.config.theme,
		fadeSeconds = Config.fadeSeconds,
		locale = mine.page or english.page,
		words = { commands = say("commands"), unknown = say("unknown"), clear = say("helpClear"), help = say("helpHelp") },
	})
	suggest(source)
end)

XEL.on("playerLoaded", function(p)
	suggest(p.source)
end)
XEL.on("playerUpdated", function(p, key)
	if key == "group" then
		suggest(p.source)
	end
end)

-- A resource that started or stopped, an admin added in the console: nobody says so.
local known = ""
set_interval(3000, function()
	local names = {}
	for _, c in commands() do
		table.insert(names, c.name)
	end
	table.sort(names)
	local now_known = table.concat(names, " ")
	local changed = now_known ~= known
	known = now_known
	for source, was in told do
		if changed or was ~= is_admin(source) then
			suggest(source)
		end
	end
end)

---------------------------------------------------------------------------
-- Story mode
---------------------------------------------------------------------------

-- The platform leaves it to the chat to keep those in story mode apart from free roam:
-- their game says which it is, and when a scene should be theirs alone.
local STORY = 1 -- the zone of everyone in story mode
local ALONE = 1000 -- plus the player's number: during a scene

local story = {} -- player number -> true or false, once their game has said
local waiting = {} -- player number -> true: held where they are (handcuffs, down, a fight), to go once they no longer are
local doubt = {} -- player number -> a timer, for a scene we don't know is still on

local function settle(source: number)
	if doubt[source] then
		clear_timer(doubt[source])
		doubt[source] = nil
	end
end

local function in_story(source: number, zone: number): boolean
	if story[source] == nil then -- this resource was restarted: go by where they are
		return zone == STORY or zone == ALONE + source
	end
	return story[source]
end

local function held(source: number): boolean
	local ok, why = pcall(call, "xel_core", "held", source)
	return ok and why ~= nil
end

set_interval(2000, function()
	for source in waiting do
		local p = player(source)
		if not p or not story[source] or p.zone ~= 0 then
			waiting[source] = nil
		elseif not held(source) then
			waiting[source] = nil
			set_zone(source, STORY)
		end
	end
end)

net.on("sixm:mode", function(source, on_story)
	local p = player(source)
	if not p then
		return
	end
	story[source] = on_story == true
	waiting[source] = nil
	settle(source)
	if not story[source] then
		if p.zone == STORY or p.zone == ALONE + source then
			set_zone(source, 0)
		end
	elseif p.zone == 0 then
		-- Nobody leaves an arrest or a fight by saying they are in story mode: they stay with the others until it's over.
		if held(source) then
			waiting[source] = true
		else
			set_zone(source, STORY)
		end
	elseif p.zone == ALONE + source then
		-- Back from a lost connection. If the scene still runs, their game says so next.
		doubt[source] = set_timeout(10000, function()
			doubt[source] = nil
			local still = player(source)
			if still and story[source] and still.zone == ALONE + source then
				set_zone(source, STORY)
			end
		end)
	end
end)

net.on("sixm:scene", function(source, alone)
	local p = player(source)
	if not p or not in_story(source, p.zone) then
		return
	end
	settle(source)
	if alone == true and p.zone == STORY then
		set_zone(source, ALONE + source)
	elseif alone ~= true and p.zone == ALONE + source then
		set_zone(source, STORY)
	end
end)

---------------------------------------------------------------------------

local function forget(p)
	settle(p.id)
	last[p.id], told[p.id], story[p.id] = nil, nil, nil
end
on("player_left", forget)
on("player_joined", forget) -- the same number, taken over by a new connection

on("resource_started", function()
	emit("xel:commands") -- every resource says again what its commands ask for
end)

-- Two chats would both open on the same key.
set_timeout(3000, function()
	for _, c in commands() do
		if c.resource == "chat" then
			print("the platform's `chat` runs too: both will open. Put `autostart = false` in resources/chat/resource.toml, and type: stop chat")
			break
		end
	end
end)
