# Shared functions

Small tools that work the same on the server and in the player's game.

## Waiting

[How waiting works](../../getting-started/scripting.md#waiting) is explained in the guide.

### thread

```luau
XEL.thread(fn: (...) -> (), ...: any)
```

Runs a function so that it may wait. Everything that isn't called by XEL needs it: a timer, an event or a
command of the platform, the top of your file. An error inside is written in the console.

**Parameters**

- `fn`: `function`. What to run
- `...`: `any`. Its arguments

**Example**

```lua
set_interval(60000, function()
	XEL.thread(function()
		XEL.wait(500)
		print("half a second later")
	end)
end)
```

### wait

```luau
XEL.wait(ms: number)
```

Waits a while. Only inside a thread.

**Parameters**

- `ms`: `number`. Thousandths of a second

**Example**

```lua
XEL.on("playerLoaded", function(player)
	XEL.wait(5000)
	print("five seconds later")
end)
```

### await

```luau
XEL.await(start: (resolve: (...any) -> ()) -> ()): ...any
```

Turns a function that calls back into one that waits.

**Parameters**

- `start`: `function`. Begins the work, and calls `resolve(...)` when it is done

**Returns**

- What `resolve` was given

**Example**

```lua
-- The platform's database, without callbacks. (Its own `db.all.await` doesn't work inside XEL's threads.)
local function db_all(sql, values)
	return XEL.await(function(resolve)
		db.all(sql, values, resolve)
	end)
end
```


## Language

### language

```luau
XEL.language(own: string?): string
```

The server's language, such as `"en"` or `"fr"`. On the server it is known once the core has answered: before
that it is `"en"`.

**Parameters**

- `own`: `string?`. The language your own config asks for, if it names one: it wins

**Example**

```lua
local words = { en = { hi = "Hello" }, fr = { hi = "Bonjour" } }

XEL.registerPlaceType("greeter", {
	-- A function: asked once the language is known.
	prompt = function()
		return (words[XEL.language()] or words.en).hi
	end,
}, function(player)
	player:notify((words[XEL.language()] or words.en).hi)
end)
```

### texts

```luau
XEL.texts(all: { [string]: { [string]: any } }, own: string?): { say: any, why: any, get: any }
```

The texts of your config, in the server's language. A line that a translation lacks comes from `en`.

**Parameters**

- `all`: `table`. The texts of each language, by its code: `{ en = {...}, fr = {...} }`
- `own`: `string?`. The language your own config asks for, if it names one: it wins

**Returns**

- A table with three functions. Each looks up the language again, so you can call `XEL.texts` at the top of your file:
  - `say(key, values?)`: a line, with each `{name}` in it replaced by `values.name`. A line that is nowhere is its own key
  - `why(reason)`: the core's short [reason](../reasons.md) in words, from the list `reasons` of your texts. One that isn't
    there gives the line `other` of that list, and the console says which it was
  - `get(key, id?)`: what is under that key as you wrote it, such as a list, or the line `id` of that list. `nil` if there is none

This is one language for the whole server. The platform's own `t_for` speaks to each player in theirs, from files of its own.

**Example**

```lua
-- Most often this table is in config.luau.
local TEXT = {
	en = {
		sold = "Sold for {price}.",
		reasons = { no_room = "Your pockets are full.", other = "That didn't work." },
	},
	fr = {
		sold = "Vendu pour {price}.",
		reasons = { no_room = "Vos poches sont pleines.", other = "Ça n'a pas marché." },
	},
}
local words = XEL.texts(TEXT)

XEL.registerUsableItem("voucher", function(player, item)
	local ok, reason = player:exchange({ take = { { name = "voucher", count = 1, slot = item.slot } }, money = 20 }, "Voucher")
	player:notify(if ok then words.say("sold", { price = XEL.money(20) }) else words.why(reason))
end)
```

## Numbers and text

### int

```luau
XEL.int(value: any, min: number?, max: number?): number?
```

A whole number within limits. For anything a player typed or sent.

**Parameters**

- `value`: `any`. A number, or text that holds one
- `min`: `number?`. The smallest allowed
- `max`: `number?`. The largest allowed

**Returns**

- The number, or `nil` if it isn't a whole one within the limits

**Example**

```lua
print(XEL.int("12", 1, 20), XEL.int("1.5"), XEL.int(99, 1, 20)) -- 12  nil  nil
```

### money

```luau
XEL.money(n: number): string
```

An amount as people read it, with the server's currency.

**Parameters**

- `n`: `number`. The amount

**Returns**

- Such as `"$1,234,567"`

**Example**

```lua
print(XEL.money(1234567))
```

### comma

```luau
XEL.comma(n: number): string
```

A number with commas.

**Parameters**

- `n`: `number`. The number. Decimals are cut off

**Returns**

- Such as `"1,234,567"`

**Example**

```lua
print(XEL.comma(1234567))
```

### trim

```luau
XEL.trim(text: string): string
```

A text without the spaces at both ends.

**Parameters**

- `text`: `string`. The text

**Returns**

- The text

**Example**

```lua
print("[" .. XEL.trim("  hello ") .. "]") -- [hello]
```

### cleanText

```luau
XEL.cleanText(text: any, min: number, max: number): string?
```

What a player typed, fit to keep or to show to others: on one line, without spaces at its ends, and neither too short nor
too long. A new line, a tab or any other control character becomes a space.

**Parameters**

- `text`: `any`. What came from the player
- `min`: `number`. The fewest letters. With `0`, nothing typed gives `""`, and `nil` only means that it is too long
- `max`: `number`. The most letters. They are counted as letters, not as bytes

**Returns**

- The text, or `nil` if it isn't text or doesn't fit

**Example**

```lua
XEL.registerCommand("motto", { playersOnly = true, args = { { name = "text", type = "text" } } }, function(ctx, args)
	local motto = XEL.cleanText(args.text, 3, 60)
	if not motto then
		return ctx.reply("From 3 to 60 letters.")
	end
	ctx.player:setMeta("motto", motto)
end)
```

## Places and distance

### distance

```luau
XEL.distance(a: Point?, b: Point?): number
```

Metres between two points.

**Parameters**

- `a`: `point`. `{x, y, z}`. A place works
- `b`: `point`. The same

**Returns**

- The distance. Infinity (`math.huge`) if one of them is missing

**Example**

```lua
print(XEL.distance({ x = 0, y = 0, z = 0 }, { x = 3, y = 4, z = 0 })) -- 5
```

### nearest

```luau
XEL.nearest(list: { any }?, at: Point?, reach: number?, fits: ((item: any, distance: number) -> boolean)?): (any, number?)
```

The nearest of a list of points. For players, see [`nearestPlayer`](../server/functions.md#nearestplayer).

**Parameters**

- `list`: `table`. Places, or anything else with `x`, `y` and `z`. A table by name works too
- `at`: `point`. From where
- `reach`: `number?`. That many metres at most
- `fits`: `function?`. `fits(item, distance)`: only those it answers `true` for

**Returns**

- The one of the list, and its distance. `nil` if there is none

**Example**

```lua
XEL.registerCommand("bank", { playersOnly = true }, function(ctx)
	local bank, far = XEL.nearest(XEL.getPlaces("bank"), ctx.player:position())
	ctx.reply(bank and `{bank.label}, {math.floor(far)} m from here.` or "There is no bank.")
end)
```

### direction

```luau
XEL.direction(from: Point?, to: Point?): number?
```

Which way something is, as a number for your own words.

**Parameters**

- `from`: `point`. Where one stands
- `to`: `point`. Where it is

**Returns**

- `1` for north, `2` for north-east, and so on clockwise to `8`, north-west. `nil` if one of them is missing

**Example**

```lua
local WAYS = { "north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west" }
print(WAYS[XEL.direction({ x = 0, y = 0, z = 0 }, { x = 50, y = 50, z = 0 })]) -- north-east
```

## Zones

Areas, and who goes in and out of them. [Zones](../zones.md) explains them, what a zone has, and how to use those that
staff draw. Here, one from coordinates.

Common to the three below:

- `name`: `string?`. For you: it comes back as `zone.name`
- `onEnter`: `function(player, zone)?`. Someone came in. In the player's game, `player` is `XEL.player`
- `onLeave`: `function(player, zone, why)?`. They went out: `why` is `"moved"`, `"left"` or `"removed"`

### zones.poly

```luau
XEL.zones.poly(def: { points: { Point }, bottom: number?, top: number?, name: string?, onEnter: any?, onLeave: any? }): (Zone?, string?)
```

A zone of any shape, from its corners.

**Parameters**

- `def`: `table`
  - `points`: 3 to 64 corners `{x, y, z}`, in order, all the way round, either way
  - `bottom`, `top`: heights. Without them, from 2 metres under the lowest corner to 4 over the highest. Corners may
    have no `z` if you give both

**Returns**

- The zone

**Reasons:** `invalid_zone`, `crossing_sides`

**Example**

```lua
local pier = XEL.zones.poly({
	points = { { x = 0, y = 0 }, { x = 40, y = 5 }, { x = 38, y = 20 }, { x = 2, y = 18 } },
	bottom = 0,
	top = 12,
})
print(pier ~= nil and pier:contains({ x = 20, y = 10, z = 3 })) -- true
```

### zones.box

```luau
XEL.zones.box(def: { from: Point, to: Point, bottom: number?, top: number?, name: string?, onEnter: any?, onLeave: any? }): (Zone?, string?)
```

A rectangle whose sides go north-south and east-west. For one at an angle, use `poly`.

**Parameters**

- `def`: `table`
  - `from`, `to`: two opposite corners
  - `bottom`, `top`: as for `poly`: the `z` of the corners aren't its floor and its top

**Returns**

- The zone, a `"poly"` of 4 corners

**Reasons:** `invalid_zone`, `crossing_sides` (it has no width)

**Example**

```lua
XEL.zones.box({
	from = { x = 0, y = 0, z = 10 },
	to = { x = 20, y = 30, z = 10 },
	onEnter = function(player, zone)
		print("in")
	end,
})
```

### zones.sphere

```luau
XEL.zones.sphere(def: { x: number, y: number, z: number, radius: number, name: string?, onEnter: any?, onLeave: any? }): (Zone?, string?)
```

Everything within `radius` metres of a point, above and below too.

**Parameters**

- `def`: `table`
  - `x`, `y`, `z`: its centre
  - `radius`: metres, 0.1 or more

**Returns**

- The zone

**Reasons:** `invalid_zone`

**Example**

```lua
local fire = XEL.zones.sphere({ x = 12, y = 40, z = 9, radius = 6 })
print(fire ~= nil and fire:contains({ x = 12, y = 44, z = 9 })) -- true
```

### zones.crosses

```luau
XEL.zones.crosses(points: { Point }, open: boolean?): boolean
```

Whether the sides through these corners cross, touch or turn back on themselves. `poly` refuses those.

**Parameters**

- `points`: `table`. The corners, in order
- `open`: `boolean?`. `true`: without the side from the last corner to the first, for a shape that isn't finished

**Returns**

- `true` if they do

**Example**

```lua
local bow = { { x = 0, y = 0 }, { x = 10, y = 10 }, { x = 10, y = 0 }, { x = 0, y = 10 } }
print(XEL.zones.crosses(bow)) -- true
```
