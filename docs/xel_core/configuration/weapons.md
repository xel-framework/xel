# Weapons

The file `resources/xel_core/config/weapons.luau`. `Config.weaponHashes` says what can be put in a player's
hand, by the name that [items](items.md) use. What weapons may do is in the
[main settings](main.md#weapons).

```lua
Config.weaponHashes = {
	pistol = { hash = "362c337e", lethal = true },
	molotov = { hash = "517ab3f0", lethal = true, thrown = true },
	flashlight = { hash = "eba4bbde" },
}
```

## Settings

| In a weapon | Type | What it does |
|---|---|---|
| `hash` | string | The weapon's hash, 8 hex digits |
| `lethal` | boolean | `true`: [`weapons.enforce`](main.md#weapons) watches it |
| `thrown` | boolean | `true`: it leaves the pockets when used, and still counts for two minutes |

The list is the platform's. A hash that isn't in the platform's `weapons` resource is refused by players' games,
so there is little reason to add one. To take a weapon away from your server, remove its **item**.

## World loot

Both switches in `Config.worldLoot` default to false. Enable them separately and restart the resource.
Use only with trusted players. The platform reports poses and weapon changes from the player's game.
The server cannot prove a knockout, a completed search animation or the origin of a weapon.

- `melee` requires the weapons resource and `take_weapon`. A held world model must be removed successfully
  and leave the hand before its item is added. Seven other models map to the nearest supported item.
  The six items are bat, golfclub, sledgehammer, machete, knife and crowbar. A drawn item is tracked by UID.
  A successful stow keeps it. A confirmed missing weapon consumes that copy, including after a throw.
  Switching characters discards pending claims. Leave space before picking up an item.
- `pedestrians` also needs the compatibility resource in `extras/xel_ped_search`. Copy the directory alongside
  the other resources and start it. Press F near a downed person and stay close during the search.
  The companion remembers downed poses for up to ten minutes while streamed. Only shared ambient people
  within 2.35 metres qualify. Local-only people, drivers, animals and players do not qualify.
- `drops` lists item names, independent chances per thousand (0 to 1000) and positive integer maximum counts.
  Firearms are excluded. Each shared person gets one roll for everyone until removal or a resource restart.
  A full inventory leaves the same contents available for another try.
