# Shared data

`XEL.shared` is what exists on the server: jobs, gangs, items, staff groups and a few settings. It is there
on both sides. Read it, don't change it: your changes would stay in your copy.

On the server it is empty until the [`ready`](../server/events.md#ready) event. In the player's game it
arrives together with the character ([`playerLoaded`](../client/events.md#playerloaded)). It follows what
other resources add later.

```lua
XEL.on("ready", function()
	for name, job in XEL.shared.jobs do
		print(name, job.label, #job.grades)
	end
end)
```

Every player's game receives all of this, salaries and staff groups included.

## XEL.shared.jobs

By name: `{name, label, type, society, defaultDuty, offDutyPay, grades}`. `grades` is a list of
`{level, name, label, salary, isBoss}`. Grades count from 0 and lists from 1: grade 0 is `grades[1]`.

## XEL.shared.gangs

By name: `{name, label, grades}`, with grades as above, without a salary.

## XEL.shared.items

By name: `{name, label, weight, description, stack, usable, weapon, gun}`. `gun`: of a gun that takes rounds, the hex number the platform
gives for it in the hand.

```lua
local function label_of(name)
	local item = XEL.shared.items[name]
	return item and item.label or name
end
```

## XEL.shared.groups

Staff groups by name: `{name, label, level, permissions}`. `level` counts from 1, the lowest.

## XEL.shared.config

| Field | What it is |
|---|---|
| `currency` | The sign in front of amounts |
| `locale` | The language of the core, such as `"en"` |
| `accounts` | `{"cash", "bank", "dirty"}` |
| `keys` | `{inventory, interact, hud, cancel}`: the keys in use |
| `theme` | The owner's [theme](../configuration/main.md#theme), for a page of yours to follow |
| `interaction` | `"native"` or `"menus"`: [what shows the actions](../interaction.md), the owner's `Config.interaction` |
| `markers` | The owner's marks on the ground at places, `{enabled, distance, kind, colour, scale}`, for marks of yours to look the same |

## Other fields of XEL

| Field | What it is |
|---|---|
| `XEL.version` | The version of the SDK, `"1.1.2"` |
| `XEL.resource` | The name of your resource |
| `XEL.isReady` | Server: `true` once the core has answered. Game: `true` once a character has been loaded |
