-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- xel_character with clothes only one of the street people has, before a game that knows them as the real one does:
-- only while that person is there, and refused for good once asked for too early. NEWER: a platform that brings that person
-- itself when it is told who they are.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    street" .. (NEWER and ", newer: " or ": ") .. name) else failed += 1 HOST.print("FAIL  street" .. (NEWER and ", newer: " or ": ") .. name .. "\n      " .. tostring(why)) end
end

local owner = {} -- hash -> the model that has it
local ruined, never, slow = {}, {}, {} -- pieces refused for good; models that never come; models that take this many seconds
local people, placed_at, most, turned = {}, -9, 0, 0
local function place_of(p) return `{p.model} {p.x} {p.y} {p.z} {p.pieces and table.concat(p.pieces, " ") or ""} {p.donors and table.concat(p.donors, " ") or ""}` end
local lacks = {} -- pieces this game doesn't have at all
local function lacking(list)
	local out = {}
	for _, piece in list do if lacks[piece:sub(1, 8)] then table.insert(out, piece:sub(1, 8)) end end
	return #out > 0 and out or false
end
local function is_here(p) return p.here == true end
local brought = 0 -- how many times the platform was told who has a piece
local function fits(list, by, donors)
	for _, piece in list do
		local hash = piece:sub(1, 8)
		if owner[hash] and not (donors and table.find(donors, owner[hash])) and not ruined[hash] then
			local near = false
			for _, p in by do near = near or p.model == owner[hash] and is_here(p) and now() - p.at > 2.5 end -- there, and for a while
			if not near then ruined[hash] = true end
		end
		if ruined[hash] then return false end
	end
	return true
end
peds.place = function(list)
	assert(#list <= 16, "too many people")
	for _, p in list do
		if NEWER and type(p.donors) == "string" then error("donors is a list of ped models (hex hashes)") end
		if p.preset and p.pieces then error("a person has a preset or pieces, not both") end
		assert(not p.donors or NEWER and p.pieces and #p.donors >= 1 and #p.donors <= 4, "donors")
	end
	most = math.max(most, #list)
	local same = #list == #people
	for i, p in list do same = same and people[i] and place_of(p) == people[i].key end
	if same then
		turned += 1
		for i, p in list do people[i].heading = p.heading end
		return true
	end
	if now() - placed_at < 1 then return false, "changed less than a second ago" end
	placed_at = now()
	local old = {}
	for _, p in people do old[p.key] = p end
	local new = {}
	for i, p in list do
		local key = place_of(p)
		local late = 0
		for _, model in p.donors or {} do late = math.max(late, never[model] and 999 or slow[model] or 0.4) end
		if p.donors and not old[key] then brought += 1 end
		new[i] = old[key] or { key = key, model = p.model, pieces = p.pieces, donors = p.donors, at = now() + late + (slow[p.model] or 0.4) }
		new[i].heading = p.heading
	end
	-- Who is in sight stays there until the next one is, for 8 seconds at most.
	if new[1] and people[1] and new[1] ~= people[1] then
		new[1].before, new[1].asked = people[1].here and people[1] or people[1].before, now()
	end
	people = new
	for _, p in people do
		if p.pieces and not p.here and p.ok == nil then p.ok = fits(p.pieces, people, p.donors) end
	end
	return true
end
peds.states = function()
	local states, missing = {}, {}
	for i, p in people do
		if p.pieces and (not p.ok or lacking(p.pieces)) then
			states[i] = "failed"
		elseif never[p.model] then
			states[i] = "waiting"
		else
			if now() >= p.at then p.here = true end
			states[i] = p.here and "here" or "waiting"
		end
		missing[i] = p.pieces and lacking(p.pieces) or false
	end
	return states, missing
end
peds.clear = function() people = {} return true end
local made, made_at = nil, -99
skin.make = function(_, list, donors)
	if now() - made_at < 8 then return false, "too soon" end
	assert(donors == nil or #donors >= 1 and #donors <= 4, "the platform takes 1 to 4 of them")
	local ok = fits(list, people, NEWER and donors)
	ok = ok and not lacking(list)
	for _, model in NEWER and donors or {} do ok = ok and not never[model] end
	made_at, made = now(), { ok = ok, list = list, donors = donors or {} }
	return true
end
skin.made = function() if now() - made_at < 1 then return "making" end return made.ok and "made" or "failed", "pieces", lacking(made.list) or nil end
ped = { hide = function(v) HOST.hidden_self = v end }
local does = nil -- what the one who stands in was told to do
peds.play = function(i, dict, clip, opts) assert(i == 1 and people[1] and clip == "base" and opts.mode == "loop", "not a calm one") does = dict return true end
peds.act = function(i, act) assert(i == 1 and act == "stand") does = nil return true end
local view = nil -- where the camera is
camera = { set = function(at) view = at end, clear = function() end }

LOAD()

-- Two tops, trousers and a hat, each of somebody else.
local function pick(sex, part, not_of)
	for line in Street[sex][part]:gmatch("[^\n]+") do
		for hash in line:gsub("@%d+", ""):gsub(":%x+", ""):gmatch("%x+") do
			local donor = Pieces.donor(sex, part, hash)
			if donor and not table.find(not_of, donor) then
				table.insert(not_of, donor)
				owner[hash] = donor
				return hash, donor
			end
		end
	end
	error("none")
end
local taken = {}
local top, top_of = pick("m", "top", taken)
local top2, top2_of = pick("m", "top", taken)
local legs, legs_of = pick("m", "legs", taken)
local hat, hat_of = pick("m", "hat", taken)

local function open(look, street)
	HOST.server("xel_character:open", { sex = "m", look = look, words = { away = "away", page = {} }, street = street ~= false })
	HOST.wait(0.1)
end
local function choose(changes, part)
	local look = HOST.look
	for k, v in changes do look[k] = v end
	HOST.route("change", { look = look, part = part })
end
local function wears(hash)
	local p = people[1]
	if p and not p.here and p.before and now() - p.asked < 8 then p = p.before end
	if not (p and p.here and p.pieces) then return false end
	for _, piece in p.pieces do if piece:sub(1, 8) == hash then return true end end
	return false
end
local function clean() assert(not next(ruined), "asked for before its owner was there: " .. tostring(next(ruined))) end

case("a piece is asked for once who has it is there, and the one shown before stays until then", function()
	HOST.look = Pieces.first("m")
	HOST.hidden_self = false
	open(table.clone(HOST.look))
	assert(not HOST.hidden_self, "nobody to see until who stands in is there")
	HOST.wait(3)
	assert(wears(HOST.look.top) and HOST.hidden_self, "nobody stands there")
	slow[top_of] = 3
	choose({ top = top }, "top")
	HOST.wait(2)
	assert(wears(Pieces.first("m").top), "nobody to see meanwhile")
	HOST.route("turn", { by = 20 }) -- turned while they come: they still come
	HOST.wait(7)
	assert(wears(top), "not worn") clean()
	assert(brought == (NEWER and 1 or 0), `the platform brought {brought}`)
end)

case("choices made quickly, of several people: the last one is worn, and nothing was asked for too early", function()
	choose({ top = top2 }, "top") HOST.wait(0.3)
	choose({ legs = legs }, "legs") HOST.wait(0.3)
	choose({ hat = hat }, "hat") HOST.route("turn", { by = 5 }) HOST.wait(16)
	assert(wears(top2) and wears(legs) and wears(hat), "not all worn") clean()
	assert((NEWER or most >= 4) and most <= 16, `{most} people`)
	assert(HOST.shown("look").waiting == nil, "the page still waits")
	-- Before, and back.
	HOST.route("before", { on = true }) HOST.wait(3) assert(not wears(top2), "not as before")
	HOST.route("before", { on = false }) HOST.wait(8) assert(wears(top2) and wears(hat), "not back") clean()
end)

case("at the end they are made whole with all of it, and nobody is left behind", function()
	HOST.server("xel_character:close", "m", table.clone(HOST.look)) HOST.wait(6)
	assert(made and made.ok, "not made") clean()
	local list = table.concat(made.list, " ")
	assert(list:find(top2) and list:find(legs) and list:find(hat), "without them")
	-- The platform hears whose they are: the other players' games have to bring them too.
	for _, model in { top2_of, legs_of, hat_of } do assert(table.find(made.donors, model), "not named: " .. model) end
	assert(#people == 0 and HOST.hidden_self == false, "somebody still there")
end)

case("coming in: the core made them without it, their own game brings who has it", function()
	HOST.wait(10)
	HOST.server("xel:client:placed", true) HOST.wait(0.1)
	HOST.server("xel_character:wear", "m", table.clone(HOST.look)) HOST.wait(12)
	assert(table.concat(made.list, " "):find(top2) and made.ok and #people == 0, "not worn") clean()
end)

case("coming in: made with it by the core already, no second body; a uniform is still put on", function()
	HOST.wait(10)
	local before = made
	HOST.server("xel:client:placed", "whole") HOST.wait(0.1)
	HOST.server("xel_character:wear", "m", table.clone(HOST.look)) HOST.wait(12)
	assert(made == before, "made again")
	HOST.server("xel:client:placed", "whole") HOST.wait(0.1)
	local look = table.clone(HOST.look)
	look.uniform1 = legs
	HOST.server("xel_character:wear", "m", look) HOST.wait(12)
	assert(made ~= before, "their uniform left off")
end)

case("somebody who never comes: the rest is worn, dressed, and their piece isn't asked for", function()
	HOST.wait(10)
	never[top_of] = true
	open(table.clone(HOST.look)) HOST.wait(9)
	assert(wears(top2), "not as they came")
	choose({ top = top }, "top") HOST.wait(NEWER and 11 or 2)
	assert(wears(top2), "nobody to see meanwhile")
	HOST.wait(NEWER and 24 or 18)
	assert(HOST.shown("note").text == "away", "not told")
	assert(wears(top2) and wears(hat), "not as before") clean()
	local back
	for i = #HOST.page, 1, -1 do back = back or HOST.page[i].action == "look" and HOST.page[i].look or nil end
	assert(back.top == top2 and back.legs == legs, "still chosen on the page: they would pay for it")
	HOST.look = table.clone(back)
	choose({ hat = false }, "hat") HOST.wait(4)
	assert(not wears(hat) and wears(legs), "waits for them again")
	-- Theirs already, and nobody comes: kept, and an ordinary one is worn.
	HOST.look.top = top
	HOST.server("xel_character:close", "m", table.clone(HOST.look)) HOST.wait(60)
	assert(made.ok and #people == 0 and table.concat(made.list, " "):find(Pieces.first("m").top), "not made") clean()
	assert(not table.find(made.donors, top_of) and table.find(made.donors, legs_of), "named, and never came")
end)

case("who has what the page shows comes ahead: chosen after that, it is on at once, and again on the way back", function()
	never, slow = {}, { [top_of] = 3 }
	HOST.server("xel_character:close") HOST.wait(1)
	HOST.look = Pieces.first("m")
	open(table.clone(HOST.look)) HOST.wait(3)
	local plain = HOST.look.top
	HOST.route("seen", { part = "top", ids = { top, top2, plain, "nothing", 5 } }) HOST.wait(8)
	assert(wears(plain) and #people == 3, `{#people} people`)
	choose({ top = top }, "top") HOST.wait(1.8)
	assert(wears(top), "still waited for") clean()
	-- Another part of the page: they stay as long as there is room.
	HOST.route("seen", { part = "hat", ids = { hat } }) HOST.wait(6)
	choose({ top = top2 }, "top") HOST.wait(1.8)
	assert(wears(top2), "gone too soon") clean()
	-- Chosen before they came: who is still on the way waits, and those who are there stay.
	if NEWER then
		local ids = {}
		for line in Street.m.legs:gmatch("[^\n]+") do
			table.insert(ids, line:gsub("@%d+ ", ""):sub(1, 8))
		end
		for i, id in ids do local who = Pieces.donor("m", "legs", id) if who then slow[who] = 6 end end
		slow[legs_of] = nil
		HOST.route("seen", { part = "legs", ids = table.move(ids, 1, 30, 1, {}) }) HOST.wait(1.5)
		local before = #people
		choose({ legs = legs }, "legs") HOST.wait(0.9)
		assert(#people < before, `{#people} people, {before} before`)
		HOST.wait(0.6)
		assert(wears(legs), "waits behind them") clean()
		HOST.wait(9)
		assert(#people >= before, "not asked for again")
		slow = {}
	end
	-- A long page: never more than the game takes, and what is worn stays worn.
	local ids = {}
	for line in Street.m.top:gmatch("[^\n]+") do
		table.insert(ids, line:gsub("@%d+ ", ""):sub(1, 8))
	end
	most = 0
	for from = 1, 90, 30 do
		HOST.route("seen", { part = "top", ids = table.move(ids, from, from + 29, 1, {}) }) HOST.wait(1.2)
	end
	HOST.wait(4)
	assert(most == 16 and wears(top2), `{most} people`) clean()
	HOST.route("seen", { part = {}, ids = "x" }) HOST.route("seen", {})
	HOST.server("xel_character:close") HOST.wait(2)
	assert(#people == 0, "somebody still there")
end)

case("a piece this game doesn't have: told, back to what was worn, and who wears one already is made without it", function()
	never, slow = {}, {}
	local vest, belt, other = Pieces.hash(Looks.m.parts.vest[1]), Pieces.hash(Looks.m.parts.belt[1]), Pieces.hash(Looks.m.parts.vest[2])
	HOST.look = Pieces.first("m")
	HOST.look.vest = other
	open(table.clone(HOST.look)) HOST.wait(4)
	assert(wears(other), "not as they came")
	lacks = { [vest] = true, [belt] = true }
	choose({ vest = vest }, "vest") HOST.wait(5)
	assert(HOST.shown("note").text == "away" and wears(other), "not back to the one before")
	local back
	for i = #HOST.page, 1, -1 do back = back or HOST.page[i].action == "look" and HOST.page[i].look or nil end
	assert(back.vest == other, "still chosen on the page: they would pay for it")
	-- Theirs from another day: everything else is worn, and it stays theirs.
	local kept = table.clone(HOST.look)
	kept.vest, kept.belt = vest, belt
	HOST.server("xel_character:close") HOST.wait(9)
	HOST.server("xel_character:wear", "m", kept) HOST.wait(30)
	local list = table.concat(made.list, " ")
	assert(made.ok and #people == 0 and list:find(kept.top) and not list:find(vest) and not list:find(belt), "not made")
	assert(kept.vest == vest, "taken from them")
	-- Something nobody can do without: given up, without asking for ever.
	lacks = { [kept.top] = true }
	HOST.server("xel_character:wear", "m", kept) HOST.wait(60)
	assert(not made.ok and #people == 0, "still trying")
	lacks = {}
end)

case("a belt no top holds comes off the page and says why; the server hears which bag is worn, and which way they face", function()
	never, slow, lacks = {}, {}, {}
	local belt, bag = Pieces.hash(Looks.m.parts.belt[1]), Kit.m.straps:sub(1, 8)
	local tight, loose = Kit.m.tucked["cf0f312f"]:sub(1, 8), Kit.m.loose:sub(1, 8)
	local function shows()
		HOST.server("xel_character:close") HOST.wait(2)
		HOST.server("xel_character:open", { sex = "m", look = table.clone(HOST.look), words = { away = "away", beltTop = "top", page = {} }, ready = "ready" })
		HOST.wait(4)
	end
	local function said(look, part)
		local n = #HOST.page
		choose(look, part) HOST.wait(3)
		local note, back
		for i = n + 1, #HOST.page do
			local m = HOST.page[i]
			note = m.action == "note" and m.text or note
			back = m.action == "look" and m.look or back
		end
		return note, back
	end
	HOST.look = Pieces.first("m")
	shows()
	local note, back = said({ top = tight, belt = belt }, "belt")
	assert(note == nil and back == nil and wears(belt), "the belt isn't worn")
	note, back = said({ top = loose, belt = belt }, "top")
	assert(note == "top" and back and back.belt == nil and back.top == loose and not wears(belt), "still worn, or not said")
	HOST.look = table.clone(back) -- as the page has it now
	local function told()
		for i = #HOST.sent, 1, -1 do
			if HOST.sent[i].name == "xel_character:bag" then return HOST.sent[i].args[1], HOST.sent[i].args[2], i end
		end
	end
	assert(told() == nil, "a bag nobody wears")
	note = said({ bag = bag }, "bag")
	local which, yaw, first = told()
	assert(note == nil and wears(bag) and which == bag and yaw == 150, `{which} {yaw}`)
	assert(does and does:find("@male_a@", 1, true), "their back moves away from the bag")
	HOST.wait(2)
	assert(select(3, told()) == first, "told again and again")
	-- The camera goes round them, and the bag stays where it is.
	local function from() return math.deg(math.atan2(-view.x, view.y)) % 360 end
	local facing, before = people[1].heading, from()
	HOST.route("turn", { by = 30 }) HOST.route("turn", { by = 30 }) HOST.wait(1)
	assert(people[1].heading == facing and select(3, told()) == first, "they turned, or the bag was put down again")
	assert(math.abs((before - from()) % 360 - 60) < 0.5, `the camera: {before} to {from()}`)
	HOST.route("focus", { on = "face" }) HOST.wait(1)
	assert(math.abs(from() - before) < 0.5 and people[1].heading ~= facing, `not back in front of them: the camera {before} and {from()}, facing {facing} and {people[1].heading}`)
	HOST.route("focus", { on = "body", part = "vest" }) HOST.wait(3)
	assert(told() == false and not wears(bag) and does == nil, "still there while a vest is chosen")
	HOST.route("focus", { on = "body", part = "bag" }) HOST.wait(3)
	assert(told() == bag and does, "not back")
	HOST.route("focus", { on = "body", light = true }) HOST.wait(3)
	assert(told() == false, "still there in light clothes")
	HOST.route("focus", { on = "body", part = "bag" }) HOST.wait(3)
	assert(told() == bag, "not back with their clothes")
	-- A wall beside them: going round, the camera stays on this side of it, and is as far away as before past it.
	local function away() return math.sqrt(view.x ^ 2 + view.y ^ 2) end
	local far, stands, side = away(), player(me().id).pos, math.rad(from() - 90)
	local wx, wy = -math.sin(side), math.cos(side)
	world = world or {}
	world.raycast = function(a, b)
		local p, q = (a.x - stands.x) * wx + (a.y - stands.y) * wy, (b.x - stands.x) * wx + (b.y - stands.y) * wy
		local k = p < 1.5 and q > 1.5 and (1.5 - p) / (q - p)
		return k and { x = a.x + (b.x - a.x) * k, y = a.y + (b.y - a.y) * k, z = a.z } or nil
	end
	HOST.route("turn", { by = 90 }) HOST.wait(1)
	assert(away() < 1.5 and away() >= 0.8, `{away()} m: in the wall`)
	HOST.route("turn", { by = 90 }) HOST.wait(1)
	assert(math.abs(away() - far) < 0.01, `{away()} m instead of {far}`)
	world.raycast = nil
	HOST.route("turn", { by = 180 }) HOST.wait(1)
	before, facing = from(), people[1].heading
	HOST.look.bag = nil
	said({}, "bag")
	assert(told() == false, "still there without its straps")
	assert(does == nil, "as stiff without a bag")
	HOST.route("turn", { by = 30 }) HOST.wait(1)
	assert(math.abs((people[1].heading - facing) % 360 - 30) < 0.5 and math.abs(from() - before) < 0.5, "without a bag they turn themselves")
	HOST.server("xel_character:close") HOST.wait(2)
end)

case("our own badge on a jacket: the server hears it while the badge is chosen, and the game's own isn't under it", function()
	never, slow, lacks = {}, {}, {}
	local badge, jacket = Kit.m.parts.badge[1], Pieces.hash(Looks.m.parts.jacket[1])
	local function told()
		for i = #HOST.sent, 1, -1 do
			if HOST.sent[i].name == "xel_character:bag" then return HOST.sent[i].args[1] end
		end
	end
	local function wears(hash) return people[1] ~= nil and table.concat(people[1].pieces, " "):find(hash, 1, true) ~= nil end
	local function shows(pins)
		HOST.server("xel_character:close") HOST.wait(2)
		HOST.look = Pieces.first("m")
		HOST.look.badge, HOST.look.jacket = badge, jacket
		HOST.server("xel_character:open", { sex = "m", look = table.clone(HOST.look), words = { away = "away", page = {} }, pins = pins })
		HOST.wait(4)
	end
	local seen, was = nil, camera.set
	camera.set = function(at, look) seen = math.deg(math.atan2(-(at.x - look.x), at.y - look.y)) end
	shows(true)
	assert(not wears(badge) and wears(jacket) and not told(), "the game's own under the jacket, or ours before it is chosen")
	HOST.route("focus", { on = "body", part = "badge" }) HOST.wait(1)
	local before = seen
	assert(told() == "jacket" and not wears(badge), tostring(told()))
	HOST.route("turn", { by = 50 }) HOST.wait(1)
	assert(math.abs(math.abs(seen - before) - 50) < 0.5, "they turned, and the badge didn't")
	HOST.route("focus", { on = "body", part = "vest" }) HOST.wait(1)
	assert(told() == false and math.abs(seen - before) < 0.5, "still there, or the camera is still beside them")
	-- From one tab to the next the zoom stays; to the face and back it doesn't.
	local function fov_at() local got; local keep = camera.set camera.set = function(_, _, fov) got = fov end HOST.route("focus", { on = "body", part = "badge" }) HOST.wait(1) camera.set = keep return got end
	local plain = fov_at()
	HOST.route("zoom", { by = -1 }) HOST.wait(1)
	assert(math.abs(fov_at() - plain) > 1, "the zoom is lost between two tabs")
	HOST.route("focus", { on = "face" }) HOST.wait(1)
	assert(math.abs(fov_at() - plain) < 0.01, "still zoomed after the face")
	HOST.route("focus", { on = "body", part = "vest" }) HOST.wait(1)
	-- Over a shirt it is the game's own, and nothing hangs.
	HOST.route("focus", { on = "body", part = "badge" }) HOST.wait(1)
	HOST.look.jacket = nil
	HOST.route("change", { part = "badge", look = table.clone(HOST.look) }) HOST.wait(4)
	assert(told() == false and wears(badge), "over a shirt")
	-- A platform that can't hang it.
	shows(false)
	HOST.route("focus", { on = "body", part = "badge" }) HOST.wait(1)
	assert(wears(badge) and not told(), "no badge at all")
	camera.set = was
	HOST.server("xel_character:close") HOST.wait(2)
end)

case("the shop has a button to pay; for a uniform the same clothes are kept too, there is nothing to pay", function()
	local function button(work)
		local n = #HOST.page
		HOST.server("xel_character:open", { sex = "m", look = table.clone(HOST.look), words = { away = "away", pay = "Pay {price}", page = {} }, ready = "ready", prices = { top = work and 0 or 35 }, work = work })
		HOST.wait(9)
		for i = n + 1, #HOST.page do
			if HOST.page[i].action == "open" then
				return HOST.page[i].pay, HOST.page[i].ready
			end
		end
		error("not open")
	end
	assert(button(false) == "Pay {price}")
	local pay, ready = button(true)
	assert(pay == nil and ready == "ready", tostring(pay))
end)

case("the camera has nothing between it and them: another side when a shelf is in front, nearer when shut in", function()
	local seen, was = nil, camera.set
	camera.set = function(at, look, fov) seen = { at = at, fov = fov } end
	local at = player(me().id).pos
	-- Walls: {dx, dy, metres}, whatever is further that way is behind one.
	local walls = {}
	world = world or {}
	world.raycast = function(from, to)
		local first
		-- Somebody stands where they do: those who stood in the last time.
		if math.abs(from.x - at.x) + math.abs(from.y - at.y) < 0.2 then return { x = from.x, y = from.y, z = from.z, entity = "1" } end
		for _, w in walls do
			local a, b = (from.x - at.x) * w[1] + (from.y - at.y) * w[2], (to.x - at.x) * w[1] + (to.y - at.y) * w[2]
			if a < w[3] and b > w[3] then first = math.min(first or 1, (w[3] - a) / (b - a)) end
		end
		return first and { x = from.x + (to.x - from.x) * first, y = from.y + (to.y - from.y) * first, z = from.z } or nil
	end
	local function look(list)
		walls = list
		HOST.server("xel_character:open", { sex = "m", look = table.clone(HOST.look), words = { away = "away", page = {} } })
		HOST.wait(1)
		local dx, dy, fov = seen.at.x - at.x, seen.at.y - at.y, seen.fov
		HOST.server("xel_character:close") HOST.wait(2)
		return dx, dy, fov
	end
	local x0, y0, fov0 = look({})
	local far = math.sqrt(x0 * x0 + y0 * y0)
	-- A shelf half a metre in front: the camera isn't on its other side, and as far away as before.
	local ux, uy = x0 / far, y0 / far
	local x, y, fov = look({ { ux, uy, 0.5 } })
	assert(x * ux + y * uy < 0.5, "behind the shelf") assert(math.abs(math.sqrt(x * x + y * y) - far) < 0.1 and fov == fov0, "nearer for nothing")
	-- A cabin of a metre and a half each way: inside it, and wider.
	x, y, fov = look({ { 1, 0, 1.5 }, { -1, 0, 1.5 }, { 0, 1, 1.5 }, { 0, -1, 1.5 } })
	assert(math.abs(x) < 1.5 and math.abs(y) < 1.5, `{x} {y}: in the wall`) assert(fov >= fov0, "not wider")
	world.raycast, camera.set = nil, was
end)

HOST.print(`\n{passed} passed, {failed} failed`)
