-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Temporary tests. Each one is a button in the dev menu (/dev, Tests). Write one, save the file, and press "Load the tests
-- again" there: no restart of the server. With a mistake in this file the old buttons stay, and the menu says so.
--
--     XEL.registerTest("Name of the button", "What it does, in a few words", function(player)
--         ... anything a script of the server can do, with the player who pressed it
--     end)
--
-- "Remember me as I am" in the menu first, and "Put everything back" after, and no test leaves anything behind.

local record = player -- the platform's player(id): below, `player` is who pressed the button

XEL.registerTest("Bag: a full one", "A duffel bag with some food, a pistol and a rope in it", function(player)
	if not player:hasItem("duffelbag") then
		local ok, why = player:addItem("duffelbag", 1)
		if not ok then
			return player:notify("No bag: " .. tostring(why), "error")
		end
	end
	for _, thing in { { "water", 3 }, { "bread", 3 }, { "pistol", 1 }, { "rope", 1 } } do
		player:addItem(thing[1], thing[2])
	end
	player:notify("It is in your pockets now. Open the inventory and move it into the bag.", "success")
end)

XEL.registerTest("Wheel: three weapons at once", "With weapons.wheel = true: the pistol and the knife go into the wheel one after the other, then your hand should be empty. The bat stays in your pockets: used, it comes to the hand, and it never lies on the ground", function(player)
	for _, name in { "pistol", "knife", "bat" } do
		if not player:hasItem(name) then
			player:addItem(name, 1)
		end
	end
	XEL.wait(9000)
	local p = player.source and record(player.source)
	player:notify(`In your hand now: {p and p.weapon or "?"} (5595784f is empty)`, "info", 12000)
end)

XEL.registerTest("Guns: the two that work now, with rounds", "The ES9 pistol and the Laird 350, 60 rounds for each. Take one in your hand, then use its rounds", function(player)
	for _, name in { "pistol", "rifle" } do
		if not player:hasItem(name) then
			player:addItem(name, 1)
		end
	end
	player:addItem("ammo_pistol", 60)
	player:addItem("ammo_sniper", 60)
	player:notify("They are in your pockets. Shoot a little first: a new gun comes full.", "success", 12000)
end)

XEL.registerTest("Rounds: what XEL has counted", "How many rounds are written down for you, by kind. Shoot, wait two seconds, look again", function(player)
	local list = {}
	for kind, n in player.metadata.rounds or {} do
		table.insert(list, `{kind}: {n}`)
	end
	player:notify(if #list > 0 then table.concat(list, ", ") else "Nothing yet. Take a gun in your hand.", "info", 9000)
end)
