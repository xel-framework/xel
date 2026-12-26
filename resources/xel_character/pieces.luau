-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- What a look is, for both sides. A look is kept as {part = hash}: face is the head, the other parts
-- are those of looks.luau. Nothing in it is trusted before Pieces.checked has read it.

Pieces = {}

-- Teeth, vests, belts, badges and bags (gear.luau) are parts like the others.
for sex, one in { m = Gear.m, f = Gear.f } do
	for part, list in one.parts do
		Looks[sex].parts[part] = list
	end
	for hash, state in one.states do
		Looks[sex].states[hash] = state
	end
end
-- Ours come first (kit.luau). Of a choice that is in both, the colours it lacks join it.
for sex, one in { m = Kit.m, f = Kit.f } do
	for part, list in one.parts do
		local out, at = table.clone(list), {}
		for i, option in list do
			for hash in option:gmatch("%x+") do
				at[hash] = i
			end
		end
		for _, option in Looks[sex].parts[part] or {} do
			local rest, with = {}, nil
			for hash in option:gmatch("%x+") do
				if at[hash] then
					with = with or at[hash]
				else
					table.insert(rest, hash)
				end
			end
			if #rest > 0 then
				local text = table.concat(rest, " ")
				if with then
					out[with] ..= " " .. text
				else
					table.insert(out, text)
				end
			end
		end
		Looks[sex].parts[part] = out
	end
end
-- The tattoos of tattoos.luau, for both bodies: after the ones each has in looks.luau.
for sex, one in Looks do
	for part, list in Tattoos.parts do
		one.parts[part] = table.move(list, 1, #list, #(one.parts[part] or {}) + 1, one.parts[part] or {})
	end
	for hash, degrees in Tattoos.sides do
		one.sides[hash] = degrees
	end
end
local function set_of(text: string): { [string]: boolean }
	local out = {}
	for hash in text:gmatch("%x+") do
		out[hash] = true
	end
	return out
end

-- The tabs of the screen, and what each has. `none`: it can be left out. `random = false`: "Random" leaves it as it is.
Pieces.tabs = {
	{ id = "face", icon = "face", focus = "face", parts = { "face" } },
	{ id = "skin", icon = "skin", focus = "face", parts = { "skin" } },
	{ id = "hair", icon = "hair", focus = "face", bare = true, parts = { "hair", "haircolor", "brows", "browscolor" } },
	{ id = "beard", icon = "beard", focus = "face", bare = true, parts = { "beard", "beardcolor" } },
	{ id = "makeup", icon = "makeup", focus = "face", bare = true, parts = { "lips", "liner", "shadow", "blush" }, only = "f" },
	{ id = "body", icon = "body", focus = "body", light = true, parts = { "weight", "muscle", "shoulders", "chest", "lift", "belly", "arms", "forearms", "hips", "butt", "thighs", "calves" } },
	{ id = "tattoos", icon = "tattoo", focus = "body", light = true, short = true, parts = { "tattooface", "tattooneck", "tattooleft", "tattooright", "tattoohandl", "tattoohandr", "tattoochest", "tattooback", "tattoolegl", "tattoolegr" } },
	{ id = "outfit", icon = "outfit", focus = "body", parts = { "top", "jacket", "dress", "legs", "socks", "shoes", "gloves" } },
	{ id = "gear", icon = "gear", focus = "body", short = true, random = false, parts = { "vest", "belt", "badge", "bag" } },
	{ id = "mouth", icon = "mouth", focus = "face", bare = true, short = true, random = false, parts = { "teeth", "grillz" } },
	{ id = "extras", icon = "extras", focus = "face", short = true, parts = { "hat", "glasses", "mask", "neck", "piercing", "watch", "bracelet", "ring", "nails", "toenails" } },
}
-- Where a part is on somebody: how far they turn for it to be seen, in degrees.
Pieces.side = { bag = 150, tattooface = 0, tattooback = 180, tattooleft = -65, tattoohandl = -65, tattooright = 65, tattoohandr = 65, tattoolegl = -20, tattoolegr = 20 }
function Pieces.sideOf(sex: string, part: string, hash: string?): number?
	return Pieces.side[part] and (Looks[sex].sides[hash or ""] or Pieces.side[part])
end
-- Worn instead of their clothes while the body and tattoos are chosen, so that these can be seen.
local LIGHT = {
	m = { legs = "8303b5e0", shoes = "a7fbf1d5" },
	f = { top = "056aadfa", legs = "3aa10747", shoes = "56e9bac8" },
}
-- Jackets that take the place of a one-piece: worn together, nothing is left of it. One or the other.
local ALONE = set_of("2a91a8d5 1d4a0e4a 2b98aae7 72a6b902 47656280 8e427039 1d030db8 7a57edec 123e172c 1a84ab75 b8865000 2fa16b45")
-- What the police wear, for the setting `police`.
Pieces.police = set_of(Gear.police)
-- What is bought in a clothes shop.
Pieces.garments = { "top", "jacket", "dress", "legs", "socks", "shoes", "gloves", "hat", "glasses", "mask", "neck", "piercing", "watch", "bracelet", "ring", "vest", "belt", "badge", "bag", "teeth", "grillz" }
-- Whether a shop can sell it: anything but the head and its skin, which are who they are.
function Pieces.part(part: string): boolean
	return part ~= "face" and part ~= "skin" and (Looks.m.parts[part] ~= nil or Looks.f.parts[part] ~= nil)
end
-- What a uniform takes the place of. Glasses, masks, jewellery and teeth stay theirs.
Pieces.work = { "top", "jacket", "dress", "legs", "socks", "shoes", "gloves", "hat", "vest", "belt", "badge", "bag" }
-- The same person in the clothes of `other`, for Pieces.checked.
function Pieces.dress(look, other)
	local out = table.clone(look)
	for _, part in Pieces.work do
		out[part] = other[part]
	end
	return out
end
-- The same person at work: these pieces instead of their clothes.
function Pieces.uniform(look, pieces: { string })
	local out = table.clone(look)
	for _, part in Pieces.work do
		out[part] = nil
	end
	for i, piece in pieces do
		out["uniform" .. i] = piece
	end
	return out
end
-- Seen on the hands, not on the head.
Pieces.low = { watch = true, bracelet = true, ring = true, nails = true, toenails = true }
Pieces.kind = { skin = "tones", haircolor = "tones", browscolor = "tones", beardcolor = "tones", weight = "steps", muscle = "steps" }
-- A part of the body made bigger or smaller by itself. Without one it is as weight and muscle make it.
local SHAPES = { "shoulders", "chest", "lift", "belly", "arms", "forearms", "hips", "butt", "thighs", "calves" }
for _, part in SHAPES do
	Pieces.kind[part] = "steps"
end
local OPTIONAL = { teeth = true, grillz = true, vest = true, belt = true, badge = true, bag = true, jacket = true, dress = true, socks = true, gloves = true, hat = true, glasses = true, mask = true, neck = true, piercing = true, watch = true, bracelet = true, ring = true, nails = true, toenails = true, hair = true, beard = true, lips = true, liner = true, shadow = true, blush = true }
for _, part in SHAPES do
	OPTIONAL[part] = true
end
local NEEDED = { "haircolor", "brows", "browscolor", "top", "legs", "shoes" }

function Pieces.optional(part: string): boolean
	return OPTIONAL[part] == true or part:sub(1, 6) == "tattoo"
end

-- A choice is a hash, {hash, colour to show}, or a style: the hashes of its colours in one text.
local function hash_of(option): string
	return type(option) == "table" and option[1] or option:sub(1, 8)
end
Pieces.hash = hash_of

-- sex -> part -> hash -> true, and sex -> head -> its line.
local known, heads = {}, {}
for sex, one in Looks do
	known[sex], heads[sex] = {}, {}
	for _, f in one.faces do
		heads[sex][f[1]] = f
	end
	for part, list in one.parts do
		known[sex][part] = {}
		for _, option in list do
			for hash in (type(option) == "table" and option[1] or option):gmatch("%x+") do
				known[sex][part][hash] = true
			end
		end
	end
end

-- A belt lies on a top that is tucked in, and sinks into any other. sex -> top -> how it is worn then.
local tucks = {}
for sex, one in { m = Kit.m, f = Kit.f } do
	tucks[sex] = {}
	for state, tops in one.tucked do
		for _, option in Looks[sex].parts.top do
			if tops:find(hash_of(option), 1, true) then
				for hash in option:gmatch("%x+") do
					tucks[sex][hash] = not one.loose:find(hash, 1, true) and state or nil
				end
			end
		end
	end
end
-- Whether their top goes under a belt.
function Pieces.tucked(sex: string, look): boolean
	return look.dress == nil and tucks[sex][look.top or ""] ~= nil
end
local function among(list: string, hash: string?): boolean
	return hash ~= nil and list:find(hash, 1, true) ~= nil
end
-- Whether their belt goes with what they wear: what hangs on the hips comes through a jacket and a long vest.
function Pieces.belted(sex: string, look): boolean
	return Pieces.tucked(sex, look) and not (among(Kit[sex].hips, look.belt) and (look.jacket ~= nil or among(Kit[sex].long, look.vest)))
end
-- Whether this bag is only its straps: the bag itself hangs on their back, see server.luau.
function Pieces.straps(sex: string, hash: string?): boolean
	return among(Kit[sex].straps, hash)
end
-- The straps in seven sizes, by what is under them: over a shirt, and over a jacket or a vest.
local CLOSE, WIDE = "9e0d4d5c", "79928467"

-- What they wear over the place of the game's own badge, "vest", "jacket" or "top" (a thick one): it is under there, or half of
-- it. Nil: it is in sight, or they have none.
local thick = { m = {}, f = {} }
for sex, one in thick do
	for _, option in Looks[sex].parts.top do
		if among(Kit[sex].thick, hash_of(option)) then
			for hash in option:gmatch("%x+") do
				one[hash] = true
			end
		end
	end
end
function Pieces.pinned(sex: string, look): string?
	return look.badge and (look.vest and "vest" or look.jacket and "jacket" or not look.dress and thick[sex][look.top or ""] and "top") or nil
end

-- Where our badge is on them: the vest, for one with a place of its own in Kit.pin.vests, in any of its colours; else as pinned.
local spots = { m = {}, f = {} }
for sex, one in spots do
	for _, option in Looks[sex].parts.vest do
		local at
		for hash in option:gmatch("%x+") do
			at = at or Kit[sex].pin.vests[hash]
		end
		for hash in option:gmatch("%x+") do
			one[hash] = at
		end
	end
end
Pieces.spots = spots
function Pieces.spot(sex: string, look): string?
	local on = Pieces.pinned(sex, look)
	return on == "vest" and spots[sex][look.vest] and look.vest or on
end

-- How much further out it is on them than on somebody of middling build, in metres. Weight and muscle push the clothes out; a
-- chest of its own takes the place of most of that. A jacket hangs looser than a vest.
local LOOSE = { vest = 1, jacket = 0.5, top = 0.8 }
function Pieces.push(sex: string, look): number
	local by, on = Kit[sex].push, Pieces.pinned(sex, look)
	local body = (by.weight[look.weight or ""] or 0) + (by.muscle[look.muscle or ""] or 0)
	if by.chest[look.chest or ""] then
		body = by.chest[look.chest] + body / 4
	end
	return body * (LOOSE[on or ""] or 0)
end

-- From the body's own point to that bone, in metres: up and ahead, and to the left while they stand calm: a woman leans.
local CHEST = { m = { 0.33, 0, 0 }, f = { 0.26, 0, 0.1 } }
-- Where the bag is, or our badge, and its turn, on somebody at `at` who faces `yaw`, and stands `calm`. The bone's own axes: up,
-- ahead, and to their left.
function Pieces.behind(bag, sex: string, at, yaw: number, calm: boolean?)
	local chest, o, r, c = CHEST[sex], bag.offset or {}, bag.rotation or {}, calm and bag.calm or {}
	local a = math.rad(yaw)
	local function world(up, ahead, left)
		return -math.sin(a) * ahead - math.cos(a) * left, math.cos(a) * ahead - math.sin(a) * left, up
	end
	local rx, ry, rz = math.rad(r.x or 0), math.rad(r.y or 0), math.rad(r.z or 0)
	-- One of the bag's own axes: turned about y, x and z, as the bone holds it, then as it is in the world.
	local function axis(x, y, z)
		x, z = x * math.cos(ry) + z * math.sin(ry), z * math.cos(ry) - x * math.sin(ry)
		y, z = y * math.cos(rx) - z * math.sin(rx), y * math.sin(rx) + z * math.cos(rx)
		return world(x * math.cos(rz) - y * math.sin(rz), x * math.sin(rz) + y * math.cos(rz), z)
	end
	local _, _, xz = axis(1, 0, 0)
	local yx, yy, yz = axis(0, 1, 0)
	local _, _, zz = axis(0, 0, 1)
	local x, y, z = world(chest[1] + (o.x or 0) + (c.x or 0), chest[2] + (o.y or 0) + (c.y or 0), (calm and chest[3] or 0) + (o.z or 0) + (c.z or 0))
	return {
		x = at.x + x, y = at.y + y, z = at.z + z,
		rx = math.deg(math.asin(math.clamp(yz, -1, 1))), ry = math.deg(math.atan2(-xz, zz)), rz = math.deg(math.atan2(-yx, yy)),
	}
end

-- What only one of the game's street people has (street_m.luau, street_f.luau): offered when `Pieces.street` is on,
-- which the server says. Worn already, a piece is known either way. Its text is searched as it is: reading them all
-- into tables would take a slow computer too long.
Pieces.street = false
local people = {} -- Street[sex] or Gear[sex].street -> the models of who has them, in their order

-- Where a part of theirs is written down: a table with the texts of the parts, and its own `donors`.
local function street_of(sex: string, part: string)
	local gear = Gear[sex].street
	return gear[part] and gear or type(Street) == "table" and Street[sex] or nil
end

-- How many styles of a part only they have: each is a line.
function Pieces.rare(sex: string, part: string): number
	local from = part ~= "donors" and street_of(sex, part)
	local _, lines = (from and type(from[part]) == "string" and from[part] or ""):gsub("[^\n]+", "")
	return lines
end

-- Where a piece is in the text of its part. A state is written the same way, after a ":".
local function find_street(sex: string, part: string, hash: any): (number?, string)
	local from = street_of(sex, part)
	local text = from and from[part]
	if part == "donors" or type(text) ~= "string" or type(hash) ~= "string" or not hash:match("^%x%x%x%x%x%x%x%x$") then
		return nil, ""
	end
	local at = text:find(hash, 1, true)
	while at and text:sub(at - 1, at - 1) == ":" do
		at = text:find(hash, at + 8, true)
	end
	return at, text
end

-- The model of who has this piece; nil for one everybody has.
function Pieces.donor(sex: string, part: string, hash: string): string?
	if Kit[sex].near[hash] then
		return Kit[sex].near[hash]
	end
	local at, text = nil, ""
	if known[sex][part] and not known[sex][part][hash] then
		at, text = find_street(sex, part, hash)
	end
	if not at then
		return nil
	end
	local from = street_of(sex, part)
	if not people[from] then
		people[from] = from.donors:split("\n")
	end
	-- The last one named before it. A line starts with one, and is never this long.
	return people[from][tonumber(text:sub(math.max(1, at - 1000), at):match(".*@(%d+)"))]
end

-- Who has to be there for this look to be made.
function Pieces.donors(sex: string, look): { string }
	local out = {}
	for _, part in Pieces.garments do
		local donor = look[part] and not (look.dress and (part == "top" or part == "legs")) and Pieces.donor(sex, part, look[part])
		if donor and not table.find(out, donor) then
			table.insert(out, donor)
		end
	end
	return out
end

function Pieces.model(sex: string): string
	return Looks[sex].model
end

local function middle(list)
	return list and hash_of(list[math.ceil(#list / 2)])
end

-- Someone to begin with, dressed.
function Pieces.first(sex: string)
	local one = Looks[sex]
	local look = { face = one.faces[1][1], skin = one.faces[1][7], hair = hash_of(one.parts.hair[1]) }
	for _, part in NEEDED do
		look[part] = one.parts[part] and hash_of(one.parts[part][1])
	end
	if one.parts.beardcolor then
		look.beardcolor = hash_of(one.parts.beardcolor[1])
	end
	for _, part in { "weight", "muscle" } do
		look[part] = middle(one.parts[part])
	end
	return look
end

-- The look with only what there is, and nothing that has to be there missing: whatever comes
-- in, a whole and dressed person comes out. `last`: the part they have just chosen, which stays when
-- two can't be worn together.
function Pieces.checked(sex: string, look, drop, last: string?)
	local out = Pieces.first(sex)
	if type(look) ~= "table" then
		return out
	end
	local ok = function(hash)
		return type(hash) == "string" and not (drop and drop[hash])
	end
	if ok(look.face) and heads[sex][look.face] then
		out.face = look.face
		out.skin = heads[sex][look.face][7]
	end
	for part, list in known[sex] do
		if ok(look[part]) and (list[look[part]] or Pieces.street and find_street(sex, part, look[part])) then
			out[part] = look[part]
		elseif Pieces.optional(part) then
			out[part] = nil
		end
	end
	if out.dress and ALONE[out.jacket or ""] then
		out[last == "dress" and "jacket" or "dress"] = nil
	end
	-- One or the other: most jackets hide the vest, and through the rest it comes out.
	if out.vest and out.jacket then
		out[last == "vest" and "jacket" or "vest"] = nil
	end
	if out.belt and not Pieces.belted(sex, out) then
		out.belt = nil
	end
	return out
end

-- The same person without the pieces of these people, or of any with nil. Still dressed.
function Pieces.without(sex: string, look, gone: { [string]: boolean }?)
	local out, first = table.clone(look), nil
	for _, part in Pieces.garments do
		local donor = look[part] and Pieces.donor(sex, part, look[part])
		if donor and (not gone or gone[donor]) then
			first = first or Pieces.first(sex)
			out[part] = first[part]
		end
	end
	return out
end

-- The same person without these pieces, which a game says it doesn't have: one of them and nobody is made at all. Nil when
-- they can't do without, or have none of them.
function Pieces.spared(look, lacking: { string }?)
	local out, any = table.clone(look), false
	for _, piece in lacking or {} do
		for part, hash in look do
			if hash == piece:sub(1, 8) and Pieces.optional(part) then
				out[part], any = nil, true
			end
		end
	end
	return any and out or nil
end

-- The same person in light clothes. Underwear is added by Pieces.list, as always.
function Pieces.light(sex: string, look)
	local out = table.clone(look)
	for _, part in { "top", "jacket", "dress", "legs", "socks", "shoes", "gloves", "vest", "belt", "badge", "bag" } do
		out[part] = LIGHT[sex][part]
	end
	return out
end

-- The same person with nothing over their hair and face, while these are chosen.
function Pieces.bare(look)
	local out = table.clone(look)
	out.hat, out.mask, out.glasses = nil, nil, nil
	return out
end

-- The game's own "no beard". Other players' games start from its first man, who has one, and put these pieces on him: with
-- none of that kind he keeps his, and his head with it.
local SHAVEN = "88a9469c"

-- Every piece the game has to make them from.
function Pieces.list(sex: string, look): { string }
	local one, f = Looks[sex], heads[sex][look.face]
	local out, have = {}, {}
	local add = function(hash, part: string?)
		if hash and not have[hash] then
			have[hash] = true
			-- Some pieces are worn one way or another, tucked in or out, and have no plain state.
			local state = one.states[hash]
			if part == "top" and look.belt then
				state = tucks[sex][hash] or state
			elseif part == "bag" and Pieces.straps(sex, hash) then
				state = (look.jacket or look.vest or not look.dress and among(Kit[sex].bulky, look.top)) and WIDE or CLOSE
			end
			if not state and part and known[sex][part] and not known[sex][part][hash] then
				local at, text = find_street(sex, part, hash)
				state = at and text:match("^:(%x+)", at + 8)
			end
			table.insert(out, state and `{hash}:{state}` or hash)
		end
	end
	for i = 1, 6 do
		add(f[i])
	end
	for _, hash in one.under do
		add(hash)
	end
	for _, hash in one.lashes do
		add(hash)
	end
	for part, hash in look do
		-- A dress takes the place of a top and trousers, which are kept for when it comes off.
		local under = look.dress and (part == "top" or part == "legs")
		if part ~= "face" and not under and not (part == "beardcolor" and not look.beard) then
			add(hash, part)
		end
	end
	if sex == "m" and not look.beard then
		add(SHAVEN)
	end
	return out
end

-- The choices of these parts, for the page. A message to a page has a limit (32 KiB), so they go in
-- several: {part = text}, one choice after the other with "|" between; a part may go on in the next one. A choice is
-- its hashes, then ";colour" or ";;tag"; nothing for one nobody may choose, so that the others keep their picture. A top
-- that goes under a belt ends in ";;;tuck", and then the colours of it that don't.
local function tuck_mark(sex: string, option: string): string
	local tucked, loose = false, ""
	for hash in option:gmatch("%x+") do
		if tucks[sex][hash] then
			tucked = true
		else
			loose ..= " " .. hash
		end
	end
	return tucked and ";;;tuck" .. loose or ""
end
local FULL = 24000
function Pieces.stock(sex: string, parts: { string }, drop): { { [string]: string } }
	local out, now, size = {}, {}, 0
	for _, part in parts do
		local list = part == "face" and Looks[sex].faces or Looks[sex].parts[part]
		local texts = {}
		for _, option in list or {} do
			local hash = hash_of(option)
			if drop and drop[hash] then
				table.insert(texts, "")
			elseif type(option) ~= "table" then
				table.insert(texts, part == "top" and option .. tuck_mark(sex, option) or option)
			elseif part == "face" then
				table.insert(texts, `{hash};;{option[8]}`)
			else
				table.insert(texts, `{hash};{option[2]}`)
			end
		end
		-- The street people's come after them, without who has them.
		local street = Pieces.street and part ~= "donors" and (street_of(sex, part) or {})[part] or ""
		for line in street:gmatch("[^\n]+") do
			local text = line:gsub("@%d+ ", ""):gsub(":%x+", "")
			local first = text:sub(1, 8)
			table.insert(texts, (drop and drop[first] or known[sex][part][first]) and "" or text)
		end
		local from, long = 1, 24
		for i, text in texts do
			if size + long + #text > FULL and size + long > 24 then
				if i > from then
					now[part] = table.concat(texts, "|", from, i - 1)
				end
				table.insert(out, now)
				now, size, from, long = {}, 0, i, 24
			end
			long += #text + 1
		end
		if #texts >= from then
			now[part] = table.concat(texts, "|", from)
			size += long
		end
	end
	if size > 0 then
		table.insert(out, now)
	end
	return out
end
