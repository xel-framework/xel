# Guns and rounds

The file `resources/xel_core/config/guns.luau`, with `Config.guns` and `Config.ammo`: the game's 55 guns, and twelve kinds of rounds. Each is an item. The shop stock `guns` and
the police armoury have them too.

## What works today

| | Platform p11.201 | The next one |
|---|---|---|
| Guns that can be held | Two: `pistol` (the ES9) and `rifle` (the Laird 350) | All of them |
| The others | Items that can be carried, given and locked away. No shop or armoury shows them | Nothing to change here |
| Rounds | Go into the gun from the pockets. What is left is kept with the character | The same, and the count is exact |

Platform p11.201 can fill a gun up, but not take rounds out of it, and the game gives some with each gun. So today a character who leaves and
comes back with an empty gun finds some rounds in it again. The next platform build can set the count, and XEL uses that by itself.

Only a few of the guns were tried one by one in the platform. Take out the line of one that doesn't behave.

## Guns

```lua
Config.guns = {
	pistols = {
		label = "Pistol", ammo = "pistol", small = true,
		{ "pistol_k17", "K17 pistol", "5875b5dc", 880 },
	},
}
```

| In a kind | Type | What it does |
|---|---|---|
| `label` | string | What it is. Shown under the name of the gun |
| `ammo` | string | The rounds they take: a name of `Config.ammo` |
| `small` | boolean | `true`: [carried out of sight](weapons.md#settings) |
| A gun | list | Its item, its label, the game's number for it, its weight in grams. A fifth word: rounds of its own |

## Rounds

One item is one round. Using them puts as many into the gun in the hand as it takes: the right kind of gun has to be in the hand. All guns of a
kind share their rounds on the body, as the game counts them.

```lua
Config.ammo = {
	pistol = { item = "ammo_pistol", label = "Pistol rounds", weight = 12 },
}
```

| In a kind | Type | What it does |
|---|---|---|
| `item` | string | The item's name |
| `label` | string | What players read |
| `weight` | number | Grams for one round |

### Rounds of the game's own

The game fills the guns of whoever walks over somebody it killed, or over rounds on the ground, and may put some in a gun it gives. By default none of them
stay (`weapons.groundRounds` in [`config.luau`](main.md#weapons)): the gun goes back to the number XEL knows, a moment after. A gun that never had
rounds of XEL's is empty.

What stays is what the server knows of: rounds loaded from the pockets, and rounds paid at a counter of the game's gun shops. At such a shop, more
rounds wait up to 20 seconds for their payment. With `money.game` off, the server hears of no payment, and rounds from those counters go too.

Once the seller of a gun shop was attacked, the game offers its shelf of rounds for nothing ("Take the ammunition"). Nobody sees that button
while the game's rounds don't stay, whatever [`hidePrompts`](main.md#hideprompts) says; buying them there goes on as before. On a build of the
platform without `interaction.hide_prompts` it is there, the rounds taken go after those 20 seconds, and the player reads why.

A whole gun lying there is another setting: [`weapons.worldPickup`](main.md#weapons), which by default takes it off again. The platform's
`pickup` and `loot` switches (`weapons.gameActions`) don't stop the rounds: they come by walking over a gun of a kind one has, without a button.

The number is the server's. A player's game can only say that there are fewer, or, after a payment at a gun shop, up to 500: the server knows that
something was paid there, not what for.
