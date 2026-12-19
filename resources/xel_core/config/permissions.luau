-- Staff groups, lowest first. A group has the permissions of those below it.
-- "command.*" matches every command of the core, "admin.*" the lines of /admin that have
-- no command: admin.kick, admin.world (time, weather, traffic) and admin.log (what staff
-- did). Scripts can ask for any name: player:can("police.armoury").
-- The server's own admins (admins.txt) always have the last group.

Config.groups = {
	{ name = "user", label = "Player", permissions = {} },
	{
		name = "helper",
		label = "Helper",
		permissions = { "command.playerinfo", "command.revive", "command.heal", "command.tpto", "command.admin" },
	},
	{
		name = "mod",
		label = "Moderator",
		permissions = { "command.wp", "command.repair", "command.tphere", "command.broadcast", "command.openinv", "command.vehicleinfo", "command.impound", "command.dv", "command.freeze", "command.dm" },
	},
	{
		name = "admin",
		label = "Admin",
		permissions = { "command.*", "admin.*" },
	},
	{ name = "owner", label = "Owner", permissions = { "*" } },
}
