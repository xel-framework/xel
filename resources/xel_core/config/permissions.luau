-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Staff groups, lowest first. A group has the permissions of those below it.
-- "command.*" matches every command of the core, "admin.*" the lines of /admin that have
-- no command: admin.kick, admin.world (time, weather, traffic) and admin.log (what staff
-- did). "command.uncuff" (xel_jobs): /uncuff from anywhere, without being police. Scripts can ask for any name: player:can("police.armoury").
-- The server's own admins (admins.txt) always have the last group.

Config.groups = {
	{ name = "user", label = "Player", permissions = {} },
	{
		name = "helper",
		label = "Helper",
		permissions = { "command.playerinfo", "command.revive", "command.heal", "command.tpto", "command.goto", "command.admin" },
	},
	{
		name = "mod",
		label = "Moderator",
		permissions = { "command.wp", "command.tpcoords", "command.repair", "command.tphere", "command.broadcast", "command.openinv", "command.vehicleinfo", "command.impound", "command.dv", "command.freeze", "command.dm", "command.uncuff" },
	},
	{
		name = "admin",
		label = "Admin",
		permissions = { "command.*", "admin.*" },
	},
	{ name = "owner", label = "Owner", permissions = { "*" } },
}
