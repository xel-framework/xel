-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Accessories as things in the pockets. The look kept with the character says what they wear; a thing says which piece it is
-- ({piece, style}), and is worn when that piece is in the look. So a hat that leaves the pockets leaves the head.

Wardrobe = {}

-- What is a thing of its own, and its weight in grams. These go with anything else one wears: no rule of Pieces.checked is about them.
local WEIGHTS = { hat = 120, glasses = 40, mask = 100, neck = 50, piercing = 5, watch = 90, bracelet = 40, ring = 10, gloves = 90 }
Wardrobe.parts = { "hat", "glasses", "mask", "neck", "piercing", "watch", "bracelet", "ring", "gloves" }
Wardrobe.enabled = Config.accessories ~= false

function Wardrobe.weight(part: string): number
	return WEIGHTS[part]
end
function Wardrobe.name(part: string): string
	return "wear_" .. part
end

-- Which one it is among the pictures of its part, and which of its colours: "81", "81-2". Nil for one of the street people's.
function Wardrobe.style(sex: string, part: string, piece: string): string?
	for i, option in Looks[sex].parts[part] or {} do
		local colour = 0
		for hash in (type(option) == "table" and option[1] or option):gmatch("%x+") do
			colour += 1
			if hash == piece then
				return colour > 1 and `{i}-{colour}` or tostring(i)
			end
		end
	end
	return nil
end

-- Which of these parts a piece is of, for this body; nil for anything else.
local parts_of = {}
function Wardrobe.part(sex: string, piece: any): string?
	local all = parts_of[sex]
	if not all then
		all = {}
		parts_of[sex] = all
		for _, part in Wardrobe.parts do
			for _, option in Looks[sex].parts[part] or {} do
				for hash in (type(option) == "table" and option[1] or option):gmatch("%x+") do
					all[hash] = all[hash] or part
				end
			end
		end
	end
	return type(piece) == "string" and all[piece] or nil
end

function Wardrobe.thing(sex: string, part: string, piece: string)
	return { name = Wardrobe.name(part), count = 1, metadata = { piece = piece, style = Wardrobe.style(sex, part, piece) } }
end

-- What there is in an inventory (player:getInventory): part -> piece -> true.
function Wardrobe.owned(inventory): { [string]: { [string]: boolean } }
	local out, part_of = {}, {}
	for _, part in Wardrobe.parts do
		out[part], part_of[Wardrobe.name(part)] = {}, part
	end
	for _, item in inventory.items do
		local part, piece = part_of[item.name], type(item.metadata) == "table" and item.metadata.piece
		if part and type(piece) == "string" then
			out[part][piece] = true
		end
	end
	return out
end

-- The things they lack for what they wear, of the parts `of` says.
function Wardrobe.missing(sex: string, look, owned, of: (string) -> boolean)
	local out = {}
	for _, part in Wardrobe.parts do
		if look[part] and of(part) and not owned[part][look[part]] then
			table.insert(out, Wardrobe.thing(sex, part, look[part]))
		end
	end
	return out
end

-- The look without what they no longer have, or nil: they have it all.
function Wardrobe.left(look, owned)
	local out = nil
	for _, part in Wardrobe.parts do
		if look[part] and not owned[part][look[part]] then
			out = out or table.clone(look)
			out[part] = nil
		end
	end
	return out
end

-- The look with this piece put on, or taken off when it is on. Nil when it can't be: another body's, one that is dropped, or
-- something else would have to come off. `look`: as Pieces.checked gives it.
function Wardrobe.turned(sex: string, look, part: string, piece: string, drop)
	local asked = table.clone(look)
	asked[part] = look[part] ~= piece and piece or nil
	local out = Pieces.checked(sex, asked, drop, part)
	for _, one in { asked, out } do
		for key in one do
			if asked[key] ~= out[key] then
				return nil
			end
		end
	end
	return out
end
