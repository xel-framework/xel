-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The players' network on the phone's own feed: the last posts, their pictures and comments. Read before it opens, since the
-- screen keeps what it opened with: as they arrive, and again on its tile. The server decides who sees and likes what.

local NAME = "network"
local POSTS = 10 -- one page of the server's
local PICTURES = 16 -- kept in this game; the oldest makes room
local AGAIN = 5 -- seconds before the posts are read again
local LATER = { not_ready = true, slow_down = true, timeout = true, database = true } -- worth asking again for; anything else waits for the tile
local PARTS = 20 -- of one photo, at most

local loaded = 0 -- counts the characters: an answer for the last one is dropped
local list = {} -- the posts on the screen
local open, busy, stale, last = false, false, false, 0
local pictures, order = {}, {} -- photo id -> the picture's key

local function say(key: string): string
	local ok, lang = pcall(XEL.language, Config.locale)
	return (ok and Config.text[lang] or Config.text.en)[key] or Config.text.en[key]
end

-- A photo of the server's, in this game's pictures: its key, nil when it can't be had.
local function picture(id): string?
	if type(id) ~= "string" then
		return nil
	elseif pictures[id] then
		return pictures[id]
	end
	local parts, count = {}, 1
	while #parts < count do
		local got = XEL.callback("photos.get", id, #parts + 1)
		if type(got) ~= "table" or type(got.data) ~= "string" then
			return nil
		end
		table.insert(parts, got.data)
		count = math.clamp(tonumber(got.parts) or 1, 1, PARTS)
	end
	if #order >= PICTURES then
		local old = table.remove(order, 1)
		if type(phone.picture_drop) == "function" then
			pcall(phone.picture_drop, pictures[old])
		end
		pictures[old] = nil
	end
	local ok, key = pcall(phone.picture, "photo" .. id, table.concat(parts))
	if not ok or type(key) ~= "string" then
		return nil
	end
	pictures[id] = key
	table.insert(order, id)
	return key
end

local refresh -- below

-- Its comments, before it is shown: a page of comments keeps what it opened with too.
local function thread_of(post)
	if post.comments == 0 then
		return
	end
	local got = XEL.callback("social.comments", post.at)
	local thread = {}
	for _, said in type(got) == "table" and type(got.comments) == "table" and got.comments or {} do
		table.insert(thread, { name = "@" .. tostring(said.handle), text = said.text })
	end
	post.thread = thread
end

local function chosen(action: string, post)
	if action == "tile" then
		refresh()
	elseif action == "like" and not post.wait then
		post.wait = true
		local got, why = XEL.callback("social.like", post.at, not post.liked)
		post.wait = false
		if type(got) == "table" then
			post.likes, post.liked = got.likes, got.liked
			PHONE_SCREENS.posts(NAME, list)
		elseif PHONE_WORDS and PHONE_WORDS[why] then
			XEL.notify(PHONE_WORDS[why])
		end
	end
end

local function read()
	local who = loaded
	local got, why = XEL.callback("social.feed", { kind = "all" })
	if who ~= loaded then
		return
	elseif type(got) ~= "table" or type(got.posts) ~= "table" then
		stale = LATER[why] == true
		return
	end
	local posts = {}
	for i, post in got.posts do
		if i > POSTS then
			break
		end
		local one = {
			at = post.at, name = "@" .. tostring(post.handle), caption = post.text, likes = post.likes, liked = post.liked == true,
			comments = tonumber(post.comments) or 0, avatar = picture(post.avatar), picture = picture(post.photo),
		}
		thread_of(one)
		table.insert(posts, one)
		if who ~= loaded then
			return
		end
	end
	list = posts
	if open then
		PHONE_SCREENS.posts(NAME, list)
	else
		open = PHONE_SCREENS.feed(NAME, say("network"), list, function(action, post)
			XEL.thread(chosen, action, post)
		end)
	end
end

function refresh()
	if busy or not XEL.isLoaded() or now() - last < AGAIN then
		stale = true
		return
	end
	busy, stale, last = true, false, now()
	XEL.thread(function()
		pcall(read)
		busy = false
	end)
end

local function state(got)
	if type(got) ~= "table" then
		return
	end
	PHONE_WORDS = type(got.words) == "table" and got.words or PHONE_WORDS
	if PHONE_HANDSET then
		PHONE_HANDSET(got)
	end
	if Config.network and got.phone and not open then
		refresh()
	elseif not got.phone and open then
		open, stale = false, false
		PHONE_SCREENS.close(NAME)
	end
end

net.on("xel_phone:state", state)
net.on("xel_phone:changed", function(what)
	if what == "social" and open then
		stale = true
	end
end)

XEL.on("playerLoaded", function()
	local who = loaded
	XEL.callback("state", function(got)
		if who == loaded then
			state(got)
		end
	end)
end)

XEL.on("playerUnloaded", function()
	loaded += 1
	open, stale, list = false, false, {}
	PHONE_SCREENS.close(NAME)
	if PHONE_HANDSET then
		PHONE_HANDSET(nil)
	end
end)

set_interval(1000, function()
	if stale and not busy and now() - last >= AGAIN then
		refresh()
	end
end)
