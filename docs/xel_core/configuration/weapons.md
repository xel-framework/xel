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
| `thrown` | boolean | `true`: one item is one throw. Used, it comes to the hand and stays in the pockets; the game holds as many as the pockets do, up to the most it lets them carry, and each one thrown leaves them. What was thrown still counts for two minutes. With platform p11.201 the game's count can only go up: the exact one needs a platform build after it |
| `small` | boolean | `true`: carried out of sight, such as a pistol or a knife. The platform can take one out of the hand, but not out of the game's weapon wheel |
| `melee` | boolean | `true`: held in the hands, such as a bat or a crowbar. In this game one falls to the ground, where anyone can take it, as soon as another weapon comes to the hand. With [`weapons.wheel`](main.md#weapons) it is not put in the wheel: it comes to the hand when its item is used, and goes back to the pockets (out of the hand) when it is used again or before another weapon comes. Without it, the same: one weapon is out at a time. Until it goes back, XEL counts it as in the hand, whatever the game says: used again it is put away, and a second one is never given. One that their game said was in the hand and that then leaves it without XEL (the game lets a player throw it, and drops it as another weapon comes) leaves the pockets: whoever picks the game's one up there gets the item back with it, else it lies there as an XEL pile after [`weapons.thrownMinutes`](main.md#weapons). The fishing rod is one too |

A small weapon that was dropped, stolen or put in a bag can so still be seen in the wheel until its player joins again. It is of no use
there: picked, it leaves the hand at once, and a hit with it does nothing.

A weapon that isn't on this list at all, such as the gun of a police officer the player fought, is taken off as soon as
it comes to the hand, with [`weapons.strip`](main.md#weapons), unless [`weapons.loose`](main.md#weapons) lets it stay. So is one on the list that the player has no item for.
Unless [`weapons.worldPickup`](main.md#weapons) says otherwise: with `"melee"` a melee one on the list picked up in the
world becomes an item in the pockets, with `"all"` a gun too. A melee weapon a player threw always comes back with its
item to whoever picks it up.

The list is the platform's. A hash that isn't in the platform's `weapons` resource is refused by players' games,
so there is little reason to add one. To take a weapon away from your server, remove its **item**.
