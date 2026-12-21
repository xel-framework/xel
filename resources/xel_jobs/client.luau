-- The half of /putin and /takeout that only a player's own game can do: taking a seat and
-- leaving it. The server asks, and looks for itself what came of it.

local can_seat = type(seat) == "table" and type(seat.put) == "function" and type(seat.leave) == "function"

-- Nil on foot.
local function in_vehicle(): boolean
	return car.health() ~= nil
end

local function wait_for(check, seconds: number): boolean
	local till = now() + seconds
	while now() < till do
		if check() then
			return true
		end
		XEL.wait(200)
	end
	return check()
end

-- The seats of `order` this vehicle has and nobody sits in, and how many passenger seats it has (nil when the game
-- can't say). All of them when the game can't say: the platform never takes one that is taken. A car with fewer than
-- three passenger seats has no back bench: the seat next to the driver comes first, or a two-seater's "back seat"
-- puts them on the roof (seen on build 196).
local function free_seats(object: number, order)
	local vehicle = type(NetToVeh) == "function" and NetToVeh(object) or 0
	if vehicle == 0 then
		return order, nil
	end
	local most = type(GetVehicleMaxNumberOfPassengers) == "function" and tonumber(GetVehicleMaxNumberOfPassengers(vehicle)) or nil
	local free = {}
	for _, n in order do
		local exists = most == nil or n < most
		local empty = type(IsVehicleSeatFree) ~= "function" or IsVehicleSeatFree(vehicle, n)
		if exists and empty then
			table.insert(free, n)
		end
	end
	local front = table.find(free, 0)
	if most and most < 3 and front and front > 1 then
		table.remove(free, front)
		table.insert(free, 1, 0)
	end
	return free, most
end

local latest = 0 -- the ticket at work: a newer one ends it

net.on("xel_jobs:putIn", function(ticket, seconds, object, order)
	if not can_seat then
		return net.emit("xel_jobs:seat", ticket, "missing")
	end
	latest = ticket
	XEL.thread(function()
		local till, why = now() + seconds, nil
		local order_now, most = free_seats(object, order)
		if #order_now == 0 then
			return net.emit("xel_jobs:seat", ticket, "full")
		end
		-- A seat the car lacks ends at once, a taken one waits: a little time each, then the
		-- first free passenger seat, whichever it is, with what is left.
		local each = math.clamp(seconds / (#order_now + 1), 2, 3)
		local function try(n: number?, most: number): boolean
			local called, ok, reason = pcall(seat.put, object, n, math.max(1, math.ceil(most)))
			why = not called and tostring(ok) or not ok and reason or why
			return called and ok and wait_for(in_vehicle, math.min(most, till - now()))
		end
		local seated = false
		for _, n in order_now do
			if latest ~= ticket or now() >= till then
				break
			end
			seated = try(n, each)
			if seated then
				break
			end
		end
		if not seated and latest == ticket and now() < till then
			try(nil, till - now())
		end
		if latest ~= ticket then
			return
		end
		seat.put(nil) -- or it would put them back once they are taken out
		if not in_vehicle() then
			net.emit("xel_jobs:seat", ticket, why or "not seated in time")
		else
			-- Which seat, of how many: said in the server's console.
			local at = type(GetSeatPedIsUsing) == "function" and type(PlayerPedId) == "function" and GetSeatPedIsUsing(PlayerPedId()) or nil
			net.emit("xel_jobs:seated", ticket, tonumber(at), most)
		end
	end)
end)

local beside -- see below

-- `officer`: who takes them out. Out of the vehicle, they are set down a step from the officer (not on the far side of
-- the vehicle), within reach to take the handcuffs off.
net.on("xel_jobs:takeOut", function(ticket, seconds, officer)
	if not can_seat then
		return net.emit("xel_jobs:seat", ticket, "missing")
	end
	latest = ticket
	XEL.thread(function()
		seat.put(nil)
		local till, why = now() + seconds, nil
		-- Refused while they fall or a move is under way: asked again for a while.
		while latest == ticket and in_vehicle() and now() < till do
			local ok, reason = seat.leave()
			why = not ok and reason or nil
			wait_for(function()
				return not in_vehicle()
			end, ok and 4 or 0.5)
		end
		if latest == ticket and in_vehicle() then
			net.emit("xel_jobs:seat", ticket, why or "still inside")
		elseif latest == ticket and type(officer) == "number" then
			XEL.wait(1200) -- the way out of the seat, to the end
			if latest == ticket and not in_vehicle() then
				beside(officer)
			end
		end
	end)
end)

-- In handcuffs, the key to get out of a vehicle is kept from the game. The platform takes
-- any name of a control and can't promise that the game listens.
local blocked = false
local function follow_cuffs()
	local cuffed = XEL.player ~= nil and XEL.player.metadata.cuffed and true or false
	if cuffed ~= blocked and type(input.block) == "function" then
		blocked = cuffed
		pcall(input.block, "INPUT_VEH_EXIT", cuffed)
	end
end
XEL.on("playerLoaded", follow_cuffs)
XEL.on("playerUpdated", follow_cuffs)
XEL.on("playerUnloaded", follow_cuffs)

-- Led by an officer (/escort) on build 196, which can't hang one player on another for every
-- game: this game keeps its own player a step from the officer by moving it straight there
-- (teleport.to with exact: no trip, no sky, no ground search), ten times a second while the
-- officer walks. The server says whom to follow and when to stop; this only moves its own
-- player, never into or out of a seat. A newer platform attaches them itself and never asks.
local can_follow = type(teleport) == "table" and type(teleport.to) == "function" and type(teleport.busy) == "function"
	and type(skin) == "table" and type(skin.make) == "function" -- the build of exact moves (196)
local GAP, SLACK, FAR, STEP = 1.0, 0.4, 12, 0.1
local leader, step_at = nil, 0

net.on("xel_jobs:escort", function(ticket, officer)
	if type(officer) ~= "number" then
		leader = nil
		return
	end
	if not can_follow then
		return net.emit("xel_jobs:escorting", ticket, "missing")
	end
	leader = officer
	net.emit("xel_jobs:escorting", ticket, "ok")
end)

-- Out of handcuffs or gone from the character: let go here too, whatever the server says next.
local function follow_still()
	if leader and not (XEL.player and XEL.player.metadata.cuffed) then
		leader = nil
	end
end
XEL.on("playerUpdated", follow_still)
XEL.on("playerUnloaded", follow_still)

-- A step from `officer`, on the side they stand. Nothing when already that close, far off, in a car, or on a game
-- without exact moves.
function beside(officer: number)
	if not can_follow or in_vehicle() or teleport.busy() then
		return
	end
	local self = me()
	local mine, lead = self and player(self.id), player(officer)
	if not (mine and mine.pos and lead and lead.pos) then
		return
	end
	local dx, dy = mine.pos.x - lead.pos.x, mine.pos.y - lead.pos.y
	local d = math.sqrt(dx * dx + dy * dy)
	if d > FAR or d <= GAP + SLACK then
		return -- standing close enough, or far off (led: the server lets go)
	end
	local k = GAP / d
	-- Never below the ground they stand on: on a slope up the officer's height would sink them.
	teleport.to(lead.pos.x + dx * k, lead.pos.y + dy * k, math.max(lead.pos.z, mine.pos.z), false, { exact = true })
	if type(ped) == "table" and type(ped.face) == "function" then
		pcall(ped.face, math.deg(math.atan2(dx, -dy)) % 360) -- towards the officer
	end
end

on("tick", function()
	if not leader or now() < step_at then
		return
	end
	step_at = now() + STEP
	beside(leader)
end)
