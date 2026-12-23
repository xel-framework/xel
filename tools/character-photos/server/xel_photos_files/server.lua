-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
local me, last = GetCurrentResourceName(), nil
AddEventHandler("xel_photos:say", function(text)
	if type(text) == "string" then
		SaveResourceFile(me, "state.json", text)
	end
end)
CreateThread(function()
	while true do
		Wait(100)
		local text = LoadResourceFile(me, "orders.json")
		if text and text ~= last then
			last = text
			TriggerEvent("xel_photos:order", text)
		end
	end
end)
