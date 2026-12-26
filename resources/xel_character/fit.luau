-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- One accessory, or a vest, put on or taken off a body that stays: at once, and what hangs on them, their health and their camera are left
-- alone. Making the whole person again does all that too, at most every eight seconds.

Fit = {}

local PARTS = { hat = true, glasses = true, mask = true, neck = true, piercing = true, watch = true, bracelet = true, ring = true, gloves = true, vest = true }
Fit.able = type(skin) == "table" and type(skin.outfit) == "function" and type(skin.outfit_done) == "function"
local takes_off = Fit.able and type(skin.take_off) == "function"

-- Those put on this way: the platform keeps on what it is asked for, and has to be told all of it each time.
local on = {}
-- Made again: they have it all of their own.
function Fit.forget()
	on = {}
end

-- `try` until it says yes: a few times, a moment apart.
local function insist(try, still): boolean
	for _ = 1, 8 do
		if not still() then
			return false
		end
		local called, done, why = pcall(try)
		if called and (done or why == "not worn") then
			return true
		elseif not called or type(why) == "string" and why:find("is not clothing", 1, true) then
			return false -- never this way: some pieces only go on with the body
		end
		XEL.wait(300)
	end
	return false
end

-- Whether they are seen with all of `new` and nothing of `gone`: not every piece takes the place of the one before (some watches
-- are bracelets to the game), and one may not come at all. True too where that can't be read.
local function seen(new, gone, still): boolean
	if type(skin.pieces) ~= "function" then
		return true
	end
	for _ = 1, 15 do
		XEL.wait(200)
		local list = still() and skin.pieces()
		if not list then
			return true
		end
		local drawn = {}
		for _, p in list do
			drawn[p.piece:sub(1, 8)] = true
		end
		local right = true
		for _, piece in new do
			right = right and drawn[piece] ~= nil
		end
		for _, piece in gone do
			right = right and not drawn[piece]
		end
		if right then
			return true
		end
	end
	return false
end

-- What the game knocks off somebody in a fight: which of these pieces they had on this body and no longer have, read twice in a
-- row. `had`, `missed`: kept by the caller for as long as that body is there.
Fit.loose = { "hat", "glasses", "mask" }
function Fit.lost(look, had, missed): string?
	local list = type(skin) == "table" and type(skin.pieces) == "function" and skin.pieces()
	if not list then
		return nil
	end
	local drawn = {}
	for _, p in list do
		drawn[p.piece:sub(1, 8)] = true
	end
	for _, part in Fit.loose do
		local piece = look[part]
		if not piece or drawn[piece] then
			had[part], missed[part] = piece, nil
		elseif had[part] == piece and drawn[look.shoes or ""] then -- the body can be read, and that one is gone from it
			missed[part] = (missed[part] or 0) + 1
			if missed[part] >= 2 then
				had[part], missed[part] = nil, nil
				return part
			end
		end
	end
	return nil
end

-- From the look `old` to `new`, on the body they have. False when it can't be done this way, and then nothing is promised of
-- what they wear: they have to be made again. Waits.
function Fit.change(sex: string, old, new, still): boolean
	if not Fit.able then
		return false
	end
	local gone, come, all = {}, {}, table.clone(old)
	for part, piece in new do
		all[part] = piece
	end
	for part in all do
		if old[part] ~= new[part] then
			-- Somebody else's piece needs them there.
			if not PARTS[part] or new[part] and Pieces.donor(sex, part, new[part]) then
				return false
			elseif old[part] then
				table.insert(gone, old[part])
				if not new[part] and not takes_off then
					return false
				end
			end
			if new[part] then
				table.insert(come, new[part])
			end
		end
	end
	local items, variants, wanted = {}, {}, {}
	local function ask(piece: string)
		table.insert(items, piece)
		if Looks[sex].states[piece] then
			table.insert(variants, { piece, Looks[sex].states[piece] })
		end
	end
	for part in PARTS do
		local piece = new[part]
		if piece and (on[piece] or piece ~= old[part]) then
			wanted[piece] = true
			ask(piece)
		end
	end
	if #items > 0 or next(on) then
		if #items == 0 then
			ask(new.shoes) -- a look can't be empty: something they have on anyway
		end
		if not insist(function() return skin.outfit({ items = items, variants = variants }) end, still) or not still() then
			return false
		end
		on = wanted
		for _ = 1, 30 do
			local done, asked = skin.outfit_done()
			if done >= asked or not still() then
				break
			end
			XEL.wait(100)
		end
	end
	-- What the new one didn't take the place of.
	for _, piece in takes_off and gone or {} do
		if not insist(function() return skin.take_off(piece) end, still) then
			return false
		end
	end
	return seen(come, gone, still) and still()
end
