-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The screen, the camera before it, and the person it shows. A look is only whole when a person is made
-- with it: someone stands in for the player while they choose, made again at each choice, and the player
-- is made once, at the end.

local can = type(skin) == "table" and type(skin.make) == "function" and type(skin.made) == "function"
	and type(peds) == "table" and type(peds.place) == "function" and type(peds.states) == "function" and type(ped.hide) == "function"
	and type(camera) == "table" and type(camera.set) == "function" and type(SendNUIMessage) == "function"
local EYES = { m = 0.655, f = 0.535 } -- from the body's own point up to the eyes, in metres
local VIEWS = { -- how far, how high the camera and what it looks at are from the eyes, how wide
	face = { far = 1.55, up = 0.02, at = -0.03, fov = 26 },
	body = { far = 2.6, up = -0.3, at = -0.72, fov = 50 },
}

local editing = nil -- {sex, look, shown, first, view, zoom, yaw, from, round}
local dressed = nil -- {sex, look}: who they are when no screen is open
local making = false
local whole = false -- the core has made them, and nothing is left to do. "whole": with the clothes of the street people too

---------------------------------------------------------------------------
-- The racks of the game's own stores
---------------------------------------------------------------------------

-- What a store of the game sells of glasses and the like isn't in the look kept here: paid for, and gone at the next change of
-- clothes. Its page also shows these people without a face at times. So it doesn't sell them, where the platform can hide them. The clothes themselves are left alone:
-- there are more of them than one resource may hide.
local RACKS = { "glasses", "hat", "mask", "neck", "piercing", "watch", "bracelet", "ring", "vest" }
local MOST = 4096
if can and type(shop) == "table" and type(shop.hide) == "function" then
	local items, seen = {}, {}
	for _, part in RACKS do
		for _, sex in { "m", "f" } do
			for _, option in Looks[sex].parts[part] or {} do
				for item in option:gmatch("%x+") do
					if #item == 8 and not seen[item] and #items < MOST then
						seen[item] = true
						table.insert(items, item)
					end
				end
			end
		end
	end
	pcall(shop.hide, items)
end

---------------------------------------------------------------------------
-- Making the person
---------------------------------------------------------------------------

local function same(a, b): boolean
	for k, v in a do
		if b[k] ~= v then
			return false
		end
	end
	for k in b do
		if a[k] == nil then
			return false
		end
	end
	return true
end

-- Whole, from nothing. Waits for its turn; true when they are there, or false and the pieces their game lacks.
-- `need`: the models of who has some of their clothes. A platform that takes them has every other player's game bring
-- them too, so that all see these clothes; the others leave them unread.
local function make(sex: string, look, still_wanted, need): (boolean, { string }?)
	local model, list = Pieces.model(sex), Pieces.list(sex, look)
	for _ = 1, 80 do
		local ok, why = skin.make(model, list, need)
		if ok then
			break
		elseif why ~= "too soon" and why ~= "changing already" then
			return false
		end
		XEL.wait(250)
		if not still_wanted() then
			return false
		end
	end
	local state, why, unknown
	repeat
		XEL.wait(100)
		state, why, unknown = skin.made()
	until state ~= "making"
	if state ~= "made" then
		print(`person not made: {why} {unknown and table.concat(unknown, " ") or ""}`)
	end
	return state == "made", type(unknown) == "table" and unknown or nil
end

---------------------------------------------------------------------------
-- The one who stands in for them
---------------------------------------------------------------------------

local stood = nil -- the one who stands in, as last asked for
-- The game only knows the pieces of people who are there. Asked for one before, it says no and goes on saying so. So who has
-- them is brought first, out of sight, and stays for as long as the stand-in wears them.
local near = {} -- the models of these people
local placed = {} -- the same, as the game was last asked for them
local den, spots = nil, {} -- where they are, and who has which spot there: moved, they would have to be made again
local came = {} -- model -> when they were first seen there
local SETTLE = 3 -- seconds they have to be there first: the time their pieces were seen to come in, tried on 40 of them
local NAMED = 4 -- how many of them the platform takes with a look
local ROOM = 15 -- with the stand-in, all that one resource may have
local worn = {} -- those the stand-in needs for what they wear
local QUICK = 8 -- seconds the platform has to bring them itself, where it can
-- Whether the platform brings who has a piece itself, and makes the person the moment the piece is loaded. No build takes
-- this list: one that knows `donors` says so first.
local brings = false
local function can_bring(): boolean
	local ok, why = pcall(peds.place, { { x = 0, y = 0, z = 0, model = "0", preset = "00000000", pieces = { "00000001" }, donors = "?" } })
	return not ok and string.find(tostring(why), "donors", 1, true) ~= nil
end
-- Who has the clothes on the page now: brought before anything of theirs is chosen, so that it is on at once.
local ahead = {}
local fetching = false

local function here()
	local self = me()
	local p = self and player(self.id)
	return p and p.pos, p and p.heading
end

local function place(): boolean
	local people, free = { stood }, {}
	for i = 0, ROOM - 1 do
		free[i] = true
	end
	for model, spot in spots do
		if table.find(near, model) then
			free[spot] = nil
		else
			spots[model], came[model] = nil, nil
		end
	end
	for _, model in near do
		local spot = spots[model]
		if not spot then
			spot = 0
			while not free[spot] do
				spot += 1
			end
			free[spot], spots[model] = nil, spot
		end
		table.insert(people, { x = den.x + spot % 4 * 1.5, y = den.y + spot // 4 * 1.5, z = den.z, model = model })
	end
	local ok = peds.place(people)
	if ok then
		placed = near
	end
	return ok
end

-- Asks for the stand-in as they should be now. The same person facing another way is only turned.
local function stand(e): boolean
	stood = {
		x = e.at.x, y = e.at.y, z = e.at.z, heading = e.yaw,
		model = Pieces.model(e.sex), pieces = Pieces.list(e.sex, e.standing), donors = e.with,
	}
	return place()
end

-- Who of these isn't ready: model -> "waiting" or "failed".
local function missing(models: { string }): { [string]: any }
	local states, gone = peds.states(), {}
	for _, model in models do
		local i = table.find(placed, model)
		local state = i and states[i + (stood and 1 or 0)]
		came[model] = state == "here" and (came[model] or now()) or nil
		if state ~= "here" or now() - came[model] < SETTLE then
			gone[model] = state == "failed" and state or "waiting"
		end
	end
	return gone
end

-- Under the ground where the player stands now.
local function dig(at)
	if not den or math.abs(den.x - at.x) + math.abs(den.y - at.y) + math.abs(den.z + 15 - at.z) > 60 then
		den, spots = { x = at.x, y = at.y, z = at.z - 15 }, {}
		came = {}
	end
end

-- These people, then those of what is worn and of what is on the page, then who is there already, as long as there is room.
local function company(models: { string }): { string }
	local all = {}
	for _, list in { models, worn, ahead, near } do
		for _, model in list do
			if #all < ROOM and not table.find(all, model) then
				table.insert(all, model)
			end
		end
	end
	return all
end

-- Those of them who have come. The game makes one person at a time: whoever is still on the way would go before what the
-- player just chose.
local function arrived(): { string }
	local states, all = peds.states(), {}
	for i, model in placed do
		if states[i + (stood and 1 or 0)] == "here" and table.find(near, model) then
			table.insert(all, model)
		end
	end
	return all
end

local function same_people(a, b): boolean
	for _, model in a do
		if not table.find(b, model) then
			return false
		end
	end
	return #a == #b
end

-- Brings who has what is on the page, all of them in one go: the list of people may change once a second at most, and
-- what the player chooses goes first.
local function fetch()
	if fetching then
		return
	end
	fetching = true
	XEL.thread(function()
		while editing and #ahead > 0 do
			local at = here()
			if not making and stood and at then
				dig(at)
				local want = company(worn)
				if not same_people(want, near) then
					near = want
				end
				if placed ~= near then
					place()
				end
			end
			missing(near) -- since when they are there
			XEL.wait(100)
		end
		fetching = false
	end)
end

-- Waits until these people are there, beside whoever is already. Returns who didn't come.
local function bring(models: { string }, still: () -> boolean): { [string]: boolean }
	local gone, at = missing(models), here()
	if not next(gone) or not at then
		return gone
	end
	dig(at)
	near = company(models)
	for _ = 1, 40 do
		if place() then
			break
		end
		XEL.wait(100)
		if not still() then
			return gone
		end
	end
	local since = now()
	repeat
		XEL.wait(50)
		gone = missing(models)
		local coming = false
		for _, state in gone do
			coming = coming or state ~= "failed"
		end
	until not coming or not still() or now() - since > 8 + SETTLE + #models
	return gone
end

-- Who should be standing there.
local function wanted(e)
	local look = e.before and e.first or e.look
	local out = e.light and Pieces.light(e.sex, look) or e.bare and Pieces.bare(look) or table.clone(look)
	-- The bag of these straps can't move with them, and they stand still for it: only while it is chosen.
	if e.part ~= "bag" and Pieces.straps(e.sex, out.bag) then
		out.bag = nil
	end
	-- The game's own badge is under what they wear: ours is over it, see hanging.
	if e.pins and Pieces.pinned(e.sex, out) then
		out.badge = nil
	end
	return out
end

-- They follow the choices, one at a time and always towards the last one.
local function follow()
	if making then
		return
	end
	making = true
	XEL.thread(function()
		local told = false
		while editing and not same(editing.shown or {}, wanted(editing)) do
			local e = editing
			local want = wanted(e)
			local need = {}
			for _, model in Pieces.donors(e.sex, want) do
				if not e.gone[model] then
					table.insert(need, model)
				end
			end
			-- Those who are here already need no bringing; the others come quicker by the platform, where it can.
			local with = brings and not e.slow and #need <= NAMED and next(missing(need)) and need or nil
			if #need > 0 and not with then
				local late = now()
				local gone = bring(need, function()
					if not told and editing == e and now() - late > 0.6 then
						told = true
						SendNUIMessage({ action = "look", waiting = "face" })
					end
					return editing == e
				end)
				if editing ~= e then
					continue
				end
				for model in gone do
					-- Not waited for again while the screen is open.
					e.gone[model] = true
					print(`{model} didn't come: their clothes can't be shown`)
				end
				if next(gone) then
					-- What was just chosen goes back to what it was: nobody pays for what they never saw. What was theirs stays theirs.
					for _, part in Pieces.garments do
						local donor = e.look[part] and Pieces.donor(e.sex, part, e.look[part])
						if donor and e.gone[donor] then
							e.look[part] = e.first[part]
						end
					end
					SendNUIMessage({ action = "look", look = e.look })
					SendNUIMessage({ action = "note", text = e.away })
					told = false
				end
				if next(gone) or not same(wanted(e), want) then
					continue
				end
			end
			worn = with and {} or need
			near = with and arrived() or company(worn) -- the others come after, see fetch
			e.standing, e.with = Pieces.without(e.sex, want, e.gone), with
			-- One person a second at most: the last choice by then is the one that counts.
			local other, before = false, stood
			while editing == e and not other and not stand(e) do
				XEL.wait(50)
				other = not same(wanted(e), want)
			end
			if other then
				continue
			end
			local since, lacking = now(), nil
			while editing == e do
				XEL.wait(50)
				local states, missing = peds.states()
				if states[1] == "here" then
					-- They stay in sight until then: nobody looks at an empty spot.
					ped.hide(true)
					break
				elseif with and (states[1] == "failed" or now() - since > QUICK) then
					-- Not that way, then: brought first, with the one they saw back in sight.
					e.slow, stood = true, before
					break
				elseif states[1] == "failed" or now() - since > 12 then
					print(`nobody to show: {missing[1] and table.concat(missing[1], " ") or states[1]}`)
					lacking = missing[1] or nil
					break
				elseif (with or #need == 0) and now() - since > (with and 1.5 or 3) and not same(wanted(e), want) then
					break -- something else was chosen meanwhile: that one may be quicker
				elseif not told and now() - since > 0.6 then
					told = true
					SendNUIMessage({ action = "look", waiting = "face" })
				end
			end
			if told then
				told = false
				SendNUIMessage({ action = "look" })
			end
			-- Here or not, they aren't asked for again for ever.
			if not (with and e.slow) then
				e.shown = want
				e.straps = Pieces.straps(e.sex, e.standing.bag) and e.standing.bag or nil
			end
			-- A piece this game doesn't have: back to what was there, and nobody pays for it.
			local spared = lacking and editing == e and Pieces.spared(e.look, lacking)
			if spared then
				for part, hash in e.look do
					if not spared[part] and e.first[part] ~= hash then
						spared[part] = e.first[part]
					end
				end
				e.look = spared
				SendNUIMessage({ action = "look", look = e.look })
				SendNUIMessage({ action = "note", text = e.away })
			end
		end
		if told and editing then
			SendNUIMessage({ action = "look" })
		end
		making = false
	end)
end

local function stand_down()
	stood, near, placed, den, spots, came = nil, {}, {}, nil, {}, {}
	worn, ahead = {}, {}
	peds.clear()
	ped.hide(false)
end

-- Those of `need` who came, as many as a look may name; nil for nobody.
local function here_of(need, gone)
	local list = {}
	for _, model in need do
		if not gone[model] and #list < NAMED then
			table.insert(list, model)
		end
	end
	return list[1] and list or nil
end

-- Out of the screen: who they are, made whole.
-- `donor`: the model of whoever has their uniform, or nil.
local function become(sex: string, look, donor: string?)
	Fit.forget()
	dressed = { sex = sex, look = look, donor = donor }
	local mine = dressed
	local function still()
		return dressed == mine and not editing
	end
	local need = Pieces.donors(sex, look)
	if donor and not table.find(need, donor) then
		table.insert(need, donor)
	end
	XEL.thread(function()
		local worn = look
		for try = 1, 3 do
			local gone = #need > 0 and not (try == 1 and brings and #need <= NAMED) and bring(need, still) or {}
			if not still() then
				break
			end
			-- Somebody didn't come: once more, and in the end without what they have.
			if try == 3 or not next(gone) then
				local done, lacking = make(sex, Pieces.without(sex, worn, gone), still, here_of(need, gone))
				while not done and still() do
					local less = Pieces.spared(worn, lacking)
					if not less then
						break
					end
					worn = less
					done, lacking = make(sex, Pieces.without(sex, worn, gone), still, here_of(need, gone))
				end
				if done then
					break
				end
			end
			XEL.wait(3000)
		end
		-- The one who stood in goes when they are there themselves.
		if still() then
			stand_down()
			camera.clear(400)
			net.emit("xel_character:made")
		end
	end)
end

---------------------------------------------------------------------------
-- The camera: it stays, and they turn. With a bag on their back, or our badge on their chest, it goes round them instead: those
-- are objects of the world, which can't turn with them.
---------------------------------------------------------------------------

-- How far the camera can go from them that way: up to the first thing in between, seen from their eyes and their knees.
-- Nil: as far as it likes.
local REACH, MARGIN = VIEWS.body.far + 0.4, 0.4 -- the camera isn't to stand in the wall itself
local function room_at(at, yaw: number, sex: string): number?
	if type(world) ~= "table" or type(world.raycast) ~= "function" then
		return nil
	end
	local rad, room = math.rad(yaw), REACH
	local fx, fy = -math.sin(rad), math.cos(rad)
	for _, up in { EYES[sex], -0.5 } do -- eyes and knees
		local from = { x = at.x, y = at.y, z = at.z + up }
		local to = { x = at.x + fx * REACH + fy * 0.33, y = at.y + fy * REACH - fx * 0.33, z = at.z + EYES[sex] + VIEWS.body.up }
		local ok, hit = pcall(world.raycast, from, to)
		if ok and hit and hit.entity and math.sqrt((hit.x - at.x) ^ 2 + (hit.y - at.y) ^ 2) < 0.4 then
			-- Whoever stands in for them, from the time before.
			from.x, from.y = at.x + fx * 0.45, at.y + fy * 0.45
			ok, hit = pcall(world.raycast, from, to)
		end
		if ok and hit then
			room = math.min(room, math.sqrt((hit.x - at.x) ^ 2 + (hit.y - at.y) ^ 2))
		end
	end
	return room < REACH and math.max(room - MARGIN, 0.8) or nil
end
-- A shop's shelf or a wall may be right in front of them, with the camera behind it. The way for the camera that is nearest to
-- the one they face with nothing in between; shut in all round, the longest, and the metres there are (nil: enough).
local function free_side(at, heading: number, sex: string): (number, number?)
	local best, most = heading, -1
	for _, by in { 0, 30, -30, 60, -60, 90, -90, 120, -120, 150, -150, 180 } do
		local room = room_at(at, heading + by, sex)
		if not room then
			return (heading + by) % 360, nil
		elseif room > most then
			best, most = heading + by, room
		end
	end
	return best % 360, most
end

-- `ms`: how long it takes to get there.
local function look_at_them(ms: number?)
	local e = editing
	if not e or not e.at then
		return
	end
	local v, eyes = VIEWS[e.view] or VIEWS.face, e.at.z + EYES[e.sex]
	local rad = math.rad(e.from + e.round)
	local fx, fy = -math.sin(rad), math.cos(rad) -- the way they faced when it opened
	local fov = math.clamp(v.fov * e.zoom, 14, 60)
	local far = math.min(v.far, e.room or v.far)
	if far < v.far then -- from nearer, as much wider: they are as large in the picture
		fov = math.min(95, math.deg(2 * math.atan(math.tan(math.rad(fov / 2)) * v.far / far)))
	end
	-- The free part of the screen is a little right of its middle.
	local aside = 0.076 * 2 * far * math.tan(math.rad(fov / 2)) * 16 / 9
	local sx, sy = fy * aside, -fx * aside
	camera.set(
		{ x = e.at.x + fx * far + sx, y = e.at.y + fy * far + sy, z = eyes + v.up * far / v.far },
		{ x = e.at.x + sx, y = e.at.y + sy, z = eyes + v.at }, fov, ms or 250)
end

-- Round them, this far from where it began.
local function go_round(e, round: number, ms: number?)
	e.round = round % 360
	e.room = room_at(e.at, e.from + e.round, e.sex)
	look_at_them(ms)
end

-- The camera goes where they are, should something have moved them.
set_interval(300, function()
	local e = editing
	if e and type(call) == "function" then
		call("xel_core", "clearScreen", "xel_character", true) -- for as long as it is said
	end
	local at = e and here()
	if at and (not e.at or math.abs(at.x - e.at.x) + math.abs(at.y - e.at.y) + math.abs(at.z - e.at.z) > 0.12) then
		e.at = at
		look_at_them()
		e.shown = nil
		follow()
	end
end)

-- What hangs on the one who stands in: these straps' bag, or our own badge, on what it says. Each only while it is chosen.
local function hanging(e): string?
	if e.straps then
		return e.straps
	end
	return e.part == "badge" and e.pins and e.standing and not e.light and Pieces.spot(e.sex, e.before and e.first or e.look) or nil
end
-- Nothing can be hung on the one who stands in: the server puts the bag behind them, or the badge before, and has to know
-- which it is and which way they face. They only breathe meanwhile: left to themselves they look around and shift their
-- weight, and their back leaves the bag.
local CALM = { m = "ambient@scenarios@stand@generic@male_a@average@base", f = "ambient@scenarios@stand@generic@female_a@average@base" }
set_interval(150, function()
	local e = editing
	if not e then
		return
	end
	local hangs = hanging(e)
	local push = hangs and not e.straps and Pieces.push(e.sex, e.before and e.first or e.look) or nil
	if hangs ~= e.told or hangs and (e.yaw ~= e.told_yaw or push ~= e.told_push) then
		e.told, e.told_yaw, e.told_push = hangs, e.yaw, push
		net.emit("xel_character:bag", hangs or false, e.yaw, push)
	end
	if type(peds.play) == "function" then
		-- Asked again and again: somebody made again is somebody else.
		if hangs then
			e.calm = true
			peds.play(1, CALM[e.sex], "base", { mode = "loop" })
		elseif e.calm then
			e.calm = nil
			peds.act(1, "stand")
		end
	end
end)

---------------------------------------------------------------------------
-- The screen
---------------------------------------------------------------------------

-- The tabs and what is in each. The choices themselves are sent before, see Pieces.stock.
local function catalogue(sex: string, words, prices)
	local tabs, names, sheets = {}, {}, type(Sheets) == "table" and Sheets[sex] or {}
	-- The pictures of tattoos.luau are those of xel_tattoos, if it is there: the page asks for them once it needs them.
	local others = type(call) == "function" and call("xel_tattoos", "sheets")
	for part, list in Tattoos.parts do
		local more, own = type(others) == "table" and others[part], sheets[part]
		if more and more.count == #list then
			own = own and table.clone(own) or { src = "", cols = 1, rows = 1, count = 0 }
			own.more = { src = `#{part}`, cols = more.cols, rows = more.rows, count = more.count, from = own.count }
			sheets = table.clone(sheets)
			sheets[part] = own
		end
	end
	-- Those of what only the street people have are in xel_streetwear, the same way.
	local worn = Pieces.street and type(call) == "function" and call("xel_streetwear", "sheets", sex)
	for part, more in type(worn) == "table" and worn or {} do
		local usual = Looks[sex].parts[part]
		if usual and more.count == Pieces.rare(sex, part) then
			local own = sheets[part] and table.clone(sheets[part]) or { src = "", cols = 1, rows = 1, count = 0 }
			own.more = { src = `#{sex}_{part}`, cols = more.cols, rows = more.rows, count = more.count, gaps = more.gaps, from = #usual }
			sheets = table.clone(sheets)
			sheets[part] = own
		end
	end
	for _, tab in Pieces.tabs do
		local parts = {}
		for _, part in (not tab.only or tab.only == sex) and tab.parts or {} do
			if (not prices or prices[part]) and (part == "face" or Looks[sex].parts[part]) then
				table.insert(names, part)
				table.insert(parts, { id = part, label = words[part], kind = Pieces.kind[part] or "tiles", none = Pieces.optional(part), focus = Pieces.low[part] and "body" or part == "tattooface" and "face" or nil, side = Pieces.side[part], price = prices and prices[part] or nil, sheet = sheets[part], common = Pieces.street and part ~= "face" and #Looks[sex].parts[part] or nil })
			end
		end
		if #parts > 0 then
			table.insert(tabs, { id = tab.id, label = words[tab.id], icon = tab.icon, focus = tab.focus, light = tab.light, bare = tab.bare, short = tab.short, random = tab.random, parts = parts })
		end
	end
	return tabs, names
end

-- `kept`: what they chose is being made, and the one who stands in stays until then.
local function close(kept: boolean?)
	if not editing then
		return
	end
	editing, ahead = nil, {}
	if type(call) == "function" then
		call("xel_core", "clearScreen", "xel_character", false)
	end
	SendNUIMessage({ action = "close" })
	SetNuiFocus(false, false)
	SetNuiPersistent(false)
	if not kept then
		camera.clear(300)
		stand_down()
	end
end

net.on("xel_character:open", function(m)
	if not can or type(m) ~= "table" or not Looks[m.sex] then
		return
	end
	XEL.thread(function()
		close()
		local at, heading = here()
		if not at then
			return
		end
		dressed, brings = nil, can_bring()
		Pieces.street = m.street == true
		local from, room = free_side(at, heading or 0, m.sex)
		editing = { sex = m.sex, look = m.look, first = table.clone(m.look), at = at, view = "face", zoom = 1, yaw = from, from = from, round = 0, room = room, gone = {}, pins = m.pins == true, away = m.words.away, loose = m.words.beltTop, over = m.words.beltOver }
		look_at_them()
		SetNuiPersistent(true)
		local tabs, names = catalogue(m.sex, m.words, m.prices)
		for _, parts in Pieces.stock(m.sex, names, m.drop) do
			SendNUIMessage({ action = "stock", parts = parts })
		end
		SendNUIMessage({ action = "open", catalogue = tabs, look = m.look, name = m.name, ready = m.ready, leave = m.leave, pay = m.prices and not m.work and m.words.pay or nil, strings = m.words.page, theme = m.theme, background = m.background })
		SetNuiFocus(true, true)
		follow()
	end)
end)

-- Said on the screen itself: it covers the notifications.
net.on("xel_character:note", function(text)
	if editing and type(text) == "string" then
		SendNUIMessage({ action = "note", text = text })
	end
end)

net.on("xel_character:close", function(sex, look, donor)
	close(sex ~= nil and look ~= nil)
	if sex and look then
		become(sex, look, donor)
	elseif not sex then
		dressed = nil
	end
end)

net.on("xel_character:wear", function(sex, look, donor)
	if can and not editing and Looks[sex] then
		-- The core made them in their own clothes: without those of the street people, where the platform doesn't bring them.
		if whole and not look.uniform1 and (whole == "whole" or #Pieces.donors(sex, look) == 0) then
			whole, dressed = false, { sex = sex, look = look, donor = donor }
			net.emit("xel_character:made")
			return
		end
		whole = false
		become(sex, look, donor)
	end
end)

-- A blow takes a hat or glasses off, for good: the server has to know, and they are back in the pockets.
do
	local body, had, missed = nil, {}, {}
	local function riding(): boolean -- the game may take a hat off in there, and gives it back
		return type(seat) == "table" and type(seat.current) == "function" and seat.current() ~= nil
			or type(car) == "table" and type(car.model) == "function" and car.model() ~= nil
	end
	if can and type(skin.pieces) == "function" then
		set_interval(1000, function()
			local was = dressed
			if was ~= body then
				body, had, missed = was, {}, {}
			end
			if not was or was.look.uniform1 or was.fitting or editing or making or skin.made() == "making" or riding() then
				missed = {}
				return
			end
			local part = Fit.lost(was.look, had, missed)
			if part then
				net.emit("xel_character:lost", part, was.look[part])
			end
		end)
	end
end

Armour.busy = function(): boolean
	return editing ~= nil or making or dressed ~= nil and dressed.fitting == true
end

-- An accessory on or off, on the body they have. Not that way: the server has them made again.
net.on("xel_character:fit", function(sex, look)
	if not can or editing or not Looks[sex] then
		return
	end
	XEL.thread(function()
		local was = dressed
		if was and was.sex == sex and skin.made() ~= "making" then
			was.goal = look
			if was.fitting then
				return -- one after the other: half of one change under another would leave a piece on
			end
			was.fitting = true
			local function still()
				return dressed == was and not editing
			end
			local done
			repeat
				local to = was.goal
				done = Fit.change(sex, was.look, to, still)
				if done then
					was.look = to
				end
			until not done or was.goal == to
			was.fitting = false
			if done or not still() then
				return -- done, or a whole body is under way
			end
		end
		net.emit("xel_character:unfit")
	end)
end)

-- Turned by so many degrees, with the mouse or a controller; closer (1) or farther (-1).
local function turn(e, by: number)
	if hanging(e) then
		go_round(e, e.round - by, 60)
		return
	end
	e.yaw = (e.yaw + by) % 360
	if e.standing then
		stand(e)
	end
end
local function zoom(e, by: number)
	e.zoom = math.clamp(e.zoom * (if by == 1 then 1.12 else 0.89), 0.5, 1.4)
	look_at_them()
end

local function hear(name: string, fn)
	RegisterNUICallback(name, function(data, cb)
		cb("ok")
		if editing and type(data) == "table" then
			fn(editing, data)
		end
	end)
end
if can then
	-- Turned so that what is being chosen shows.
	local function turn_to(e, side: number)
		if side ~= (e.side or 0) then
			e.side, e.yaw = side, (e.from + side) % 360
			if e.round ~= 0 then
				go_round(e, 0)
			end
			if e.standing then
				stand(e)
			end
		end
	end
	hear("change", function(e, data)
		local part = data.part
		e.look = Pieces.checked(e.sex, data.look, nil, part)
		-- What can't be worn with the rest came off: the page has to know.
		local asked = type(data.look) == "table" and data.look or e.look
		if e.look.dress ~= asked.dress or e.look.jacket ~= asked.jacket or e.look.vest ~= asked.vest or e.look.belt ~= asked.belt then
			SendNUIMessage({ action = "look", look = e.look })
		end
		if asked.belt and not e.look.belt then
			SendNUIMessage({ action = "note", text = Pieces.tucked(e.sex, e.look) and e.over or e.loose })
		end
		e.part = (part == "bag" or part == "badge") and part or e.part
		local side = type(part) == "string" and e.look[part] and Pieces.sideOf(e.sex, part, e.look[part])
		if side then
			turn_to(e, side)
		end
		follow()
	end)
	-- What the page shows now, the likeliest first.
	hear("seen", function(e, data)
		local models = {}
		for i, id in type(data.ids) == "table" and data.ids or {} do
			local donor = i <= 60 and Pieces.street and table.find(Pieces.garments, data.part) and type(id) == "string" and Pieces.donor(e.sex, data.part, id)
			if donor and not e.gone[donor] and #models < ROOM and not table.find(models, donor) then
				table.insert(models, donor)
			end
		end
		ahead = models
		fetch()
	end)
	hear("before", function(e, data)
		e.before = data.on == true
		follow()
	end)
	hear("turn", function(e, data)
		turn(e, tonumber(data.by) or 0)
	end)
	hear("zoom", function(e, data)
		zoom(e, tonumber(data.by) or 0)
	end)
	hear("focus", function(e, data)
		local view, side = VIEWS[data.on] and data.on or "face", tonumber(data.side) or 0
		if view ~= e.view or side ~= (e.side or 0) then
			e.view, e.zoom = view, 1 -- from one part to the next one beside it the zoom stays
		end
		e.light, e.bare, e.part = data.light == true, data.bare == true, data.part
		if e.round ~= 0 then
			go_round(e, 0)
		end
		turn_to(e, side)
		look_at_them()
		follow()
	end)
	-- A sheet of xel_tattoos, or of xel_streetwear ("m_hat"), in pieces: a message to the page has room for one.
	local PIECE = 28000
	hear("picture", function(_, data)
		local part = data.part
		local from_whom = type(part) == "string" and part:match("^[mf]_") and "xel_streetwear" or "xel_tattoos"
		XEL.thread(function()
			local from, size, refused = 1, 1, 0
			while from <= size and refused < 100 do
				local piece, all = call(from_whom, "picture", part, from, PIECE)
				if type(piece) ~= "string" or type(all) ~= "number" then
					return
				end
				size = all
				if SendNUIMessage({ action = "picture", part = part, from = from, size = size, piece = piece }) then
					from += PIECE
				else
					refused += 1
				end
				XEL.wait(10)
			end
		end)
	end)
	-- The page shows and hears no key: let go of for a moment and taken again, the focus goes to it. Asked less and less, as nobody may
	-- be in front of the game.
	hear("unfocused", function(e)
		if now() < (e.retake or 0) then
			return
		end
		e.patience = math.min((e.patience or 0.75) * 2, 24)
		e.retake = now() + e.patience
		SetNuiFocus(false, false)
		set_timeout(100, function()
			if editing == e then
				SetNuiFocus(true, true)
			end
		end)
	end)
	hear("leave", function()
		net.emit("xel_character:leave")
	end)
	hear("done", function(e, data)
		net.emit("xel_character:done", Pieces.checked(e.sex, data.look))
	end)
end

-- The page was unloaded and is back, or the mouse went to the platform's own menu: theirs again.
set_interval(1000, function()
	if editing and not IsNuiFocused() and not (type(input.overlay_busy) == "function" and input.overlay_busy()) then
		SetNuiFocus(true, true)
	end
end)

-- A controller, on a platform that says its buttons: the page moves about by it, and the right stick turns them and comes
-- closer. The left stick is the arrows. The game doesn't get the buttons meanwhile.
local ARROWS = { "up", "down", "left", "right" }
local PAD = { "a", "b", "x", "lb", "rb" }
local held, since, kept = nil, 0, false
on("tick", function()
	if not editing or type(input) ~= "table" or type(input.pad) ~= "function" then
		return
	end
	local p = input.pad()
	if type(p) ~= "table" or not p.connected then
		held = nil
		return
	end
	for _, name in PAD do
		if input.pad_pressed(name) then
			SendNUIMessage({ action = "pad", name = name })
		end
	end
	local x, y = tonumber(p.lx) or 0, tonumber(p.ly) or 0
	local way = nil
	for _, name in ARROWS do
		way = way or p[name] and name
	end
	if not way and math.max(math.abs(x), math.abs(y)) > 0.6 then
		way = if math.abs(x) > math.abs(y) then (if x > 0 then "right" else "left") else (if y > 0 then "up" else "down")
	end
	-- Kept down it goes on, after a moment.
	if way ~= held then
		held, since = way, now() + 0.4
		if way then
			SendNUIMessage({ action = "pad", name = way })
		end
	elseif way and now() >= since then
		since = now() + 0.09
		SendNUIMessage({ action = "pad", name = way })
	end
end)
local stick = 0
set_interval(33, function()
	local p = editing and type(input) == "table" and type(input.pad) == "function" and input.pad() or nil
	if type(p) == "table" and p.connected then
		local x, y = tonumber(p.rx) or 0, tonumber(p.ry) or 0
		if math.abs(x) > 0.25 then
			turn(editing, x * 5)
		end
		stick += if math.abs(y) > 0.5 then 1 else -stick
		if stick % 4 == 1 then
			zoom(editing, if y > 0 then -1 else 1)
		end
	end
	if kept ~= (editing ~= nil) and type(input) == "table" and type(input.hide_pad) == "function" then
		kept = editing ~= nil
		for _, list in { ARROWS, PAD } do
			for _, name in list do
				pcall(input.hide_pad, name, kept)
			end
		end
	end
end)

local function hello()
	net.emit("xel_character:hello", can, Fit.able)
end
XEL.onStart(function()
	XEL.thread(function()
		XEL.wait(1500)
		hello()
	end)
end)
on("resource_stopping", function()
	close()
end)
-- They stand in the city: only now, for a new body on the way there would take them back.
-- `made`: the core has made them whole already, with what `pieces` gave it.
net.on("xel:client:placed", function(made)
	whole = (made == true or made == "whole") and made
	XEL.thread(function()
		for _ = 1, 120 do
			if not teleport.busy() then
				break
			end
			XEL.wait(250)
		end
		if XEL.player then
			hello()
		end
	end)
end)
