-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The bulletproof vest: a thing in the pockets, and all there is of armour. What it still stops is written in it ({id, armour}),
-- so taking it off and on again, a uniform or a new day don't mend it. The metadata `worn` of a character says which one is on.

Vest = {}
Vest.item = "bulletproof_vest"
Vest.part = "armour" -- in `worn`, and what the item says it is worn as

local c = type(Config.vest) == "table" and Config.vest or {}
Vest.enabled = Config.vest ~= false
Vest.points = math.clamp(math.floor(tonumber(c.points) or 50), 1, 1000)

-- Which piece is seen on them.
function Vest.piece(sex: string, law: boolean): string?
	local by = type(c[sex]) == "table" and c[sex] or {}
	return law and by.law or by.plain
end

-- The look with it over their clothes. A jacket isn't worn with one, and comes back after.
function Vest.over(sex: string, look, law: boolean)
	local piece = Vest.piece(sex, law)
	if not piece then
		return look
	end
	local out = table.clone(look)
	out.vest = piece
	return look.uniform1 and out or Pieces.checked(sex, out, nil, "vest")
end

-- What a vest still stops. One that was never worn is new.
function Vest.left(item): number
	local n = type(item.metadata) == "table" and tonumber(item.metadata.armour) or nil
	return n and math.clamp(n, 0, Vest.points) or Vest.points
end

-- The vest of that number in an inventory (player:getInventory).
function Vest.find(inventory, id: string)
	for _, item in inventory.items do
		if item.name == Vest.item and type(item.metadata) == "table" and item.metadata.id == id then
			return item
		end
	end
	return nil
end
