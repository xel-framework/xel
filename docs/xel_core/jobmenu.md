# Job menu

One key, **F6** unless the server changes it, opens a menu with what the player's job can do: handcuff, search, fine,
treat, put someone into a vehicle, give a bill. No command to type, no player number to look up. What anyone can do,
whatever their job, is in the [actions menu](#the-actions-menu) on **F5**.

They are the menus front end of the [actions of jobs](interaction.md). Where the platform has the game's own targeting and
[`interaction`](configuration/main.md#interaction) is `"native"`, the same actions are also on it, done to the one the
player looks at. On a build that has the button on players too (after build 198), these two menus aren't there: it is one or the other. With `interaction = "menus"`, the menus are the only way.

- It opens for someone whose job has at least one line, and who is on duty. A job with
  [`duty = false`](configuration/jobs.md#settings) is always on duty. Off duty, the player is told to go on duty
  first. With a job that has no lines, the key does nothing.
- Each line shows from the grade it needs.
- An action done to someone is done to **the nearest player** within its distance, as the server sees where everyone
  stands. There is no list to choose from. With nobody close enough, the player is told so and nothing happens.
- An action of a [zone](interaction.md#what-each-mode-shows) shows while the player stands in it. Actions on cars,
  people of the server and objects are on the game's targeting only.
- After the choice, the resource that gave the line checks everything again, as its command does: job, grade, duty,
  items, distance, what state both people are in. The menu is a shortcut, never a permission.

## The actions menu

**F5** opens the actions menu: the lines of actions registered with [`everyone = true`](interaction.md#registeraction),
which every character has, whatever their job, grade or duty. Its title is **Actions**, not a job's name. The lines of
XEL's resources:

| Line | From |
|---|---|
| Take the bag (from the nearest one in reach who can't stop it) | [`xel_bag`](../addons/xel_bag.md) |
| The plant or station here | [`xel_grow`](../addons/xel_grow.md) |

With no line to show (no such resource, or a zone line away from its zone), the key does nothing. Everything else works
as in the job menu: the nearest player, zones, and the resource checks everything again.

## The keys

`keys.actions` and `keys.jobmenu` in [`config/config.luau`](configuration/main.md#keys), `"f5"` and `"f6"` by default.
`""` turns a key off. On a controller there is none unless you give one in `pad.actions` or `pad.jobmenu`, such as
`"lb+left"`.

```lua
Config.keys.actions = "f5"
Config.keys.jobmenu = "f6"
Config.pad.jobmenu = "lb+left"
```

Both on the same key (an older `config.luau` that still says `jobmenu = "f5"`): that key opens one menu with both, the
job's lines and everyone's, as before. It bears the job's name when a line of the job is in it, else **Actions**. Set
`jobmenu = "f6"` to split them.

The player's game only says that a key went down. Which lines there are, and who an action is done to, the server
decides.

## The lines of XEL's resources

| Job | Lines | From |
|---|---|---|
| Police (type `law`) | Handcuff, Remove handcuffs, Search, Fine (a form asks the amount and why), Licences (give or take away, one by one), Escort and Stop escorting, Put into the vehicle, Take out of the vehicle | [`xel_jobs`](../addons/xel_jobs.md) |
| Ambulance (type `medical`) | Revive (the nearest person who is down), Treat wounds, Put into the vehicle, Take out of the vehicle | [`xel_jobs`](../addons/xel_jobs.md) |
| Taxi | Calls and fares, as `/fares` | [`xel_taxi`](../addons/xel_taxi.md) |
| Every job of `xel_bills`' `Config.jobs`, but the police (`menu = false`) | Give a bill (a form asks the amount and what for) | [`xel_bills`](../addons/xel_bills.md) |
| Car dealer | Sell a vehicle: the catalogue of the dealership they stand at, for themselves or for the nearest person, with a bill | [`xel_shops`](../addons/xel_shops.md#sales-by-a-car-dealer) |

Each runs the same function as its command, so `/cuff 12` and the menu refuse the same things. A line may also choose its
person itself, as **Put into the vehicle** does (the nearest in handcuffs, not the nearest): register it with
[`XEL.registerAction`](interaction.md#registeraction), `target = "player"` and `nearest = false`, so that `fn` gets no
`target` in the job menu and looks itself, and the one looked at on the game's targeting.

### registerJobAction

```luau
XEL.registerJobAction(name: string, def: JobActionDef, fn: (player, target?) -> ())
```

Adds a line to the job menu of the jobs you name. It is [`XEL.registerAction`](interaction.md#registeraction) with
`target = true` meaning `"player"`, and nothing meaning `"self"`: a line with `target = true` is on the game's
targeting too. New code can use `registerAction`, which also reaches cars, objects and zones.

**Parameters**

- `name`: `string`. Up to 40 letters, digits, `-` or `_`. Yours only: another resource may use the same name
- `def`: `table`. See below
- `fn`: `function`. `fn(player, target)` when the player chooses the line. You can wait inside. `target` is there only
  with `target = true`: the nearest other player, still connected

| In `def` | Type | Meaning |
|---|---|---|
| `label` | string | The line. Needed |
| `jobs` | table | Job names that have the line |
| `types` | table | Job types that have it, as `{"law"}`. `jobs` or `types` is needed |
| `grade` | number | The lowest grade that sees it. 0 unless given |
| `target` | boolean | `true`: done to the nearest other player within `reach` |
| `reach` | number | Metres, 1 to 15. 3 unless given |
| `description` | string | A line under it |
| `icon` | string | One of the [icons](interface.md#icons) |
| `order` | number | Smaller first. 100 unless given |

A text may be a function that returns it, called once the server's language is known.

Check again in `fn` everything that allows the action: `player` may have changed while the menu was open, and
`target` may have walked off since. Give the line and your command the same function, and both stay right.

**Example**

```lua
local function hand_ticket(player, target)
	if player.job.name ~= "parking" or not player.job.onDuty or not player:isNear(target, 3) then
		return player:notify("You can't do that now.", "error")
	end
	-- ...
end

XEL.registerCommand("ticket", { help = "Give someone a parking ticket", playersOnly = true, args = { { name = "player", type = "player" } } }, function(ctx, args)
	hand_ticket(ctx.player, args.player)
end)

XEL.registerJobAction("ticket", { label = "Parking ticket", jobs = { "parking" }, target = true, reach = 3 }, hand_ticket)
```

The lines of a resource that stopped stay in the menu until it starts again or the core restarts; choosing one then
does nothing.
