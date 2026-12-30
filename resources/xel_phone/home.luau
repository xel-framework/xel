-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The phone's home screen: the wallpaper they chose, kept with their character; their notices on the card at the top, the
-- newest first, and none when there is nothing to read; and the stock apps a server has no use for, gone.

if type(phone) ~= "table" then
	return
end

local SHOWN = 11 -- notices on the card's page; one more row clears those, and the next ones come
-- The page's head, the card's button and the page with nothing on it, by the game's labels.
local WORDS = { ["8aa9dd09"] = "notices", ["243fde89"] = "notices", ["28628aad"] = "noNotices" }
local SAVE = 1500 -- milliseconds after the last choice: they try several

local who = 0 -- counts the characters
local paper, choice = nil, nil -- the server's wallpaper, and one not sent yet
local notices = {}
local hidden = false
local called = false -- the first row is of a call
local said = {} -- label -> the words it has now

local function key_of(value): string?
	return type(value) == "string" and #value == 16 and value:match("^%x+$") and value or nil
end

local function wallpaper(key: string?)
	if type(phone.wallpaper) == "function" then
		pcall(phone.wallpaper, key or false)
	end
end

local function draw()
	if type(phone.notices) ~= "function" then
		return
	end
	for label, key in WORDS do -- each time: their language may come after the phone
		local words = PHONE_SAY(key)
		if said[label] ~= words then
			local ok, set = pcall(text.set, label, words)
			said[label] = ok and set ~= false and words or nil
		end
	end
	local rows = {}
	local call = PHONE_CALL and PHONE_CALL()
	if call then -- first, above what can wait
		local who = call.name or call.number
		local key, hint = "callOn", "callOnHint"
		if call.state ~= "talking" then
			key, hint = call.state == "incoming" and "callIncoming" or "calling", call.state == "incoming" and "callAnswerHint" or "callOnHint"
		end
		table.insert(rows, { title = PHONE_CLEAN((PHONE_SAY(key):gsub("{name}", function() return who end))) or "?", text = PHONE_SAY(hint) })
	end
	local above = #rows
	for i, notice in notices do
		if i <= SHOWN - above then
			table.insert(rows, { title = PHONE_CLEAN(notice.title) or "?", text = PHONE_CLEAN(notice.text), picture = PHONE_ICON(notice.app) })
		end
	end
	if #rows > above + 1 then
		local more = #notices - (#rows - above)
		table.insert(rows, { title = if more > 0 then (PHONE_SAY("clearShown"):gsub("{count}", tostring(more))) else PHONE_SAY("clearNotices") })
	end
	pcall(phone.notices, rows)
	called = call ~= nil
end

local function read()
	local mine = who
	XEL.callback("notices.list", function(list)
		if mine == who and type(list) == "table" then
			notices = list
			draw()
		end
	end)
end

local function chosen(row: number)
	local call = PHONE_CALL and PHONE_CALL()
	if (call ~= nil) ~= called then
		return -- the rows moved under their finger
	elseif call then
		row -= 1
		if row == 0 then
			return XEL.thread(function()
				if call.state == "incoming" then PHONE_CALL_ANSWER(true) else PHONE_CALL_END() end
			end)
		end
	end
	local shown = math.min(#notices, if call then SHOWN - 1 else SHOWN)
	local notice = row <= shown and notices[row]
	if not notice and row ~= shown + 1 then
		return
	end
	local ids = {}
	for i = 1, shown do -- never one they haven't seen: more may wait on the server
		ids[i] = notices[i].id
	end
	XEL.callback(notice and "notices.open" or "notices.read", notice and notice.id or ids, function(done, why)
		if done == nil and PHONE_WORDS and PHONE_WORDS[why] then
			XEL.notify(PHONE_WORDS[why])
		end
	end)
end

local function save(key: string)
	choice = key
	local mine = who
	set_timeout(SAVE, function()
		if mine ~= who or choice ~= key then
			return -- another since
		end
		XEL.callback("settings.set", { wallpaper = key }, function(state)
			if mine == who and choice == key then
				choice = nil
				paper = type(state) == "table" and key or paper
			end
		end)
	end)
end

table.insert(PHONE_HEARS, function(e): boolean
	if e.kind == "wallpaper" then
		local key = key_of(e.id)
		if key and XEL.isLoaded() then
			save(key)
		end
	elseif e.kind == "notice" then
		chosen((tonumber(e.index) or -1) + 1)
	else
		return false
	end
	return true
end)

-- `got`: the server's state; nil: the character left.
table.insert(PHONE_STATES, function(got)
	if not got then
		who += 1
		paper, choice, notices = nil, nil, {}
		wallpaper(nil)
		return draw()
	end
	if not hidden then
		local ok, there = pcall(phone.available)
		if ok and there then
			hidden = true
			for _, app in Config.hide do
				pcall(phone.hide, app)
			end
		end
	end
	local key = key_of(got.wallpaper)
	-- Not over one they just chose, which the server doesn't know yet.
	if key ~= paper and choice == nil then
		paper = key
		wallpaper(key)
	end
	if got.phone then
		read()
	else
		notices = {}
		draw()
	end
end)

net.on("xel_phone:changed", function(what)
	if what == "notices" and XEL.isLoaded() then
		read()
	end
end)

if PHONE_CALL_HEARS then
	table.insert(PHONE_CALL_HEARS, draw)
end
draw() -- no card until there is something on it
