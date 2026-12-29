-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Photos. A game sends one as the base64 text of a PNG, in parts, each after the answer to the one before; it is looked at
-- and written once whole. It is read back in parts too, by who may see it. Its name is drawn here: nothing a game says is
-- ever a name or a path.
--
-- A photo leaves the database when it is in no gallery any more and nothing shows it.

local Store = Phone.store
local RULES = Config.photos

local PART = 32000 -- letters: two of the 60 messages the platform lets a game send at once. A multiple of 4: each reads alone
Phone.PART = PART
local BACK = 120000 -- of one part on the way back: a server isn't held to that rate. A page of the network is some 50 parts
local LONGEST = math.ceil(math.min(RULES.bytes, 700000) / 3) * 4 -- the platform takes about 1 MB in one value
local TIME = 60 -- seconds to send one

table.insert(Phone.tables, [[CREATE TABLE IF NOT EXISTS xel_phone_photos(id TEXT PRIMARY KEY, citizenid TEXT NOT NULL, at BIGINT NOT NULL,
	width INTEGER NOT NULL, height INTEGER NOT NULL, size INTEGER NOT NULL, kept INTEGER NOT NULL, data TEXT NOT NULL)]])
table.insert(Phone.tables, "CREATE INDEX IF NOT EXISTS xel_phone_photos_who ON xel_phone_photos(citizenid, at)")

---------------------------------------------------------------------------
-- Is it a picture?
---------------------------------------------------------------------------

local VALUES = {}
for i = 1, 64 do
	VALUES[("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"):byte(i)] = i - 1
end

-- `count` bytes from byte `from` (0 for the first) of what the text stands for: only those are worked out.
local function bytes(text: string, from: number, count: number): { number }
	local out = {}
	for at = from, from + count - 1 do
		local group, place = at // 3 * 4 + 1, at % 3
		local a, b, c, d = text:byte(group, group + 3)
		local n = (VALUES[a] or 0) * 262144 + (VALUES[b] or 0) * 4096 + (VALUES[c] or 0) * 64 + (VALUES[d] or 0)
		table.insert(out, if place == 0 then n // 65536 elseif place == 1 then n // 256 % 256 else n % 256)
	end
	return out
end

local function whole(b: { number }, at: number): number
	return b[at] * 16777216 + b[at + 1] * 65536 + b[at + 2] * 256 + b[at + 3]
end

local SIGNATURE = "137 80 78 71 13 10 26 10"
-- What a picture is made of. A part with words or anything else in it is refused: it would travel to every game.
local CHUNKS = { IHDR = true, PLTE = true, tRNS = true, IDAT = true, IEND = true, sRGB = true, gAMA = true, cHRM = true, pHYs = true, sBIT = true }

-- Its width and height, or nil. The shape of the file is checked from end to end, not the colours in it.
local function picture(text: string): (number?, number?)
	if #text % 4 ~= 0 or #text < 80 or not text:match("^[%w+/]+=?=?$") then
		return nil
	end
	local size = #text // 4 * 3 - (if text:sub(-2) == "==" then 2 elseif text:sub(-1) == "=" then 1 else 0)
	if table.concat(bytes(text, 0, 8), " ") ~= SIGNATURE then
		return nil
	end
	local at, width, height, drawn = 8, nil, nil, false
	for _ = 1, 2000 do
		if at + 12 > size then
			return nil
		end
		local head = bytes(text, at, 8)
		local long, name = whole(head, 1), string.char(head[5], head[6], head[7], head[8])
		if not CHUNKS[name] or at + 12 + long > size or (at == 8) ~= (name == "IHDR") then
			return nil
		end
		if name == "IHDR" then
			local b = if long == 13 then bytes(text, at + 8, 13) else nil
			if not b then
				return nil
			end
			width, height = whole(b, 1), whole(b, 5)
			-- 8 bits a colour, grey, colours or a palette, and none of the odd ways.
			if width < 16 or height < 16 or width > RULES.width or height > RULES.width or b[9] ~= 8
				or not table.find({ 0, 2, 3, 4, 6 }, b[10]) or b[11] ~= 0 or b[12] ~= 0 or b[13] ~= 0 then
				return nil
			end
		elseif name == "IDAT" then
			drawn = drawn or long > 0
		elseif name == "IEND" then
			if long ~= 0 or not drawn or at + 12 ~= size then
				return nil
			end
			return width, height
		end
		at += 12 + long
	end
	return nil
end

---------------------------------------------------------------------------
-- Room
---------------------------------------------------------------------------

local MEGA = 1048576
local total = nil -- letters in the database, nil until counted
local coming = 0 -- and of those being sent

local function measure()
	local row = Store.one("SELECT SUM(size) AS n FROM xel_phone_photos")
	if row then
		total = tonumber(row.n) or 0
	end
end

-- Everything that can show a photo. One that is in nobody's gallery stays while one of these has it.
local SHOWN = {
	"SELECT 1 FROM xel_phone_messages s WHERE s.photo = xel_phone_photos.id",
	"SELECT 1 FROM xel_phone_contacts s WHERE s.photo = xel_phone_photos.id",
	"SELECT 1 FROM xel_phone_posts s WHERE s.photo = xel_phone_photos.id",
	"SELECT 1 FROM xel_phone_accounts s WHERE s.avatar = xel_phone_photos.id",
}

local sweeping = false
-- Soon, and once for all that is asked meanwhile: takes away the photos nothing uses any more.
function Phone.sweep()
	if sweeping then
		return
	end
	sweeping = true
	set_timeout(3000, function()
		sweeping = false
		XEL.thread(function()
			local sql = "DELETE FROM xel_phone_photos WHERE kept = 0"
			for _, one in SHOWN do
				sql ..= ` AND NOT EXISTS ({one})`
			end
			if Store.run(sql) then
				measure()
			end
		end)
	end)
end

---------------------------------------------------------------------------
-- Sending one
---------------------------------------------------------------------------

local uploads = {} -- citizen id -> {ticket, size, parts, got, list, till}

local function drop(citizenid: string)
	local up = uploads[citizenid]
	if up then
		uploads[citizenid] = nil
		coming -= up.size
	end
end
XEL.on("playerUnloaded", function(player)
	drop(player.citizenid)
end)
set_interval(5000, function()
	for who, up in table.clone(uploads) do
		if up.till < now() then
			drop(who)
		end
	end
end)

-- Waits. nil: there is room for one more of theirs.
local function no_room(citizenid: string, size: number): string?
	local row = Store.one("SELECT COUNT(*) AS n FROM xel_phone_photos WHERE citizenid = ?", { citizenid })
	if not row or not total then
		return "database"
	elseif tonumber(row.n) >= RULES.perPlayer or total + coming + size > RULES.total * MEGA then
		return "full"
	end
	return nil
end

Phone.answer("photos.start", { rate = RULES.rate }, function(player, _, size)
	if type(size) ~= "number" or not XEL.int(size, 80) or size % 4 ~= 0 then
		return nil, "invalid"
	elseif size > LONGEST then
		return nil, "too_big"
	end
	local why = no_room(player.citizenid, size)
	if why then
		return nil, why
	elseif not player:isStillHere() then
		return nil, "failed"
	end
	drop(player.citizenid)
	local up = { ticket = Phone.id(), size = size, parts = math.ceil(size / PART), got = 0, list = {}, till = now() + TIME }
	uploads[player.citizenid] = up
	coming += size
	return { ticket = up.ticket, part = PART, parts = up.parts }
end)

-- Not through Phone.answer: thirty parts are one photo, and photos.start has counted it.
XEL.registerCallback("photos.put", function(player, ticket, i, text)
	local who = player.citizenid
	local up = uploads[who]
	if not up or up.ticket ~= ticket or up.till < now() then
		return nil, "expired"
	end
	local expected = if up.got + 1 == up.parts then up.size - (up.parts - 1) * PART else PART
	if i ~= up.got + 1 or type(text) ~= "string" or #text ~= expected then
		drop(who)
		return nil, "invalid"
	end
	up.got += 1
	up.list[up.got] = text
	if up.got < up.parts then
		return true
	end
	local data = table.concat(up.list)
	drop(who)
	local width, height = picture(data)
	if not width then
		return nil, "not_a_picture"
	end
	local why = no_room(who, #data) -- others were saved meanwhile
	if why then
		return nil, why
	end
	local photo = { id = Phone.id(), at = Phone.stamp(), width = width, height = height }
	total += #data
	if not Store.run(
		"INSERT INTO xel_phone_photos(id, citizenid, at, width, height, size, kept, data) VALUES(?, ?, ?, ?, ?, ?, 1, ?)",
		{ photo.id, who, photo.at, width, height, #data, data }
	) then
		total -= #data
		return nil, "database"
	end
	Phone.changed(player, "photos")
	return photo
end)

---------------------------------------------------------------------------
-- The gallery
---------------------------------------------------------------------------

-- Waits. Whether it is in their own gallery: only such a photo can be sent, posted or shown.
function Phone.ownPhoto(citizenid: string, id: any): boolean
	return Phone.isId(id) and Store.one("SELECT id FROM xel_phone_photos WHERE id = ? AND citizenid = ? AND kept = 1", { id, citizenid }) ~= nil
end

local PAGE = 30
Phone.answer("photos.list", {}, function(player, _, before)
	if before ~= nil and not Phone.isStamp(before) then
		return nil, "invalid"
	end
	local rows, why = Store.all(
		"SELECT id, at, width, height FROM xel_phone_photos WHERE citizenid = ? AND kept = 1 AND at < ? ORDER BY at DESC LIMIT ?",
		{ player.citizenid, before or 9007199254740991, PAGE + 1 }
	)
	local count = rows and Store.one("SELECT COUNT(*) AS n FROM xel_phone_photos WHERE citizenid = ?", { player.citizenid })
	if not count then
		return nil, why or "database"
	end
	local out = { photos = {}, more = #rows > PAGE, count = tonumber(count.n), max = RULES.perPlayer }
	for i = 1, math.min(#rows, PAGE) do
		local row = rows[i]
		out.photos[i] = { id = row.id, at = tonumber(row.at), width = tonumber(row.width), height = tonumber(row.height) }
	end
	return out
end)

-- Their own, one on the network, one of their conversations, or the picture of one of their contacts.
Phone.answer("photos.get", { rate = { 120, 10 } }, function(player, line, id, i)
	if not Phone.isId(id) or type(i) ~= "number" or not XEL.int(i, 1, 100) then
		return nil, "invalid"
	end
	local number = line.number or ""
	local network = Config.social.enabled and (line.number ~= nil or not Config.social.needSim)
	local row, why = Store.one(
		[[SELECT substr(data, ?, ?) AS part, size, width, height FROM xel_phone_photos WHERE id = ? AND ((citizenid = ? AND kept = 1)
		OR EXISTS (SELECT 1 FROM xel_phone_messages s WHERE s.photo = xel_phone_photos.id AND s.number = ?)
		OR EXISTS (SELECT 1 FROM xel_phone_contacts s WHERE s.photo = xel_phone_photos.id AND s.number = ?)
		OR (? = 1 AND (EXISTS (SELECT 1 FROM xel_phone_posts s WHERE s.photo = xel_phone_photos.id AND s.hidden = 0)
		OR EXISTS (SELECT 1 FROM xel_phone_accounts s WHERE s.avatar = xel_phone_photos.id))))]],
		{ (i - 1) * BACK + 1, BACK, id, player.citizenid, number, number, network and 1 or 0 }
	)
	if not row or row.part == "" then
		return nil, why or "not_found"
	end
	return { data = row.part, parts = math.ceil(tonumber(row.size) / BACK), width = tonumber(row.width), height = tonumber(row.height) }
end)

Phone.answer("photos.delete", {}, function(player, _, id)
	if not Phone.ownPhoto(player.citizenid, id) then
		return nil, "not_found"
	elseif not Store.run("UPDATE xel_phone_photos SET kept = 0 WHERE id = ? AND citizenid = ?", { id, player.citizenid }) then
		return nil, "database"
	end
	Phone.sweep()
	Phone.changed(player, "photos")
	return true
end)

-- After a restart: how much there is, and what a crash left behind.
function Phone.startPhotos()
	measure()
	Phone.sweep()
end
