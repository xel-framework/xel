# Places

A place is a point on the map where players press a key: a bank, a garage, a shop. You put them down in
game, where you stand, so nobody needs to know a coordinate. Players who can use a place see it on their
map, and see what the key does when they are close.

Owners: start here. Script authors: the functions are [further down](#for-scripts).

## Putting one down

1. Stand where you want it.
2. Type `/place add <type> <name> [label]`. The type is one of the table below. The name is yours, in one
   word. The label is what players read on the map; without it, the type's own.
3. The answer gives the number of the place, and the settings it can have.
4. Change a setting with `/place set <number> <setting> <value>`.

```text
/place add shop harbour Harbour store
/place set 3 stock hardware
```

It works at once, for everyone, and stays after a restart.

| | |
|---|---|
| `/place list [type]` | Every place with its number |
| `/place goto <number>` | Takes you there |
| `/place set <number> <setting>` | Without a value: removes the setting |
| `/place remove <number>` | Removes the place |
| `/place` | The types that exist on this server |

To move or rename a place, remove it and put it down again. Two places of the same type can't have the same
name.

## Types

| Type | From | What players do there |
|---|---|---|
| [`bank`](../addons/xel_banking.md#places) | `xel_banking` | Deposit, withdraw, transfer, see their movements |
| [`atm`](../addons/xel_banking.md#places) | `xel_banking` | Deposit and withdraw, up to a limit |
| [`garage`](../addons/xel_garage.md#places) | `xel_garage` | Store their vehicle, take one out |
| [`impound`](../addons/xel_garage.md#places) | `xel_garage` | Pay to get a vehicle back |
| [`dealerdelivery`](../addons/xel_garage.md#places) | `xel_garage` | Collect a new vehicle |
| [`vehiclespawn`](../addons/xel_garage.md#places) | `xel_garage` | Nothing: it says where vehicles appear |
| [`driving_school`](../addons/xel_school.md#opening-a-school) | `xel_school` | Pass the theory test, then a driving test |
| [`driving_check`](../addons/xel_school.md#opening-a-school) | `xel_school` | No key: a point on the way of the driving test |
| [`driving_start`](../addons/xel_school.md#opening-a-school) | `xel_school` | No key: where the test vehicles wait |
| [`fuel`](../addons/xel_fuel.md#pumps) | `xel_fuel` | Fill their tank, buy a jerrycan |
| [`repair_shop`](../addons/xel_repair.md#the-workshop) | `xel_repair` | Have their vehicle repaired, by a mechanic if there is one. |
| [`shop`](../addons/xel_shops.md#places) | `xel_shops` | Buy items |
| [`clothing`](../addons/xel_clothing.md) | `xel_clothing` | Try clothes on and buy them |
| [`dealership`](../addons/xel_shops.md#places) | `xel_shops` | Buy vehicles |
| [`office`](../addons/xel_society.md#places) | `xel_society` | Run their company |
| [`duty`](../addons/xel_jobs.md#places) | `xel_jobs` | Go on or off duty |
| [`armoury`](../addons/xel_jobs.md#places) | `xel_jobs` | Take equipment for their job |
| [`fishing`](../addons/xel_fishing.md#places) | `xel_fishing` | Fish, with a rod |
| [`fish_market`](../addons/xel_fishing.md#places) | `xel_fishing` | Sell their fish |
| [`delivery`](../addons/xel_delivery.md#places) | `xel_delivery` | Take a round of parcels, or bring it back |
| [`hospital`](#hospital) | `xel_core` | Nothing: it says where people wake up |
| [`spawn`](#spawn) | `xel_core` | Nothing: it says where new characters start |
| [`safezone`](#safezone) | `xel_core` | Nobody is hurt there |

A type exists once its resource has started. Without that resource, its places stay saved but players don't see them.
If you stop the resource while people play, its places stay on their map until the next restart, and do nothing.

### hospital

Shows nothing to players. Someone who goes down and gives up wakes up at the nearest one, or at another
hospital place within 100 metres of it, at random, a free one first: put several by the same hospital so
people don't land on each other (`/place add hospital main1`, `main2`...). Without any, they wake up where they
lie.

### spawn

Shows nothing to players. A new character starts at one of them (several close together: one at random), and
so does someone whose last spot can't be reached (under the map, a building that never loads). A downed
player can pay `death.fee` to get up at the nearest. Without any, `/setspawn` or `characters.spawn` is used.

### safezone

A circle on the map, at any height: `/place add safezone city`, then `/place set <number> radius 60` (5 to 1000
metres). Every hit on a player who stands in one, or from a player who does, is cancelled by the server (cars
too); weapons still work there, for games. Players are told when they come in and go out, and a badge stays
on screen meanwhile.

## Settings any place can have

| Setting | What it does | Example |
|---|---|---|
| `job` | Only people with this job see it and can use it | `/place set 4 job police` |
| `gang` | The same for a gang | `/place set 9 gang causeway` |
| `radius` | How close one must be, in metres. Give a number | `/place set 4 radius 5` |
| `ped` | Who stands there: a name of [`config/peds.luau`](./configuration/peds.md), a hash, or `none`. Shops and dealerships have someone unless you write `none`. They look the way you looked when you put the place down. Needs FasterMP build 193 | `/place set 4 ped s_m_x_aa_shopkeeperbodega_00` |

The settings that belong to one type (`stock`, `category`, `grade`, ...) are on the page of its resource.

## In the config instead

Places can also be written in [`xel_core/config/places.luau`](#configplaces). That is useful to copy a map
from one server to another. Those have a number below zero, and `/place` can't change or remove them.

### Config.places

```lua
Config.places = {
	{ type = "bank", name = "central", label = "Central bank", x = 12.5, y = -40.2, z = 9.1 },
	{ type = "office", name = "police", x = 80.0, y = 5.5, z = 9.0, data = { job = "police" } },
}
```

| In a place | Type | What it does |
|---|---|---|
| `type` | string | Needed. One of the types above |
| `name` | string | A name of your own, different from the others of the same type |
| `label` | string | The name on the map. Without it, the type's |
| `x`, `y`, `z` | number | Needed. Stand there and type [`/coords`](commands.md#coords) |
| `heading` | number | For a `vehiclespawn`: the way vehicles face, in degrees |
| `data` | table | The settings that `/place set` would give |

## For scripts

Your resource says what kinds of place exist and what happens there. Admins decide where.

### registerPlaceType

```luau
XEL.registerPlaceType(type: string, def: PlaceDef, fn: (player, place) -> ())
```

Makes a kind of place.

When your function runs, the server has already checked that the player is close, not down, and has the
place's `job` or `gang` if it has one. If two resources register the same type, both functions run: give yours a
name nobody else uses.

**Parameters**

- `type`: `string`. Up to 40 letters, digits, `-` or `_`
- `def`: `table`. See below
- `fn`: `function`. `fn(player, place)`, when a player presses the key. You can wait inside. `place` is
  `{id, type, name, label, x, y, z, heading, data}`

| In `def` | Type | Meaning |
|---|---|---|
| `label` | string | The name on the map, for places that have none of their own |
| `prompt` | string | What the player reads next to the key |
| `radius` | number | Metres, 0.5 to 50. 2 unless you say otherwise |
| `ped` | string | Who stands at such a place, unless the place has its own. Nobody if you leave it out |
| `icon` | string | The game's own [icon](map-icons.md) on the map. One place can have another: `/place set <number> icon <name>` |
| `blip` | boolean | `false`: not on the map |
| `hidden` | boolean | `true`: no key, no mark. A point that scripts look up |
| `fields` | table | `{name = "what it does"}`: settings to tell admins about when they put one down |

`place.data` holds what `/place set` gave: a number, a text, `true` or `false`. Admins type what they like,
so read it with `tonumber` or `tostring`.

**Example**

```lua
XEL.registerPlaceType("coffeecart", {
	label = "Coffee cart",
	prompt = "Buy a coffee",
	fields = { price = "what a coffee costs (3 without it)" },
}, function(player, place)
	local price = XEL.int(place.data.price, 1) or 3
	local ok, reason = player:buy({ { name = "coffee", count = 1, price = price } }, "cash", place.label)
	player:notify(ok and "Careful, it's hot." or "No coffee: " .. reason)
end)
```

### addPlace

```luau
XEL.addPlace(def: NewPlace): (Place?, string?)
```

Waits. Puts a place down for good: it is saved, and still there after a restart. Calling it at each start is
harmless: from the second time it answers `name_taken`.

**Parameters**

- `def`: `table`. `{type, name, x, y, z, label?, heading?, data?}`

**Returns**

- The place, or `nil` and a reason

**Reasons:** `invalid_place`, `name_taken`

**Example**

```lua
XEL.on("ready", function()
	XEL.addPlace({ type = "coffeecart", name = "pier", x = 10, y = 20, z = 5, data = { price = 4 } })
end)
```

### removePlace

```luau
XEL.removePlace(id: number): (true?, string?)
```

Waits. Removes one.

**Parameters**

- `id`: `number`. Its number

**Returns**

- `true`, or `nil` and a reason

**Reasons:** `not_found`, `in_config`

**Example**

```lua
XEL.registerCommand("nocoffee", { permission = "command.nocoffee" }, function()
	for _, place in XEL.getPlaces("coffeecart") or {} do
		XEL.removePlace(place.id)
	end
end)
```

### getPlaces

```luau
XEL.getPlaces(type: string?): ({ Place }?, string?)
```

Waits. The places of a type, or all of them.

**Parameters**

- `type`: `string?`. The type

**Returns**

- A list of places

**Example**

```lua
XEL.registerCommand("carts", {}, function(ctx)
	for _, place in XEL.getPlaces("coffeecart") or {} do
		ctx.reply(place.name .. ": " .. place.label)
	end
end)
```
