-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Apps on the phone's other stock screens, with our own words, rows and pictures in them. For now the feed: posts with a
-- picture, and their comments. What a choice does is for whoever opened the screen, and the server decides it.
--
-- PHONE_SCREENS.feed(name, words, posts, on): boolean   a tile that opens a feed; false where the platform can't
-- PHONE_SCREENS.posts(name, posts): boolean             other posts in it
-- PHONE_SCREENS.close(name)                             the tile goes
-- PHONE_SCREENS.event(e): boolean                       an event of the phone's: whether it was for one of these
--
-- A post: {name, avatar?, verified?, caption?, place?, picture?, likes?, comments?, thread = {{name, text}, ...}?}, pictures by
-- their keys (`phone.picture`). on(action, post, index): "post" (they are on it), "comments", "options", "like", "profile"; and
-- on("tile") when they are on the tile: time to read again what it will open with.

local FEED = "590c3b27" -- the stock screen it borrows
local BYTES = 255 -- of one text
local POSTS, THREAD = 100, 8 -- shown at most

local open = {} -- by name: {id, posts, on}

PHONE_SCREENS = {}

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
			thread = thread,
		})
	end
	return out
end

local function able(): boolean
	if type(phone) ~= "table" or type(phone.screen_feed) ~= "function" then
		return false
	end
	local ok, there = pcall(phone.available)
	return ok and there == true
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
	local ok, id = pcall(phone.app_add, name, clean(words) or name, FEED, FEED)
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
			elseif post and app.on and type(e.action) == "string" then
				app.on(e.action, post, e.post)
			end
			return true
		end
	end
	return false
end
