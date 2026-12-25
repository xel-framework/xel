-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Armour is what the vest they wear still has, and nothing else. The game gives some to whoever has a vest among their clothes,
-- and all of it again each time the clothes are put on: it is brought back to what the server said. It only ever goes down.

Armour = { busy = function() return false end } -- `busy`: whether their clothes are being changed (client.luau)

local able = type(armour) == "table" and type(armour.get) == "function" and type(armour.set) == "function"
local id: string? = nil -- the vest that is on
local left: number? = nil -- what it still stops. Nil: not heard of yet, and the game's armour is left alone
local extra = 0 -- on top of that, for a while: what a script gave (call "armour")
local sure = false -- the game has that number, on the body it has now: less than it is a hit
local low = 0 -- how many times in a row less was read
local gone = 0 -- and no vest at all
local told, told_at = nil, 0

local function dead(): boolean
	local p = XEL.player
	return p ~= nil and p.metadata ~= nil and p.metadata.isDead == true
end

local function look()
	local now_, most = armour.get()
	if type(now_) ~= "number" or type(most) ~= "number" or Armour.busy() or (type(skin) == "table" and type(skin.made) == "function" and skin.made() == "making") then
		sure, low, gone = false, 0, 0
		if type(now_) == "number" and type(most) == "number" and most > 0 and now_ > math.min(left + extra, most) + 0.6 then
			armour.set(math.min(left + extra, most)) -- not even while they dress
		end
		return
	elseif most <= 0 and sure and id then
		gone += 1 -- the game itself takes a vest off that stopped its last bullet, on the dead too
		if gone >= 3 then
			left, extra, sure, gone = 0, 0, false, 0
		end
		return
	elseif most <= 0 or dead() then
		sure, low, gone = false, 0, 0
		return
	end
	gone = 0
	local want = math.min(left + extra, most)
	if not sure or now_ > want + 0.6 then
		if math.abs(now_ - want) <= 0.6 or armour.set(want) == true then
			sure, low = true, 0
		end
	elseif now_ < want - 0.6 then
		low += 1
		if low >= 2 then -- a body being changed can say anything for a moment
			local lost = want - now_
			local from_extra = math.min(extra, lost)
			extra -= from_extra
			left = math.max(0, math.min(left, most) - (lost - from_extra))
			low = 0
		end
	else
		low = 0
	end
end

if able then
	set_interval(200, function()
		if left == nil then
			return
		end
		pcall(look)
		local n = math.floor(left + 0.5)
		if id and told ~= n and now() - told_at >= 0.5 then
			told, told_at = n, now()
			net.emit("xel_character:hit", id, n)
		end
	end)
	-- `more`: only that much on top, and nothing else.
	net.on("xel_character:armour", function(new: string?, n: number, more: number?)
		if type(more) == "number" then
			if id and left and left > 0 then
				extra, sure = math.clamp(extra + more, 0, 1000), false
			end
			return
		end
		id, left, extra, sure, low = new, new and tonumber(n) or 0, 0, false, 0
		told = left
	end)
end
