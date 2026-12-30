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

---------------------------------------------------------------------------
-- Spam
---------------------------------------------------------------------------

local spam = type(Config.spam) == "table" and Config.spam or nil
local written = {} -- player number -> {times, last, last_at, until_at}: what they wrote lately

-- A letter or sign more than `most` times in a row, cut to `most`. Digits stay: 1000000 is not spam.
local function cut_runs(text: string, most: number): string
	local out, run, previous = {}, 0, nil
	for _, code in utf8.codes(text) do
		run = code == previous and run + 1 or 1
		previous = code
		if run <= most or (code >= 48 and code <= 57) then
			table.insert(out, utf8.char(code))
		end
	end
	return table.concat(out)
end

local function shouted(text: string, share: number): boolean
	local letters = select(2, text:gsub("%a", ""))
	return letters >= 10 and select(2, text:gsub("%u", "")) > letters * share
end

local function has_link(text: string): boolean
	local low = text:lower()
	return low:find("https?://") ~= nil or low:find("www%.") ~= nil or low:find("discord%.gg") ~= nil
		or low:find("discord%.com/invite") ~= nil
end

-- The line as it goes out, or nil and the player told why not. The staff, from spam.staff up, are never held.
local function unspammed(p, text: string): string?
	if not spam or (spam.staff and p:isAtLeast(spam.staff)) then
		return text
	end
	local t = now()
	local record = written[p.source]
	if not record then
		record = { times = {} }
		written[p.source] = record
	end
	if record.until_at and t < record.until_at then
		tell(p.source, "spamMuted", { seconds = math.ceil(record.until_at - t) })
		return nil
	end
	-- Every try counts, refused or not: someone who keeps sending is held all the same.
	local within, recent = tonumber(spam.within) or 10, {}
	for _, at in record.times do
		if t - at < within then
			table.insert(recent, at)
		end
	end
	table.insert(recent, t)
	record.times = recent
	if #recent > (tonumber(spam.lines) or 5) then
		local mute = tonumber(spam.mute) or 30
		record.until_at, record.times = t + mute, {}
		tell(p.source, "spamMuted", { seconds = math.ceil(mute) })
		if Config.log then
			print(`[spam] #{p.source} {p.fullname}: can't write for {mute} s`)
		end
		return nil
	end
	if spam.links and has_link(text) then
		tell(p.source, "spamLink")
		return nil
	end
	if tonumber(spam.flood) then
		text = cut_runs(text, math.max(2, spam.flood))
	end
	if tonumber(spam.caps) and shouted(text, spam.caps) then
		text = text:lower():gsub("^%l", string.upper)
	end
	local same = text:lower()
	if tonumber(spam.again) and same == record.last and t - record.last_at < spam.again then
		tell(p.source, "spamAgain")
		return nil
	end
	record.last, record.last_at = same, t
	return text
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
			return text ~= "" and unspammed(p, text) or nil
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

local tag_of -- below

local function near(kind: string, p, text: string)
	local line = { kind = kind, author = p.fullname, author_id = p.source, text = text, tag = tag_of(p, kind) }
	net.emit(p.source, "chat:add", line)
	for _, other in XEL.nearbyPlayers(p.source, Config.range) do
		if other ~= p then
			net.emit(other.source, "chat:add", line)
		end
	end
	log(kind, p, text)
end

local ROSE = { 255, 147, 178 }

local function rgb(colour: any)
	if type(colour) ~= "string" then
		return nil
	end
	-- Not `type(...) and colour:match(...)`: an `and` keeps only the first of the three it finds.
	local r, g, b = colour:match("^#(%x%x)(%x%x)(%x%x)$")
	return r and { tonumber(r, 16), tonumber(g, 16), tonumber(b, 16) } or nil
end

-- The tag before the name of one of the staff, where the config shows them (`where`: ooc, whisper, near, me, do). None
-- for who hid theirs with /tag. An older config with tags = true: the group's name, in rose, out of character only.
function tag_of(p, where: string)
	local tags = Config.tags
	local group = XEL.shared.groups[p.group]
	if not tags or not group or p.metadata.xel_chat_notag then
		return nil
	elseif tags == true then
		return where == "ooc" and group.level > 1 and { text = group.label, color = ROSE, staff = true } or nil
	end
	local colour = type(tags) == "table" and rgb(tags[p.group])
	if not colour or not (Config.tagsIn or { ooc = true })[where] then
		return nil
	end
	local words = (mine.tags or english.tags or {})[p.group] or group.label
	return { text = words, color = colour, staff = true }
end

-- /tag: one of the staff hides their tag, or shows it again. Only with tags, and unless the owner turned it off.
local tag_command = Config.tags and Config.tagCommand ~= false
local function register_tag(fn)
	if tag_command then
		XEL.registerCommand("tag", { help = function() return say("helpTag") end, playersOnly = true }, fn)
	end
end
register_tag(function(ctx)
	local p = ctx.player
	local tags = Config.tags
	local group = XEL.shared.groups[p.group]
	local has = group and (if tags == true then group.level > 1 else type(tags) == "table" and rgb(tags[p.group]) ~= nil)
	if not has then
		return tell(p.source, "tagNone")
	end
	local hide = not p.metadata.xel_chat_notag
	if p:setMeta("xel_chat_notag", hide or nil) then
		tell(p.source, hide and "tagHidden" or "tagShown")
	end
end)

local function ooc(p, text: string)
	net.emit(-1, "chat:add", { kind = "say", author = p.fullname, author_id = p.source, text = text, tag = tag_of(p, "ooc") })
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
-- /twt
---------------------------------------------------------------------------

-- A short public post under the character's name, as on a phone's social app: everyone reads it, wherever they are.
local twt = type(Config.twt) == "table" and Config.twt.enabled ~= false and Config.twt or nil

local function carries_phone(p): boolean
	for name in p.items do
		if name:sub(1, 5) == "phone" then
			return true
		end
	end
	return false
end

if twt then
	XEL.registerCommand("twt", {
		help = function() return say("helpTwt") end,
		playersOnly = true,
		args = { { name = "text", type = "text", max = Config.length * 4 } },
	}, function(ctx, args)
		local p = ctx.player
		if p.metadata.isDead or p.metadata.cuffed then
			return tell(p.source, "twtUnable")
		elseif twt.phone and not carries_phone(p) then
			return tell(p.source, "twtPhone")
		elseif not XEL.cooldown(p.source, "xel_chat_twt", tonumber(twt.pause) or 15) then
			return tell(p.source, "twtSoon")
		end
		local text = ready(p) and clean(p, args.text)
		if not text then
			return
		end
		net.emit(-1, "chat:add", {
			kind = "system",
			tag = { text = say("twtTag"), color = rgb(twt.colour) or { 29, 161, 242 } },
			author = "@" .. (p.fullname:gsub("%s+", "_")),
			author_id = p.source,
			text = text,
		})
		log("twt", p, text)
	end)
end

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
	net.emit(to.source, "chat:add", { kind = "whisper", author = p.fullname, author_id = p.source, text = text, tag = tag_of(p, "whisper") })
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
		-- What the player may set in /ui: false, or the fields the owner allows (tags only when there are tags).
		screen = Config.screen ~= false and {
			size = (Config.screen or {}).size ~= false,
			height = (Config.screen or {}).height ~= false,
			fade = (Config.screen or {}).fade ~= false,
			tags = (Config.screen or {}).tags ~= false and Config.tags ~= false,
		} or false,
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
	last[p.id], told[p.id], story[p.id], written[p.id] = nil, nil, nil, nil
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
