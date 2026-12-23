-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Who stands before the camera for each picture, and what they wear. tools/character-photos.mjs runs it after
-- config.luau, looks.luau, gear.luau, kit.luau and pieces.luau of xel_character, with `Extra` (what --with and --without said), and reads a line for each:
--   m|f  part  number  hash  model  view  floor  object  near  pieces       tabs between; "-" for a view or floor of the part's own
-- object: the bag that hangs from these straps, "model x y z rx ry rz", from the middle of somebody who faces north; else "-"
-- near: the models of those the game has their pieces from, or "-"
-- A choice goes by its hash here, so that this holds when looks.luau grows.

-- The same person on every picture of a part, so that only what is chosen changes. Heads have a face of their own:
-- bare, with short or tied hair, so that nothing covers a hat, glasses or make-up.
local PERSON = {
	m = { face = "57e3bfa9", hair = "2dcfac58", top = "4f95b54c", legs = "553b6450", shoes = "468a5600" },
	f = { face = "fe1f476b", hair = "04978c49", top = "af69a6c3", legs = "1c7c8573", shoes = "3009898d" },
}
local HEAD = { m = "4dc6355f", f = "4277bc62" }
-- With their arms bare and nothing at the wrist.
local ARMS = { m = { top = "7ff48646", legs = "08e4b12c" }, f = { top = "18cd978d", legs = "1c7c8573" } }
-- What goes with a part so that it is seen whole: an open jacket over a plain top, short trousers over shoes.
-- "light": what xel_character has them wear while the body is chosen.
local WITH = {
	m = { jacket = { top = "f86f9240" }, shoes = { legs = "66c4f754" }, neck = { top = "7ff48646" }, socks = { legs = "light" } },
	f = { jacket = { top = "011d5983" }, neck = { top = "18cd978d" }, nails = { top = "18cd978d" }, legs = { top = "056aadfa", shoes = "light" },
		dress = { shoes = "light" }, socks = { top = "light", legs = "light" }, belt = { top = "011d5983" }, bag = { hair = "979f39ea" } }, -- a bun: nothing over the bag
}
for _, part in { "watch", "bracelet", "ring", "gloves" } do
	for sex, wear in ARMS do
		WITH[sex][part] = { top = wear.top, legs = wear.legs, shoes = "light" }
	end
end
-- The same for one piece alone: high boots, which trousers would cover.
local WITH_ONE = { m = { f9ea65e1 = { legs = "516d93f7" } }, f = { a20db330 = { legs = "5cd4209b" } } }
-- Hats their hair comes through.
local NO_HAIR = { fe12bff8 = true, ["7c57b395"] = true }

-- Which hand or side a piece is worn on, when it isn't that of most of its part (views.mjs says which that is).
local VIEW = {
	m = {
		watch = { wristR = "e973e010 d277aeaf 2e3412dd c30adf25 6f3525d5 1312a1fa" },
		bracelet = { wristL = "2fc410f3 d0ef499a 24b8a213 0aad7ffb" },
		ring = { ringR = "7498f614 ef52d1f0 93f2e67d 386cad17 38b3064e" },
	},
	f = {
		watch = { wristR = "4aea826d 4fd9d667 ecac6fce b327f9e0 c30268da 6539db49 3ec38d8f a9b46385 c1f6c9ec", front = "52a4d4eb" },
		bracelet = { wristL = "141147a2 ac9949e0 8018ed43 4275e4af 156574ec", wristS = "c30268da a9b46385", front = "1ea8e9fd f5f5f2fa 52a4d4eb" },
		ring = { ringR = "4394d42d 9e11d7c6 1f03bcd0 e9b88422 a68ac3fb 0f224c4c 792f5b46 646b47cd" },
	},
}
-- What counts as the floor's shadow around these, when it isn't what does for their part (cut.mjs).
local FLOOR = { shoes = { a20db330 = "blue", ["5116dede"] = "dark,blue,deep", ["9ef317d8"] = "blue,gaps" }, legs = { ["1c8d27ee"] = "blue" } }

local PARTS = { "face", "hair", "brows", "beard", "blush", "lips", "liner", "shadow", "nails", "top", "jacket", "dress", "legs", "socks", "shoes",
	"gloves", "vest", "belt", "badge", "bag", "hat", "glasses", "mask", "neck", "piercing", "watch", "bracelet", "ring" }
local FACE = { face = true, hair = true, brows = true, beard = true, blush = true, lips = true, liner = true, shadow = true, nails = true }

for _, sex in { "m", "f" } do
	local one = Looks[sex]
	local skin = {}
	for _, f in one.faces do
		skin[f[1]] = f[7]
	end
	local start = Pieces.first(sex)
	for part, hash in PERSON[sex] do
		start[part] = hash
	end
	start.beard = nil
	local light = Pieces.light(sex, start)
	for _, part in PARTS do
		for i, option in (part == "face" and one.faces or one.parts[part] or {}) do
			local hash, look = Pieces.hash(option), table.clone(start)
			if FACE[part] then
				look.face = HEAD[sex]
			end
			for k, v in WITH[sex][part] or {} do
				look[k] = if v == "light" then light[k] else v
			end
			for k, v in part == "shoes" and WITH_ONE[sex][hash] or {} do
				look[k] = v
			end
			if part == "socks" then
				look.shoes = nil
			elseif NO_HAIR[hash] then
				look.hair = nil
			end
			look[part] = hash
			for k, v in Extra do
				look[k] = v or nil
			end
			look.skin = skin[look.face]
			local list = Pieces.list(sex, look)
			-- The clothes beside it are worn in their plain way: tucked in or open, they would cover it. A belt lies on a top
			-- that is tucked in.
			for k, piece in list do
				local plain = piece:sub(1, 8)
				if plain ~= hash and part ~= "jacket" and part ~= "belt" and (plain == look.top or plain == look.legs) then
					list[k] = plain
				end
			end
			local view = "-"
			for name, hashes in VIEW[sex][part] or {} do
				if hashes:find(hash, 1, true) then
					view = name
				end
			end
			local object, near = "-", Pieces.donors(sex, look)
			for _, bag in part == "bag" and Config.bags or {} do
				if bag.straps:find(hash, 1, true) then
					local o = Pieces.behind(bag, sex, { x = 0, y = 0, z = 0 }, 0)
					object = table.concat({ bag.model, o.x, o.y, o.z, o.rx, o.ry, o.rz }, " ")
				end
			end
			print(table.concat({ sex, part, i, hash, Pieces.model(sex), view, FLOOR[part] and FLOOR[part][hash] or "-", object, #near > 0 and table.concat(near, " ") or "-", table.concat(list, " ") }, "\t"))
		end
	end
end
