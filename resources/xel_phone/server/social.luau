-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The players' network: an account with a handle nobody else has, posts, likes, comments, who follows whom, and what
-- players report to the staff. An account belongs to the character, so it stays when the SIM card changes.

local Store, say = Phone.store, Phone.say
local RULES = Config.social

for _, sql in {
	[[CREATE TABLE IF NOT EXISTS xel_phone_accounts(citizenid TEXT PRIMARY KEY, handle TEXT NOT NULL UNIQUE, name TEXT NOT NULL,
		bio TEXT NOT NULL, avatar TEXT, at BIGINT NOT NULL, suspended INTEGER NOT NULL)]],
	[[CREATE TABLE IF NOT EXISTS xel_phone_posts(at BIGINT PRIMARY KEY, citizenid TEXT NOT NULL, body TEXT NOT NULL, photo TEXT,
		hidden INTEGER NOT NULL)]],
	"CREATE INDEX IF NOT EXISTS xel_phone_posts_who ON xel_phone_posts(citizenid, at)",
	"CREATE INDEX IF NOT EXISTS xel_phone_posts_photo ON xel_phone_posts(photo)",
	"CREATE INDEX IF NOT EXISTS xel_phone_accounts_avatar ON xel_phone_accounts(avatar)",
	"CREATE TABLE IF NOT EXISTS xel_phone_likes(post BIGINT NOT NULL, citizenid TEXT NOT NULL, PRIMARY KEY(post, citizenid))",
	"CREATE TABLE IF NOT EXISTS xel_phone_comments(at BIGINT PRIMARY KEY, post BIGINT NOT NULL, citizenid TEXT NOT NULL, body TEXT NOT NULL)",
	"CREATE INDEX IF NOT EXISTS xel_phone_comments_post ON xel_phone_comments(post, at)",
	"CREATE TABLE IF NOT EXISTS xel_phone_follows(citizenid TEXT NOT NULL, other TEXT NOT NULL, PRIMARY KEY(citizenid, other))",
	"CREATE INDEX IF NOT EXISTS xel_phone_follows_other ON xel_phone_follows(other)",
	-- One report by one person for one thing. kind: "post" or "comment".
	[[CREATE TABLE IF NOT EXISTS xel_phone_reports(kind TEXT NOT NULL, target BIGINT NOT NULL, citizenid TEXT NOT NULL, reason TEXT NOT NULL,
		at BIGINT NOT NULL, PRIMARY KEY(kind, target, citizenid))]],
} do
	table.insert(Phone.tables, sql)
end

local FOREVER = 9007199254740991

-- Waits. Somebody's account, or nil.
function Phone.account(citizenid: string)
	return Store.one("SELECT * FROM xel_phone_accounts WHERE citizenid = ?", { citizenid })
end

local function is_staff(player): boolean
	return player:can(RULES.permission) or (RULES.group ~= nil and player:isAtLeast(RULES.group))
end

-- Waits. A notice about something somebody did, once in ten minutes: liking again and again tells it once.
local told = {}
local function tell(citizenid: string, by, key: string, words: string)
	if citizenid == by.citizenid then
		return
	end
	local name = `{key}:{by.citizenid}:{citizenid}`
	if (told[name] or 0) > now() then
		return
	end
	told[name] = now() + 600
	Phone.notify(citizenid, { app = "social", title = say(words, { handle = by.handle }) })
end
set_interval(60000, function()
	for name, till in told do
		if till <= now() then
			told[name] = nil
		end
	end
end)

-- As Phone.answer. `account`: they need one, and get it after `line`; `write`: one that isn't suspended.
local function answer(name: string, rule, fn)
	rule.sim = RULES.needSim or nil
	Phone.answer("social." .. name, rule, function(player, line, ...)
		if not RULES.enabled then
			return nil, "disabled"
		end
		local account, why = Phone.account(player.citizenid)
		if why then
			return nil, why
		elseif (rule.account or rule.write) and not account then
			return nil, "no_account"
		elseif rule.write and tonumber(account.suspended) == 1 then
			return nil, "suspended"
		end
		return fn(player, account, ...)
	end)
end

---------------------------------------------------------------------------
-- Accounts
---------------------------------------------------------------------------

-- What was typed as a handle, or nil. Small letters only, so that two can't look alike by their size.
local function handle_of(value: any): string?
	if type(value) ~= "string" or #value > 21 then
		return nil
	end
	local handle = value:lower():gsub("^@", "")
	return if #handle >= 3 and #handle <= 20 and handle:match("^[a-z0-9_][a-z0-9_%.]*[a-z0-9_]$") then handle else nil
end

-- Waits. An account as a screen shows it to `me` (a citizen id).
local function profile(account, me: string)
	local row, why = Store.one(
		[[SELECT (SELECT COUNT(*) FROM xel_phone_posts WHERE citizenid = ? AND hidden = 0) AS posts,
		(SELECT COUNT(*) FROM xel_phone_follows WHERE other = ?) AS followers,
		(SELECT COUNT(*) FROM xel_phone_follows WHERE citizenid = ?) AS following,
		(SELECT COUNT(*) FROM xel_phone_follows WHERE citizenid = ? AND other = ?) AS followed]],
		{ account.citizenid, account.citizenid, account.citizenid, me, account.citizenid }
	)
	if not row then
		return nil, why
	end
	return {
		handle = account.handle,
		name = account.name,
		bio = account.bio,
		avatar = account.avatar,
		posts = tonumber(row.posts),
		followers = tonumber(row.followers),
		following = tonumber(row.following),
		followed = tonumber(row.followed) > 0,
		mine = account.citizenid == me,
		suspended = tonumber(account.suspended) == 1 or nil,
	}
end

-- Waits. The account of a handle, or nil and why.
local function by_handle(value: any)
	local handle = handle_of(value)
	if not handle then
		return nil, "not_found"
	end
	local account, why = Store.one("SELECT * FROM xel_phone_accounts WHERE handle = ?", { handle })
	return account, if account then nil else why or "not_found"
end

answer("me", { account = true }, function(player, account)
	return profile(account, player.citizenid)
end)

answer("profile", {}, function(player, _, handle)
	local account, why = by_handle(handle)
	if not account then
		return nil, why
	end
	return profile(account, player.citizenid)
end)

local function name_of(value: any): (string?, string?)
	local name, why = Phone.text(value, RULES.name)
	if name == "" then
		return nil, "empty"
	end
	return name, why
end

answer("create", { rate = { 5, 60 } }, function(player, account, form)
	if account then
		return nil, "exists"
	elseif type(form) ~= "table" then
		return nil, "invalid"
	end
	local handle = handle_of(form.handle)
	if not handle then
		return nil, "bad_handle"
	elseif table.find(RULES.reserved, handle) and not is_staff(player) then
		return nil, "taken"
	end
	local name, why = name_of(form.name)
	if not name then
		return nil, why
	end
	local other
	other, why = by_handle(handle)
	if other then
		return nil, "taken"
	elseif why ~= "not_found" then
		return nil, why
	end
	-- Two at the same instant: the second changes nothing, and is read back below.
	if not Store.run(
		"INSERT INTO xel_phone_accounts(citizenid, handle, name, bio, avatar, at, suspended) VALUES(?, ?, ?, '', ?, ?, 0) ON CONFLICT DO NOTHING",
		{ player.citizenid, handle, name, db.NULL, Phone.stamp() }
	) then
		return nil, "database"
	end
	account = Phone.account(player.citizenid)
	if not account or account.handle ~= handle then
		return nil, "taken"
	end
	Phone.changed(player, "social")
	return profile(account, player.citizenid)
end)

answer("edit", { write = true, rate = { 10, 60 } }, function(player, account, form)
	if type(form) ~= "table" then
		return nil, "invalid"
	end
	local name, bio, avatar, why = account.name, account.bio, account.avatar, nil
	if form.name ~= nil then
		name, why = name_of(form.name)
		if not name then
			return nil, why
		end
	end
	if form.bio ~= nil then
		bio, why = Phone.text(form.bio, RULES.bio)
		if not bio then
			return nil, why
		end
	end
	if form.avatar == false then
		avatar = nil
	elseif form.avatar ~= nil then
		if not Phone.ownPhoto(player.citizenid, form.avatar) then
			return nil, "not_found"
		end
		avatar = form.avatar
	end
	if not Store.run("UPDATE xel_phone_accounts SET name = ?, bio = ?, avatar = ? WHERE citizenid = ?", { name, bio, Store.maybe(avatar), player.citizenid }) then
		return nil, "database"
	end
	account.name, account.bio, account.avatar = name, bio, avatar
	Phone.sweep()
	Phone.changed(player, "social")
	return profile(account, player.citizenid)
end)

answer("follow", { write = true, rate = { 20, 60 } }, function(player, me, handle, on_)
	local account, why = by_handle(handle)
	if not account then
		return nil, why
	elseif account.citizenid == player.citizenid then
		return nil, "invalid"
	end
	local sql = if on_ == true
		then "INSERT INTO xel_phone_follows(citizenid, other) VALUES(?, ?) ON CONFLICT(citizenid, other) DO NOTHING"
		else "DELETE FROM xel_phone_follows WHERE citizenid = ? AND other = ?"
	if not Store.run(sql, { player.citizenid, account.citizenid }) then
		return nil, "database"
	end
	if on_ == true then
		tell(account.citizenid, me, "follow", "followed")
	end
	return profile(account, player.citizenid)
end)

---------------------------------------------------------------------------
-- Posts
---------------------------------------------------------------------------

local POST = [[SELECT p.at, p.citizenid, p.body, p.photo, a.handle, a.name, a.avatar,
	(SELECT COUNT(*) FROM xel_phone_likes l WHERE l.post = p.at) AS likes,
	(SELECT COUNT(*) FROM xel_phone_comments c WHERE c.post = p.at) AS comments,
	(SELECT COUNT(*) FROM xel_phone_likes l WHERE l.post = p.at AND l.citizenid = ?) AS liked
	FROM xel_phone_posts p JOIN xel_phone_accounts a ON a.citizenid = p.citizenid WHERE p.hidden = 0 AND ]]

local function shown(row, me: string)
	return {
		at = tonumber(row.at),
		handle = row.handle,
		name = row.name,
		avatar = row.avatar,
		text = row.body,
		photo = row.photo,
		likes = tonumber(row.likes),
		comments = tonumber(row.comments),
		liked = tonumber(row.liked) > 0,
		mine = row.citizenid == me,
	}
end

answer("feed", {}, function(player, _, form)
	form = if form == nil then {} else form
	if type(form) ~= "table" or (form.before ~= nil and not Phone.isStamp(form.before)) then
		return nil, "invalid"
	end
	local me = player.citizenid
	local where, values = "", { me }
	if form.kind == "following" then
		where = "p.citizenid IN (SELECT other FROM xel_phone_follows WHERE citizenid = ?) AND "
		table.insert(values, me)
	elseif form.kind == "user" then
		local account, why = by_handle(form.handle)
		if not account then
			return nil, why
		end
		where = "p.citizenid = ? AND "
		table.insert(values, account.citizenid)
	elseif form.kind ~= nil and form.kind ~= "all" then
		return nil, "invalid"
	end
	table.insert(values, form.before or FOREVER)
	table.insert(values, RULES.page + 1)
	local rows, why = Store.all(POST .. where .. "p.at < ? ORDER BY p.at DESC LIMIT ?", values)
	if not rows then
		return nil, why
	end
	local out = { posts = {}, more = #rows > RULES.page }
	for i = 1, math.min(#rows, RULES.page) do
		out.posts[i] = shown(rows[i], me)
	end
	return out
end)

-- The statements that take a post away with all that hangs on it.
local function erase(list, at: number)
	for _, sql in {
		"DELETE FROM xel_phone_reports WHERE kind = 'comment' AND target IN (SELECT at FROM xel_phone_comments WHERE post = ?)",
		"DELETE FROM xel_phone_reports WHERE kind = 'post' AND target = ?",
		"DELETE FROM xel_phone_comments WHERE post = ?",
		"DELETE FROM xel_phone_likes WHERE post = ?",
		"DELETE FROM xel_phone_posts WHERE at = ?",
	} do
		table.insert(list, { sql, { at } })
	end
	return list
end

answer("post", { write = true, rate = RULES.postRate }, function(player, account, form)
	if type(form) ~= "table" then
		return nil, "invalid"
	end
	local body, why = Phone.text(form.text, RULES.length)
	if not body then
		return nil, why
	elseif body == "" and form.photo == nil then
		return nil, "empty"
	elseif form.photo ~= nil and not Phone.ownPhoto(player.citizenid, form.photo) then
		return nil, "not_found"
	end
	local at = Phone.stamp()
	if not Store.run("INSERT INTO xel_phone_posts(at, citizenid, body, photo, hidden) VALUES(?, ?, ?, ?, 0)", { at, player.citizenid, body, Store.maybe(form.photo) }) then
		return nil, "database"
	end
	if Config.log then
		print(`[post {at}] {player.fullname} ({player.citizenid}) as @{account.handle}: {body}{form.photo and " [photo]" or ""}`)
	end
	local old = Store.all("SELECT at FROM xel_phone_posts WHERE citizenid = ? ORDER BY at DESC LIMIT 20 OFFSET ?", { player.citizenid, RULES.posts })
	for _, row in old or {} do
		Store.together(erase({}, row.at))
	end
	Phone.sweep()
	Phone.changed(player, "social")
	return {
		at = at, handle = account.handle, name = account.name, avatar = account.avatar, text = body, photo = form.photo,
		likes = 0, comments = 0, liked = false, mine = true,
	}
end)

-- Waits. A post that can be seen, or nil and why.
local function post_of(at: any)
	if not Phone.isStamp(at) then
		return nil, "invalid"
	end
	local row, why = Store.one("SELECT * FROM xel_phone_posts WHERE at = ? AND hidden = 0", { at })
	return row, if row then nil else why or "not_found"
end

local function removed(player, kind: string, citizenid: string, at: number)
	if citizenid ~= player.citizenid then
		Phone.notify(citizenid, { app = "staff", title = say("removedTitle"), text = say(if kind == "post" then "removedPost" else "removedComment") })
		print(`[{kind} {at}] of {citizenid} removed by {player.fullname} ({player.name})`)
	end
end

answer("delete", {}, function(player, _, at)
	local post, why = post_of(at)
	if not post then
		return nil, why
	elseif post.citizenid ~= player.citizenid and not is_staff(player) then
		return nil, "not_found"
	elseif not Store.together(erase({}, at)) then
		return nil, "database"
	end
	removed(player, "post", post.citizenid, at)
	Phone.sweep()
	Phone.changed(player, "social")
	return true
end)

answer("like", { write = true, rate = { 30, 60 } }, function(player, me, at, on_)
	local post, why = post_of(at)
	if not post then
		return nil, why
	end
	local sql = if on_ == true
		then "INSERT INTO xel_phone_likes(post, citizenid) VALUES(?, ?) ON CONFLICT(post, citizenid) DO NOTHING"
		else "DELETE FROM xel_phone_likes WHERE post = ? AND citizenid = ?"
	local done = Store.run(sql, { at, player.citizenid })
	local row = done and Store.one("SELECT COUNT(*) AS n FROM xel_phone_likes WHERE post = ?", { at })
	if not row then
		return nil, "database"
	end
	if on_ == true then
		tell(post.citizenid, me, "like" .. at, "liked")
	end
	return { likes = tonumber(row.n), liked = on_ == true }
end)

---------------------------------------------------------------------------
-- Comments
---------------------------------------------------------------------------

answer("comments", {}, function(player, _, at, before)
	local post, why = post_of(at)
	if not post then
		return nil, why
	elseif before ~= nil and not Phone.isStamp(before) then
		return nil, "invalid"
	end
	local rows
	rows, why = Store.all(
		[[SELECT c.at, c.citizenid, c.body, a.handle, a.name, a.avatar FROM xel_phone_comments c JOIN xel_phone_accounts a ON a.citizenid = c.citizenid
		WHERE c.post = ? AND c.at < ? ORDER BY c.at DESC LIMIT ?]],
		{ at, before or FOREVER, RULES.page + 1 }
	)
	if not rows then
		return nil, why
	end
	local out = { comments = {}, more = #rows > RULES.page }
	for i = 1, math.min(#rows, RULES.page) do
		local row = rows[i]
		out.comments[i] = {
			at = tonumber(row.at), handle = row.handle, name = row.name, avatar = row.avatar, text = row.body, mine = row.citizenid == player.citizenid,
		}
	end
	return out
end)

answer("comment", { write = true, rate = RULES.commentRate }, function(player, me, form)
	if type(form) ~= "table" then
		return nil, "invalid"
	end
	local body, why = Phone.text(form.text, RULES.comment)
	if not body then
		return nil, why
	elseif body == "" then
		return nil, "empty"
	end
	local post
	post, why = post_of(form.post)
	if not post then
		return nil, why
	end
	local at = Phone.stamp()
	-- One at a time under a post: several at once would all find the same room.
	Phone.inTurn("comment:" .. post.at, function()
		local count = Store.one("SELECT COUNT(*) AS n, SUM(CASE WHEN citizenid = ? THEN 1 ELSE 0 END) AS own FROM xel_phone_comments WHERE post = ?",
			{ player.citizenid, post.at })
		if not count then
			why = "database"
		elseif tonumber(count.n) >= RULES.comments or (post.citizenid ~= player.citizenid and (tonumber(count.own) or 0) >= RULES.commentsEach) then
			why = "full"
		else
			-- Only under a post that is still there.
			why = if Store.run(
				"INSERT INTO xel_phone_comments(at, post, citizenid, body) SELECT ?, at, ?, ? FROM xel_phone_posts WHERE at = ?",
				{ at, player.citizenid, body, post.at }
			) then nil else "database"
		end
	end)
	if why then
		return nil, why
	end
	if Config.log then
		print(`[comment {at}] {player.fullname} ({player.citizenid}) as @{me.handle}: {body}`)
	end
	tell(post.citizenid, me, "comment" .. post.at, "commented")
	return { at = at, handle = me.handle, name = me.name, avatar = me.avatar, text = body, mine = true }
end)

local function erase_comment(at: number): boolean
	return Store.together({
		{ "DELETE FROM xel_phone_reports WHERE kind = 'comment' AND target = ?", { at } },
		{ "DELETE FROM xel_phone_comments WHERE at = ?", { at } },
	})
end

-- Their own, one under their own post, or any for the staff.
answer("uncomment", {}, function(player, _, at)
	local row = Phone.isStamp(at)
		and Store.one("SELECT c.citizenid, p.citizenid AS host FROM xel_phone_comments c JOIN xel_phone_posts p ON p.at = c.post WHERE c.at = ?", { at })
	local own = row and (row.citizenid == player.citizenid or row.host == player.citizenid)
	if not row or not (own or is_staff(player)) then
		return nil, "not_found"
	elseif not erase_comment(at) then
		return nil, "database"
	end
	if not own then
		removed(player, "comment", row.citizenid, at)
	end
	return true
end)

---------------------------------------------------------------------------
-- Reports, and what the staff does with them
---------------------------------------------------------------------------

answer("report", { account = true, rate = { 5, 300 } }, function(player, _, form)
	if type(form) ~= "table" then
		return nil, "invalid"
	end
	local kind = if form.post ~= nil then "post" else "comment"
	local target = form[kind]
	local reason, why = Phone.text(form.reason, 100)
	if not reason then
		return nil, why
	elseif not Phone.isStamp(target) then
		return nil, "invalid"
	end
	local row = Store.one(`SELECT citizenid FROM xel_phone_{kind}s WHERE at = ?`, { target })
	if not row then
		return nil, "not_found"
	elseif not Store.run(
		"INSERT INTO xel_phone_reports(kind, target, citizenid, reason, at) VALUES(?, ?, ?, ?, ?) ON CONFLICT(kind, target, citizenid) DO NOTHING",
		{ kind, target, player.citizenid, reason, Phone.stamp() }
	) then
		return nil, "database"
	end
	if Config.log then
		print(`[{kind} {target}] reported by {player.fullname} ({player.citizenid}): {reason}`)
	end
	if kind == "post" and RULES.hideAfter > 0 then
		Store.run(
			"UPDATE xel_phone_posts SET hidden = 1 WHERE at = ? AND (SELECT COUNT(*) FROM xel_phone_reports WHERE kind = 'post' AND target = ?) >= ?",
			{ target, target, RULES.hideAfter }
		)
	end
	return true
end)

-- Waits. What is reported, the most reported first.
local function reported()
	local out = {}
	for _, kind in { "post", "comment" } do
		local rows = Store.all(
			"SELECT x.at, x.citizenid, x.body, "
				.. (if kind == "post" then "x.photo" else "NULL AS photo")
				.. ", a.handle, r.n, r.reason FROM (SELECT target, COUNT(*) AS n, MAX(reason) AS reason FROM xel_phone_reports WHERE kind = ? GROUP BY target) r"
				.. ` JOIN xel_phone_{kind}s x ON x.at = r.target JOIN xel_phone_accounts a ON a.citizenid = x.citizenid ORDER BY r.n DESC, x.at LIMIT 30`,
			{ kind }
		)
		for _, row in rows or {} do
			row.kind, row.n = kind, tonumber(row.n)
			table.insert(out, row)
		end
	end
	table.sort(out, function(a, b)
		return if a.n ~= b.n then a.n > b.n else a.at < b.at
	end)
	return out
end

local function allowed(player): boolean
	return player:isStillHere() and is_staff(player)
end

XEL.registerCommand("phonereports", { help = function() return say("helpReports") end, playersOnly = true }, function(ctx)
	local player = ctx.player
	if not is_staff(player) or not Phone.ready then
		return player:notify(Phone.why(if Phone.ready then "invalid" else "not_ready"), "error")
	end
	while allowed(player) do
		local list = reported()
		if #list == 0 then
			return player:notify(say("noReports"))
		end
		local items = {}
		for i, row in list do
			items[i] = {
				label = `@{row.handle}: {if row.body == "" then say("reportPhoto") else row.body}`,
				description = row.reason,
				right = say("reportCount", { count = row.n }),
				icon = "paper",
				value = row,
			}
		end
		local row = player:menu({ title = say("reports"), items = items })
		if not row then
			return
		end
		local choice = player:menu({
			title = `@{row.handle}`,
			subtitle = say(if row.kind == "post" then "reportPost" else "reportComment"),
			items = {
				{ label = if row.body == "" then say("reportPhoto") else row.body, description = if row.photo then say("reportPhoto") else row.reason, disabled = true },
				{ label = say("reportRemove"), icon = "trash", value = "remove" },
				{ label = say("reportSuspend"), icon = "trash", value = "suspend" },
				{ label = say("reportKeep"), value = "keep" },
			},
		})
		if choice and allowed(player) then
			local done
			if choice == "keep" then
				done = Store.together({
					{ "DELETE FROM xel_phone_reports WHERE kind = ? AND target = ?", { row.kind, row.at } },
					{ "UPDATE xel_phone_posts SET hidden = 0 WHERE at = ? AND ? = 'post'", { row.at, row.kind } },
				})
			else
				done = if row.kind == "post" then Store.together(erase({}, row.at)) else erase_comment(row.at)
				if done then
					removed(player, row.kind, row.citizenid, row.at)
					Phone.sweep()
				end
				if done and choice == "suspend" then
					done = Store.run("UPDATE xel_phone_accounts SET suspended = 1 WHERE citizenid = ?", { row.citizenid })
					print(`@{row.handle} ({row.citizenid}) suspended by {player.fullname} ({player.name})`)
				end
			end
			player:notify(if done then say("reportDone") else Phone.why("database"), if done then "success" else "error")
		end
	end
end)

XEL.registerCommand("phonerestore", {
	help = function() return say("helpRestore") end,
	playersOnly = true,
	args = { { name = "handle", type = "string" } },
}, function(ctx, args)
	local player = ctx.player
	if not is_staff(player) or not Phone.ready then
		return player:notify(Phone.why(if Phone.ready then "invalid" else "not_ready"), "error")
	end
	local account = by_handle(args.handle)
	if not account then
		return player:notify(say("noAccount"), "error")
	elseif not Store.run("UPDATE xel_phone_accounts SET suspended = 0 WHERE citizenid = ?", { account.citizenid }) then
		return player:notify(Phone.why("database"), "error")
	end
	print(`@{account.handle} ({account.citizenid}) can write again, by {player.fullname} ({player.name})`)
	player:notify(say("restored", { handle = account.handle }), "success")
end)
