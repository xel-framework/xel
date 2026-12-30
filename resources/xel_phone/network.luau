-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The players' network on the phone's own feed: the last posts, their pictures and comments. Read before it opens, since the
-- screen keeps what it opened with: as they arrive, and again on its tile. The first
-- one is an entry to write a post, and so is the first comment under each. The server decides who sees, likes and writes what.

local NAME = "network"
local POSTS = 10 -- one page of the server's
local AGAIN = 5 -- seconds before the posts are read again
local LATER = { not_ready = true, slow_down = true, timeout = true, database = true } -- worth asking again for; anything else waits for the tile
local STOCK = "590c3b27" -- the feed ours takes the place of
local LETTERS, COMMENT, HANDLE = 300, 150, 20 -- of a post, a comment and a name, unless the server says less

local loaded = 0 -- counts the characters: an answer for the last one is dropped
local list = {} -- the posts on the screen
local open, busy, stale, last = false, false, false, 0
local limits = {}
local under, since = nil, 0 -- the post whose comments they are on

local say = PHONE_SAY

local refresh -- below

-- Its comments, before it is shown: a page of comments keeps what it opened with too.
local function thread_of(post)
	post.thread = { { name = say("comment"), text = say("commentHint") } }
	if post.comments == 0 then
		return
	end
	local got = XEL.callback("social.comments", post.at)
	for _, said in type(got) == "table" and type(got.comments) == "table" and got.comments or {} do
		table.insert(post.thread, { name = "@" .. tostring(said.handle), text = said.text })
	end
end

local function refused(why)
	XEL.notify(PHONE_WORDS and PHONE_WORDS[why] or say("failed"))
end

-- Waits. What the server says to it; somebody without an account on the network is asked for a name there first.
local function write(name: string, form)
	local done, why = XEL.callback(name, form)
	if why == "no_account" then
		local handle = PHONE_WRITE(say("handle"), HANDLE, true)
		if not handle or handle == "" then
			return nil
		end
		done, why = XEL.callback("social.create", { handle = handle, name = handle })
		if done then
			done, why = XEL.callback(name, form)
		end
	end
	if not done then
		refused(why)
	end
	return done
end

-- Waits. `photo`: one of their own, by its id.
function PHONE_POST(photo: string?)
	local text = PHONE_WRITE(say(if photo then "photoText" else "postText"), limits.post or LETTERS)
	if text and (text ~= "" or photo) and write("social.post", { text = text, photo = photo }) then
		PHONE_TAKEN(photo)
		XEL.notify(say("posted"))
	end
end

local function comment(post)
	local text = PHONE_WRITE(say("commentText"), limits.comment or COMMENT)
	local said = text and text ~= "" and write("social.comment", { post = post.at, text = text })
	if type(said) == "table" then
		post.comments += 1
		table.insert(post.thread, 2, { name = "@" .. tostring(said.handle), text = said.text })
		PHONE_SCREENS.posts(NAME, list)
	end
end

local function chosen(action: string, post)
	if action == "comment" and post.at then
		if under ~= post then
			under, since = post, now()
		end
		return
	end
	under = nil
	if action == "tile" then
		refresh()
	elseif action == "button" then
		PHONE_POST(PHONE_TAKEN())
	elseif action == "like" and post.at and not post.wait then
		post.wait = true
		local got, why = XEL.callback("social.like", post.at, not post.liked)
		post.wait = false
		if type(got) == "table" then
			post.likes, post.liked = got.likes, got.liked
			PHONE_SCREENS.posts(NAME, list)
		else
			refused(why)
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
	local posts = { { button = true, name = say("newPost"), caption = say("newPostHint"), picture = PHONE_PICTURE(PHONE_TAKEN()) } }
	for i, post in got.posts do
		if i > POSTS then
			break
		end
		local one = {
			at = post.at, name = "@" .. tostring(post.handle), caption = post.text, likes = post.likes, liked = post.liked == true,
			comments = tonumber(post.comments) or 0, avatar = PHONE_PICTURE(post.avatar), picture = PHONE_PICTURE(post.photo),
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
		if open then
			pcall(phone.hide, STOCK)
		end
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
	limits = type(got.limits) == "table" and got.limits or limits
	if PHONE_HANDSET then
		PHONE_HANDSET(got)
	end
	for _, hears in PHONE_STATES do
		hears(got)
	end
	if Config.network and got.phone and not open then
		refresh()
	elseif not got.phone and open then
		open, stale = false, false
		PHONE_SCREENS.close(NAME)
		pcall(phone.hide, STOCK, false)
	end
end

-- Choosing a comment says nothing: a button of ours writes one. Not with the press that opened the page.
on("tick", function()
	local post = under
	if PHONE_BUTTON(NAME, post and say("comment")) and now() - since > 0.5 then
		XEL.thread(comment, post)
	end
end)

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
	under = nil
	if open then
		pcall(phone.hide, STOCK, false)
	end
	open, stale, list = false, false, {}
	PHONE_SCREENS.close(NAME)
	if PHONE_HANDSET then
		PHONE_HANDSET(nil)
	end
	for _, hears in PHONE_STATES do
		hears(nil)
	end
end)

set_interval(1000, function()
	if stale and not busy and now() - last >= AGAIN then
		refresh()
	end
end)
