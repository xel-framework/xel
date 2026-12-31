# xel_wheel

The weapons on a wheel, and everything the player carries in a grid, on the key of the game's own wheel, which this takes the place of. It is drawn to
look like the game's. What is in it comes from the [inventory](../xel_core/inventory.md) of `xel_core`: this resource only shows it, and
the server decides.

It is new and still changes. While it runs, the key of XEL's inventory (**I**, [`keys.inventory`](../xel_core/configuration/main.md#keys)) opens the items
here, and so does every boot, storage and search. XEL's own page is there for the controller, and for a server without this resource.

## The weapons

| Key | What it does |
|---|---|
| **Tab**, pressed | The weapon in the hand is put away, or the last one taken again. Each press counts, quick ones too |
| **Tab**, held for half a second | The wheel. The way the mouse goes chooses one of the eight places, and letting go takes what is there |
| **I** | The items, at once. Again, or **Escape**, and they are closed |
| **R**, **F** | The first thing to eat and the first to drink of the pockets: both are shown at the lower left, with how many there are. What heals isn't there: it is used from the items |
| **Ctrl** | Puts the weapon aimed at on the ground |
| **A**, or the right mouse button | The items, and back |

What the mouse did before is soon forgotten: from any place, a short move towards another goes there. The game's own way to put the
weapon away with a press of the same key is off while this runs: the two undid each other.

There are eight places: two handguns, two shoulder weapons, one for blades and clubs, one for grenades, one for equipment, and the bare hand.
The weapons in them are items, those of the player's [weapon places](../xel_core/inventory.md). For a gun, a card tells its damage, accuracy,
handling and range, as the game's own does.

## The items

A grid: the pockets on one side, the [bag](../xel_core/inventory.md#bags) on the other, and categories above. A drag moves a thing, and a click
opens its card, to use, give, drop or destroy it, or to put it in the bag or take it out. With a boot or a storage open, a right click sends it
across. The player walks on meanwhile. On a gun with parts there is **Take a part off**, and on what they wear **Fold my clothes**.

Under the pockets are the weapons they carry, grenades included, then what they wear and the bag. The one in the hand is marked as on the wheel, a gun
shows its rounds, and a grenade how many there are. All of it can be done with them too. Rounds in a gun stay with the player, not with the gun: put
in the bag, dropped or given, it goes with its parts and its number, and without them. With many weapons and clothes, that part scrolls.

## With a controller

Hold the left bumper, aim with the right stick, and let go. On the cross, left eats, right drinks, and down lets go of the weapon aimed at. The right bumper opens
XEL's own inventory rather than the grid, and so do boots and storages: the grid is for a mouse.

## Boots, storages and lockers

The same grid opens for every [stash](../xel_core/inventory.md#stashes): the boot of a vehicle, the storage of a house, somebody's bag. It opens
on the items at once. The pockets and the bag are both beside it. A stash with [`only = "weapons"`](../xel_core/server/player.md#openstash) opens on
the weapons: that is a weapon locker.

What the server refuses is said over the grid.

## What it needs

A build of the platform that can block the game's controls and draw pages. Without that it says so in the console, and the game's own wheel
stays.

The blur is made of small pictures of the game, taken one after the other. The game's third bar isn't shown while it is
open: the platform can't read it.

## Configuration

`resources/xel_wheel/config.luau`. After a change: `restart xel_wheel`.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `key` | string | `"tab"` | The key |
| `hold` | number | `0.5` | Seconds it is held before the wheel opens |
| `switch` | string | `"a"` | From the weapons to the items and back. The letter on the keyboard |
| `keys.food` | string | `"r"` | With the wheel open: eat |
| `keys.drink` | string | `"f"` | With the wheel open: drink |
| `keys.drop` | string | `"ctrl"` | With the wheel open: let go of the weapon aimed at |
| `pad.key` | string | `"lb"` | With a controller: the button held |
| `pad.switch` | string | `"rb"` | With a controller: XEL's own inventory |
| `pad.food`, `pad.drink`, `pad.drop` | string | `"left"`, `"right"`, `"down"` | With a controller: as `keys` |
| `text` | table | `en`, `fr` | `Config.text`: the words of each language |

`stats.luau` has the figures of the card, by item. A gun that isn't in it has no card.
