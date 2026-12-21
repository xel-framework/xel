# xel_robbery

Hold-ups: stores, pawn shops, jewellers and banks. A player points a gun at the clerk, who raises their hands. Then
the crew empties the registers, smashes the cases, cracks the safe or drills the vault, one at a time, with a bar
that fills. The police on duty get the alarm, with a mark on their map. The loot is dirty money and things a fence buys.
Whoever walks out of the place is out of the robbery, and with nobody left inside it ends.

Everything is decided on the server: where each player stands, what they hold, how many police are on duty, the
order of the steps, the cooldown of each place. A player's game only says "I aim at this clerk" or "I pressed the key
here", and neither is believed as it is.

## How players do it

1. **Hold the place up.** With a gun of theirs in hand (`weapons`), they aim at the person who stands there. On FasterMP
   builds that can't tell who a player aims at (build 196 and older), when the owner chose
   [menus](../xel_core/interaction.md#the-two-modes), or at a place without anyone standing there, XEL's prompt **Hold
   up** shows near the counter while a gun is in hand.
2. **Work the spots.** XEL's prompt shows at each register, case, safe or vault that can be worked now, with a red mark on
   the ground. On FasterMP builds with the game's targeting (after build 196), the same spots are on it too, unless the
   owner chose menus. The HUD says how many are left.
3. **Get out.** Leaving the zone ends the robbery for them. What they took is theirs already.

The clerk raises their hands in every player's game where FasterMP can do it (after build 196); elsewhere they stand on.

## Places

| Type | What it is |
|---|---|
| `robbery` | Where a clerk can be held up. Someone stands there (move them with **Where they stand** in `/place`), with no key and no mark on the ground. Its setting `kind` is `store`, `pawn`, `jewellery` or `bank` (`store` without it) |
| `robbery_spot` | A register, a case, a safe, a vault or its cash. Settings: `robbery`, the name of the `robbery` it belongs to (or `shop`, the name of a shop of `xel_shops`), and `what`: `register`, `case`, `safe`, `vault` or `cash`. Players never see it until a robbery begins |
| `fence` | Buys what robberies give, for dirty money. Leave `fence` empty in the config and there is none |

A robbery without any `robbery_spot`, of a kind that has `register`, is its own register: the till on the counter.

The shops of [`xel_shops`](xel_shops.md) whose `stock` is in `shops` (the `general` ones) can be held up as they are, with
their own clerk and counter: nothing to put down.

```text
/place add robbery gems Diamond corner
/place set 12 kind jewellery
/place add robbery_spot gems1
/place set 13 robbery gems
/place set 13 what case
```

The same in the menu: `/place`, then **Robbery**. Put each spot where the player should stand to work it.

## A robbery, step by step

- The one who holds the place up needs the gun's item in their pockets and that gun in hand, and must be within `start`
  metres of the clerk or the point. Police on duty can't, unless `lawCanRob`.
- It begins only with `police` officers on duty, `crew` players in the zone, and the place's cooldown over. The cooldown
  starts at once, and stays through restarts.
- Everyone in the zone who isn't police on duty is in the crew. Someone who comes in later and aims at the clerk, or works a
  spot, joins it.
- Each spot is worked once, by one player at a time. The bar stops if they move more than `reach` metres away. A spot with
  `after` waits until every spot of that kind is done, and their `opens` seconds have passed (the vault's door).
- `alarm` seconds after the start, the police on duty are told, in a message, in the chat and on their map, for
  `alertSeconds`. Those who come on duty later get the mark within 15 seconds.
- A robbery ends when nobody of the crew is left in the zone, or after `limit` seconds. The clerk stands again.

## Configuration

`resources/xel_robbery/config.luau`. After a change: `restart xel_robbery`.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `locale` | string | `nil` | `"en"`, `"fr"`, or one you add to `Config.text`. `nil`: the language of `xel_core` |
| `police` | list | `{ "law" }` | Job types that are told, and count as police |
| `lawCanRob` | boolean | `false` | `true`: police on duty may rob too |
| `alertSeconds` | number | `300` | How long the robbery stays on the police's map |
| `weapons` | table | | Item name and the weapon in hand that goes with it, in hex as in `xel_core`'s `config/weapons.luau` |
| `weapons.pistol` | string | `"362c337e"` | The pistol |
| `weapons.rifle` | string | `"13a8dc79"` | The rifle |
| `shops` | table | | Shops of `xel_shops` robbed as a kind, by their `stock`. `{}`: none |
| `shops.general` | string | `"store"` | Shops that sell `general` are held up as stores |
| `start` | number | `8` | Metres from the clerk or the point to hold it up |
| `reach` | number | `2` | Metres from a spot to work it |
| `pause` | number | `1` | Seconds between two things one player does |
| `native.reach` | number | `15` | For the [hook](#for-scripts-the-games-own-robberies): metres from a place a site may be |
| `native.max` | number | `2000` | For the hook: the most dirty money one robbery pays for what was taken |
| `Config.kinds` | table | | The kinds of robbery (below) |
| `Config.items` | table | | Things this resource makes: `robbery_jewels`, `robbery_goldbar`, with their weight in grams |
| `Config.fence` | table | | What a fence pays for each, in dirty money |
| `Config.text` | table | | Every text players read, by language |

### Config.kinds

```lua
Config.kinds = {
	jewellery = {
		police = 2, crew = 1, cooldown = 5400, zone = 25, alarm = 5, limit = 600,
		steps = {
			case = { ms = 5000, items = { { name = "robbery_jewels", count = { 2, 4 } } } },
		},
	},
}
```

| In a kind | What it does |
|---|---|
| `police` | Police on duty needed. `0`: none |
| `crew` | Players in the zone needed to begin |
| `cooldown` | Seconds before the same place can be robbed again |
| `zone` | Metres around the place. Whoever leaves it is out |
| `alarm` | Seconds after the start before the police are told |
| `limit` | Seconds a robbery lasts at most |
| `steps` | What can be done, by the `what` of the spots: `register`, `case`, `safe`, `vault`, `cash` |

| In a step | What it does |
|---|---|
| `ms` | How long the bar takes |
| `dirty` | `{least, most}` dirty money |
| `items` | `{ { name, count = { least, most } } }`: things, in the pockets. With no room, nothing is given and the spot stays to do |
| `item` | An item needed for it. `use = true`: it is used up |
| `after` | A kind of spot to finish first |
| `opens` | Seconds after it is done before what is `after` it can be reached |

The defaults: a store (register, safe), a pawn shop (register, cases of gold watches, safe), a jeweller (cases of jewels)
and a bank (registers, a vault with a two-minute door, then the cash and gold bars; three police, a crew of two).

## For scripts: the game's own robberies

The game has robberies of its own in its shops, which FasterMP shares between players. They need the game's shops, which
an empty world switches off, and the server never hears of them. A resource that reads them in players' games (FasterMP's
`sixm:robbery`) can make one of them a robbery of ours, with the same checks, cooldown, police and alarm:

```lua
-- server.luau of that resource, once it has heard of a robbery and checked what it can
call("xel_robbery", "nativeRobbery", source, "start", x, y, z)        -- they threatened the clerk at this site
call("xel_robbery", "nativeRobbery", source, "loot", x, y, z, amount) -- they took this much money there
```

`true` when it was taken in, `false` for wrong values. Then, in its own time: `"start"` holds up the nearest `robbery`
place or shop within `native.reach` metres of the site, as aiming at its clerk does. `"loot"` pays `amount` in dirty money
to someone in the crew of a robbery under way there, up to `native.max` for one robbery; anything else is ignored.

## Limits

- Aiming at the clerk, their raised hands and the game's targeting need a FasterMP after build 196. None of it has been
  tried in the game yet.
- The game's own registers, cases and safes don't open or break: their models aren't known to scripts yet. The spots are
  points where XEL's prompt shows.
- There is no sound of an alarm: the police are told, the robbers read that it went off.
- The cooldown is of a place, not of a player.
