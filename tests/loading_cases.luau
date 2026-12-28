-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.

-- xel_loading in the game: over everything while joining, the mouse while it shows, and gone
-- for good once the player goes in.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    loading: " .. name) else failed += 1 HOST.print("FAIL  loading: " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end
local function sent(action)
	local list = {}
	for _, m in HOST.page do
		if m.action == action then table.insert(list, m) end
	end
	return list
end

-- xel_core's answer (nil: not running yet), and what it was told. The clip's parts: how many
-- run, and what each was told.
local CORE, TOLD, QUIET, ARRIVE = nil, {}, nil, nil
local PARTS = { count = 0, told = {} }
local function told(i, what)
	local list = {}
	for _, t in PARTS.told do
		if (i == nil or t.i == i) and (what == nil or t.what == what) then table.insert(list, t) end
	end
	return list
end
function call(resource, name, up, options, arrive)
	local i = tonumber(string.match(resource, "^xel_loading_clip_(%d+)$"))
	if i and name == "part" then
		if i > PARTS.count then return nil, "not running" end
		table.insert(PARTS.told, { i = i, what = up, options = options })
		return true
	end
	if resource ~= "xel_core" or name ~= "loadingScreen" then return nil, "no such" end
	table.insert(TOLD, up == nil and "ask" or up)
	QUIET, ARRIVE = options, arrive
	if not CORE then return nil, "not running" end
	return table.clone(CORE)
end
-- The last the core was told, leaving out mere questions: once a screen went before the game was
-- ready, it is still asked whether the game is, to give up if it never gets.
local function last_told()
	for i = #TOLD, 1, -1 do
		if TOLD[i] ~= "ask" then return TOLD[i] end
	end
	return nil
end
-- What the platform keeps for this resource on the player's disk.
local KEPT = { choices = { volume = 0.3, muted = true } }
store = { get = function(key) return KEPT[key] end, set = function(key, value) KEPT[key] = value end }
function SetNuiRect(l, t, w, h, pinned) HOST.rect = { l, t, w, h, pinned } return true end
function SetNuiVisible(on_) HOST.visible = on_ return true end
-- The page answers that it is there, as ui/loading.js does, until it breaks.
local BROKEN, ASKED, plain = false, 0, SendNUIMessage
function SendNUIMessage(m)
	if m.action ~= "alive" then return plain(m) end
	ASKED += 1
	if not BROKEN then HOST.route("alive", {}) end
	return true
end

-- The screen is put up on the first turn of the game after the file is loaded.
local function start()
	LOAD()
	HOST.wait(0.05)
end

start()
emit("resource_started", "xel_loading")

case("over everything at once, with the player's own volume; the mouse kept from the core only once its page is there", function()
	local r = HOST.rect
	assert(r and r[1] == 0 and r[2] == 0 and r[3] == 1 and r[4] == 1 and r[5] == true, "not pinned over the whole window")
	local open = sent("open")[1]
	assert(open, "no screen")
	eq(open.video, "media/clip.webm") eq(open.music, "media/song.ogg")
	eq(open.volume, 0.3, "volume") eq(open.muted, true, "muted") eq(open.keep, false, "keep")
	eq(open.words.ready, "Ready") eq(open.fit, "cover")
	eq(open.countdown, 0, "goes by itself without being asked to") eq(open.arrive, 5000, "the way in")
	eq(HOST.focus, true, "the mouse")
	HOST.wait(1.2)
	eq(TOLD[#TOLD], false, "told the core it is up before its page was")
	HOST.route("hello", {})
	HOST.wait(0.6)
	eq(TOLD[#TOLD], true, "the core wasn't told") eq(QUIET, 300, "the street still heard") eq(ARRIVE, nil, "already on the way in")
	eq(#sent("ready"), 0, "ready before the core said so")
end)

case("the game ready behind it: said once; the server's language and colour followed", function()
	CORE = { joined = false, language = "fr", accent = "#ff93b2" }
	HOST.wait(0.6)
	eq(sent("words")[1].words.ready, "Prêt", "French")
	eq(sent("theme")[1].accent, "#ff93b2")
	eq(#sent("ready"), 0, "ready too soon")
	CORE.joined = true
	HOST.wait(0.6)
	eq(#sent("ready"), 1, "ready")
	HOST.wait(3)
	eq(#sent("ready"), 1, "said again")
end)

case("the player's choices are kept for their next visit; rubbish isn't", function()
	HOST.route("save", { volume = 2, muted = false, keep = true })
	eq(KEPT.choices.volume, 1) eq(KEPT.choices.muted, false) eq(KEPT.choices.keep, true)
	for _, bad in { { volume = "loud", muted = "yes", keep = 1 }, { volume = 0 / 0 }, "x", 5 } do
		HOST.route("save", bad)
	end
	eq(KEPT.choices.volume, 1, "volume") eq(KEPT.choices.muted, false, "muted") eq(KEPT.choices.keep, true, "keep")
	HOST.route("save", { volume = -1 })
	eq(KEPT.choices.volume, 0, "below nothing") eq(KEPT.choices.keep, true, "the others lost")
end)

case("the mouse taken back when lost, but not over the console", function()
	HOST.focus, HOST.busy = false, true
	HOST.wait(1.2)
	eq(HOST.focus, false, "taken over the console")
	HOST.busy = false
	HOST.wait(0.6)
	eq(HOST.focus, true, "not taken back")
end)

case("a clip in parts: found and loaded in order, the first played, each next started at the time the last ends", function()
	eq(#told(nil, "load"), 0, "parts before there were any")
	PARTS.count = 2
	HOST.wait(0.6)
	eq(#told(1, "load"), 1, "part 1 loaded") eq(#told(2, "load"), 1, "part 2 loaded") eq(told(nil, "load")[1].i, 1, "out of order")
	eq(#told(3, nil), 0, "a third")
	eq(#told(1, "play"), 1, "part 1 played") eq(#told(2, "play"), 0, "part 2 played")
	eq(#sent("clip"), 1, "the page not told to give way")
	HOST.wait(1)
	assert(#told(2, "alive") >= 2, "parts not kept")
	local clip = HOST.provided.clip
	clip("ending", 1, 5000)
	eq(told(2, "arm")[1].options.at, 5000, "the next armed for the time")
	eq(told(1, "leave")[1].options.at, 5000, "the one ending told to give way then")
	clip("started", 2)
	eq(#told(1, "hide"), 1, "the one before still showing")
	clip("ending", 1, 6000)
	eq(#told(2, "arm"), 1, "armed by one not showing") eq(#told(1, "arm"), 0, "armed by one not showing")
	clip("ending", 2, 9000)
	eq(told(1, "arm")[1].options.at, 9000, "round again to the first")
	for _, bad in { { "ending", 3, 1 }, { "ending", 1.5, 1 }, { "ending", "1", 1 }, { "started", 0 } } do
		eq(clip(bad[1], bad[2], bad[3]), false, "rubbish taken")
	end
end)

case("the parts pause, play and fade with the page", function()
	HOST.route("media", { paused = true })
	eq(#told(2, "pause"), 1, "the one showing not paused") eq(#told(1, "cancel"), 1, "the next still armed")
	HOST.route("media", { paused = true })
	eq(#told(2, "pause"), 1, "paused twice")
	local plays = #told(2, "play")
	HOST.route("media", { paused = false })
	eq(#told(2, "play"), plays + 1, "not played again")
	HOST.route("media", { paused = "no" })
	HOST.route("leaving", { ms = 2500, wait = 350 })
	eq(#told(1, "fade"), 1) eq(#told(2, "fade"), 1)
	eq(told(2, "fade")[1].options.ms, 2500, "how long the dissolve is") eq(told(2, "fade")[1].options.wait, 350)
	eq(ARRIVE, 5000, "the camera not told to come down")
	HOST.route("leaving", { ms = "long", wait = -5 }) HOST.route("leaving", "x")
	eq(told(2, "fade")[2].options.ms, 900, "rubbish") eq(told(2, "fade")[2].options.wait, 0, "rubbish") eq(told(2, "fade")[3].options.ms, 900)
	eq(TOLD[#TOLD], true, "the mouse given up before it is gone") eq(QUIET, 0, "the camera still up as the picture shows")
	HOST.wait(0.6)
	eq(QUIET, 0, "the camera sent up again")
end)

case("they go in: the screen stops, hides, and the core gets the mouse back", function()
	HOST.route("close", {})
	eq(#sent("stop"), 1, "stopped") eq(HOST.visible, false, "hidden") eq(HOST.focus, false, "mouse kept")
	eq(#told(1, "stop"), 1, "part 1 still there") eq(#told(2, "stop"), 1, "part 2 still there")
	eq(HOST.provided.clip("ending", 2, 1), false, "the parts still followed")
	eq(TOLD[#TOLD], false, "the core wasn't told")
	local n = #TOLD
	HOST.wait(3)
	eq(#TOLD, n, "still talking to the core")
	HOST.route("close", {})
	eq(#sent("stop"), 1, "stopped twice")
end)

case("started again in the middle of play: nothing shows", function()
	local opens = #sent("open")
	HOST.rect, HOST.focus = nil, false
	CORE = { joined = true }
	start()
	HOST.wait(2)
	eq(#sent("open"), opens, "a screen mid-game") eq(HOST.rect, nil, "placed") eq(HOST.focus, false, "the mouse taken")
end)

case("a clip of one part goes round by itself", function()
	PARTS.count, PARTS.told = 1, {}
	CORE = nil
	start()
	HOST.route("hello", {})
	HOST.wait(0.6)
	eq(#told(1, "play"), 1, "not played")
	HOST.provided.clip("ending", 1, 100)
	eq(#told(1, "again"), 1, "not round again") eq(#told(1, "arm"), 0, "armed itself")
	HOST.route("close", {})
end)

case("nothing set up: no screen, unless a clip in parts comes before the game is ready", function()
	NOTHING = true
	local opens = #sent("open")
	PARTS.count, PARTS.told, CORE, HOST.focus = 0, {}, nil, false
	start()
	HOST.wait(30)
	eq(#sent("open"), opens, "a black screen") eq(HOST.focus, false, "the mouse taken")
	PARTS.count = 1
	HOST.wait(0.6)
	eq(#sent("open"), opens + 1, "no screen for a clip in parts")
	HOST.route("hello", {})
	HOST.wait(0.6)
	eq(#told(1, "play"), 1, "not played")
	HOST.route("close", {})
	-- The game ready first: too late for one.
	PARTS.count, CORE = 0, nil
	start()
	HOST.wait(1)
	CORE = { joined = true }
	HOST.wait(1)
	PARTS.count = 1
	HOST.wait(2)
	eq(#sent("open"), opens + 1, "a screen over the game")
	NOTHING, PARTS.count = false, 0
end)

case("as XEL comes: its logo, without a clip or a song", function()
	DEFAULT, CORE, TOLD = true, nil, {}
	start()
	local open = sent("open")[#sent("open")]
	eq(open.logo, "ui/logo.svg", "the logo") eq(open.video, "", "a clip") eq(open.music, "", "a song")
	eq(HOST.focus, true, "the mouse")
	HOST.route("hello", {})
	HOST.route("close", {})
	DEFAULT = false
end)

case("a server chooses: the logo, the clip, or both, and the waves round the logo", function()
	local function opened(show)
		SHOW, CORE, PARTS.count, PARTS.told, HOST.focus = show, nil, 1, {}, false
		start()
		HOST.route("hello", {})
		HOST.wait(0.6)
		local open = sent("open")[#sent("open")]
		HOST.route("close", {})
		return open
	end
	local both = opened(nil)
	eq(both.logo, "ui/logo.svg") eq(both.video, "media/clip.webm") eq(both.waves, true, "no waves") eq(#told(1, "play"), 1, "no parts")
	local logo = opened("logo")
	eq(logo.logo, "ui/logo.svg") eq(logo.video, "", "a clip behind the logo") eq(logo.music, "media/song.ogg", "no song")
	eq(#PARTS.told, 0, "a clip in parts behind the logo") eq(logo.waves, false, "waves where none are wanted")
	local clip = opened("clip")
	eq(clip.logo, "", "a logo over the clip") eq(clip.video, "media/clip.webm") eq(#told(1, "play"), 1, "no parts")
	eq(opened("rubbish").logo, "ui/logo.svg", "rubbish")
	SHOW, PARTS.count = nil, 0
end)

case("the looks an owner sets reach the page; what makes no sense is the usual one instead", function()
	local function opened(look)
		LOOK, CORE, PARTS.count, HOST.focus = look, nil, 0, false
		start()
		LOOK = nil
		HOST.route("hello", {})
		return sent("open")[#sent("open")]
	end
	local open = opened({})
	local look = open.look
	eq(look.loadingLine, false) eq(look.buttons, true) eq(look.bars, true) eq(look.logoSize, 1) eq(look.circleSize, 1) eq(look.waveHeight, 1) eq(look.pulse, 1)
	eq(look.circleColour, "#15162b") eq(#look.background, 3) eq(look.waveColours, nil, "waves of another colour than the accent") eq(open.alone, 1500)
	HOST.route("close", {})
	open = opened({ loadingLine = true, buttons = false, bars = false, logoSize = 1.5, circleSize = 0.8, waveHeight = 2, pulse = 0, circleColour = "#FF0000", background = { "#000000" },
		waveColours = { "#111111", "#222222", "#333333", "#444444" }, accent = "#00ff00", alone = 4 })
	look = open.look
	eq(look.loadingLine, true) eq(look.buttons, false) eq(look.bars, false) eq(look.logoSize, 1.5) eq(look.circleSize, 0.8) eq(look.waveHeight, 2) eq(look.pulse, 0)
	eq(look.circleColour, "#FF0000") eq(#look.background, 1) eq(look.waveColours[4], "#444444") eq(open.accent, "#00ff00") eq(open.alone, 4000)
	-- Its own accent stays when the server says another.
	CORE = { joined = false, accent = "#ff93b2" }
	local themes = #sent("theme")
	HOST.wait(0.6)
	eq(#sent("theme"), themes, "the server's colour over the one set")
	HOST.route("close", {})
	open = opened({ logoSize = "big", circleSize = 99, waveHeight = -1, pulse = 0 / 0, circleColour = "red", background = { "#000000", 5 }, waveColours = { "#111111" }, accent = "pink", alone = {} })
	look = open.look
	eq(look.logoSize, 1) eq(look.circleSize, 2) eq(look.waveHeight, 0) eq(look.pulse, 1) eq(look.circleColour, "#15162b") eq(look.background[1], "#000000")
	eq(look.background[2], "#2b2d52") eq(look.waveColours, nil) eq(open.accent, nil) eq(open.alone, 1500)
	HOST.route("close", {})
	eq(#opened({ background = "#000000" }).look.background, 3)
	HOST.route("close", {})
end)

case("the logo only, and no song: a clip in parts makes no screen of it either", function()
	local opens = #sent("open")
	NOTHING, SHOW, CORE, PARTS.count, PARTS.told = true, "logo", nil, 1, {}
	start()
	HOST.wait(3)
	eq(#sent("open"), opens, "an empty screen") eq(#PARTS.told, 0, "parts asked")
	NOTHING, SHOW, PARTS.count = false, nil, 0
end)

case("it stays as long as they watch, while its page answers", function()
	PARTS.count, PARTS.told, CORE, TOLD = 1, {}, { joined = true }, {}
	local first = true
	local plain_call = call
	function call(...) -- not mid-game when it starts
		local answer, why = plain_call(...)
		if first then first = false return nil, "not running" end
		return answer, why
	end
	start()
	call = plain_call
	HOST.route("hello", {})
	ASKED = 0
	HOST.wait(600)
	assert(ASKED > 500, "the page not asked") eq(HOST.focus, true, "they were thrown out") eq(TOLD[#TOLD], true, "the core has the mouse")
end)

case("a page that breaks lets them go: the mouse back, the clip gone", function()
	local stops = #sent("stop")
	BROKEN = true
	HOST.wait(8)
	eq(HOST.focus, true, "gone for a moment's silence")
	BROKEN = false HOST.wait(1) BROKEN = true
	HOST.wait(8)
	eq(HOST.focus, true, "the silences added up")
	HOST.wait(5)
	eq(HOST.focus, false, "the mouse held for good") eq(HOST.visible, false, "still over the game") eq(#sent("stop"), stops + 1, "not stopped")
	eq(#told(1, "stop"), 1, "the clip still over the game") eq(last_told(), false, "the core still kept away")
	HOST.wait(5)
	eq(HOST.focus, false, "taken again")
	BROKEN = false
end)

case("a way in that never ends is ended", function()
	PARTS.count, PARTS.told, CORE = 0, {}, nil
	start()
	HOST.route("hello", {})
	HOST.route("leaving", { ms = 2500, wait = 350 })
	HOST.wait(9)
	eq(HOST.focus, true, "cut short")
	HOST.wait(2)
	eq(HOST.focus, false, "the mouse held") eq(HOST.visible, false, "still there") eq(last_told(), false, "the core still kept away")
end)

case("its page loaded again while a clip in parts plays: told so, or it would lie black over it", function()
	PARTS.count, PARTS.told, CORE = 1, {}, nil
	start()
	HOST.route("hello", {})
	HOST.wait(0.6)
	local opens, clips = #sent("open"), #sent("clip")
	emit("nui_ready", false)
	eq(#sent("open"), opens, "told twice")
	emit("nui_ready", true)
	assert(#sent("open") > opens, "not told again") assert(#sent("clip") > clips, "over the clip")
	HOST.route("close", {})
end)

case("a page that never comes holds nothing", function()
	local opens = #sent("open")
	CORE = nil
	start()
	eq(#sent("open"), opens + 1, "no screen")
	HOST.wait(21)
	eq(HOST.focus, false, "the mouse still held") eq(last_told(), false, "the core still kept away")
end)

-- What was said since `from`: to the player (ui.notify), in their F9 console ("print: ..."), and to the server.
local function heard(from, text)
	for i = from + 1, #HOST.notices do
		if string.find(HOST.notices[i], text, 1, true) then return HOST.notices[i] end
	end
	return nil
end
local function gave_up(from)
	for i = from + 1, #HOST.sent do
		if HOST.sent[i].name == "xel_loading:gaveUp" then return HOST.sent[i].args end
	end
	return nil
end
-- Every screen of the cases above sees the game ready, so that none of them gives up in the cases below.
local function settle()
	CORE = { joined = true }
	HOST.wait(1)
end

case("the game never gets ready: after giveUp the screen goes, the mouse is theirs, and the player, F9 and the server say why", function()
	settle()
	local notes, sent_, stops = #HOST.notices, #HOST.sent, #sent("stop")
	DEFAULT, PARTS.count, CORE = true, 0, nil
	start()
	DEFAULT = false
	HOST.route("hello", {})
	CORE = { joined = false, settings = true, page = false } -- the server answered; xel_core's page never did
	HOST.wait(80)
	eq(HOST.focus, true, "gone too soon") eq(gave_up(sent_), nil, "the server told too soon") eq(heard(notes, "XEL interface"), nil, "told too soon")
	HOST.wait(11)
	eq(HOST.focus, false, "the mouse held") eq(HOST.visible, false, "still over the game") eq(#sent("stop"), stops + 1, "not stopped")
	assert(heard(notes, "This server's XEL interface didn't start"), "the player not told")
	assert(heard(notes, "print: xel_loading: 90 s") and heard(notes, "resources/xel_core/ui"), "nothing in the F9 console")
	local args = gave_up(sent_)
	assert(args, "the server not told") eq(args[1], "page", "the cause") eq(args[2], 90, "the time")
	eq(last_told(), false, "the core still kept away")
	local n = #HOST.sent
	HOST.wait(30)
	eq(gave_up(n), nil, "said again")
end)

case("in the server's language, and a core that doesn't answer at all is named as such", function()
	settle()
	local notes, sent_ = #HOST.notices, #HOST.sent
	DEFAULT, CORE = true, { joined = false, language = "fr", settings = false, page = false }
	start()
	DEFAULT = false
	HOST.route("hello", {})
	HOST.wait(1)
	CORE = nil -- gone
	HOST.wait(91)
	assert(heard(notes, "L'interface XEL de ce serveur n'a pas démarré"), "not in French")
	eq(gave_up(sent_)[1], "core", "the cause")
	assert(heard(notes, "xel_core doesn't answer in this game"), "the cause not in F9")
end)

case("a core that never says a word: told to join again after 30 seconds; one that comes late isn't given up", function()
	settle()
	local notes, sent_ = #HOST.notices, #HOST.sent
	DEFAULT, CORE = true, nil
	start()
	DEFAULT = false
	HOST.route("hello", {})
	HOST.wait(28)
	eq(gave_up(sent_), nil, "too soon")
	HOST.wait(4)
	local args = gave_up(sent_)
	assert(args, "not told") eq(args[1], "core", "the cause") assert(args[2] >= 30 and args[2] <= 32, "the time")
	eq(HOST.focus, false, "the mouse held")
	assert(heard(notes, "Leave the server and join again"), "the player not told what to do")
	eq(heard(notes, "This server's XEL interface"), nil, "told both")
	settle()
	sent_ = #HOST.sent
	DEFAULT, CORE = true, nil
	start()
	DEFAULT = false
	HOST.route("hello", {})
	HOST.wait(25)
	CORE = { joined = false }
	HOST.wait(1)
	CORE = nil -- started again on the server: not a core that was left out
	HOST.wait(40)
	eq(gave_up(sent_), nil, "given up after it had answered")
	HOST.wait(30)
	eq(gave_up(sent_)[2] >= 90, true, "never given up")
end)

case("the game ready in time: no word of giving up, ever", function()
	settle()
	local notes, sent_ = #HOST.notices, #HOST.sent
	DEFAULT, CORE = true, { joined = false }
	start()
	DEFAULT = false
	HOST.route("hello", {})
	HOST.wait(60)
	CORE = { joined = true }
	HOST.wait(1)
	HOST.route("close", {})
	HOST.wait(120)
	eq(gave_up(sent_), nil, "the server told") eq(heard(notes, "XEL interface"), nil, "the player told")
end)

case("gone before the game is ready (Enter after `most`): still told when giveUp comes; giveUp = 0 never gives up", function()
	settle()
	local notes, sent_ = #HOST.notices, #HOST.sent
	CORE, LOOK = { joined = false }, { most = 10, giveUp = 40 }
	start()
	LOOK = nil
	HOST.route("hello", {})
	HOST.wait(11)
	eq(#sent("ready") > 0, true, "the way in not shown after most")
	HOST.route("leaving", {})
	HOST.route("close", {})
	eq(HOST.focus, false, "the mouse held")
	HOST.wait(20)
	eq(gave_up(sent_), nil, "too soon")
	HOST.wait(10)
	eq(gave_up(sent_)[2], 40, "not told after it went")
	assert(heard(notes, "This server's XEL interface"), "the player not told")
	settle()
	sent_ = #HOST.sent
	CORE, LOOK = nil, { giveUp = 0 }
	start()
	LOOK = nil
	HOST.route("hello", {})
	HOST.wait(200)
	eq(gave_up(sent_), nil, "gave up with 0") eq(HOST.focus, true, "the screen went with 0")
	HOST.route("close", {})
end)

case("the game stands still while the screen goes up and the platform cuts it: put up again", function()
	local rect, cuts, opened = SetNuiRect, 1, #sent("open")
	function SetNuiRect(...)
		if cuts > 0 then
			cuts -= 1
			error("took longer than 100 ms: stopped")
		end
		return rect(...)
	end
	LOAD()
	pcall(HOST.wait, 0.05) -- the platform goes on after a timer that failed; the stand-in stops
	eq(#sent("open"), opened, "put up in spite of it")
	HOST.wait(0.6)
	eq(#sent("open"), opened + 1, "not put up again")
	HOST.wait(1.2)
	eq(#sent("open"), opened + 1, "put up more than once")
	SetNuiRect = rect
end)

HOST.print(`{passed} passed, {failed} failed`)
