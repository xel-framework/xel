# Places

A place is a point on the map where players press a key: a bank, a garage, a shop. You put them down in
game, where you stand, so nobody needs to know a coordinate. Players who can use a place see it on their
map, and see what the key does when they are close.

Owners: start here. Script authors: the functions are [further down](#for-scripts).

## The menu

Type `/place` alone in the game. It lists what your server has, the way players know it:

- **What's missing**, at the top: every point still missing, everywhere. Pick one to put it where you stand.
- **Each job** of [`config/jobs.luau`](./configuration/jobs.md) that needs points, such as `Police  2/3`: points
  there, points needed. A check mark when nothing is missing, a warning sign and the names of what is missing otherwise.
- **Each service**: banks, garages and vehicles, fuel, shops, clothes, hospital, prison, driving school, fishing,
  deliveries, casino, job centre, farm jobs.

Inside, one line per kind of point, with what players do there. Each says how many there are and how far the
nearest is, or **MISSING**. Some are needed: at least one. Others are as many as you like (ATMs, fuel stations,
fishing spots, slot machines): they show their count, never a warning.

In a job, the lines are what that job needs, already tied to it: **Duty** (on and off duty), **Armoury** (its
equipment, if [`xel_jobs`](../addons/xel_jobs.md) has a list for it), **Company office**, **Service vehicles** (if
`xel_jobs` has a fleet for it) and where those appear. The car dealer's has its **showroom** (`dealership`, where players
buy vehicles; what they buy is stored in a garage, the one its `garage` setting picks or the nearest). Its own **Garage**, for the vehicles people own, is there too, as
many as you like.

Pick a line:

- **Put one here** puts one where you stand, facing where you face. In a job, it is that job's: no question about it.
  The first field is **Name on the map**: what players read on the map and next to the key, such as `Job Center`. It
  starts as the type's own; 32 characters at most. The form is filled in already: that name, the short name, the settings the type has (`stock` for a shop, the next `step`
  of a driving test), the map icon and the ground marker.
- Below are those already there, nearest first: go there, **Duplicate here**, **Name on the map**, change settings, where
  its person stands, map icon, ground marker, move, remove.

**Duplicate here** puts a copy where you stand, facing where you face: the same type, name on the map and settings (its
job, icon, marker, who stands there, stock...). Its short name is the next free number, as for **Put one here**; a
driving test point gets the next `step`; someone standing beside the point stands beside the copy the same way. The menu
stays open: walk to the next pump or ATM and choose it again. A type that leads to another (a garage, then where its
vehicles appear) asks for that one after each copy.

Some points come in pairs, and the menu leads you through: after a garage or an impound, where its vehicles appear; after a jail, its exit; after a driving school, where the test vehicles
wait, then each point of the way, one after another until you choose **Later**. A garage asks for one parking spot after
another: walk to each, **One more here**, and **That's all** at the last. Later, the garage's own menu has a line that
says how many it has and adds some. Walk there, face the way, choose
**Here**.

**Map icon**: as its type, none (the place isn't on the map), or one you type: a name such as `blip_marker_star`, or a
code such as `0x6BFA7A8B`. Find them on the [blips page](blips.md): click one to copy its name. Anything else is refused,
and the place keeps its icon. Then its [colour](blips.md#colours). In the form of **Put one here**, the same field:
empty for its type's, `none`, a name or a code. With [`xel_decor`](../addons/xel_decor.md), **Pick it from the pictures**
begins with **Your own pictures**, and their names can be typed too.

**Decor**, with [`xel_decor`](../addons/xel_decor.md): objects that stand around the place, from a map file, such as a shop
counter or a market stall. They move, turn and go with the place, and a duplicate has them too.

**Who sees its map icon**: as usual (everyone, or its job only when it has a `job`), everyone, this job only, or nobody
but staff. Using the place still follows its `job`: a company's showroom can show to everyone, an armoury stays the
police's.

**Someone standing there**: as usual (shops, clothes shops and dealerships have someone, other places nobody), nobody, or
someone. **Their model**: a name of [`config/peds.luau`](./configuration/peds.md) or a hash; empty, one chosen at random
among [`people`](configuration/main.md#people) of the config, always the same at that place. Both are in the form of
**Put one here** and of **Change its settings**. **Where they stand**, a line of each place's menu: on the point, facing
its way, or **Here, facing my way**: where you stand now, up to 30 metres from the point, such as behind a counter. A place
with nobody gets someone at random then. They move and turn with the place.

**Ground marker**: as usual, none, a column, an arrow or a pink column; its colour; small, normal or large.
[`markers`](configuration/main.md#markers) in the config gives the usual ones. Pink columns and colours other than
red, blue, green, yellow and white haven't been seen in the game yet: the menu says so.

All of it is kept in the place's settings: it stays after a restart, and goes with the place.

**All places, nearest first**, at the bottom, lists every place.

### The city's shops

**The city's shops**, in the same menu, puts down all the shops of a kind at once, where the city itself has them: stores, banks,
clothes shops, barbers, tattoo parlours, gun shops, jewellers, pawn shops, electronics shops, petrol stations and garages for repairs.
With [`xel_grow`](../addons/xel_grow.md#sellers), its sellers too, as one set: garden shops, hardware shops, seed dealers and chemists.

- Pick a kind, then **Put down the missing**. A shop with a place of the same sort within 30 metres is left as it is, so
  what you put down by hand stays, and choosing it again only fills what is missing.
- They are places like any other: move one to its counter, change what it sells, remove it.
- Banks, jewellers and pawn shops are few: the city marks the middle of the building, at times its roof. Only those where a
  player was seen to stand well are in the list, and they reach 5 metres around. Put the others down by hand.
- Stores, barbers, tattoo parlours and gun shops are where a customer stands, inside, with the city's own people behind the counter.
  So nobody of XEL's stands there: that person would be in the way. **Change its settings** gives a place someone.
- Clothes shops are in the middle of the clothes, and reach all around the shop: the button is in front of the player, wherever they
  stand in it. The game's own buttons on the clothes there are hidden (`hidePrompts` in the config), so put these shops down: until
  then nobody can change clothes in them. The console says so when `xel_core` starts.
- The sellers of `xel_grow` are where the city has that trade: a nursery, a tool shop, a supplies yard, with somebody of XEL's at each.
  The seed dealers and the chemists stand out of the way and are not on the map. Remove those you don't want.
- **Remove those put down from here** takes away that kind again, those you moved or changed too, and never the ones put down by hand.
- A kind only shows while its resource runs (`xel_banking` for banks).

From the console: `place city` says how many there are, `place city store` puts the stores down, `place city store remove`
takes them away.

Where they are is in `xel_core/config/cityshops.luau`: remove a line for a shop you never want, or add a kind of your own.
Its settings are read when `xel_core` starts.

| In a kind of `Config.cityShops` | Type | What it does |
|---|---|---|
| `id` | string | What the command calls it |
| `type` | string | The [type](#types) of place each becomes |
| `data` | table | The settings each gets, as with `/place set` |
| `at` | list | `{ x, y, z }` for each, where a player stands. A fourth number is the way its person faces. `type = "..."` in one: its own type, in a kind of several |
| `person` | boolean | `true`: whoever the type has stands there. Without it nobody of XEL's does |

## Putting one down with commands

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
| `/place city [kind] [remove]` | [The city's own shops](#the-citys-shops) of a kind, all at once |
| `/place` | [The menu](#the-menu); from the console, the types that exist on this server |

To move or rename a place, use [the menu](#the-menu). Two places of the same type can't have the same
name.

## Types

| Type | From | What players do there |
|---|---|---|
| [`bank`](../addons/xel_banking.md#places) | `xel_banking` | Deposit, withdraw, transfer, see their movements |
| [`atm`](../addons/xel_banking.md#places) | `xel_banking` | Deposit and withdraw, up to a limit |
| [`garage`](../addons/xel_garage.md#places) | `xel_garage` | Store their vehicle, take one out |
| [`impound`](../addons/xel_garage.md#places) | `xel_garage` | Pay to get a vehicle back |
| [`vehiclespawn`](../addons/xel_garage.md#places) | `xel_garage` | Nothing: it says where vehicles appear |
| [`showroom`](../addons/xel_shops.md#the-showroom) | `xel_shops` | Nothing: it says where a dealership shows its vehicles |
| [`driving_school`](../addons/xel_school.md#opening-a-school) | `xel_school` | Pass the theory test, then a driving test |
| [`driving_check`](../addons/xel_school.md#opening-a-school) | `xel_school` | No key: a point on the way of the driving test |
| [`driving_start`](../addons/xel_school.md#opening-a-school) | `xel_school` | No key: where the test vehicles wait |
| [`fuel`](../addons/xel_fuel.md#pumps-of-your-own) | `xel_fuel` | Fill their tank, buy a jerrycan |
| [`repair_shop`](../addons/xel_repair.md#the-workshop) | `xel_repair` | Have their vehicle repaired, by a mechanic if there is one. Mechanics open their [job sheet](../addons/xel_mechanic.md) there |
| [`shop`](../addons/xel_shops.md#places) | `xel_shops` | Buy items |
| [`clothing`](../addons/xel_clothing.md) | `xel_clothing` | Try clothes on and buy them |
| [`barber`](../addons/xel_character.md#barbers-and-tattoo-parlours) | `xel_character` | Hair, beard, make-up and nails, for a price |
| [`tattoo`](../addons/xel_character.md#barbers-and-tattoo-parlours) | `xel_character` | Tattoos, for a price |
| [`dealership`](../addons/xel_shops.md#places) | `xel_shops` | Buy vehicles. In `/place`, under the car dealer too |
| [`office`](../addons/xel_society.md#places) | `xel_society` | Run their company |
| [`duty`](../addons/xel_jobs.md#places) | `xel_jobs` | Go on or off duty |
| [`armoury`](../addons/xel_jobs.md#places) | `xel_jobs` | Take equipment for their job |
| [`fleet`](../addons/xel_jobs.md#service-vehicles) | `xel_jobs` | Take a service vehicle of their job, or put it back |
| [`jail`](../addons/xel_jail.md#places) | `xel_jail` | Serve a sentence |
| [`jail_exit`](../addons/xel_jail.md#places) | `xel_jail` | Nothing: it says where they come out |
| [`fishing`](../addons/xel_fishing.md#places) | `xel_fishing` | Fish, with a rod |
| [`fish_market`](../addons/xel_fishing.md#places) | `xel_fishing` | Sell their fish |
| [`grow_garden`](../addons/xel_grow.md#sellers) | `xel_grow` | Buy pots, water and fertiliser |
| [`grow_seeds`](../addons/xel_grow.md#sellers) | `xel_grow` | Buy seeds |
| [`grow_hardware`](../addons/xel_grow.md#sellers) | `xel_grow` | Buy drying tables, benches, stoves and mixers |
| [`grow_chemist`](../addons/xel_grow.md#sellers) | `xel_grow` | Buy ingredients |
| [`grow_grocer`](../addons/xel_grow.md#sellers) | `xel_grow` | Buy herbs and spices, without `xel_shops` |
| [`grow_supplier`](../addons/xel_grow.md#places) | `xel_grow` | Buy seeds, pots, water, fertiliser, drying tables, all in one |
| [`grow_buyer`](../addons/xel_grow.md#places) | `xel_grow` | Sell weed, coke, meth and pills |
| [`lab_supplier`](../addons/xel_grow.md#places) | `xel_grow` | Buy chemicals, additives, benches, stoves and mixers, all in one |
| [`locker`](../addons/xel_housing.md#a-weapon-locker-for-all) | `xel_housing` | Put their weapons away, and take them again |
| [`casino_cage`](../addons/xel_casino.md#the-games) | `xel_casino` | Buy chips, cash them in |
| [`casino_roulette`](../addons/xel_casino.md#roulette) | `xel_casino` | Play roulette with everyone at the table |
| [`casino_blackjack`](../addons/xel_casino.md#blackjack) | `xel_casino` | Play blackjack, five seats |
| [`casino_slots`](../addons/xel_casino.md#slot-machines) | `xel_casino` | Play a slot machine |
| [`casino_wheel`](../addons/xel_casino.md#the-wheel-of-fortune) | `xel_casino` | Spin the wheel of fortune, once a day |
| [`delivery`](../addons/xel_delivery.md#places) | `xel_delivery` | Take a round of parcels, or bring it back |
| [`farm`](../addons/xel_farm.md#places) | `xel_farm` | Begin a job made with `/farm`. `/farm` puts these down itself |
| [`jobcenter`](../addons/xel_jobcenter.md#places) | `xel_jobcenter` | Take a public job, or apply to a company |
| [`robbery`](../addons/xel_robbery.md#places) | `xel_robbery` | Nothing with the key: they hold up its clerk with a gun |
| [`robbery_spot`](../addons/xel_robbery.md#places) | `xel_robbery` | No key: a register, a case, a safe or a vault, worked during a robbery |
| [`fence`](../addons/xel_robbery.md#places) | `xel_robbery` | Sell what robberies give (marked bills too), for dirty money |
| [`hospital`](#hospital) | `xel_core` | Nothing: it says where people wake up |

A type exists once its resource has started. Without that resource, its places stay saved but players don't see them.
If you stop the resource while people play, its places stay on their map until the next restart, and do nothing.

### hospital

Shows nothing to players. Someone who goes down and gives up wakes up at the nearest one. Without any, they
wake up where they lie. Put one in front of each hospital: `/place add hospital main`.

## Settings any place can have

| Setting | What it does | Example |
|---|---|---|
| `job` | Only people with this job see it and can use it | `/place set 4 job police` |
| `gang` | The same for a gang | `/place set 9 gang causeway` |
| `radius` | How close one must be, in metres. Give a number | `/place set 4 radius 5` |
| `ped` | Who stands there: a name of [`config/peds.luau`](./configuration/peds.md), a hash, `random` (one of [`people`](configuration/main.md#people), always the same at that place) or `none`. Shops and dealerships have someone unless you write `none`; where the game has its own clerk, that one is there instead. Needs platform build 193 | `/place set 4 ped s_m_x_aa_shopkeeperbodega_00` |
| `pedAt` | Where they stand, when not on the point: `{x, y, z, heading}`, 30 metres from the point at most. Set with **Where they stand** in [the menu](#the-menu) | |
| `icon` | Its icon on the map, instead of its type's: a [name](blips.md), or that of [a picture of your own](../addons/xel_decor.md#your-own-pictures) | `/place set 4 icon blip_store_gun` |
| `colour` | The [colour](blips.md#colours) of that icon | `/place set 4 colour red` |
| `blip` | `none`: not on the map | `/place set 4 blip none` |
| `seen` | Who sees its icon: `everyone`, `job` (its job only: the usual when it has a `job`) or `staff`. Who may use it doesn't change | `/place set 4 seen everyone` |
| `marker` | Its mark on the ground: `none`, `cylinder`, `chevron` or `pink_cylinder` | `/place set 4 marker none` |
| `markerColour` | The colour of that mark: `red`, `blue`, `green`, `yellow`, `white`, or another colour name of the game | `/place set 4 markerColour red` |
| `decor` | What stands around it: the name of one of [`xel_decor`](../addons/xel_decor.md#objects-around-a-place) | `/place set 4 decor stall` |
| `markerSize` | `small`, `normal` or `large`, times [`markers.scale`](configuration/main.md#markers) | `/place set 4 markerSize small` |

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
| `heading` | number | For a `vehiclespawn` or a `showroom`: the way vehicles face, in degrees |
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
  `{id, type, name, label, x, y, z, heading, radius, data, marked}`

| In `def` | Type | Meaning |
|---|---|---|
| `label` | string | The name on the map, for places that have none of their own |
| `prompt` | string | What the player reads next to the key |
| `radius` | number | Metres, 0.5 to 50. 2 unless you say otherwise |
| `ped` | string | Who stands at such a place, unless the place has its own. Nobody if you leave it out |
| `counter` | boolean | `true`: where the game has a person of its own behind that counter, within 1.6 metres of yours, theirs stays and yours isn't shown while the player is near. The place's button is on theirs. For shops: the game's robberies need its own clerk. After platform build 198; before it both stand there |
| `icon` | string | The game's own [icon](blips.md) on the map. One place can have another: `/place set <number> icon <name>` |
| `colour` | string | The [colour](blips.md#colours) of that icon. One place can have another: `/place set <number> colour <name>` |
| `blip` | boolean | `false`: not on the map |
| `hidden` | boolean | `true`: no key, no mark. A point that scripts look up |
| `quiet` | boolean | `true`: someone may stand there, but there is no key and, unless an admin gives one, no mark on the ground. For a resource that offers its own prompt there, only to some players or at some times (`xel_robbery`'s counters) |
| `mapOnly` | boolean | `true`: only a mark on the whole map, seen wherever the player is. No key, nothing on the ground, no one standing there. The staff's [blips](blips.md#blips-made-in-game) are such places |
| `fields` | table | `{name = "what it does"}`: settings to tell admins about when they put one down. Ending with a list, as in `"what it sells: general, hardware"`, makes it a choice in the menu. Ending with a type in brackets, as in `"where they go: <garage>"`, makes it a choice of the places of that type, by name |
| `description` | string | What players do there, in one line, for the menu of `/place` |
| `next` | string | A type the menu offers right after one of these, with the same name. `xel_garage`'s garages have `"vehiclespawn"`. In the menu it is needed once there is one of these |
| `optional` | boolean | `true`: as the `next` of another type, it is offered in the menu but never shown as missing. `xel_shops`' `showroom` has it |
| `series` | boolean | For a type that comes after another (its `next`): several go with one place, called `north`, `north-2`, `north-3`. The menu asks for one more until they are done. `xel_garage`'s `"vehiclespawn"` has it |
| `group` | string | The service the menu shows it under: `banks`, `garages`, `fuel`, `repair`, `shops`, `clothes`, `hospital`, `prison`, `school`, `fishing`, `delivery`, `casino`, `jobcenter`, `farm`, or a name of your own. Without it and without `jobs`: under Other |
| `need` | boolean | `true`: a server needs at least one, and the menu says when there is none. Else: as many as they like |
| `retired` | boolean | `true`: the menu and the lists of types don't offer one, unless the server has some already, which go on as before. `/place add` still takes the name. For a type that others have replaced |
| `jobs` | boolean, string or table | Tied to jobs: the menu shows it in each job, and one put down there gets that `job`. `true`: every job needs one. A list of job names: those need one. `"optional"`: every job may have some |
| `except` | table | Job names that never need one, with `jobs = true` |
| `public` | boolean | With `jobs`: the job's own, yet open to everyone, so the menu doesn't set its `job`. `xel_shops`'s dealerships have it |
| `duty` | boolean | With `jobs`: where a job goes on duty. A job with [`duty = false`](configuration/jobs.md#settings) doesn't need one. `xel_jobs`'s duty points have it |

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

### placePose

```luau
XEL.placePose(id: number, act: string?): (true?, string?)
```

Waits. Has the person who stands at a place raise their hands (`"hands_up"`), cower (`"cower"`), or stand again
(`"stand"` or nil), in the game of every player near it. Their game does it on the platform after build 196 (`peds.act`);
before it, they stand as always. It lasts until you change it, the place goes, or the server restarts: let them stand
when you are done. A place without anyone standing there keeps it for when it has someone. The
[`placeAimed`](server/events.md#placeaimed) event says when someone points a gun at that person.

**Parameters**

- `id`: `number`. The place's number
- `act`: `string?`. `"hands_up"`, `"cower"`, `"stand"` or nil

**Returns**

- `true`, or `nil` and a reason

**Reasons:** `not_found`, `unknown_pose`

**Example**

```lua
XEL.on("placeAimed", function(player, place)
	if place.type == "shop" then
		XEL.placePose(place.id, "hands_up")
		XEL.thread(function()
			XEL.wait(10000)
			XEL.placePose(place.id, "stand")
		end)
	end
end)
```

### getPlaces

```luau
XEL.getPlaces(type: string?): ({ Place }?, string?)
```

Waits. The places of a type, or all of them, each as `fn` of [`registerPlaceType`](#registerplacetype) gets it, without
`radius`. `marked` is `true` where players see a mark on the ground (or someone standing): a resource that draws marks of
its own leaves that spot to it.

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
