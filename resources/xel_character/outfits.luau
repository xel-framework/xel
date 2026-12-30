-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Clothes folded into one thing: {name, label?, sex, look = {part = piece}}. Only clothes: accessories are things of their own (wardrobe.luau).

Outfits = {}
Outfits.item = "outfit"
Outfits.enabled = Config.outfits ~= false
Outfits.parts = { "top", "jacket", "dress", "legs", "socks", "shoes", "vest", "belt" }

-- What they wear now, as the thing it would be.
function Outfits.folded(sex: string, look, name: string, label: string?)
	local out = {}
	for _, part in Outfits.parts do
		out[part] = look[part]
	end
	return { name = Outfits.item, count = 1, metadata = { name = name, label = label, sex = sex, look = out } }
end

local function with(sex: string, look, clothes)
	local out = table.clone(look)
	for _, part in Outfits.parts do
		out[part] = clothes[part]
	end
	return Pieces.checked(sex, out)
end

-- The look in the simple clothes everybody starts with: nobody is ever without any. Nil when that is what they wear.
function Outfits.plain(sex: string, look)
	local out = with(sex, look, Pieces.first(sex))
	for _, part in Outfits.parts do
		if out[part] ~= look[part] then
			return out
		end
	end
	return nil
end

-- The look in the clothes of that thing. Nil for one that is empty, or made for another body.
function Outfits.worn(sex: string, look, metadata)
	if type(metadata) ~= "table" or metadata.sex ~= sex or type(metadata.look) ~= "table" then
		return nil
	end
	return with(sex, look, metadata.look)
end
