-- Pose memory belongs to a single streamed handle and model.
local bodies = {}

local function query(fn, ...)
	if not fn then return end
	local ok, value = pcall(fn, ...)
	if ok then return value end
end

local function bone(h, name)
	local i = query(GetEntityBoneIndexByName, h, name)
	if i and i >= 0 then return query(GetWorldPositionOfEntityBone, h, i) end
end

local function distance(a, b)
	return (a.x-b.x)^2 + (a.y-b.y)^2 + (a.z-b.z)^2
end

local reach
local function sample(me)
	if not reach or reach.ready then return end
	local head = bone(me, "head")
	local foot = bone(me, "left_foot") or bone(me, "right_foot")
	local l, r = bone(me, "left_hand"), bone(me, "right_hand")
	local hand = l and (not r or l.z < r.z) and l or r
	if not head or not foot or not hand then return end
	local height = head.z - foot.z
	reach.start = reach.start or height
	if height < 1.38 and height > 0.45 and reach.start-height > 0.18 and hand.z-foot.z < 0.76 then
		reach.ready = true
	end
end

local function scan()
	local me = PlayerPedId()
	sample(me)
	local pos, now = GetEntityCoords(me), GetGameTimer()
	local seen, best, radius = {}, nil, 2.35^2
	for _, h in pairs(GetGamePool("CPed")) do
		if h ~= me and not IsPedAPlayer(h) and not IsPedInAnyVehicle(h, false) and query(IsPedHuman, h) ~= false then
			local q = GetEntityCoords(h)
			local d = distance(pos, q)
			local b = bodies[h]
			if b and (b.model ~= GetEntityModel(h) or now-b.at > 600000 or distance(q, b.pos) > 2.25) then b = nil end
			if d <= 144 then
				local head, foot = bone(h, "head"), bone(h, "left_foot") or bone(h, "right_foot")
				local height = head and foot and math.abs(head.z-foot.z)
				if query(IsPedGettingUp, h) or (height and height > 1.15) then
					b = nil
				elseif query(IsEntityDead, h, false) or query(IsPedDeadOrDying, h, true)
					or query(IsPedRagdoll, h) or (height and height < 0.65) then
					b = b or { model = GetEntityModel(h), at = now, pos = q }
				end
				if b and d < radius and not query(IsPedFalling, h) and (query(GetEntitySpeed, h) or 0) <= 0.6 then
					best, radius = { model = b.model, pos = q, handle = h }, d
				end
			end
			seen[h] = b
		end
	end
	bodies = seen
	return best
end

CreateThread(function()
	while true do
		Wait(240)
		scan()
	end
end)

RegisterNetEvent("xel:loot:probe", function(confirm)
	local b = scan()
	if confirm then
		local prior = reach
		reach = nil
		if not b or not prior or not prior.ready or prior.handle ~= b.handle then return end
	else
		reach = b and { handle = b.handle }
		sample(PlayerPedId())
	end
	if b then TriggerServerEvent("xel:loot:body", b.model, b.pos.x, b.pos.y, b.pos.z) end
end)
