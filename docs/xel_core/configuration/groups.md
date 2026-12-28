# Staff groups

The file `resources/xel_core/config/permissions.luau`. `Config.groups` is the list of staff groups, lowest
first. A group has its own permissions and those of every group before it.

```lua
Config.groups = {
	{ name = "user", label = "Player", permissions = {} },
	{ name = "mod", label = "Moderator", permissions = { "command.revive", "command.heal", "command.tpto" } },
	{ name = "admin", label = "Admin", permissions = { "command.*" } },
	{ name = "owner", label = "Owner", permissions = { "*" } },
}
```

## Settings

| In a group | Type | What it does |
|---|---|---|
| `name` | string | What commands and scripts use |
| `label` | string | What people read |
| `permissions` | list | What the group adds |

## The default groups

| Group | What it adds |
|---|---|
| `user` | Nothing. Every new player has the first group of the list |
| `helper` | `/playerinfo`, `/revive`, `/heal`, `/tpto`, `/goto` |
| `mod` | `/tphere`, `/tpcoords`, `/broadcast`, `/openinv`, `/vehicleinfo`, `/impound`, `/dv`, `/freeze`, `/dm` |
| `admin` | `"command.*"`: every staff command, and `"admin.*"`: the lines of `/admin` that have no command |
| `owner` | `"*"`: everything |

## Permissions

- The permission of a command is `command.` and its name: `"command.setjob"`.
- `"command.*"` covers every name that starts with `command.`. `"*"` covers everything.
- Three lines of [`/admin`](../commands.md#admin) have no command, and a permission of their own: `admin.kick`,
  `admin.world` (time, weather, traffic) and `admin.log` (the staff log).
- Scripts may ask for names of their own, with [`player:can("vault.open")`](../server/player.md#can). Give such a
  name to a group here.

## Giving a group

`/setgroup <player> <group>`, in game or in the console. Nobody can give a group above their own.

The server's own admins (`admin add` in the console) may do everything, whatever their group, for as long as they are
admins.
