-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Opens and shuts the boot when the server says so. The server asks the game that runs the car (its holder), the
-- only one whose door moves for everyone. A platform build without car.door leaves the boot as it is.

local able = type(car) == "table" and type(car.door) == "function"

net.on("xel_trunk:boot", function(object, open)
	if able and type(object) == "number" and type(open) == "boolean" then
		pcall(car.door, object, "boot", open)
	end
end)
