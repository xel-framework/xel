-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The players' network on the phone's own feed: the last posts, their pictures and comments. Read before it opens, since the
-- screen keeps what it opened with: as they arrive, and again on its tile. The tile itself waits for none of them: the home screen
-- only takes new ones as the phone comes out. The first post is an entry to write a post, and so is the first comment under each: they become the field, on the page of comments, which
-- is the one page of the feed whose words change while it is open. The server decides who sees, likes and writes what.

local NAME = "network"
local POSTS = 10 -- one page of the server's
local AGAIN = 5 -- seconds before the posts are read again
local LATER = { not_ready = true, slow_down = true, timeout = true, database = true } -- worth asking again for; anything else waits for the tile
local COMMENTS = { "422779b5", "ad155836" } -- the button that opens a post's page, and the title of it: one writes there, too
local STOCK = "590c3b27" -- the feed ours takes the place of
local LETTERS, COMMENT, HANDLE = 300, 150, 20 -- of a post, a comment and a name, unless the server says less

local WAIT = 5 -- seconds before the phone's state is asked for again, when no answer came

local loaded = 0 -- counts the characters: an answer for the last one is dropped
local list = {} -- the posts on the screen
local open, busy, stale, last = false, false, false, 0
local limits = {}
local told = false -- the server said what they carry
local early = nil -- what it said before the phone's own screens were there
local under, since = nil, 0 -- the post whose comments they are on
local ENTRY = "new" -- the entry's key among the drafts; a post's is its hour
local drafts = {} -- what they gave up or what wasn't sent
local field, field_at = nil, nil -- what they write now, and on which post's page

local say = PHONE_SAY

local refresh -- below

-- Its comments, before it is shown: a page of comments keeps what it opened with too.
local function thread_of(post)
	post.said = {}
	if (post.comments or 0) == 0 then
		return
	end
	local got = XEL.callback("social.comments", post.at)
	for _, said in type(got) == "table" and type(got.comments) == "table" and got.comments or {} do
		table.insert(post.said, { name = "@" .. tostring(said.handle), text = said.text })
	end
end

-- What its page of comments shows: the place to write, then what was said, the newest first. The page keeps the number of rows it
-- opened with, and only their words change: so there are two at least, and the second says the keys while they write.
local function lay(post)
	local mine = field_at == post and field or nil
	local left = drafts[post.at or ENTRY]
	local rows = table.clone(post.said or {})
	if mine then
		rows[1] = { name = mine.send, text = mine.stop or "..." }
		table.insert(rows, 1, { name = mine.what, text = mine.text })
	else
		if #rows == 0 then
			rows[1] = if post.at then { name = say("noComments"), text = say("firstComment") } else { name = say("photo"), text = say("newPostPhoto") }
		end
		local key = say(if PHONE_PAD() then "padSend" else "keySend")
		table.insert(rows, 1, {
			name = say(if post.at then "comment" else "newPost"),
			text = if left then `{say("draft")} {left}` else (say("pressToWrite"):gsub("{key}", key)),
		})
	end
	post.thread = rows
end

local function put(post)
	lay(post)
	PHONE_SCREENS.posts(NAME, list)
end

local function refused(why)
	XEL.notify(PHONE_WORDS and PHONE_WORDS[why] or say("failed"))
end

-- Waits. What the server says to it; somebody without an account on the network is asked for a name there first.
local function write(name: string, form, show)
	local done, why = XEL.callback(name, form)
	if why == "no_account" then
		local handle = PHONE_WRITE({ what = say("handle"), verb = "save", most = HANDLE, show = show, next = true, keep = true })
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

-- Waits. Their words, in the field of a post's page, or in the button beside the phone without one; then what the server says to
-- them. What isn't sent is there the next time.
local function compose(post, key, ask, name: string, form)
	local who = loaded
	local show = post and function(now_shown)
		field, field_at = now_shown, now_shown and post
		put(post)
	end
	ask.show, ask.text, ask.keep = show, drafts[key], true
	local text, left = PHONE_WRITE(ask)
	local done
	if who == loaded then
		drafts[key] = left ~= "" and left or nil
		if text and (text ~= "" or form.photo) then
			form.text = text
			done = write(name, form, show)
			if done and who == loaded then
				drafts[key] = nil
			end
		end
	end
	if show and who == loaded then
		show(nil)
	end
	return done
end

-- Waits. `photo`: one of their own, by its id. `entry`: the feed's first post, when they write on its page.
function PHONE_POST(photo: string?, entry)
	local ask = { what = say(if photo then "photoText" else "postText"), verb = "post", most = limits.post or LETTERS }
	if compose(entry, if entry then ENTRY else photo or ENTRY, ask, "social.post", { photo = photo }) then
		PHONE_TAKEN(photo)
		XEL.notify(say("posted"))
	end
end

local function comment(post)
	local said = compose(post, post.at, { what = say("commentText"), verb = "post", most = limits.comment or COMMENT }, "social.comment", { post = post.at })
	if type(said) == "table" then
		post.comments += 1
		table.insert(post.said, 1, { name = "@" .. tostring(said.handle), text = said.text })
		put(post)
	end
end

local function start(post)
	if post.at then
		comment(post)
	else
		PHONE_POST(PHONE_TAKEN(), post)
	end
end

local function chosen(action: string, post)
	if action == "comment" then
		if under ~= post then
			under, since = post, now()
			put(post)
			if not post.at then
				start(post) -- there is nothing else on this page
			end
		end
		return
	end
	under = nil
	if action == "tile" then
		refresh()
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

local function entry()
	local post = { name = say("newPost"), caption = say("newPostHint"), comments = 0 }
	lay(post)
	return post
end

local function show()
	list = { entry() }
	if type(text) == "table" and type(text.set) == "function" then
		for _, label in COMMENTS do
			pcall(text.set, label, say("comments"))
		end
	end
	open = PHONE_SCREENS.feed(NAME, say("network"), list, function(action, post)
		XEL.thread(chosen, action, post)
	end)
	if open then
		pcall(phone.hide, STOCK)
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
	local posts = { entry() }
	posts[1].picture = PHONE_PICTURE(PHONE_TAKEN())
	for i, post in got.posts do
		if i > POSTS then
			break
		end
		local one = {
			at = post.at, name = "@" .. tostring(post.handle), caption = post.text, likes = post.likes, liked = post.liked == true,
			comments = tonumber(post.comments) or 0, avatar = PHONE_PICTURE(post.avatar), picture = PHONE_PICTURE(post.photo),
		}
		thread_of(one)
		lay(one)
		table.insert(posts, one)
		if who ~= loaded then
			return
		end
	end
	if under then
		stale = true -- not while they read or write on the page of one of these
		return
	end
	list = posts
	if open then
		PHONE_SCREENS.posts(NAME, list)
	end
end

function refresh()
	if busy or under or not XEL.isLoaded() or now() - last < AGAIN then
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
	told, early = true, not PHONE_THERE() and got or nil
	PHONE_WORDS = type(got.words) == "table" and got.words or PHONE_WORDS
	limits = type(got.limits) == "table" and got.limits or limits
	if PHONE_HANDSET then
		PHONE_HANDSET(got)
	end
	for _, hears in PHONE_STATES do
		hears(got)
	end
	if Config.network and got.network ~= false and got.phone and not open then
		show()
		refresh()
	elseif not got.phone and open then
		open, stale = false, false
		PHONE_SCREENS.close(NAME)
		pcall(phone.hide, STOCK, false)
	end
end

-- Choosing a comment says nothing: a button of ours writes one. Not with the press that opened the page.
local was_pad = false
on("tick", function()
	local post = under
	if PHONE_BUTTON(NAME, post and say("write"), true) and now() - since > 0.5 then
		XEL.thread(start, post)
	elseif post and was_pad ~= PHONE_PAD() and not PHONE_WRITING() then
		was_pad = PHONE_PAD()
		put(post) -- the key it names
	end
end)

net.on("xel_phone:state", state)
net.on("xel_phone:changed", function(what)
	if what == "social" and open then
		stale = true
	end
end)

local function ask()
	local who = loaded
	XEL.callback("state", function(got)
		if who ~= loaded then
			return
		elseif type(got) == "table" then
			state(got)
		elseif not told then
			set_timeout(WAIT * 1000, function()
				if who == loaded and not told then
					ask()
				end
			end)
		end
	end)
end
XEL.on("playerLoaded", ask)

XEL.on("playerUnloaded", function()
	loaded += 1
	told, early = false, nil
	under, field, field_at, drafts = nil, nil, nil, {}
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
	if early and PHONE_THERE() then
		state(early)
	end
	if stale and not busy and now() - last >= AGAIN then
		refresh()
	end
end)
