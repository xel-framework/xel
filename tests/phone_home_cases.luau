-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- xel_phone: the home screen (wallpaper, notices, stock apps), writing, the camera and the gallery.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    the phone's home: " .. name) else failed += 1 HOST.print("FAIL  the phone's home: " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end
function call() return nil end
local words_of = {}
local apps, feeds, albums, queue, hidden, paper, notices, prompts, png, state_now = {}, {}, nil, {}, {}, "unset", nil, {}, nil, 9
me = function() return { id = 7 } end
players = function() return {} end
ui.prompt = function(words) table.insert(prompts, words or "-") end
ui.prompt_pressed = function() return false end
ui.game_notice = function() error("a box in the corner") end
text = { set = function(label, words) words_of[label] = words return true end }
local ids = { network = "0badfeed", photos = "0badf070" }
phone = {
	available = function() return true end,
	state = function() return state_now, "home" end,
	app_add = function(name, _, _, _, place) apps[name] = place or "last" return ids[name] or "00000001" end,
	app_remove = function(name) apps[name] = nil return true end,
	app_icon = function() end, capture = function() return true end, screen_rows = function() end, screen_texts = function() end, screen_list = function() end,
	picture = function(name) return string.format("%016x", #name * 100 + name:byte(-1)) end,
	picture_drop = function() return true end,
	hide = function(id, on_) hidden[id] = on_ ~= false or nil return true end,
	wallpaper = function(key) paper = key return key or nil end,
	notices = function(list) for _, n in list do assert(#n.title > 0 and #n.title <= 255, "a title") end assert(#list <= 12, "too many") notices = list end,
	screen_feed = function(name, posts) feeds[name] = posts end,
	screen_gallery = function(_, list) for _, a in list do assert(#a.photos <= 19, "too many photos") end albums = list end,
	photo = function(_, square) assert(square, "with the camera's buttons on it") return true end,
	photo_poll = function() local p = png png = nil return p end,
	events = function() local q = queue queue = {} return q end,
}

LOAD()
emit("resource_started", "xel_phone")
local SHARED = { config = { interaction = "native", locale = "en", currency = "$" }, jobs = {}, gangs = {}, items = {}, groups = {} }
local function load(id)
	HOST.server("xel:client:load", { source = 7, citizenid = id, job = { name = "unemployed", onDuty = false, grade = { level = 0 } }, items = {}, money = { bank = 1, cash = 1, dirty = 0 }, metadata = {} }, SHARED)
end
local function asked(name)
	for i = #HOST.sent, 1, -1 do
		local s = HOST.sent[i]
		local args = s.args or s
		if s.name == "xel:cb:xel_phone" and args[2] == name then return args end
	end
	return nil
end
local function times(name) local n = 0 for _, s in HOST.sent do if s.name == "xel:cb:xel_phone" and (s.args or s)[2] == name then n += 1 end end return n end
local function answer(name, ...) local q = asked(name) assert(q, "not asked: " .. name) HOST.server("xel:cbr:xel_phone", q[1], true, ...) end
local function refuse(name, why) local q = asked(name) assert(q, "not asked: " .. name) HOST.server("xel:cbr:xel_phone", q[1], false, why) end
local function event(e) table.insert(queue, e) HOST.wait(0.1) end
local function press(button) HOST.pad = button HOST.wait(0.02) HOST.pad = nil HOST.wait(0.1) end
local function type_in(text) HOST.wait(0.5) HOST.typed = text HOST.wait(0.1) end
local ORANGE, BLUE = "d1c44f9a2ee513f9", "c58e8a5d46542b25"
local function state(more) local s = { phone = true, words = { no_account = "No account yet." }, limits = { post = 300, comment = 10 } } for k, v in more or {} do s[k] = v end return s end

case("no card before anybody is there", function() eq(#notices, 0) end)

case("the wallpaper is the character's, the stock apps of no use go", function()
	load("A1")
	answer("state", state({ wallpaper = ORANGE }))
	eq(paper, ORANGE) eq(hidden["daaf4950"], true) eq(hidden["00945ad8"], true) eq(hidden["a4feb6f7"], nil) eq(words_of["8aa9dd09"], "Notifications") eq(words_of["28628aad"], "Nothing new")
	HOST.server("xel_phone:state", state({ wallpaper = "rubbish" }))
	eq(paper, false, "not a key")
end)

case("one they choose is kept: the last of several, and an older state doesn't undo it", function()
	event({ kind = "wallpaper", app = "00000000", index = 1, id = ORANGE })
	event({ kind = "wallpaper", app = "00000000", index = 1, id = BLUE })
	paper = "chosen in the game"
	HOST.server("xel_phone:state", state({ wallpaper = ORANGE }))
	eq(paper, "chosen in the game")
	HOST.wait(1.6)
	eq(times("settings.set"), 1) eq(asked("settings.set")[3].wallpaper, BLUE)
	answer("settings.set", state({ wallpaper = BLUE }))
	HOST.server("xel_phone:state", state({ wallpaper = BLUE }))
	eq(paper, "chosen in the game", "it is there already")
	event({ kind = "wallpaper", app = "00000000", index = 1, id = "~r~" })
	HOST.wait(1.6)
	eq(times("settings.set"), 1, "not a key")
end)

case("notices: the newest first, a row to clear them, opened by the server", function()
	answer("notices.list", { { id = "n2", title = "Bank", text = "250 ~r~came" }, { id = "n1", title = "Garage", app = "garage" } })
	eq(#notices, 3) eq(notices[1].picture, nil) eq(type(notices[2].picture), "string", "the app's own") eq(notices[1].title, "Bank") eq(notices[1].text, "250 -r-came") eq(notices[3].title, "Clear all")
	event({ kind = "notice", app = "00000000", index = 1, id = "x" })
	eq(asked("notices.open")[3], "n1")
	event({ kind = "notice", app = "00000000", index = 2, id = "x" })
	eq(table.concat(asked("notices.read")[3], " "), "n2 n1", "those on the page, by their names")
	event({ kind = "notice", app = "00000000", index = 7, id = "x" })
	eq(times("notices.open"), 1)
	HOST.server("xel_phone:changed", "notices")
	answer("notices.list", {})
	eq(#notices, 0)
	local many = {} for i = 1, 40 do many[i] = { id = "m" .. i, title = "Line " .. i } end
	HOST.server("xel_phone:changed", "notices")
	answer("notices.list", many)
	eq(#notices, 12) eq(notices[12].title, "Clear these (29 more after)")
	event({ kind = "notice", app = "00000000", index = 11, id = "x" })
	eq(#asked("notices.read")[3], 11) eq(asked("notices.read")[3][11], "m11", "never one they haven't seen")
	table.move(many, 12, 40, 1) for i = 30, 40 do many[i] = nil end
	HOST.server("xel_phone:changed", "notices")
	answer("notices.list", many)
	eq(notices[1].title, "Line 12", "then the next ones")
	eq(notices[12].title, "Clear these (18 more after)")
end)

case("a call: the first row, which answers, then hangs up; the notices stay under it", function()
	local function ring(state, why) HOST.server("xel_phone:call", { id = "c1", number = "512-3456", name = "Lea", state = state, why = why }) end
	ring("incoming")
	eq(#notices, 12) eq(notices[1].title, "Lea is calling you") eq(notices[2].title, "Line 12") eq(notices[12].title, "Clear these (19 more after)")
	event({ kind = "notice", app = "00000000", index = 1, id = "x" })
	eq(asked("notices.open")[3], "m12", "the one under it")
	event({ kind = "notice", app = "00000000", index = 11, id = "x" })
	eq(#asked("notices.read")[3], 10) eq(asked("notices.read")[3][10], "m21", "one less with a call on the page")
	event({ kind = "notice", app = "00000000", index = 0, id = "x" })
	eq(asked("calls.answer")[3], "c1") eq(asked("calls.answer")[4], true) answer("calls.answer", true)
	ring("talking")
	event({ kind = "notice", app = "00000000", index = 0, id = "x" })
	eq(times("calls.hangup"), 1) answer("calls.hangup", true)
	ring("ended", "hung_up")
	eq(notices[1].title, "Line 12")
end)

case("the photos' tile waits for no answer, and one that fails is asked for again", function()
	eq(apps.photos, 3) eq(#albums, 1) eq(albums[1].title, "One moment...")
	local before = times("photos.list")
	HOST.server("xel:cbr:xel_phone", asked("photos.list")[1], false, "unable")
	HOST.wait(3.2)
	eq(times("photos.list"), before + 1)
	answer("photos.list", { photos = {} })
	eq(albums[1].title, "No photos yet")
	HOST.server("xel_phone:changed", "photos")
end)

case("their photos, in two albums", function()
	answer("photos.list", { photos = { { id = "aa" }, { id = "bb" } } })
	answer("photos.get", { data = "AAAA", parts = 1 })
	answer("photos.get", nil)
	eq(apps.photos, 3, "its place, whoever answers first") eq(PHONE_PLACE("network"), 4) eq(PHONE_PLACE("messages"), 1) eq(PHONE_PLACE("xel_taxi"), 102) eq(PHONE_PLACE("xel_other"), nil)
	eq(#albums, 2) eq(#albums[1].photos, 1, "one that can't be had is left out")
	HOST.wait(3.2)
	answer("photos.list", { photos = { { id = "aa" }, { id = "bb" } } }) answer("photos.get", { data = "BBBB", parts = 1 })
	eq(#albums[1].photos, 2, "and asked for again")
	HOST.server("xel_phone:changed", "photos") answer("photos.list", { photos = { { id = "aa" } } })
	eq(#albums[1].photos, 1) eq(albums[2].title, "Delete a photo") eq(hidden["1a7e17bc"], true)
end)

local function to_photo(which)
	event({ kind = "launch", app = ids.photos, index = 0, id = "x" })
	event({ kind = "select", app = ids.photos, index = which, id = "x" })
	eq(prompts[#prompts] == "Post it" or prompts[#prompts] == "Delete it", false, "not before a photo is up")
	event({ kind = "select", app = ids.photos, index = 0, id = "x" })
end

case("a photo of theirs, posted with its words", function()
	to_photo(0)
	eq(prompts[#prompts], "Post it")
	press("a")
	eq(PHONE_WRITING(), true) eq(HOST.typing, true) eq(prompts[#prompts], "post: |", "no other place for words in the viewer")
	press("a") HOST.typed = "\r" HOST.wait(0.1)
	eq(PHONE_WRITING(), true, "the press that opened it sends nothing")
	type_in("Hélloo\b ~r~") HOST.wait(0.2)
	eq(prompts[#prompts], "post (Enter): Héllo ~r~|")
	type_in("\r")
	eq(PHONE_WRITING(), false) eq(HOST.typing, false)
	eq(asked("social.post")[3].text, "Héllo ~r~", "the server cleans it") eq(asked("social.post")[3].photo, "aa")
	local busy = input.overlay_busy
	input.overlay_busy = function() return true end -- as it is for a frame after ours
	refuse("social.post", "no_account")
	HOST.wait(0.1)
	input.overlay_busy = busy
	eq(PHONE_WRITING(), true, "a name on the network first")
	type_in("lea\r")
	eq(asked("social.create")[3].handle, "lea")
	answer("social.create", { handle = "lea" })
	eq(times("social.post"), 2) eq(asked("social.post")[3].photo, "aa")
	answer("social.post", { at = 50 })
	event({ kind = "exit", app = ids.photos, index = 0, id = "x" })
	eq(prompts[#prompts], "-", "no button left behind")
end)

case("a photo deleted, by the server", function()
	to_photo(1)
	eq(prompts[#prompts], "Delete it")
	press("a")
	eq(asked("photos.delete")[3], "aa")
	answer("photos.delete", true)
	HOST.wait(0.1)
	eq(prompts[#prompts], "-", "not twice")
	HOST.server("xel_phone:changed", "photos")
	local before = times("photos.list")
	event({ kind = "exit", app = ids.photos, index = 0, id = "x" })
	eq(times("photos.list"), before + 1, "read again once they left it")
	answer("photos.list", { photos = {} })
	eq(#albums, 1) eq(albums[1].title, "No photos yet") eq(#albums[1].photos, 1, "a picture, or the screen is all white")
	local before = #prompts
	to_photo(0)
	eq(#prompts, before, "nothing to post nor to delete in it")
	event({ kind = "exit", app = ids.photos, index = 0, id = "x" })
end)

case("the camera: one photo at a press, sent in parts", function()
	state_now = 13
	HOST.wait(0.5) press("a")
	eq(asked("photos.start"), nil, "the press that opened it")
	HOST.wait(1) eq(prompts[#prompts], "Keep a photo")
	png = "AAAABBBBCC=="
	press("a") press("a")
	eq(times("photos.start"), 1) eq(asked("photos.start")[3], 12)
	answer("photos.start", { ticket = "t", part = 8, parts = 2 })
	eq(asked("photos.put")[4], 1) eq(asked("photos.put")[5], "AAAABBBB") answer("photos.put", true)
	eq(asked("photos.put")[4], 2) eq(asked("photos.put")[5], "CC==") answer("photos.put", { id = "cc" })
	eq(PHONE_TAKEN(), "cc")
	state_now = 9
	HOST.wait(0.1) eq(prompts[#prompts], "-")
end)

case("the feed's first entry writes a post, with the photo just taken", function()
	answer("social.feed", { posts = { { at = 20, handle = "marco", text = "Hi", likes = 0, comments = 0 } } })
	eq(feeds.network[1].button, false) eq(feeds.network[1].name, "New post") eq(words_of["422779b5"], "Write / comments") eq(hidden["590c3b27"], true)
	event({ kind = "select", app = ids.network, post = 1, action = "comments" })
	event({ kind = "row", app = ids.network, post = 1, action = "comment" })
	local thread = feeds.network[1].thread
	eq(PHONE_WRITING(), true, "its page is for nothing else") eq(thread[1].name, "Words for the photo") eq(thread[1].text, "| Type on the keyboard") eq(thread[2].name, "A: post") eq(thread[2].text, "B: cancel")
	type_in("Suns") HOST.wait(0.2) thread = feeds.network[1].thread eq(thread[1].text, "Suns|") eq(thread[2].name, "Enter: post")
	type_in("\27")
	eq(PHONE_WRITING(), false) eq(times("social.post"), 2, "given up") eq(feeds.network[1].thread[1].text, "Not sent: Suns") eq(#feeds.network[1].thread, 2, "as many rows as it opened with")
	HOST.keys.space = true HOST.wait(0.02) HOST.keys.space = nil
	eq(PHONE_WRITING(), false, "the press that ended it opens nothing")
	HOST.wait(0.5)
	HOST.keys.mouse1 = true HOST.wait(0.02) HOST.keys.mouse1 = nil HOST.wait(0.1)
	eq(PHONE_WRITING(), true, "a click")
	type_in("et\r")
	eq(asked("social.post")[3].text, "Sunset") eq(asked("social.post")[3].photo, "cc")
	answer("social.post", { at = 60 })
	eq(PHONE_TAKEN(), nil, "once") eq(feeds.network[1].thread[1].text, "Press Enter to write here.")
	event({ kind = "back", app = ids.network, index = 1, id = "x" })
	HOST.wait(0.5)
end)

case("a comment, no longer than the server takes", function()
	event({ kind = "select", app = ids.network, post = 2, action = "comments" })
	event({ kind = "row", app = ids.network, post = 2, action = "comment" })
	eq(prompts[#prompts], "Write") eq(feeds.network[2].thread[1].name, "Write a comment")
	press("a")
	eq(PHONE_WRITING(), false, "the press that opened the page")
	event({ kind = "back", app = ids.network, index = 1, id = "x" })
	eq(prompts[#prompts], "-", "no button left behind")
	event({ kind = "row", app = ids.network, post = 2, action = "comment" })
	HOST.wait(0.5)
	press("a")
	eq(PHONE_WRITING(), true)
	type_in("Nice one, really\r")
	eq(asked("social.comment")[3].text, "Nice one,") eq(asked("social.comment")[3].post, 20)
	answer("social.comment", { handle = "lea", text = "Nice one" })
	eq(feeds.network[2].comments, 1) eq(feeds.network[2].thread[2].name, "@lea")
end)

case("an empty gallery after a restart: its picture is asked for again, and photos that are late aren't told as none", function()
	local picture = phone.picture
	phone.picture = function() error("this name is taken") end
	HOST.server("xel_phone:changed", "photos") answer("photos.list", { photos = { { id = "late" } } })
	answer("photos.get", { data = "AAAA", parts = 1 })
	eq(#albums, 1) eq(albums[1].title, "One moment...") eq(#albums[1].photos, 1)
	phone.picture = picture
	local before = times("photos.list")
	HOST.wait(3.2)
	eq(times("photos.list"), before + 1)
	answer("photos.list", { photos = {} })
	eq(albums[1].title, "No photos yet") eq(#albums[1].photos, 1)
end)

case("the camera's own shutter keeps it too: the mouse without a controller, the trigger with one", function()
	event({ kind = "back", app = ids.network, index = 1, id = "x" }) -- from the comments
	state_now = 13
	HOST.held_keys = { mouse1 = true } HOST.wait(0.5)
	local before, kept = times("photos.start"), PHONE_TAKEN()
	HOST.wait(1)
	eq(times("photos.start"), before, "the button held since before the camera")
	local function shot(down, up)
		HOST.wait(0.1) png = "AAAABBBBCC=="
		down() HOST.wait(0.5)
		eq(times("photos.start"), before + 1, "once, however long it is held") before += 1
		up() refuse("photos.start", "slow_down") HOST.wait(0.1)
	end
	HOST.held_keys = nil
	shot(function() HOST.held_keys = { mouse1 = true } end, function() HOST.held_keys = nil end)
	local rt = 0
	input.pad = function() return { rt = rt } end
	shot(function() rt = 1 end, function() rt = 0 end)
	shot(function() HOST.held_keys = { mouse1 = true } end, function() HOST.held_keys = nil end)
	input.pad = nil
	state_now = 9 HOST.wait(0.1) state_now = 13 HOST.wait(0.05) -- the camera again, and a click at once: the game takes its own
	png = "AAAABBBBCC=="
	HOST.held_keys = { mouse1 = true } HOST.wait(0.1) HOST.held_keys = nil HOST.wait(0.3)
	eq(times("photos.start"), before, "not while the picture comes up from black")
	HOST.wait(0.5)
	eq(times("photos.start"), before + 1, "once") before += 1 refuse("photos.start", "slow_down") HOST.wait(1)
	state_now = 9 HOST.wait(0.1) state_now = 13 HOST.wait(0.05)
	HOST.keys.enter = true HOST.wait(0.02) HOST.keys.enter = nil HOST.wait(1)
	eq(times("photos.start"), before, "our own button chose the camera: not at once")
	HOST.keys.enter = true HOST.wait(0.02) HOST.keys.enter = nil png = "AAAABBBBCC==" HOST.wait(0.2)
	eq(times("photos.start"), before + 1, "our own button, on the keyboard") refuse("photos.start", "slow_down")
	eq(PHONE_TAKEN(), kept)
	state_now = 9
	HOST.held_keys = { mouse1 = true } HOST.wait(0.2) HOST.held_keys = nil
	eq(times("photos.start"), before + 1, "not out of the camera")
end)

case("the phone put away, or the character gone, ends the writing", function()
	HOST.wait(0.5)
	event({ kind = "row", app = ids.network, post = 1, action = "comment" })
	eq(PHONE_WRITING(), true)
	state_now = -1 HOST.wait(0.1)
	eq(PHONE_WRITING(), false) eq(HOST.typing, false)
	state_now = 9
	HOST.server("xel:client:unload")
	eq(paper, false) eq(#notices, 0) eq(apps.photos, nil) eq(hidden["1a7e17bc"], nil) eq(hidden["590c3b27"], nil)
end)

HOST.print(`\n{passed} passed, {failed} failed`)
