# Zones

A zone is an area: a harbour, a gang's streets, a car park, the inside of a bank. Scripts are told who goes in and who
comes out. A [place](places.md) is one point where a key does something; a zone needs no key.

Staff draw zones in the game by walking round them, with [`/zone`](#drawing-one). A script reads them by
[name](#zonesnamed), or [makes its own](#zones-made-by-a-script).

## Drawing one

1. Type `/zone`, or open `/admin`, **Map**, **Zones**. Whoever may use [`/place`](commands.md#place) may.
2. **Draw a new zone**, then its kind:

   | Kind | How |
   |---|---|
   | **Any shape** | Walk to a corner, **Put a corner here**, walk to the next. 3 to 64 corners, in order, all the way round |
   | **Rectangle** | Two opposite corners. Its sides go north-south and east-west: for one at an angle, take **Any shape** |
   | **Sphere** | **The centre is here**, then walk to the edge and **The edge is here**, or type the **Radius in metres** |

3. You walk about with the menu open, and see the shape grow: red walls you can see through, as high as the zone is, with
   a line where you stood.
   **Undo the last corner** takes one back.
4. **Height**: how far it goes under its lowest corner and over its highest. 2 and 4 metres unless you change it.
5. **Save it**, with a name of plain letters, digits, `_` and `-`: `harbour`, `turf-1`. Scripts use that name.

A corner whose side would cross another is refused. If the menu closes, the drawing waits in `/zone`, **Go on drawing**,
until you leave.

**The walls are only for you.** They are drawn over the picture, so you see them through houses and people too. Only on a
platform build where scripts can't read the camera are there marks on the ground instead: red at the corners, yellow along
the sides, the 12 nearest to you.

### Changing one

Choose it in `/zone`: show it, go there, rename it, move it (the same shape, its middle where you stand),
change its height or radius, draw it again, remove it. Drawn again, it keeps its name, and its old shape until you save.
Scripts follow every change at once. **Renamed or removed, a script that uses the old name has no zone any more.**

There can be 500.

## Using one in a script

```lua
-- server.luau
XEL.zones.named("harbour", {
	onEnter = function(player, zone)
		player:notify("The harbour. Mind the cranes.")
	end,
	onLeave = function(player, zone, why)
		print(player.fullname .. " left the harbour: " .. why)
	end,
})
```

`onEnter` runs once when someone comes in, `onLeave` once when they go out, for `why`:

| `why` | |
|---|---|
| `"moved"` | They walked out, or staff changed the zone |
| `"left"` | They went back to their characters, left the server, or went to a world of their own. `player.source` is nil if they are no longer playing |
| `"removed"` | Your script removed the zone |

Both may [wait](../getting-started/scripting.md#waiting). Each `onEnter` has its `onLeave`, unless your resource stops:
its zones are gone then, and nothing is called.

- **The server decides.** On the server, zones go by where the server has each player, never by what a game says in
  an event.
- It looks twice a second. Someone who crosses a small zone in a fast car may not be seen in it.
- A player in a vehicle is in the zone like anyone. So is one who is down: ask `player.metadata.isDead`.
- Only people playing a character count, in the main world: not someone who is making one.
- When the core starts again, everyone leaves, then enters.
- One timer looks at all the zones of a resource, and there is none without a zone. A zone the player isn't close to
  costs a few comparisons. Zones without `onEnter` and `onLeave` cost nothing until you ask.

### What a zone has

| | |
|---|---|
| `zone:contains(point)` | Whether `{x, y, z}` is in it. Its sides are part of it |
| `zone:contains(player)` | Whether a player is in it now |
| `zone:players()` | On the server: the players in it now |
| `zone:remove()` | Your script no longer uses it. Whoever is in it leaves. What staff drew stays drawn |
| `zone.name` | The name you gave, or that of the staff's zone |
| `zone.kind` | `"poly"` or `"sphere"`. A box is a `"poly"` of 4 corners. **nil: it is nowhere**, because staff have drawn none of that name yet, or it was removed |
| `zone.points`, `zone.bottom`, `zone.top` | The corners `{x, y, z}` and heights of a `"poly"` |
| `zone.x`, `zone.y`, `zone.z`, `zone.radius` | Those of a `"sphere"` |

Read them, don't change them: make another zone instead. Fields of your own on it are fine.

```lua
local yard = XEL.zones.named("yard")

XEL.registerCommand("unload", { playersOnly = true }, function(ctx)
	if not yard:contains(ctx.player) then
		return ctx.reply("Not here: in the yard.")
	end
	ctx.reply(#yard:players() .. " people are in the yard.")
end)
```

### zones.named

```luau
XEL.zones.named(name: string, options: { onEnter: ((Player, Zone) -> ())?, onLeave: ((Player, Zone, string) -> ())? }?): Zone
```

The zone staff drew under that name. It answers at once, even at the top of your file. It need not be drawn yet: it
is nowhere until it is.

**Parameters**

- `name`: `string`. Capitals or not
- `options`: `table?`. `onEnter` and `onLeave`

**Returns**

- The zone, always

**Example**

```lua
local turf = XEL.zones.named("turf-1")
XEL.registerCommand("turf", {}, function(ctx)
	ctx.reply(if turf.kind then "It is on the map." else "Staff haven't drawn it: /zone")
end)
```

### zones.names

```luau
XEL.zones.names(): ({ string }?, string?)
```

Waits. The names of every zone staff drew, in order. With it a script takes all those whose name begins alike.

**Returns**

- A list of names

**Example**

```lua
local turfs = {}
XEL.on("ready", function()
	for _, name in XEL.zones.names() or {} do
		if name:sub(1, 5) == "turf-" and not turfs[name] then
			turfs[name] = XEL.zones.named(name, {
				onEnter = function(player)
					player:notify("Someone's streets.")
				end,
			})
		end
	end
end)
```

`ready` comes again when the core starts again: `turfs` keeps those there are already from being followed twice.

## Zones made by a script

[`XEL.zones.poly`](shared/functions.md#zonespoly), [`XEL.zones.box`](shared/functions.md#zonesbox) and
[`XEL.zones.sphere`](shared/functions.md#zonessphere) make one from coordinates. It belongs to your resource, isn't saved,
and goes when the resource stops. `/coords` says where you stand.

```lua
local pit = XEL.zones.box({
	from = { x = 120.5, y = -40, z = 12 },
	to = { x = 150, y = -12.5, z = 12 },
	onEnter = function(player)
		player:notify("Hard hats only.", "warning")
	end,
})
```

They exist in the player's game too, for that player alone: a sound, a text on the screen. What is worth something
(money, items, who may do what) is decided with a zone on the server. The staff's zones aren't sent to games.
