-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Apps in the game's own phone that other resources answer for. Each is one of the phone's stock screens with our words in
-- it (the platform's `phone`), not a page: a head of two lines, a first row, and a list its second row opens. What is in
-- them, and what choosing a row does, is asked from the resource's server side: XEL.registerCallback("phone", ...).

if type(phone) ~= "table" or type(phone.app_add) ~= "function" then
	return
end

local SCREEN = "a4feb6f7" -- the stock screen they borrow
local HEAD, UNDER, FIRST, SECOND = "0C7108C0", "8C61189D", "BF03BCA5", "26806143" -- its words, by the game's labels
local ROWS = 11 -- of the list, no more
local WIDE = 34 -- letters a row shows; words to read go on in the next one
local TRIES = 4 -- times a resource is asked whether it has an app
local ICON = 10 -- times an icon is asked for at once; then one time in ICON, for as long as it takes
local AGAIN = 3 -- seconds before a screen is asked for again
local FOLLOW = 90 -- seconds a screen is kept up to date after a row did something: a form, a question or a driver takes its time

local apps = {} -- {resource, picture, id, asked, shown, listed, page, deep, follow, tried, tries, waiting, screen}, one a line of Config.apps
local loaded = 0 -- counts the characters: an answer for the last one is dropped
local without = false -- they carry no phone

local say = PHONE_SAY

-- Cut between two words into lines the phone shows whole; a word longer than a line, between two letters.
local function lines_of(text: string): { string }
	local out, line = {}, ""
	for word in text:gmatch("%S+") do
		while (utf8.len(word) or 0) > WIDE do
			local stop = utf8.offset(word, WIDE + 1)
			if line ~= "" then
				table.insert(out, line)
				line = ""
			end
			table.insert(out, word:sub(1, stop - 1))
			word = word:sub(stop)
		end
		local both = line == "" and word or line .. " " .. word
		if (utf8.len(both) or 0) > WIDE then
			table.insert(out, line)
			line = word
		else
			line = both
		end
	end
	if line ~= "" or #out == 0 then
		table.insert(out, line)
	end
	return out
end

local function clean(value): string
	local text = tostring(value or "")
	return utf8.len(text) and (text:gsub("%c", " ")) or ""
end

local function show(app, rows, from: number?)
	local first = from or 1
	local more = #rows - first + 1 > ROWS
	app.page = table.move(rows, first, math.min(#rows, first + ROWS - (more and 2 or 1)), 1, {})
	if more then
		table.insert(app.page, { say("more"), function() show(app, rows, first + ROWS - 1) end })
	end
	local words = {}
	for i, row in app.page do
		words[i] = row[1]
	end
	local all = table.concat(words, "\n")
	if all ~= app.listed and pcall(phone.screen_list, app.resource, words) then
		app.listed = all
	end
end

local ask -- below

-- What the resource answered, on the phone. `deep`: a page behind the first list; its last row goes back.
local function put(app, screen, deep: boolean)
	app.screen, app.deep = screen, deep
	if not deep then
		local first = type(screen.first) == "table" and screen.first or {}
		local texts = { [HEAD] = clean(screen.head), [UNDER] = clean(screen.under), [FIRST] = clean(first.text), [SECOND] = clean(screen.list) }
		local key = `{texts[HEAD]}\n{texts[UNDER]}\n{texts[FIRST]}\n{texts[SECOND]}`
		if key ~= app.shown and pcall(phone.screen_texts, app.resource, texts) then
			app.shown = key
		end
	end
	local rows = {}
	for _, row in type(screen.rows) == "table" and screen.rows or {} do
		local go = type(row) == "table" and type(row.go) == "string" and row.go or nil
		local text = clean(type(row) == "table" and row.text or row)
		if go then
			table.insert(rows, { text, function() ask(app, go) end })
		else
			for _, line in lines_of(text) do
				table.insert(rows, { line })
			end
		end
	end
	if #rows == 0 then
		rows[1] = { say("nothing") }
	end
	if deep then
		table.insert(rows, { say("back"), function() ask(app) end })
	end
	show(app, rows)
end

local function route(to)
	if type(to) ~= "table" or type(to.x) ~= "number" or type(to.y) ~= "number" then
		return
	end
	local ok, done = pcall(map.waypoint, to.x, to.y, to.z)
	XEL.notify(say(ok and done ~= false and "route" or "noRoute"))
end

-- `go`: the row they chose, nil for the app's first screen. An answer without a screen leaves what is there.
function ask(app, go: string?)
	if app.waiting or not app.id then
		return
	end
	app.waiting, app.asked = true, now()
	local who, before = loaded, app.page
	if go then
		show(app, { { say("wait") } })
	end
	XEL.callback(app.resource .. "/phone", go, function(screen)
		if who ~= loaded or not app.id then
			return
		end
		app.waiting = false
		if type(screen) ~= "table" then
			if go then
				show(app, before)
			end
			return
		end
		put(app, screen, go ~= nil and screen.deep == true)
		if go then
			app.follow = now() + FOLLOW
		end
		route(screen.route)
	end)
end

-- After a restart the last one's picture may not be gone yet, and with a page left open it stays until that is closed.
local function dress(app)
	app.bare += 1
	if app.bare > ICON and app.bare % ICON ~= 0 then
		return
	end
	local icon = PHONE_ICON(app.picture)
	if icon then
		app.bare = nil
		pcall(phone.app_icon, app.resource, icon)
	end
end

local function add(app, screen)
	local name = clean(screen.name)
	local fine, tile = pcall(phone.app_add, app.resource, name, SCREEN, SCREEN, PHONE_PLACE(app.resource)) -- its icon too, until ours is in
	if not fine or type(tile) ~= "string" then
		return
	end
	app.id, app.shown, app.listed, app.asked, app.waiting, app.follow = tile, nil, nil, now(), false, 0
	app.bare = 0 -- tries of its icon, until it has it
	dress(app)
	pcall(phone.capture, tile) -- a row chosen is ours, never the stock screen's
	pcall(phone.screen_rows, app.resource, 0)
	put(app, screen, false)
end

-- Each resource once a character: one that has no app, or isn't there, says so by its answer.
local function start()
	local ok, there = pcall(phone.available)
	if not ok or not there or without or not XEL.isLoaded() then
		return
	end
	local who = loaded
	for _, app in apps do
		if app.id and app.bare then
			dress(app)
		end
		if not app.tried then
			app.tried = true
			app.tries += 1
			XEL.callback(app.resource .. "/phone", nil, function(screen, why)
				if who ~= loaded or app.id then
					return
				elseif type(screen) == "table" and type(screen.name) == "string" then
					add(app, screen)
				elseif why ~= nil and why ~= "unknown callback" and app.tries < TRIES then
					app.tried = false -- it may not know them yet, or be starting
				end
			end)
		end
	end
end

-- Another character: nothing of the last one's stays in the phone.
local function stop()
	loaded += 1
	for _, app in apps do
		if app.id then
			pcall(phone.app_remove, app.resource)
		end
		app.id, app.tried, app.tries, app.waiting, app.page = nil, false, 0, false, {}
	end
end

for _, app in Config.apps do
	table.insert(apps, { resource = app.resource, picture = app.picture, page = {}, tried = false, tries = 0, waiting = false })
end

XEL.on("playerLoaded", start)
XEL.on("playerUnloaded", stop)
table.insert(PHONE_STATES, function(got)
	local none = Config.needItem and got ~= nil and not got.phone
	if none ~= without then
		without = none
		if none then
			stop() -- no tile stays in a phone they don't have
		else
			start()
		end
	end
end)
set_interval(2000, start) -- the phone's own screens may not be there yet when they arrive

local function event(app, e)
	if e.kind == "focus" or e.kind == "launch" then
		if now() - app.asked >= AGAIN then
			ask(app) -- as soon as they are on the tile: there when it opens
		end
	elseif e.kind == "back" or e.kind == "exit" then
		if e.kind == "exit" then
			app.follow = 0
		end
		if app.deep then
			ask(app)
		end
	elseif e.kind == "select" and not app.waiting then
		if e.list then
			local row = app.page[(tonumber(e.index) or -1) + 1]
			if row and row[2] then
				row[2]()
			end
		elseif e.index == 0 and type(app.screen.first) == "table" and type(app.screen.first.go) == "string" then
			ask(app, app.screen.first.go)
		elseif e.index == 1 and now() - app.asked >= AGAIN then
			ask(app)
		end
	end
end

set_interval(1000, function()
	for _, app in apps do
		if app.id and not app.deep and now() < app.follow and now() - app.asked >= AGAIN then
			ask(app)
		end
	end
end)

on("tick", function()
	local ok, events = pcall(phone.events)
	events = ok and type(events) == "table" and events or {}
	table.insert(events, PHONE_ENTERED(events))
	for _, e in events do
		local heard = PHONE_SCREENS.event(e)
		for _, hears in PHONE_HEARS do
			heard = heard or hears(e)
		end
		for _, app in heard and {} or apps do
			if app.id and e.app == app.id then
				event(app, e)
			end
		end
	end
end)
