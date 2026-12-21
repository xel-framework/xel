local told, at = nil, 0

CreateThread(function()
	while true do
		local me = PlayerPedId()
		local most = GetEntityMaxHealth(me)
		local health = most > 0 and math.floor(GetEntityHealth(me) / most * 100 + 0.5) or nil
		at = at + 1
		-- Now and then again: xel_core may have started after us.
		if health and (health ~= told or at % 20 == 0) then
			told = health
			pcall(function()
				exports.xel_core:vitals({ health = health })
			end)
		end
		Wait(250)
	end
end)

-- Hunger and thirst: `percent` of their most health, gone, and never below `least` percent. Whoever has less keeps it.
exports("hurt", function(percent, least)
	local me = PlayerPedId()
	local most, health = GetEntityMaxHealth(me), GetEntityHealth(me)
	if most <= 0 or health <= 0 or IsEntityDead(me) then
		return false
	end
	local left = math.max(math.floor(health - most * percent / 100), math.ceil(most * least / 100), 0)
	if left >= health then
		return false
	end
	SetEntityHealth(me, left)
	return true
end)
