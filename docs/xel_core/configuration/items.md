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
| `image` | string | the picture XEL has for its name | A picture of your own: the name of a file, [below](#your-own-picture) |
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

## Your own picture

1. Put the picture in `resources/xel_images/images/`, such as `lemonade.png`.
2. Name it on the item:

```lua
Config.items.lemonade = { label = "Lemonade", weight = 400, image = "lemonade.png" }
```

3. Restart the server.

It takes the place of XEL's picture in the pockets, the bag, vehicles and storages, under the pointer while it is moved, in the
notice of what came in or went out, on the wheel of [`xel_wheel`](../../addons/xel_wheel.md), and in the shop menus that XEL's page
draws. [The game's own list](../interface.md#in-the-games-own-list) has words only. What lies on the ground is an object, not this picture.

An item that isn't in this file (a gun, or one of another resource) gets its picture by a list of names, at the end of the file. This list
goes before what a script says; `false` gives XEL's picture back.

```lua
Config.itemImages = {
	weed_bud = "bud.webp",
	pistol_k17 = "k17.png",
}
```

A script does the same with `image` in [`XEL.registerItem`](../server/functions.md#registeritem). Its picture goes in the same folder.

| The file | |
|---|---|
| Format | PNG or WebP, with a transparent background |
| Size | 256 x 256 is plenty. For a long thing such as a rifle, 512 x 170: cut the picture close, it keeps its shape. 1024 at most, either way |
| Weight | 30 KB or less is best, 256 KB at most. All of them together: 4.5 MB, and 500 files. Past that the platform doesn't start `xel_images`, and every item has XEL's picture |
| Name | Letters, digits, `-`, `_` and `.`, without spaces. Capital letters count: `Water.png` isn't `water.png` |

Players get the pictures once, when they join, and again only when you change them. An update of XEL touches neither your pictures nor
your lines, as long as you keep the folder `xel_images`.

**It doesn't show?** The item then has its usual picture, and the server's console says why:

| In the console | What to do |
|---|---|
| `it isn't in resources/xel_images/images` | Compare the name in the line with the file's, ending included: Windows may hide a second `.png` |
| `KB, more than` or `pixels, more than` | Make it smaller |
| `not a whole picture of that kind` | Renaming a JPG doesn't make it a PNG: open it and save it as one. Or the upload was cut short |
| `is the name of a .png or .webp file` | Only the name of the file: no folder, no address on the web |
| `doesn't show in a player's game` | Nearly always a capital letter that differs |
| `the resource xel_images isn't running` | Type `start xel_images`: what it answers says why. The folder may be missing, or too heavy |
| Nothing at all | Type `refresh`, then `restart xel_images`. After a change to `items.luau`, restart `xel_core` too |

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
| For your scripts: nothing happens yet when they are used | `lighter`, `evidencebag`, `fish`, `scrap`, `weed`, `coke`, `goldwatch`, `earrings`, `goldchain`, `diamondring` |

A weapon that doesn't stack gets a serial number of its own.

## Removing an item

People who have some keep them. They show by their name, can't be used, and work again if you put the item back.

Without [a picture of your own](#your-own-picture), the picture of an item is chosen from its name.
