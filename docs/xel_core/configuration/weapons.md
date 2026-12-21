# Weapons

The file `resources/xel_core/config/weapons.luau`. `Config.weaponHashes` says what can be put in a player's
hand, by the name that [items](items.md) use. What weapons may do is in the
[main settings](main.md#weapons).

```lua
Config.weaponHashes = {
	pistol = { hash = "362c337e", lethal = true, small = true },
	molotov = { hash = "517ab3f0", lethal = true, thrown = true },
	flashlight = { hash = "eba4bbde", small = true },
}
```

## Settings

| In a weapon | Type | What it does |
|---|---|---|
| `hash` | string | The weapon's hash, 8 hex digits |
| `lethal` | boolean | `true`: [`weapons.enforce`](main.md#weapons) watches it |
| `thrown` | boolean | `true`: it leaves the pockets when used, and still counts for two minutes |
| `small` | boolean | `true`: carried out of sight, such as a pistol or a knife. FasterMP can take one out of the hand, but not out of the game's weapon wheel |
| `melee` | boolean | `true`: held in the hands, such as a bat or a crowbar. In this game one falls to the ground, where anyone can take it, as soon as another weapon comes to the hand. With [`weapons.wheel`](main.md#weapons) it is not put in the wheel: it comes to the hand when its item is used, and goes back to the pockets (out of the hand) when it is used again or before another weapon comes |

A small weapon that was dropped, stolen or put in a bag can so still be seen in the wheel until its player joins again. It is of no use
there: picked, it leaves the hand at once, and a hit with it does nothing.

The list is the platform's. A hash that isn't in the platform's `weapons` resource is refused by players' games,
so there is little reason to add one. To take a weapon away from your server, remove its **item**.
