# xel_shops

Shops that sell items, and dealerships that sell vehicles: 187 cars, motorcycles, bicycles and vans. Boats, aircraft, buses, trucks
and the vehicles of police and rescue are not for sale; add a line to `vehicles.luau` for one you want.

## Places

| Type | What players do there |
|---|---|
| `shop` | Buy items, in cash or by bank |
| `dealership` | Buy vehicles. A car dealer on duty sells them there too: see [Sales by a car dealer](#sales-by-a-car-dealer) |

| Setting | For | What it does |
|---|---|---|
| `stock` | `shop` | Which list of `Config.stock` it sells: `general` (without this setting), `hardware`, `clinic`, `electronics`, `pawn`, `jewellery` or `guns` |
| `category` | `dealership` | Sells only that category of `vehicles.luau`. Without it, all of them |
| `garage` | `dealership` | The garage its vehicles are stored in. The menu of the place offers the garages there are |

```text
/place add shop harbour Harbour tools
/place set 12 stock hardware
```

Pressing the key at the counter opens what the shop sells in [the game's own list](../xel_core/interface.md#in-the-games-own-list). With more
than 12 things and a `group` on some lines of `Config.stock`, it asks which sort first; a group's name is in `Config.text`, under `groups`. One of
a thing is paid in cash or by the bank with a key, and "Take several" asks how many.

A bought vehicle is stored in the garage the place names. Without that setting, or if that garage is gone: in
the nearest `garage` without a `job`. The buyer is told which. With no garage on the map, nothing is sold.
With `dealership.handOver` it stands outside at once, for them to drive away: at a `vehiclespawn` place with the dealership's
name within 100 metres, else at a free one of a garage within `dealership.spotReach` metres. When it can't, it waits in the garage and the
buyer is told why; a dealership with no spot at all is named in the server's log.

A dealership can have two spots. Stand where a vehicle should appear, facing the way it should point, and type
`/place add vehiclespawn dealer`: the spot goes to the nearest dealership. When the first is taken, the second is used;
when both are, one of a garage close by, and else the vehicle waits in the garage.

More on putting places down: [Places](../xel_core/places.md).

## The showroom

Whoever opens the list sees the vehicle of the row they are on, from the first list on (there, the first one of each
category). Put down one place more: stand where the vehicle should be shown, facing the
way it should point, and type `/place add showroom dealer`. It goes to the nearest dealership (within 100 m); in the menu of
`/place`, it is offered right after the dealership.

They are alone there in a world of their own, with the vehicle and a camera that goes slowly round it, until they have paid or
close the list. Several people can look at once. The vehicle is locked and goes when they are done, walk
off, are hurt or leave: nobody can keep it.

From one row to the next the vehicle stands a little further along, about 2 m from the spot, on one of four sides: that is what lets each
one show at once.

Leave about 8 m free around the spot, for the camera. It can be the spot bought vehicles appear on. Without this place, or with
`dealership.showroom = false`, there is the list alone. A car dealer on duty doesn't get it when he sells: his customer couldn't see it.

## Sales by a car dealer

Someone of the company of `dealership.society` (`cardealer`), on duty and from `dealership.sale.grade`, sells the vehicles
of the dealership he stands at: through the place, or **Sell a vehicle** in his [job menu](../xel_core/jobmenu.md) (F6).
After the vehicle, he chooses who it is for:

- **For me**: he buys it himself at the list price of `vehicles.luau`, as any customer does at the counter.
- **For** the person nearest him, within `dealership.sale.reach` metres, as the server sees where everyone stands. There
  is no list. He chooses the price: a row of `dealership.sale.margins` (list price, +10%, +20%, +30%), another margin in
  percent, or another price. It is never below the list price plus `minMargin`, nor above it plus `maxMargin`; anything
  else is refused and he chooses again.

The buyer then has a bill in front of them: the price, the vehicle, the seller and the company. They pay it in cash or by
bank, or refuse it. No answer within `dealership.sale.wait` seconds is a no. The price is fixed once the bill is shown,
and there is no paying later: the vehicle only exists once it is paid.

When they pay, in one step the money leaves their account and the vehicle is theirs, stored in the dealership's garage
and handed over as at the counter (`handOver`). Nothing is made if they refuse, can't pay, or if by then they walked off,
the seller left, or went off duty.

Who gets what, for a vehicle of list price **P** sold at price **S** (with the defaults: share 10%, seller 20%):

| Who | Gets | Emperor, list $6,500, sold +20% at $7,800 |
|---|---|---|
| The buyer | Pays S | -$7,800 |
| The maker | P, out of the game, as at the counter | $6,500 |
| The company | S - P, the margin, plus `share` percent of P, as for a sale at the counter; less the seller's part | +$1,950 - $390 = +$1,560 |
| The seller | `sellerShare` percent of what the company got, from its account to his bank | +$390 |

The company never pays for a sale: the list price is the maker's, and the seller's part comes out of what the company has
just got. Sold at the list price, the company gets its share and the seller his part of it.

## Configuration

`resources/xel_shops/config.luau`. After a change: `restart xel_shops`.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `locale` | string | `"en"` | `"en"`, `"fr"`, or one you add to `Config.text` |
| `reach` | number | `5` | Metres. Someone who walks further away is done |
| `accounts` | list | `{ "cash", "bank" }` | How one may pay, in the order shown |
| `maxCount` | number | `20` | Most of one item in one purchase |
| `pause` | number | `1` | Seconds between two purchases |
| `brought` | list | `{ "xel_grow" }` | Resources that put [things of theirs](#things-of-other-resources) on the shelves. `{}`: none |
| `dealership.share` | number | `10` | Percent of each vehicle sale paid to a company. `0`: none |
| `dealership.society` | string | `"cardealer"` | That company |
| `dealership.handOver` | boolean | `true` | The vehicle stands there once it is paid, at a `vehiclespawn` place with the name of the dealership, or of a garage close by. `false`, no such place, or no room: it waits in the garage |
| `dealership.spotReach` | number | `80` | How far from the dealership, in metres, the spots of a garage are used too. `0`: only its own |
| `dealership.showroom` | boolean | `true` | The vehicle of the row they are on is shown at the `showroom` place with the name of the dealership. `false`, or no such place: the list alone |
| `dealership.showroomReach` | number | `120` | Metres from the dealership to its showroom, at most |
| `dealership.showroomTime` | number | `180` | Seconds a list may stay open there without a choice |
| `dealership.sale.grade` | number | `0` | The lowest grade of the company that sells to others |
| `dealership.sale.margins` | list | `{ 0, 10, 20, 30 }` | Percent above the list price: the rows of the price menu. Those out of bounds aren't shown |
| `dealership.sale.minMargin` | number | `0` | Percent: the lowest price. Never below `0`, the list price |
| `dealership.sale.maxMargin` | number | `100` | Percent: the highest price. `100`: twice the list price |
| `dealership.sale.sellerShare` | number | `20` | Percent of what the company gets on a sale, for the seller. `0`: none |
| `dealership.sale.reach` | number | `4` | Metres between the seller and the buyer |
| `dealership.sale.wait` | number | `60` | Seconds the buyer has to answer |
| `dealership.sale.pause` | number | `5` | Seconds between two bills of the same seller |
| `Config.stock` | table | 7 lists | What each kind of shop sells (below) |
| `Config.vehicles` | list | 8 categories | What dealerships sell (below) |
| `Config.text` | table | | Every text players read, by language. The names of shops, of vehicle categories and of licences are there too |

### Things of other resources

A resource named in `brought` can add to a shelf without a change to `Config.stock`: herbs and spices of [`xel_grow`](xel_grow.md#sellers) are in the
stores that way, and its tables, benches, stoves and mixers in the shops with `stock hardware`. It is asked each time a player opens a shop, so its things are there while it runs. Of an item the shelf has already, the shelf's price counts.

```lua
-- In the other resource. group, groupLabel: the sort it comes under, when a shop has more than 12 things.
provide("shopLines", function(shelf)
	return shelf == "general" and { { name = "coffee_beans", price = 9, group = "coffee", groupLabel = "Coffee" } } or {}
end)
```

### Config.stock

Lists of items, by name. Add one, and shops can use it:

```lua
Config.stock.bait = {
	items = {
		{ name = "fishingrod", price = 95, max = 1 },
		{ name = "rope", price = 35 },
	},
}
Config.text.en.stock.bait = "Bait and tackle"
```

Put this at the end of `config.luau`, after `Config.text`.

| In an item | Type | What it does |
|---|---|---|
| `name` | string | An item of [`xel_core`](../xel_core/configuration/items.md). One that doesn't exist isn't shown |
| `price` | number | For one |
| `max` | number | Most in one purchase, instead of `maxCount` |
| `licence` | string | A licence the buyer needs, such as `"weapon"`. Can also be put next to `items`, for the whole shop |
| `service` | string | Instead of `name` and `price`: a resource that does something at the counter, such as `"xel_phone"` for a [lost SIM card](xel_phone.md#lines). Not shown without that resource. It answers `call(resource, "shopService")` with the row, `{label, description, right}`, and `call(resource, "shopService", source, place)` by starting; the prices and checks are its own |
| `colours` | list | Colours to choose from, at the same price: `{ { "black", 6 }, { "navy", 15 } }`. The name is in `Config.text`, under `colours`; the number is the `tint` the item keeps in its data, for [a phone](xel_phone.md#the-colour-of-a-phone). With one colour nothing is asked, so a line for each gives each its price |

### Config.vehicles

In `resources/xel_shops/vehicles.luau`: a list of categories, each with an `id` and its `vehicles`.

| In a vehicle | Type | What it does |
|---|---|---|
| `label` | string | What players read |
| `model` | string | The 64-bit hash of the model, in hex |
| `price` | number | |

The name of a category for players is in `Config.text`, under `categories`. The hashes come from
[Kerosene](https://github.com/ACDevkit/Kerosene)'s list (MIT licence).

## Good to know

- An item with `licence = "weapon"` is sold only to someone with that licence. The police give it with
  [`/licence`](xel_jobs.md#licence). With the default setup, pistols and rifles need it.
- What people pay in shops goes to nobody. Only vehicle sales give a share to a company.
- A car dealer's bill for a vehicle is this resource's own, not one of [`xel_bills`](xel_bills.md): it is paid on the spot
  or not at all, and is not in `/bills`. A bill for anything else is still `/bill`.
- There are no commands. **Sell a vehicle** is in the job menu of the car dealer.

## For scripts

Licences are the metadata `licences`, such as `{weapon = true}`:

```lua
XEL.registerCommand("shootingtest", { playersOnly = true }, function(ctx)
	local licences = table.clone(ctx.player:getMeta("licences") or {})
	licences.weapon = true
	ctx.player:setMeta("licences", licences)
end)
```

To sell something yourself: [`player:buy`](../xel_core/server/player.md#buy) and
[`player:buyVehicle`](../xel_core/server/player.md#buyvehicle).
