-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Apps on the phone's other stock screens, with our own words, rows and pictures in them. For now the feed: posts with a
-- picture, and their comments. What a choice does is for whoever opened the screen, and the server decides it.
--
-- PHONE_SCREENS.feed(name, words, posts, on): boolean   a tile that opens a feed; false where the platform can't
-- PHONE_SCREENS.posts(name, posts): boolean             other posts in it
-- PHONE_SCREENS.close(name)                             the tile goes
-- PHONE_SCREENS.event(e): boolean                       an event of the phone's: whether it was for one of these
--
-- A post: {name, avatar?, verified?, caption?, place?, picture?, likes?, comments?, thread = {{name, text}, ...}?, button?}, pictures
-- by their keys (`phone.picture`). on(action, post, index): "post" (they are on it), "comments", "comment" (they are on
-- one of them: choosing one says nothing), "options", "like", "profile", "button" (a post that is an entry to choose, and nothing else); and
-- on("tile") when they are on the tile: time to read again what it will open with; on("left") when they go back or put it away.

local FEED = "590c3b27" -- the stock screen it borrows
local BYTES = 255 -- of one text
local POSTS, THREAD = 100, 8 -- shown at most

local open = {} -- by name: {id, posts, on}

PHONE_SCREENS = {}
PHONE_HEARS = {} -- each is given the phone's events in turn, until one says it was its own
PHONE_STATES = {} -- each is given what the server says of the phone, and nil when the character leaves

function PHONE_SAY(key: string): string
	local ok, lang = pcall(XEL.language, Config.locale)
	return (ok and Config.text[lang] or Config.text.en)[key] or Config.text.en[key]
end

-- One line, whole letters, and no sign the game reads as an order (~r~): players write these.
local function clean(value): string?
	local text = tostring(value or "")
	if not utf8.len(text) then
		return nil
	end
	text = text:gsub("%c", " "):gsub("~", "-")
	if #text > BYTES then
		local stop = BYTES + 1
		while stop > 1 and bit32.band(text:byte(stop), 0xC0) == 0x80 do
			stop -= 1
		end
		text = text:sub(1, stop - 1)
	end
	return text:find("%S") and text or nil
end
PHONE_CLEAN = clean

-- The picture of an app of Config.apps, by its resource (with or without "xel_") or its name in icons.luau: its key, or nil.
-- Made once: the game keeps it until it ends.
local icons = {}
function PHONE_ICON(app): string?
	local name = app
	for _, one in Config.apps do
		if one.resource == app or one.resource == "xel_" .. tostring(app) then
			name = one.picture
		end
	end
	if type(name) ~= "string" or not PHONE_ICONS[name] then
		return nil
	end
	if icons[name] == nil then
		local ok, key = pcall(phone.picture, name, PHONE_ICONS[name])
		icons[name] = ok and type(key) == "string" and key or nil -- asked again next time: a restart's old one may still be there
	end
	return icons[name]
end

-- Where a tile stands among the added ones, whoever's answer comes first: Config.order, then Config.apps.
function PHONE_PLACE(name: string): number?
	local place = table.find(Config.order or {}, name)
	if place then
		return place
	end
	for i, one in Config.apps do
		if one.resource == name then
			return 100 + i
		end
	end
	return nil
end

local function count(value): number
	return math.clamp(math.floor(tonumber(value) or 0), 0, 999999999)
end

local function ready(posts)
	local out = {}
	for i, post in posts do
		if i > POSTS then
			break
		end
		local thread = {}
		for _, said in post.thread or {} do
			local name, text = clean(said.name), clean(said.text)
			if name and text and #thread < THREAD then
				table.insert(thread, { name = name, text = text })
			end
		end
		-- Always one for one: the phone answers by a post's number.
		table.insert(out, {
			name = clean(post.name) or "?", avatar = post.avatar, verified = post.verified == true, caption = clean(post.caption),
			place = clean(post.place), picture = post.picture, likes = count(post.likes), comments = count(post.comments or #thread),
			thread = thread, button = post.button == true,
		})
	end
	return out
end

-- Whether the phone takes apps: not yet when the game has just started.
function PHONE_THERE(): boolean
	if type(phone) ~= "table" or type(phone.available) ~= "function" then
		return false
	end
	local ok, there = pcall(phone.available)
	return ok and there == true
end

local function able(): boolean
	return PHONE_THERE() and type(phone.screen_feed) == "function"
end

function PHONE_SCREENS.posts(name: string, posts): boolean
	local app = open[name]
	if not app or not pcall(phone.screen_feed, name, ready(posts)) then
		return false
	end
	app.posts = posts
	return true
end

function PHONE_SCREENS.feed(name: string, words: string, posts, on): boolean
	if not able() then
		return false
	end
	local ok, id = pcall(phone.app_add, name, clean(words) or name, FEED, FEED, PHONE_PLACE(name))
	if not ok or type(id) ~= "string" then
		return false
	end
	open[name] = { id = id, posts = posts, on = on }
	if not PHONE_SCREENS.posts(name, posts) then
		PHONE_SCREENS.close(name) -- never the game's own posts under our tile
		return false
	end
	return true
end

function PHONE_SCREENS.close(name: string)
	if open[name] then
		open[name] = nil
		pcall(phone.app_remove, name)
	end
end

function PHONE_SCREENS.event(e): boolean
	for _, app in open do
		if e.app == app.id then
			local post = app.posts[tonumber(e.post) or 0]
			if app.on and e.kind == "focus" and e.action == nil then
				app.on("tile")
			elseif app.on and (e.kind == "back" or e.kind == "exit") then
				app.on("left")
			elseif post and app.on and type(e.action) == "string" then
				app.on(e.action, post, e.post)
			end
			return true
		end
	end
	return false
end
