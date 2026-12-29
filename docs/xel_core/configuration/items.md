# Items

The file `resources/xel_core/config/items.luau`. `Config.items` is the list of items, by name: letters,
digits, `-` and `_`. A script can add one with [`XEL.registerItem`](../server/functions.md#registeritem), in
the same shape.

```lua
Config.items.lemonade = { label = "Lemonade", weight = 400, description = "Cold.", use = { thirst = 30 } }
```

Put lines like these at the end of the file, or write the same thing inside the list.

## Settings

| In an item | Type | Without it | What it does |
|---|---|---|---|
| `label` | string | needed | What players read |
| `weight` | number | 0 | Grams, for one |
| `description` | string | | A line in the inventory |
| `holds` | table | none | `{ slots = 20, maxWeight = 25000 }` makes it a [bag](../inventory.md#bags) |
| `stack` | boolean | `true` | `false`: one per slot, for things with their own history |
| `wear` | string | none | The part of a look it is worn as, such as `hat`: it is marked **Worn** while the look of its owner has the piece in its metadata `piece`. A script puts it on ([`xel_character`](../../addons/xel_character.md#accessories-in-the-pockets)). It gets a place in the [line of what they wear](../inventory.md#what-they-wear). `clothes`: everything they wear at once, taken off by an action named `fold` |
| `arms` | boolean | none | `true`: it goes in a [weapon locker](../server/player.md#openstash), as weapons and rounds do by themselves: the parts of a gun |
| `use` | table | | What happens when a player uses it. Without it, nothing, unless a script handles it |

| In `use` | Type | What it does |
|---|---|---|
| `hunger`, `thirst` | number | Added to that need, which goes from 0 to 100 |
| `anim` | string | The [gesture](anims.md) meanwhile, when it isn't [the game's own](meals.md) that comes to the hand. Without it, `eat` for food and `drink` for a drink |
| `health` | boolean | `true`: full health |
| `weapon` | string | Puts a weapon in hand: a name from [`config/weapons.luau`](weapons.md) or [`config/guns.luau`](guns.md) |
| `ammo` | string | Goes into the gun in the hand: a name of `Config.ammo` in [`config/guns.luau`](guns.md) |
| `keep` | boolean | `true`: it isn't used up |

An item used that way is gone, unless `keep` is `true`. For anything else, write a script:
[`XEL.registerUsableItem`](../server/functions.md#registerusableitem).

## The default items

| | |
|---|---|
| Food and drink | `bread`, `sandwich`, `burger`, `hotdog`, `orange`, `apple`, `donut`, `empanada`, `proteinbar`, `chocolate`, `chips`, `water`, `cola`, `soda`, `energydrink`, `coffee`, `beer`. All but `bread` and `orange` are [the game's own](meals.md) in the hand |
| Care | `medkit` (full health for anyone), `bandage` and `defib` (for the ambulance) |
| Police | `handcuffs` |
| With [`xel_id`](../../addons/xel_id.md) | `idcard` |
| With [`xel_radio`](../../addons/xel_radio.md) | `radio` |
| In hand | `pistol`, `rifle`, `bat`, `golfclub`, `sledgehammer`, `machete`, `knife`, `crowbar`, `molotov`, `stickybomb`, `grenade`, `flashbang`, `flashlight`, `binoculars`, `fishingrod` |
| With [`xel_keys`](../../addons/xel_keys.md) | `lockpick` |
| With [`xel_repair`](../../addons/xel_repair.md) | `repairkit` |
| With [`xel_rope`](../../addons/xel_rope.md) | `rope` |
| For your scripts: nothing happens yet when they are used | `phone`, `lighter`, `evidencebag`, `fish`, `scrap`, `weed`, `coke`, `goldwatch`, `earrings`, `goldchain`, `diamondring` |

A weapon that doesn't stack gets a serial number of its own.

## Removing an item

People who have some keep them. They show by their name, can't be used, and work again if you put the item back.

The picture of an item is chosen from its name. There is no setting for it.
