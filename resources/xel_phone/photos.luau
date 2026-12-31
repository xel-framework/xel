-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Photos: the server's in this game's pictures, for every screen; the phone's camera, whose photos go to the player's own
-- gallery; and that gallery on the phone's own, where one is posted or deleted. The server keeps them, and says which are theirs.
--
-- PHONE_PICTURE(id): string?   waits; the picture's key, nil when it can't be had
-- PHONE_TAKEN(used?): string?  the photo they took a moment ago, for a post; `used`: one that is posted, no more to propose

PHONE_PICTURE = function() return nil end
PHONE_TAKEN = function() return nil end

if type(phone) ~= "table" or type(phone.picture) ~= "function" then
	return
end

local NAME, SCREEN = "photos", "1a7e17bc" -- the stock screen it borrows, which goes from the phone while ours is there
local KEPT = 40 -- pictures in this game: a full gallery and a page of posts with their faces. The game has 64 for every script
local SHOWN = 19 -- in an album, no more
local PARTS = 20 -- of one photo, at most
local WIDTH = 512
local FRESH = 300 -- seconds a photo just taken stays with "New post"
local CAMERA = 13 -- the phone's state while its camera is open

local loaded = 0 -- counts the characters
local pictures, order = {}, {} -- photo id -> key; the last used at the end
local tile, list = nil, {} -- our app's id, and the photos in it
local level, album, photo = nil, 1, 1 -- where they are in it: "albums", "grid", "photo"
local reading, stale = false, false
local late = true -- not read yet, or they have photos and none could be had
local taken, taken_at = nil, 0
local since, shooting = nil, false -- since when the camera is open

local function used(id: string)
	local at = table.find(order, id)
	if at then
		table.remove(order, at)
	end
	table.insert(order, id)
end

local function keep(id: string, data: string): string?
	if #order >= KEPT then
		local old = table.remove(order, 1)
		if type(phone.picture_drop) == "function" then
			pcall(phone.picture_drop, pictures[old])
		end
		pictures[old] = nil
	end
	local ok, key = pcall(phone.picture, "photo" .. id, data)
	if not ok or type(key) ~= "string" then
		return nil
	end
	pictures[id] = key
	used(id)
	return key
end

function PHONE_PICTURE(id): string?
	if type(id) ~= "string" then
		return nil
	elseif pictures[id] then
		used(id)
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
	return pictures[id] or keep(id, table.concat(parts))
end

function PHONE_TAKEN(posted: string?): string?
	if posted and posted == taken then
		taken = nil
	end
	return now() - taken_at < FRESH and taken or nil
end

local function tell(why)
	XEL.notify(PHONE_WORDS and PHONE_WORDS[why] or PHONE_SAY("failed"))
end

local function ask(words: string?): boolean
	return PHONE_BUTTON(NAME, words)
end

---------------------------------------------------------------------------
-- The camera
---------------------------------------------------------------------------

-- Waits. The game's picture as it is now, nil when it gives none.
local function shoot(): string?
	if not pcall(phone.photo, WIDTH, true) then -- the square in the camera's frame, without its buttons
		return nil
	end
	for _ = 1, 60 do
		XEL.wait(50)
		local png, why = phone.photo_poll()
		if type(png) == "string" then
			return png
		elseif why ~= nil then
			return nil
		end
	end
	return nil
end

-- Waits. The photo as the server wrote it, or nil and why.
local function send(data: string)
	local up, why = XEL.callback("photos.start", #data)
	if type(up) ~= "table" then
		return nil, why
	end
	local got
	for i = 1, math.clamp(tonumber(up.parts) or 0, 1, 100) do
		got, why = XEL.callback("photos.put", up.ticket, i, data:sub((i - 1) * up.part + 1, i * up.part))
		if got == nil then
			return nil, why
		end
	end
	return if type(got) == "table" and type(got.id) == "string" then got else nil, why
end

local function take()
	local who = loaded
	local data = shoot()
	local kept, why
	if data then
		kept, why = send(data)
	end
	if who ~= loaded then
		return
	elseif not kept then
		return tell(why)
	end
	keep(kept.id, data)
	taken, taken_at = kept.id, now()
	XEL.notify(PHONE_SAY("photoKept"))
end

---------------------------------------------------------------------------
-- The gallery
---------------------------------------------------------------------------

local function close()
	if tile then
		tile, level = nil, nil
		pcall(phone.app_remove, NAME)
		pcall(phone.hide, SCREEN, false)
	end
end

local function fill()
	local keys = {}
	for i, one in list do
		keys[i] = one.key
	end
	-- Two albums of the same photos: the phone's viewer has one button for us, and what it does is the album's.
	local albums = { { title = PHONE_SAY("myPhotos"), photos = keys }, { title = PHONE_SAY("deletePhotos"), photos = keys } }
	if #keys == 0 then
		-- Never an album without a picture: an empty gallery was seen all white, without even its words.
		albums = { { title = PHONE_SAY(if late then "wait" else "noPhotos"), photos = { PHONE_ICON("photos") } } }
	end
	return pcall(phone.screen_gallery, NAME, albums)
end

local function open(): boolean
	local ok, there = pcall(phone.available)
	if not ok or not there or type(phone.screen_gallery) ~= "function" then
		return false
	end
	local fine, id = pcall(phone.app_add, NAME, PHONE_SAY("photos"), SCREEN, SCREEN, PHONE_PLACE(NAME))
	if not fine or type(id) ~= "string" then
		return false
	end
	tile = id
	if not fill() then
		close()
		return false
	end
	pcall(phone.hide, SCREEN)
	return true
end

local tries = 0 -- for photos that couldn't be had: just after a restart the game still holds the pictures of before
local refresh

local function again(missed: boolean)
	local who = loaded
	tries = if missed then tries + 1 else 0
	if missed and tries <= 20 then
		set_timeout(math.min(3000 * tries, 30000), function()
			if who == loaded and tile then
				refresh()
			end
		end)
	end
end

-- Waits.
local function read()
	local who = loaded
	local got = XEL.callback("photos.list")
	if who ~= loaded then
		return
	elseif type(got) ~= "table" or type(got.photos) ~= "table" then
		return again(true)
	end
	local fresh, missed = {}, false
	for _, one in got.photos do
		if #fresh < SHOWN then
			local key = PHONE_PICTURE(one.id)
			if who ~= loaded then
				return
			elseif key then
				table.insert(fresh, { id = one.id, key = key })
			else
				missed = true
			end
		end
	end
	local none = #fresh == 0
	if none and not PHONE_ICON("photos") then
		missed = true -- the picture of an empty gallery is one too
	end
	again(missed)
	if level then
		stale = true -- not under their fingers: what they choose is a photo's number
		return
	end
	list, late = fresh, none and #got.photos > 0
	if tile then
		fill()
	end
end

function refresh()
	if reading or level then
		stale = true
		return
	end
	reading, stale = true, false
	XEL.thread(function()
		pcall(read)
		reading = false
	end)
end

local function use(one, delete: boolean)
	if delete then
		local done, why = XEL.callback("photos.delete", one.id)
		if not done then
			return tell(why)
		end
		one.gone = true
		if taken == one.id then
			taken = nil
		end
		XEL.notify(PHONE_SAY("photoDeleted"))
	elseif PHONE_POST then
		PHONE_POST(one.id) -- its words show in the button beside the phone: the viewer has no place for any
	end
end

table.insert(PHONE_HEARS, function(e): boolean
	if e.kind == "exit" or e.kind == "focus" then
		level = nil
	end
	if not tile or (e.app ~= tile and level == nil) then
		return false
	end
	local index = tonumber(e.index) or 0
	if e.app == tile and e.kind == "launch" then
		level = #list > 0 and "albums" or nil
	elseif e.app == tile and e.kind == "select" then
		if level == "albums" then
			level, album = "grid", index + 1
		elseif level == "grid" then
			level, photo = "photo", index + 1
		end
	elseif level == "photo" and e.kind == "other" and e.id == "f9dfa147" then
		photo += if index == 1 then 1 else -1
	elseif level == "photo" and (e.kind == "row" or e.kind == "back") then
		level = "grid"
	elseif level == "grid" and e.kind == "back" then
		level = "albums"
	else
		return e.app == tile
	end
	return true
end)

-- The camera's own shutter, the trigger or the left mouse button: the same press takes the game's photo and theirs. `input.pad`
-- is for controllers: it isn't sure to know the mouse, which stands in for the trigger in the game.
local trigger = false
local function shutter(): boolean
	local pad = type(input.pad) == "function" and input.pad() or nil
	local ok, mouse = pcall(input.down, "mouse1")
	local down = (pad ~= nil and (pad.rt or 0) > 0.5) or (ok and mouse == true)
	local pressed_now = down and not trigger
	trigger = down
	return pressed_now
end

local busy = false
on("tick", function()
	if PHONE_WRITING() then
		return
	end
	local ok, state = pcall(phone.state)
	if ok and state == CAMERA and type(phone.photo) == "function" and XEL.isLoaded() then
		local kept, shot = ask(PHONE_SAY(shooting and "wait" or "takePhoto")), shutter()
		if not since then
			since, shot = now(), false -- the press that opened the camera, still held
		end
		-- The game takes one as soon as the camera is there, and so does this. Our own button also chose the camera: not at once.
		if (shot or (kept and now() - since > 1)) and not shooting then
			shooting = true
			local early = now() - since < 0.3 -- its picture still comes up from black
			XEL.thread(function()
				if early then
					XEL.wait(600) -- past the flash of the game's own
				end
				pcall(take)
				shooting = false
			end)
		end
		return
	end
	since = nil
	local one = level == "photo" and list[photo]
	if one and not one.gone and not busy then
		if ask(PHONE_SAY(album == 2 and "deleteThis" or "postThis")) then
			busy = true
			XEL.thread(function()
				pcall(use, one, album == 2)
				busy = false
			end)
		end
	else
		ask(nil)
	end
	if stale and not level and not reading then
		refresh()
	end
end)

net.on("xel_phone:changed", function(what)
	if what == "photos" and tile then
		refresh()
	end
end)

table.insert(PHONE_STATES, function(got)
	if got and got.phone then
		if not tile and open() then -- at once: the home screen only takes new tiles as the phone comes out
			refresh()
		end
	else
		if not got then
			loaded += 1
			taken, list, late, tries = nil, {}, true, 0
		end
		close()
		ask(nil)
	end
end)
