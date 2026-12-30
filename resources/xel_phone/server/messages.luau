-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Messages between numbers. Each side has its own copy, so deleting a conversation, or keeping only its last messages,
-- takes nothing from the other. A message to a phone that is off, or in nobody's pockets, waits on its number.

local Store, say = Phone.store, Phone.say
local RULES = Config.messages

table.insert(Phone.tables, [[CREATE TABLE IF NOT EXISTS xel_phone_messages(number TEXT NOT NULL, other TEXT NOT NULL, at BIGINT NOT NULL,
	mine INTEGER NOT NULL, body TEXT NOT NULL, photo TEXT, PRIMARY KEY(number, other, at))]])
table.insert(Phone.tables, "CREATE INDEX IF NOT EXISTS xel_phone_messages_photo ON xel_phone_messages(photo) WHERE photo IS NOT NULL")
table.insert(Phone.tables, "CREATE INDEX IF NOT EXISTS xel_phone_messages_at ON xel_phone_messages(at)") -- for those that go by their age
-- The last line of each conversation, for the list.
table.insert(Phone.tables, [[CREATE TABLE IF NOT EXISTS xel_phone_threads(number TEXT NOT NULL, other TEXT NOT NULL, at BIGINT NOT NULL,
	mine INTEGER NOT NULL, body TEXT NOT NULL, photo INTEGER NOT NULL, unread INTEGER NOT NULL, PRIMARY KEY(number, other))]])
-- For the list, the newest first, and how many wait to be read.
table.insert(Phone.tables, "CREATE INDEX IF NOT EXISTS xel_phone_threads_at ON xel_phone_threads(number, at)")
table.insert(Phone.tables, "CREATE INDEX IF NOT EXISTS xel_phone_threads_unread ON xel_phone_threads(number, unread) WHERE unread > 0")

-- The statements that put one message on one side.
local function side(list, number: string, other: string, at: number, mine: boolean, body: string, photo: string?)
	table.insert(list, {
		"INSERT INTO xel_phone_messages(number, other, at, mine, body, photo) VALUES(?, ?, ?, ?, ?, ?)",
		{ number, other, at, mine and 1 or 0, body, Store.maybe(photo) },
	})
	table.insert(list, {
		[[INSERT INTO xel_phone_threads(number, other, at, mine, body, photo, unread) VALUES(?, ?, ?, ?, ?, ?, ?)
		ON CONFLICT(number, other) DO UPDATE SET at = excluded.at, mine = excluded.mine, body = excluded.body, photo = excluded.photo,
		unread = CASE WHEN excluded.mine = 1 THEN 0 ELSE xel_phone_threads.unread + 1 END]],
		{ number, other, at, mine and 1 or 0, body, photo and 1 or 0, mine and 0 or 1 },
	})
	-- What is beyond the length of a conversation.
	table.insert(list, {
		[[DELETE FROM xel_phone_messages WHERE number = ? AND other = ? AND at <= (SELECT at FROM xel_phone_messages
		WHERE number = ? AND other = ? ORDER BY at DESC LIMIT 1 OFFSET ?)]],
		{ number, other, number, other, RULES.history },
	})
end

local function shown(row)
	return { at = tonumber(row.at), mine = tonumber(row.mine) == 1, text = row.body, photo = row.photo }
end

-- Once a day at most is enough: the server restarts more often than that.
function Phone.oldMessages()
	if RULES.keepDays <= 0 then
		return
	end
	local before = (os.time() - RULES.keepDays * 86400) * 1000
	Store.together({
		{ "DELETE FROM xel_phone_messages WHERE at < ?", { before } },
		{ "DELETE FROM xel_phone_threads WHERE at < ?", { before } },
		{ "DELETE FROM xel_phone_calls WHERE at < ?", { before } },
	})
	Phone.sweep()
end
set_interval(86400000, function()
	XEL.thread(Phone.oldMessages)
end)

Phone.answer("messages.threads", { sim = "read" }, function(_, line, before)
	if before ~= nil and not Phone.isStamp(before) then
		return nil, "invalid"
	end
	local rows, why = Store.all(
		[[SELECT t.other, t.at, t.mine, substr(t.body, 1, 80) AS body, t.photo, t.unread, c.name, c.photo AS face, b.other AS blocked FROM xel_phone_threads t
		LEFT JOIN xel_phone_book c ON c.number = t.number AND c.other = t.other
		LEFT JOIN xel_phone_blocks b ON b.number = t.number AND b.other = t.other
		WHERE t.number = ? AND t.at < ? ORDER BY t.at DESC LIMIT ?]],
		{ line.number, before or Store.LAST, Store.PAGE + 1 }
	)
	if not rows then
		return nil, why
	end
	local out = {}
	out.threads, out.more = Store.page(rows, Store.PAGE, function(row)
		return {
			number = row.other,
			name = row.name,
			face = row.face,
			blocked = row.blocked ~= nil,
			text = row.body,
			photo = tonumber(row.photo) == 1,
			mine = tonumber(row.mine) == 1,
			at = tonumber(row.at),
			unread = tonumber(row.unread),
		}
	end)
	return out
end)

Phone.answer("messages.read", { sim = "read" }, function(player, line, value, before)
	local other, why = Phone.number(value)
	if not other then
		return nil, why
	elseif before ~= nil and not Phone.isStamp(before) then
		return nil, "invalid"
	end
	local rows
	rows, why = Store.all(
		"SELECT * FROM xel_phone_messages WHERE number = ? AND other = ? AND at < ? ORDER BY at DESC LIMIT ?",
		{ line.number, other, before or Store.LAST, RULES.page + 1 }
	)
	if not rows then
		return nil, why
	end
	local out = {}
	out.messages, out.more = Store.page(rows, RULES.page, shown)
	if before == nil then
		out.person, why = Phone.person(line.number, other)
		if why then
			return nil, why
		end
	end
	if before == nil and rows[1] and line.mine then -- for its holder it stays unread until they read it themselves
		-- Not one that came while these were read.
		Store.run("UPDATE xel_phone_threads SET unread = 0 WHERE number = ? AND other = ? AND unread > 0 AND at <= ?", { line.number, other, rows[1].at })
		Phone.sendState(player)
	end
	return out
end)

Phone.answer("messages.send", { sim = "write", rate = RULES.rate }, function(player, line, form)
	if type(form) ~= "table" then
		return nil, "invalid"
	elseif line.off then
		return nil, "off"
	end
	local body, why = Phone.text(form.text, RULES.length)
	if not body then
		return nil, why
	elseif form.photo == nil and body == "" then
		return nil, "empty"
	end
	local other
	other, why = Phone.number(form.to)
	if not other then
		return nil, why
	elseif other == line.number then
		return nil, "yourself"
	elseif form.photo ~= nil and not Phone.ownPhoto(player.citizenid, form.photo) then
		return nil, "not_found"
	end
	-- Someone who is blocked isn't told: on their side it is sent.
	local blocked = Phone.blocks(other, line.number)
	local at, list = Phone.stamp(), {}
	side(list, line.number, other, at, true, body, form.photo)
	if not blocked then
		side(list, other, line.number, at, false, body, form.photo)
	end
	if not Store.together(list) then
		return nil, "database"
	end
	Phone.sweep()
	Phone.changed(player, "messages")
	if not blocked then
		XEL.thread(function()
			local to = Phone.holder(other)
			if not to then
				return
			end
			local name = Phone.nameFor(other, line.number)
			Phone.push(to, "message", { number = line.number, name = name, text = body, photo = form.photo, at = at })
			Phone.changed(to, "messages")
			if Phone.reads(to, line.number) then
				return -- it comes in before their eyes
			end
			local short = if utf8.len(body) > 80 then body:sub(1, utf8.offset(body, 81) - 1) .. "…" else body
			Phone.toast(to, if body == "" then say("photoFrom", { name = name or line.number }) else say("messageFrom", { name = name or line.number, text = short }))
		end)
	end
	return { at = at, mine = true, text = body, photo = form.photo }
end)

Phone.answer("messages.delete", { sim = "write" }, function(player, line, value)
	local other, why = Phone.number(value)
	if not other then
		return nil, why
	end
	local done = Store.together({
		{ "DELETE FROM xel_phone_messages WHERE number = ? AND other = ?", { line.number, other } },
		{ "DELETE FROM xel_phone_threads WHERE number = ? AND other = ?", { line.number, other } },
	})
	if not done then
		return nil, "database"
	end
	Phone.sweep()
	Phone.changed(player, "messages")
	return true
end)
