-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- To the game a fish is an animal. One that was caught hangs on the player who holds it up, and that is what is looked for:
-- only with the rod in hand, four times a second. Nothing here changes the fishing.
local ROD = 0xccca787d

CreateThread(function()
	local told = {} -- who hung on us at the last look: each is said once
	while true do
		local me = PlayerPedId()
		if GetSelectedPedWeapon(me) == ROD then
			local held = {}
			for _, ped in ipairs(GetGamePool("CPed")) do
				if ped ~= me and IsEntityAttachedToEntity(ped, me) then
					local model = GetEntityModel(ped)
					if not told[ped] and model ~= 0 then
						-- As text: the low 53 bits of the model, all that a script of this kind gets.
						TriggerServerEvent("xel_catch:caught", string.format("%06x%08x", math.floor(model / 2 ^ 32), model % 2 ^ 32))
					end
					held[ped] = model ~= 0 -- not known yet: again at the next look
				end
			end
			told = held
			Wait(250)
		else
			told = {}
			Wait(1000)
		end
	end
end)
