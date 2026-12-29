# xel_housing

Properties that players buy: a house, a flat in a building, a hangar, a convenience store, a clothes shop, a tattoo parlour, or an
area you drew yourself. Staff make them in the game, where they stand, without a file to write.

There is no furniture to put down: a property is a place of the game's own map.

## A new property

1. Stand in front of its door and type [`/property`](#property). You need a staff group with `command.property` (admins have it).
2. Choose **Make one here**, what it is, its name and its price. It is for sale at once.
3. In the menu that follows, walk to where each thing goes and choose its line.

| Line | What it does |
|---|---|
| **Put a for sale sign here** | One of three of the game's own signs, in front of you, its written side towards you. The property is bought there and no longer at its door. It goes once it is bought, and is back when it is for sale again |
| **Put down here: Storage** | Where its storage is opened. In the rooms of its inside too: go in first |
| **Put down here: Wardrobe** | Where clothes and accessories are kept, apart from the rest |
| **Put down here: Weapon locker** | Where weapons, their rounds and their parts are kept: it takes nothing else |
| **Put down here: Garage** | Where its vehicles are put away and come out. Outside only, facing the way they come out, with 5 m free ahead |
| **Put down here: Inside** | Where one arrives when going in. See [Its inside](#its-inside) |
| **Choose a ready-made inside** | Rooms for a door that opens on nothing. See [Ready-made insides](#ready-made-insides) |
| **Doors** | The locks of [`xel_doors`](xel_doors.md) within 40 m. Those chosen open with the property's keys |
| **Zone** | One of those drawn with [`/zone`](../xel_core/zones.md), the ones around its door first. A shop in it counts as the property's |
| **Add flats** | For a building: how many, and their price. Each is bought on its own |
| **Name**, **Price** | The price holds for the next buyer |
| **Put its entrance here** | Moves the door |
| **Owner** | Takes it from its owner. Nothing is paid back, and what was in its storage and its till is out of everyone's reach: the next owner starts with an empty one |
| **Go there**, **Remove it** | A building goes with its flats |

## For players

A property for sale is bought at its sign, whose prompt gives the price, or at its door when it has none. For a building, the sign lists the flats left.

XEL's prompt shows at the door. What it opens depends on who one is:

| | |
|---|---|
| Nobody owns it | **Buy it**, from the bank account or in cash |
| It is theirs | **Go in**, **Keys**, **Sell it back to the city**, **Sell it to someone near**, and the till of a shop |
| They have a key | **Go in**, its storage, its wardrobe, its locker, its garage and its doors |
| Someone else's | **Ring**. Whoever is inside and has a key is asked whether to let them in |

- A key opens everything but the sale, the till and the keys themselves. It is for a character, not an item to lose.
- Selling needs an empty storage, wardrobe, locker and till. All the keys go with the sale.
- Nobody does any of this while down or in handcuffs.
- The garage puts away one's own vehicles within 15 m of it, and brings out those put away there. A vehicle whose garage is no more, as after a
  sale, comes out there too.
- **Property** in the game's phone ([`xel_phone`](xel_phone.md)) lists them, with the money in each till, and what is for sale. Choose one for the way there.
- One's own properties are green on the map, those for sale grey.

## Its inside

Going in takes the player to the point **Inside**, in a world of its own: only those in the same property are there. Ten flats can so
share the same rooms, each with its own people. Whoever leaves the game in there is back at the door the next time, and whoever is taken
more than 80 m away, as to a hospital, is in everyone's world again.

A house whose rooms are behind its real door needs no such point: put a lock on the door and choose it under **Doors**.

## Ready-made insides

A closed building, a flat on the tenth floor: the property is only its door, and the staff choose its rooms in a list, with **Choose a
ready-made inside** in `/property`. There are six: a motel room, a small flat, a flat with two rooms, a large flat, a house and a large
house. They are furnished rooms of the game's, somewhere else on the map. Each property, and each flat of a building, is alone in them.

- The storage and the wardrobe are put down with it, and a weapon locker in the three largest. Take one away and put it elsewhere: go in first.
- One goes out at the point where one came in. Whoever leaves by the real door of these rooms is at the property's own door too.
- Nobody of the game's lives there while a player is in.
- Taking it away takes what was put down in it, and puts out whoever is in there. What is in the storage is kept.

A place that is open in the game needs none of this: lock its doors, and put the points down in it. Both ways stay.

## A private area

A yard, a pier, a piece of land: draw it with [`/zone`](../xel_core/zones.md), make a property of the kind **Private area**, and choose that
zone. Once someone owns it, strangers who come in are told that it is private, and the owner hears that somebody is there, wherever
they are, every five minutes at most. Nobody is stopped: that is for a gate with a lock. It may have a storage, a locker, a garage and the rest.

## A weapon locker for all

`/place add locker` puts down a weapon locker anywhere, such as at a police station: everyone finds their own weapons in it. Give it a
[`job`](../xel_core/places.md) and only that job sees it.

## A shop

A store, a clothes shop or a tattoo parlour brings its owner a part of each sale, in the till: a quarter or so, as `share` says.
What the customer pays doesn't change.

The shop itself is the place that [`/place`](../xel_core/places.md) puts down. It is the property's when it is in the property's zone, or, without a zone,
within 40 m of its entrance. When two properties could have it, the nearest does. A shop that nobody owns works as before.

## Commands

### /property

```text
/property
```

Makes a property where one stands, or changes one of those there are, the nearest first.

**Who may:** `command.property`

## Configuration

`resources/xel_housing/config.luau`. After a change: `restart xel_housing`.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `locale` | string | `nil` | `nil`: the language of `xel_core`. Or one of `Config.text` |
| `accounts` | list | `{ "bank", "cash" }` | What one may pay with |
| `most` | number | `3` | Properties one character may own at once. `0`: as many as they like |
| `keys` | number | `8` | Keys an owner may give, for each property |
| `resale` | number | `0.5` | What the city gives back, as a part of the price paid, or of the city's own price if that is lower. `0`: it buys nothing back |
| `reach` | number | `1.8` | Metres. How close one must be to a point of a property |
| `offerReach` | number | `6` | Metres. How close the other player must be for a sale or a key |
| `map.own` | boolean | `true` | One's own properties on the map, and those one has a key of |
| `map.forSale` | boolean | `true` | Those for sale on the map |
| `map.most` | number | `40` | Icons at once, the nearest first |
| `signs` | table | | The signs of what is for sale: see below |
| `insides` | table | | The ready-made insides: see below |
| `kinds` | table | | What a property can be: see below |
| `wardrobe.slots`, `wardrobe.weight` | number | `40`, `50000` | The size of a wardrobe, in grams |
| `locker.slots`, `locker.weight` | number | `30`, `80000` | The size of a weapon locker, in grams |
| `alert` | number | `300` | Seconds. How often at most the owner of a private area hears that a stranger is in it. `0`: never |
| `businessReach` | number | `40` | Metres. How far from its entrance a shop is still the property's, without a zone |
| `text` | table | | What players and staff read |

Each of `signs`, whose name in the menu is in `text`:

| Field | What it is |
|---|---|
| `model` | One of the game's objects, as `"0x"` and 16 digits |
| `turn` | Degrees. `180` for one whose written side is its back |
| `reach` | Metres. How close one must be to it |
| `ahead` | Metres. How far in front of the staff it is put down |
| `order` | Its place in the menu |

Each player's game draws the signs within 150 m of them. A platform that can't still has the prompt there.

Each of `insides`, whose name in the menu is in `text`:

| Field | What it is |
|---|---|
| `at` | Where one arrives, just behind the door: `{ x = , y = , z = }`, as `/coords` gives them |
| `stash`, `wardrobe`, `locker` | Where these are, if there |
| `order` | Its place in the menu |

A property keeps the places of the one it was given: a change here is for the next ones.

Each of `kinds`:

| Field | What it is |
|---|---|
| `icon` | Its icon on the map |
| `sign` | Which of `signs` is proposed first |
| `price` | The price proposed to the staff |
| `points` | What may be put down in it: `"stash"`, `"wardrobe"`, `"locker"`, `"garage"`, `"inside"` |
| `stash` | The size of its storage: `{ slots = 60, weight = 150000 }`, in grams |
| `private` | `true`: in its zone, strangers are told it is private, and the owner that somebody is there |
| `units` | `true`: a building, whose flats are bought one by one |
| `business`, `share` | The types of place whose sales are its owner's, and the owner's part: `{ "shop" }`, `0.25` |

## For your scripts

```lua
-- Whether a character's keys open lock 12 of xel_doors.
local yes = call("xel_housing", "opens", citizenid, 12)

-- The properties a character owns or has a key of. Without an id: all of them.
for _, p in call("xel_housing", "properties", citizenid) or {} do
	print(p.id, p.name, p.kind, p.owner, p.x, p.y, p.z)
end

on("xel_housing:bought", function(id, citizenid, price) end)
on("xel_housing:sold", function(id, citizenid, price) end) -- back to the city
```

A shop of your own counts for its owner once it tells of its sales, on the server:

```lua
emit("xel:sale", { type = "shop", total = 120, x = place.x, y = place.y, z = place.z })
```

The money isn't taken by this: the shop has been paid already.
