-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The half of /putin and /takeout that only a player's own game can do: taking a seat and
-- leaving it. The server asks, and looks for itself what came of it.

local can_seat = type(seat) == "table" and type(seat.put) == "function" and type(seat.leave) == "function"

-- `car.health` is nil on foot, and in a wrecked one: a later platform says where they sit.
local can_sit = type(seat) == "table" and type(seat.current) == "function"
local function in_vehicle(): boolean
	if can_sit then
		return seat.current() ~= nil
	end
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

-- Where the platform seats people from the server: which seats are left in the vehicle beside us, for someone we put in.
net.on("xel_jobs:seats", function(ticket, object, order)
	if type(object) == "number" and type(order) == "table" then
		net.emit("xel_jobs:seats", ticket, free_seats(object, order))
	end
end)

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

-- Taken out by the platform, asked by the server: only the last step is left to do.
net.on("xel_jobs:beside", function(officer)
	if type(officer) ~= "number" then
		return
	end
	latest += 1
	local mine = latest
	XEL.thread(function()
		XEL.wait(1200) -- the way out of the seat, to the end
		if latest == mine and not in_vehicle() then
			beside(officer)
		end
	end)
end)

-- In handcuffs. The core holds them as /freeze does (walking, attack, aim, punch, grapple,
-- the weapon wheel, jump, getting in): a punch and a grab still went through in the game
-- (build 196), so more of the game's controls are kept from it here, under this resource's
-- own budget of blocks. The platform takes any `INPUT_` name and can't promise that the game
-- listens; past its limit (16 actions a resource on build 196, 40 later) it refuses the
-- rest, so the list goes from what matters most. The chat, voice and XEL's menus go on.
local KEEP = {
	"INPUT_VEH_EXIT", -- out of a vehicle by themselves
	"INPUT_MELEE_ATTACK_LIGHT", "INPUT_MELEE_ATTACK_HEAVY", "INPUT_MELEE_BLOCK", -- the game's fists, apart from `punch`
	-- The game's own actions on people they look at: grab, threaten, rob, talk, sell...
	"INPUT_INTERACT_LOCKON", "INPUT_INTERACT_LOCKON_NEG", "INPUT_INTERACT_LOCKON_NEG_ALTERNATE",
	"INPUT_INTERACT_LOCKON_Y", "INPUT_INTERACT_LOCKON_A", "INPUT_INTERACT_LOCKON_POS",
	"INPUT_PICKUP", "INPUT_CONTEXT_A", -- picking up, the use button of the game's prompts
	"INPUT_SELECT_NEXT_WHEEL", "INPUT_COVER", "INPUT_SPRINT", "INPUT_INTERACT_LOCKON_VEH",
}
-- The game's own interactions (the platform after p11.201, `interaction.block`): taken by preset, most needed first.
local ACTIONS = { "restrain", "lift", "hold_hands", "rob", "hand_over_weapon", "pickup", "loot", "pick_lock", "clone_key", "trunk", "vehicle_call" }
local CLAIM = "cuffs"

-- From the server (Config.cuffs, Config.gestures). Until it says, the full hold and no pose.
local cuff_settings = { freeze = true, pose = false, game = false, server = false }
local kept = {} -- control or preset -> true, what the game was asked to keep from them
local function keep(list, wanted: { [string]: boolean }, block)
	for _, name in list do
		local want = wanted[name] == true
		if want ~= (kept[name] == true) then
			-- One the platform refuses (its limit, an older build) stays on: the others still go.
			local ok = pcall(block, name, want)
			if ok or not want then
				kept[name] = want or nil
			end
		end
	end
end

local function cuffed_now(): boolean
	return XEL.player ~= nil and XEL.player.metadata.cuffed and true or false
end

local function follow_cuffs()
	local cuffed = cuffed_now()
	local wanted = {}
	if cuffed then
		for i, name in KEEP do
			wanted[name] = i == 1 or cuff_settings.freeze
		end
		for _, name in ACTIONS do
			wanted[name] = cuff_settings.freeze
		end
	end
	if type(input.block) == "function" then
		keep(KEEP, wanted, function(name, on_)
			return input.block(name, on_, CLAIM)
		end)
	end
	if type(interaction) == "table" and type(interaction.block) == "function" then
		keep(ACTIONS, wanted, function(name, on_)
			return interaction.block(name, on_, { claim = CLAIM })
		end)
	end
end
-- Handcuffed at the wheel: the game takes them out of the car its own way, and the engine is off until they are out (or
-- free, where they can't be taken out). A passenger stays: an officer put them there. The game drives on with its own
-- controls blocked (`INPUT_VEH_ACCELERATE`, seen on build 198), so it is the engine that is held, as xel_keys and
-- xel_fuel do: asked for on every frame, as the platform has one hold for all resources and whoever lets go frees it.
-- Never asked "on".
local can_stop = type(car) == "table" and type(car.engine) == "function"
local stopped, out_at = false, 0
on("tick", function()
	if not can_stop then
		return
	elseif cuff_settings.freeze and cuffed_now() then
		stopped = car.engine(false) == true -- false: not at the wheel
		if not stopped then
			out_at = 0
		elseif can_seat and now() >= out_at then
			-- Refused while they fall or are being moved: soon again. Taken: the game brakes first, 14 s from 107 km/h.
			out_at = now() + (seat.leave() and 20 or 2)
		end
	elseif stopped then
		stopped, out_at = false, 0
		car.engine() -- our own hold only: it stays off, but they may start it
	end
end)

XEL.on("playerLoaded", follow_cuffs)
XEL.on("playerUpdated", follow_cuffs)
XEL.on("playerUnloaded", follow_cuffs)

-- The game's own stance in handcuffs, hands behind the back (the platform after build 198, `ped.cuff`): the platform keeps it
-- through a walk, a vehicle and a respawn, and every other game shows it. Whether it is what they have now.
-- Where the server puts it on (`cuff`, police.luau), nothing is asked here: with two of them asking, the handcuffs come off
-- only when both let go.
local can_cuff = type(ped) == "table" and type(ped.cuff) == "function"
local game_cuffs = false -- asked by us
local function follow_game_cuffs(): boolean
	local want = can_cuff and cuff_settings.game and cuffed_now()
	local ours = want and not cuff_settings.server
	if ours ~= game_cuffs then
		game_cuffs = ours
		pcall(ped.cuff, ours)
	end
	return want
end

-- Without it, a pose of `Config.gestures`, on foot and standing: asked again while it lasts, as another gesture
-- or a move may end it. Only this resource's clip is ever stopped.
local can_pose = type(anim) == "table" and type(anim.play) == "function" and type(anim.stop) == "function"
local posed = nil -- {dict, clip} asked of the game

local function sexed(dict: string): string
	return (dict:gsub("{sex}", XEL.player and XEL.player.sex == "f" and "female" or "male"))
end

local function good_clip(g): boolean
	return type(g) == "table" and type(g.dict) == "string" and type(g.clip) == "string" and #g.dict > 0 and #g.dict <= 200
		and #g.clip > 0 and #g.clip <= 200
end

local function playing(p): boolean
	if type(anim.is) == "function" then
		local ok, state = pcall(anim.is, p.dict, p.clip)
		return ok and state ~= nil
	end
	return type(anim.playing) == "function" and anim.playing() == true -- builds without anim.is
end

local function follow_pose()
	local by_game = follow_game_cuffs()
	if not can_pose then
		return
	end
	local p = XEL.player
	local pose = cuff_settings.pose
	-- Over somebody's shoulder they lie, whatever their hands do: xel_carry has the pose then.
	local over = type(call) == "function" and call("xel_carry", "carried") == true
	local want = not by_game and cuffed_now() and not p.metadata.isDead and not in_vehicle() and not over and good_clip(pose)
	local wanted = want and { dict = sexed(pose.dict), clip = pose.clip } or nil
	if posed and (not wanted or wanted.dict ~= posed.dict or wanted.clip ~= posed.clip) then
		pcall(anim.stop, 1, posed.dict, posed.clip)
		posed = nil
	end
	if wanted and (not posed or not playing(posed)) then
		local ok, why = pcall(anim.play, wanted.dict, wanted.clip, { mode = "loop" })
		if ok then
			posed = wanted
		else
			print(`handcuffs pose: {why}`)
			cuff_settings.pose = false -- a name the platform refuses: not every second
		end
	end
end
XEL.on("playerUpdated", follow_pose)
XEL.on("playerUnloaded", function()
	follow_game_cuffs()
	if posed and can_pose then
		pcall(anim.stop, 1, posed.dict, posed.clip)
	end
	posed = nil
end)
set_interval(1000, function()
	if XEL.player then
		follow_pose()
	end
end)

net.on("xel_jobs:cuffs", function(settings)
	if type(settings) ~= "table" then
		return
	end
	cuff_settings = {
		freeze = settings.freeze ~= false,
		pose = good_clip(settings.pose) and settings.pose or false,
		game = settings.game == true,
		server = settings.server == true,
	}
	follow_cuffs()
	if XEL.player then
		follow_pose()
	end
end)
net.emit("xel_jobs:cuffsAsk")

-- The officer's gesture, for a while: cuffing, uncuffing, putting someone in a vehicle. Walking ends it.
net.on("xel_jobs:gesture", function(g)
	if not can_pose or not good_clip(g) or not XEL.player or cuffed_now() or XEL.player.metadata.isDead or in_vehicle() then
		return
	end
	local ms = math.clamp(math.floor(tonumber(g.ms) or 2000), 1, 600000)
	pcall(anim.play, sexed(g.dict), g.clip, { mode = "loop", duration = ms, cancel_on_move = true })
end)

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
