-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Where their own vehicles stand, on their map. The server says which and where.

if type(map) == "table" and type(map.marks) == "function" then
	net.on("xel_garage:mine", function(list)
		local marks = {}
		for i, v in type(list) == "table" and list or {} do
			local cut = utf8.offset(v.label, 33) -- 32 characters at most
			marks[i] = { x = v.x, y = v.y, z = v.z, kind = "place", icon = "blip_car", icon_colour = "yellow", label = v.label:sub(1, cut and cut - 1 or -1), listed = true }
		end
		pcall(map.marks, marks)
	end)
	net.emit("xel_garage:hello")
end
