-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- What a look is, for both sides. A look is kept as {part = hash}: face is the head, the other parts
-- are those of looks.luau. Nothing in it is trusted before Pieces.checked has read it.

Pieces = {}

-- The tabs of the screen, and what each has. `none`: it can be left out.
Pieces.tabs = {
	{ id = "face", icon = "face", focus = "face", parts = { "face" } },
	{ id = "skin", icon = "skin", focus = "face", parts = { "skin" } },
	{ id = "hair", icon = "hair", focus = "face", parts = { "hair", "haircolor", "brows", "browscolor" } },
	{ id = "beard", icon = "beard", focus = "face", parts = { "beard", "beardcolor" } },
	{ id = "makeup", icon = "makeup", focus = "face", parts = { "lips", "liner", "shadow", "blush" }, only = "f" },
	{ id = "body", icon = "body", focus = "body", light = true, parts = { "weight", "muscle", "shoulders", "chest", "lift", "belly", "arms", "forearms", "hips", "butt", "thighs", "calves" } },
	{ id = "tattoos", icon = "tattoo", focus = "body", light = true, short = true, parts = { "tattooneck", "tattooleft", "tattooright", "tattoohandl", "tattoohandr", "tattoochest", "tattooback", "tattoolegl", "tattoolegr" } },
	{ id = "outfit", icon = "outfit", focus = "body", parts = { "top", "jacket", "dress", "legs", "socks", "shoes", "gloves" } },
	{ id = "extras", icon = "extras", focus = "face", short = true, parts = { "hat", "glasses", "mask", "neck", "piercing", "watch", "bracelet", "ring", "nails", "toenails" } },
}
-- Where a part is on somebody: how far they turn for it to be seen, in degrees.
Pieces.side = { tattooback = 180, tattooleft = -65, tattoohandl = -65, tattooright = 65, tattoohandr = 65, tattoolegl = -20, tattoolegr = 20 }
function Pieces.sideOf(sex: string, part: string, hash: string?): number?
	return Pieces.side[part] and (Looks[sex].sides[hash or ""] or Pieces.side[part])
end
-- Worn instead of their clothes while the body and tattoos are chosen, so that these can be seen.
local LIGHT = {
	m = { legs = "8303b5e0", shoes = "a7fbf1d5" },
	f = { top = "056aadfa", legs = "3aa10747", shoes = "56e9bac8" },
}
-- Jackets that take the place of a one-piece: worn together, nothing is left of it. One or the other.
local ALONE = {}
for hash in ("2a91a8d5 1d4a0e4a 2b98aae7 72a6b902 47656280 8e427039 1d030db8 7a57edec"):gmatch("%x+") do
	ALONE[hash] = true
end
-- What is bought in a clothes shop.
Pieces.garments = { "top", "jacket", "dress", "legs", "socks", "shoes", "gloves", "hat", "glasses", "mask", "neck", "piercing", "watch", "bracelet", "ring" }
-- Seen on the hands, not on the head.
Pieces.low = { watch = true, bracelet = true, ring = true, nails = true, toenails = true }
Pieces.kind = { skin = "tones", haircolor = "tones", browscolor = "tones", beardcolor = "tones", weight = "steps", muscle = "steps" }
-- A part of the body made bigger or smaller by itself. Without one it is as weight and muscle make it.
local SHAPES = { "shoulders", "chest", "lift", "belly", "arms", "forearms", "hips", "butt", "thighs", "calves" }
for _, part in SHAPES do
	Pieces.kind[part] = "steps"
end
local OPTIONAL = { jacket = true, dress = true, socks = true, gloves = true, hat = true, glasses = true, mask = true, neck = true, piercing = true, watch = true, bracelet = true, ring = true, nails = true, toenails = true, hair = true, beard = true, lips = true, liner = true, shadow = true, blush = true }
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
		if ok(look[part]) and list[look[part]] then
			out[part] = look[part]
		elseif Pieces.optional(part) then
			out[part] = nil
		end
	end
	if out.dress and ALONE[out.jacket or ""] then
		out[last == "dress" and "jacket" or "dress"] = nil
	end
	return out
end

-- The same person in light clothes. Underwear is added by Pieces.list, as always.
function Pieces.light(sex: string, look)
	local out = table.clone(look)
	for _, part in { "top", "jacket", "dress", "legs", "socks", "shoes", "gloves" } do
		out[part] = LIGHT[sex][part]
	end
	return out
end

-- Every piece the game has to make them from.
function Pieces.list(sex: string, look): { string }
	local one, f = Looks[sex], heads[sex][look.face]
	local out, have = {}, {}
	local add = function(hash)
		if hash and not have[hash] then
			have[hash] = true
			-- Some pieces are worn one way or another, tucked in or out, and have no plain state.
			local state = one.states[hash]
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
			add(hash)
		end
	end
	return out
end

-- The choices of these parts, for the page. A message to a page has a limit (32 KiB), so they go in
-- several: {part = text}, one choice after the other with "|" between. A choice is its hashes, then
-- ";colour" or ";;tag"; nothing for one nobody may choose, so that the others keep their picture.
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
				table.insert(texts, option)
			elseif part == "face" then
				table.insert(texts, `{hash};;{option[8]}`)
			else
				table.insert(texts, `{hash};{option[2]}`)
			end
		end
		local text = table.concat(texts, "|")
		if size > 0 and size + #text > FULL then
			table.insert(out, now)
			now, size = {}, 0
		end
		if #texts > 0 then
			now[part] = text
			size += #text + 24
		end
	end
	if size > 0 then
		table.insert(out, now)
	end
	return out
end
