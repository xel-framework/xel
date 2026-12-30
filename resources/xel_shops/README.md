# xel_shops

Shops that sell items, and dealerships that sell vehicles.

## Places

Stand there and type `/place add shop harbour`, or list them in `xel_core/config/places.luau`.
Settings are given with the number it answers: `/place set <number> stock hardware`.

| Type | Settings | What it does |
|---|---|---|
| `shop` | `stock`: a list of `Config.stock` (`general`, `hardware`, `clinic`, `guns`). Without it: `general` | Sells items, for cash or by bank |
| `dealership` | `category`: sell only that category of `vehicles.luau`. `garage`: the garage its vehicles are stored in. Both optional | Sells vehicles |

A bought vehicle is stored in the garage the place names, else in the nearest `garage` of `xel_garage`
without a `job`; the buyer is told which. With `dealership.handOver` and a `vehiclespawn` place with the dealership's
name it also stands there, ready to go. With no garage on the map, nothing is sold.

A car dealer on duty (`cardealer`) sells there too, or with **Sell a vehicle** in his job menu (F6): to himself at the
list price, or to the person nearest him with a bill at a price he sets between `minMargin` and `maxMargin` above it.
When the buyer pays, the vehicle is theirs; the company gets the margin and its `share` of the list price, and the
seller `sellerShare` percent of that. Refused or unpaid, nothing is made. More in `docs/addons/xel_shops.md`.

## Settings

`config.luau`:

| Setting | Meaning |
|---|---|
| `locale` | `"en"` or `"fr"`, or a table you add to `Config.text` |
| `stock` | What each kind of shop sells, and for how much |
| `accounts` | `"cash"`, `"bank"` |
| `brought` | Resources that put things of theirs on the shelves while they run, such as `xel_grow` |
| `maxCount` | Most of one item per purchase; `max` on an item overrides it |
| `dealership.share`, `dealership.society` | Percent of each vehicle paid to that job's shared account. 0 turns it off |
| `dealership.sale` | Sales by a car dealer: `grade`, `margins`, `minMargin`, `maxMargin`, `sellerShare`, `reach`, `wait`, `pause` |

`vehicles.luau`: the vehicles, by category, with their price. The models come from
[Kerosene](https://github.com/ACDevkit/Kerosene)'s list (MIT licence).

## Licences

An item with `licence = "weapon"` is sold only to a character whose metadata has
`licences = { weapon = true }`. The police give and take licences with `/licence` (`xel_jobs`). Another
script can do it with `player:setMeta("licences", {...})`.

No commands. The job menu of the car dealer has **Sell a vehicle**.
