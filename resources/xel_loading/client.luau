-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The loading screen: from the moment this game has the resource until the game is ready
-- behind it (the character list in its scene, or the character where they play). A clip
-- and a song, in a loop, with pause, mute and volume, until the player presses Enter (or, with
-- `countdown`, until it goes by itself). With neither, a logo, and it goes by itself. Once a
-- visit: a /logout, or this resource started again in the middle of play, shows none.
--
-- xel_core says whether the game is ready (call "loadingScreen"), and leaves this page the
-- mouse and keyboard while it is told the screen is up.

local state = "waiting" -- for a clip in parts, where there is no other; "on" while the screen shows; then "off" for good
local page = false -- the page said it is there
local ready = false -- the game behind is ready (or `most` seconds went by)
local leaving = false -- they pressed Enter: the picture is about to show
local silent = 0 -- times in a row the page was asked if it is there, and didn't answer
local gone_by = math.huge -- on the way in: when the page must have said it is over
local started = now()
local shown = false -- a screen was put up on this visit
local joined = false -- xel_core has said the game is ready behind it
local told = false -- the player was told the screen gave up
local unheard = 0 -- times xel_core was asked, and it has never answered yet; -1 once it has
local language = nil
-- What the server shows of what it has: Config.show.
local show_logo, show_clip = Config.show ~= "clip", Config.show ~= "logo"

-- A file the config names, or "" for none.
local function named(file: any, shown: boolean?): string
	return if shown ~= false and type(file) == "string" then file else ""
end

-- A colour as "#rrggbb", or the one given instead.
local function colour(v: any, default: string?): string?
	return if type(v) == "string" and string.match(v, "^#%x%x%x%x%x%x$") then v else default
end

-- A list of that many colours, or the one given instead.
local function colours(list: any, least: number, most: number, default: { string }?): { string }?
	if type(list) ~= "table" or #list < least or #list > most then
		return default
	end
	local out = {}
	for i, v in ipairs(list) do
		out[i] = colour(v) or colour(default and default[i], "#ffffff")
	end
	return out
end

local accent = colour(Config.accent) -- the server's own, once xel_core says it

-- xel_core's answer, or nil when it isn't running in this game yet.
local function core(up)
	if type(call) ~= "function" then
		return nil
	end
	local ok, answer
	if leaving then
		local arrive = math.clamp(tonumber(Config.arrive) or 5, 0, 10) * 1000
		ok, answer = pcall(call, "xel_core", "loadingScreen", up, 0, arrive)
	else
		ok, answer = pcall(call, "xel_core", "loadingScreen", up, tonumber(Config.quiet) or 0)
	end
	answer = if ok and type(answer) == "table" then answer else nil
	unheard = if answer or unheard < 0 then -1 else unheard + 1
	return answer
end

-- What the player chose here before, kept on their own disk: { volume, muted, keep }. The platform
-- has no store where it can't keep one.
local function chosen(): any
	if type(store) ~= "table" or type(store.get) ~= "function" then
		return {}
	end
	local ok, kept = pcall(store.get, "choices")
	return if ok and type(kept) == "table" then kept else {}
end

local function remember(choices: any)
	if type(store) == "table" and type(store.set) == "function" then
		pcall(store.set, "choices", choices)
	end
end

-- The words in the server's language, each falling back on the English one.
local function words()
	local english = Config.text.en
	local mine = Config.text[Config.locale or language or "en"] or english
	local out = {}
	for key, text in english do
		out[key] = if type(mine[key]) == "string" then mine[key] else text
	end
	return out
end

local function number(v: any, low: number, high: number, default: number): number
	v = tonumber(v)
	return if v and v == v then math.clamp(v, low, high) else default
end

local function opening()
	local mine = chosen()
	return {
		action = "open",
		words = words(),
		logo = named(Config.logo, show_logo),
		waves = Config.waves ~= false,
		look = {
			loadingLine = Config.loadingLine == true,
			buttons = Config.buttons ~= false,
			bars = Config.bars ~= false,
			background = colours(Config.background, 1, 3, { "#343765", "#2b2d52", "#15162b" }),
			logoSize = number(Config.logoSize, 0.2, 3, 1),
			circleSize = number(Config.circleSize, 0.4, 2, 1),
			circleColour = colour(Config.circleColour, "#15162b"),
			waveColours = colours(Config.waveColours, 4, 4),
			waveHeight = number(Config.waveHeight, 0, 3, 1),
			pulse = number(Config.pulse, 0, 3, 1),
		},
		video = named(Config.video, show_clip),
		music = named(Config.music),
		fit = if Config.fit == "contain" then "contain" else "cover",
		dim = number(Config.dim, 0, 1, 0.2),
		countdown = math.floor(number(Config.countdown, 0, 60, 0)),
		arrive = number(Config.arrive, 0, 10, 5) * 1000,
		alone = number(Config.alone, 0, 60, 1.5) * 1000,
		volume = number(mine.volume, 0, 1, number(Config.volume, 0, 1, 0.5)),
		muted = mine.muted == true,
		keep = mine.keep == true,
		accent = accent,
	}
end

-- The screen over everything, with the mouse.
local function take()
	if type(input.overlay_busy) == "function" and input.overlay_busy() then
		return -- the console or a menu of the platform: later
	end
	SetNuiFocusKeepInput(false)
	SetNuiFocus(true, true)
end

---------------------------------------------------------------------------
-- A clip in parts, for one of better quality than a resource may send (tools/loading-clip.mjs):
-- resources xel_loading_clip_1, _2, ..., each a piece on a page of its own, under this one.
-- They play one after the other, each starting at the moment by the clock the one before
-- ends, round and round. Their game may start them after this one: they are looked for
-- until the screen goes, each loaded as it comes, so that their pages lie in order.
---------------------------------------------------------------------------

local PARTS = "xel_loading_clip_"
local parts = 0 -- found so far, in order
local active = 0 -- the one showing; 0 before the first
local paused = false

local function part(i: number, what: string, options): any
	if type(call) ~= "function" then
		return nil
	end
	local ok, answer = pcall(call, PARTS .. i, "part", what, options)
	return if ok then answer else nil
end

local function each(what: string, options)
	for i = 1, parts do
		part(i, what, options)
	end
end

local function find()
	while show_clip and parts < 64 and part(parts + 1, "hello") == true do
		parts += 1
		part(parts, "load", { fit = if Config.fit == "contain" then "contain" else "cover" })
	end
end

-- From the parts: one will end at a time of the clock, or one has started.
if type(provide) == "function" then
	provide("clip", function(what, k, at)
		if state ~= "on" or type(k) ~= "number" or k < 1 or k > parts or k % 1 ~= 0 then
			return false
		end
		if what == "ending" and k == active and not paused and type(at) == "number" then
			local next_ = if k < parts then k + 1 else 1
			if next_ == k then
				part(k, "again") -- the only one: round by itself
			else
				part(next_, "arm", { at = at })
				part(k, "leave", { at = at }) -- gives way then, even where it lies over the next
			end
		elseif what == "started" and k ~= active then
			local before = active
			active = k
			if before > 0 then
				part(before, "hide")
			end
		end
		return true
	end)
end

local function close()
	if state ~= "on" then
		return
	end
	state = "off"
	each("stop")
	SendNUIMessage({ action = "stop" })
	SetNuiFocus(false, false)
	core(false) -- xel_core takes the mouse back now, if its list is open
	if type(SetNuiVisible) == "function" then
		SetNuiVisible(false)
	end
end

-- Why the game never got ready, as far as this side can see: xel_core doesn't answer here
-- ("core"), the server never sent it its settings ("server"), its page never answered
-- ("page"), or the page did and the list of characters never came ("list").
local CAUSES = {
	core = "xel_core doesn't answer in this game: it isn't running, or its client scripts failed or were stopped as too slow (see the lines above). Joining again may be enough",
	server = "the server never answered xel_core: look in the server's console for xel_core's errors (its database?)",
	page = "xel_core's page never loaded: check that every file of resources/xel_core/ui is on the server, whole",
	list = "the server never sent the list of characters: look in the server's console for xel_core's errors",
}

local SILENT = 30 -- seconds without a word from xel_core, ever

-- `giveUp` seconds and the game still isn't ready: something is broken on the server, and a
-- screen that stays would hide it for good. The screen goes, the game is theirs again, and the
-- player, their console and the server's console say why.
-- An xel_core that never said a word is told sooner: every resource starts within seconds of the
-- others, so the platform left it out of this visit (its files took too long to start on a busy
-- computer) and only joining again brings it. Counted in times asked too: a game that stood still
-- asked nobody.
local function give_up(answer): boolean
	local limit = number(Config.giveUp, 0, 3600, 90)
	local out = unheard >= SILENT -- asked twice a second: at least half of the times
	if told or joined or not shown or limit <= 0 or now() - started < (if out then math.min(limit, SILENT) else limit) then
		return false
	end
	local waited = math.floor(now() - started)
	told = true
	close()
	SetNuiFocus(false, false)
	local cause = if not answer then "core" elseif answer.settings == false then "server" elseif answer.page == false then "page" else "list"
	print(`xel_loading: {waited} s and xel_core never said the game is ready, so the loading screen went. Likely cause: {CAUSES[cause]}.`)
	if type(ui) == "table" and type(ui.notify) == "function" then
		local text = words()
		pcall(ui.notify, if out and type(text.rejoin) == "string" then text.rejoin else text.gaveUp, 30000)
	end
	if type(net) == "table" and type(net.emit) == "function" then
		pcall(net.emit, "xel_loading:gaveUp", cause, waited)
	end
	return true
end

-- The game may stand still for a second while this runs, and the platform then cuts it as too
-- long: `opened` says it went to its end, and it is done again half a second later until it did.
local opened = false
local function begin()
	if state ~= "on" then
		state, started, shown = "on", now(), true
	end
	if type(SetNuiRect) == "function" then
		SetNuiRect(0, 0, 1, 1, true) -- pinned: above every other page, the core's included
	end
	SendNUIMessage(opening())
	take()
	opened = true
end

local decided = false
local function decide()
	local first = core(nil)
	if first and first.joined then
		state = "off" -- mid-game (this resource started again): nothing to show
	elseif named(Config.logo, show_logo) .. named(Config.video, show_clip) .. named(Config.music) ~= "" then
		begin()
	end
	decided = true
end
-- Not while this file loads: cut there, the whole resource would be left out for this visit.
set_timeout(0, decide)

RegisterNUICallback("hello", function(_, cb)
	page, silent = true, 0
	cb({ ok = true })
end)

-- The browser can have the keyboard and this page not, after the player came back from another window: Enter does nothing
-- then. Let go of for a moment and taken again, it is the page's.
local retaken, patience = -math.huge, 3
RegisterNUICallback("alive", function(data, cb)
	silent = 0
	cb({ ok = true })
	if type(data) ~= "table" or data.focus ~= false then
		patience = 3
	elseif state == "on" and not leaving and now() - retaken > patience then
		retaken, patience = now(), math.min(patience * 2, 24)
		SetNuiFocus(false, false)
		set_timeout(100, function()
			if state == "on" then
				take()
			end
		end)
	end
end)

-- The player's own choices, kept for their next visit to this server.
RegisterNUICallback("save", function(data, cb)
	if type(data) == "table" then
		local mine = table.clone(chosen())
		local volume = tonumber(data.volume)
		if volume and volume == volume then
			mine.volume = math.round(math.clamp(volume, 0, 1) * 100) / 100
		end
		if type(data.muted) == "boolean" then
			mine.muted = data.muted
		end
		if type(data.keep) == "boolean" then
			mine.keep = data.keep
		end
		remember(mine)
	end
	cb({ ok = true })
end)

RegisterNUICallback("close", function(_, cb)
	cb({ ok = true })
	close()
end)

-- Paused or playing on the page: the part showing does the same.
RegisterNUICallback("media", function(data, cb)
	cb({ ok = true })
	if type(data) ~= "table" or type(data.paused) ~= "boolean" or data.paused == paused then
		return
	end
	paused = data.paused
	if active > 0 then
		if paused then
			each("cancel")
			part(active, "pause")
		else
			part(active, "play")
		end
	end
end)

-- Going in: the parts dissolve with the page, as long as it says, and the camera comes down.
RegisterNUICallback("leaving", function(data, cb)
	cb({ ok = true })
	if state == "on" then
		leaving = true
		gone_by = now() + number(Config.arrive, 0, 10, 5) + 5
		core(page)
	end
	data = if type(data) == "table" then data else {}
	each("fade", { ms = number(data.ms, 0, 10000, 900), wait = number(data.wait, 0, 5000, 0) })
end)

-- A page that was unloaded and loaded again knows nothing: told again.
on("nui_ready", function(reloaded)
	if reloaded and state == "on" then
		SendNUIMessage(opening())
		if active > 0 then
			SendNUIMessage({ action = "clip" })
		end
		if ready then
			SendNUIMessage({ action = "ready" })
		end
	end
end)

set_interval(500, function()
	if not decided then
		decide()
	end
	if state == "waiting" then
		-- No clip or song of its own: only a clip in parts makes a screen of it, and only
		-- before the game is ready. A server that set nothing up never shows one.
		local answer = core(nil)
		if answer and answer.joined then
			state = "off"
		elseif show_clip and part(1, "hello") == true then
			begin()
		end
	end
	if state == "off" then
		-- Gone before the game was ready (Enter after `most`, or a page that broke): still
		-- watched, so that the player hears why if it never gets ready.
		if shown and not joined and not told then
			local answer = core(nil)
			joined = answer ~= nil and answer.joined == true
			give_up(answer)
		end
		return
	end
	if state ~= "on" then
		return
	elseif not opened then
		begin()
	end
	-- Until the page is there, the core keeps the mouse; a page that never comes holds nothing.
	local answer = core(page)
	joined = joined or (answer ~= nil and answer.joined == true)
	if give_up(answer) then
		return
	end
	if not page then
		if now() - started > 20 then
			close() -- hidden too: a page that shows but can't answer would stay over the game
		end
		return
	end
	-- Only the page can say they go in: a script sees no key while a page has them. One that
	-- breaks would hold the player for good, so it is asked each time if it is there. After 10
	-- seconds without a word, or a way in that doesn't end, the screen goes by itself. Counted in
	-- times asked, not by the clock: a game that stood still for a while is no silence.
	silent += 1
	if silent > 20 or now() > gone_by then
		return close()
	end
	SendNUIMessage({ action = "alive" })
	if answer then
		if answer.language ~= language and type(answer.language) == "string" then
			language = answer.language
			if not Config.locale then
				SendNUIMessage({ action = "words", words = words() })
			end
		end
		if not colour(Config.accent) and type(answer.accent) == "string" and answer.accent ~= accent then
			accent = answer.accent
			SendNUIMessage({ action = "theme", accent = accent })
		end
	end
	if not ready and ((answer and answer.joined) or now() - started > number(Config.most, 10, 3600, 120)) then
		ready = true
		SendNUIMessage({ action = "ready" })
	end
	if not IsNuiFocused() then
		take()
	end
	-- The clip in parts: new ones found, all told they are still wanted, the first started.
	find()
	for i = 1, parts do
		part(i, "alive")
	end
	if active == 0 and parts > 0 and not paused then
		active = 1
		part(1, "play")
		SendNUIMessage({ action = "clip" }) -- the page's own clip and background give way
	end
end)

on("resource_stopping", function()
	each("stop")
	if state == "on" then
		SetNuiFocus(false, false)
		core(false)
	end
end)
