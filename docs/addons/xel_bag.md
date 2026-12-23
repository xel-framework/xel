# xel_bag

Shows the [bag](../xel_core/inventory.md#bags) somebody carries on their back, and lets others take it off them, with everything in it.
The bag itself, bought and carried like any other item, and what is in it are part of `xel_core`.

| From whom | How |
|---|---|
| Hands up (**G**, or `/e handsup`), tied up, cuffed or down | Stand next to them, look at them, press the key of places |
| Anyone, from behind | The same, behind their back. They are warned, and keep it when they turn round or get away |
| A bag on the ground | Look into it or take it: `xel_core` does that, without this resource |

Who already carries a bag can't take another. The server works out who stands where and who looks at whom.

## On the back

Who has a bag is seen with it: the game's own bag, on their back. It comes and goes when the hand of the
gesture reaches it, on the ground as on the back.

| Platform build | How it is worn |
|---|---|
| Without `props.attach` | Not seen. Everything else works |
| With `props.attach` (build 198) | Hung on the back, without its strap: where `back` says |
| With `props.carry` | As in the game: on the back, its strap over the shoulder, on every screen. The game's own wheel (**Tab**, items) puts it down, with the game's gesture: it then lies there with what is in it, for anyone to open or take |

Put down with the wheel, a bag follows the same rules as one dropped from the pockets
([on the ground](../xel_core/inventory.md#bags)): the server checks that it is theirs and lies near them. Where nothing may be dropped,
they are told so and the bag is back on them after a few seconds.

A server with `empty_world = true` keeps the wheel away from players. Let it out in server.toml, then type `restart now` in the
server's window:

```toml
[empty_world_parts]
block_weapon_wheel = false
```

## Where it is offered

The same action, **Take the bag**, is on the [interaction layer](../xel_core/interaction.md) of `xel_core`, for every character
(`everyone = true`), whatever their job:

| `Config.interaction` of `xel_core` | What players get |
|---|---|
| `"native"` (default) | The prompt when they look at someone they can take from (the key of places), the game's own targeting on whoever they look at, where the platform has it, and the line in the [actions menu](../xel_core/jobmenu.md#the-actions-menu) (F5) |
| `"menus"` | The line in the actions menu (F5) only, and no prompt. It takes from the nearest one in reach it can take from, with the same rules |

The game's targeting has not been tried in the game yet.

## Configuration

`resources/xel_bag/config.luau`. After a change: `restart xel_bag`.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `locale` | string | `nil` | `nil`: the language of `xel_core`. Or one of `Config.text` |
| `helpless` | boolean | `true` | From who can't stop it |
| `snatch` | boolean | `true` | From behind, at any time |
| `reach` | number | `1.8` | Metres |
| `helplessMs` | number | `3000` | How long it takes, in thousandths of a second |
| `snatchMs` | number | `4000` | The same from behind |
| `pause` | number | `15` | Seconds between two tries by the same player |
| `spared` | number | `60` | Seconds nobody can pull at somebody again after it failed |
| `takes`, `searches`, `gives` | table | | The game's gestures for it: standing, from who lies there, and for who loses it |
| `back` | table | the game's bag, bone `61625` | The bag on the back, seen by everyone: `model`, and for a platform without `props.carry`, `bone` (a name or a number), `offset` and `rotation` |
| `handMs` | number | `650` | Thousandths of a second from the bag changing hands to its being seen there: when the hand reaches it |
