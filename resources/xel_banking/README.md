# xel_banking

Banks and cash machines. Deposit, withdraw, transfer to another character by citizen ID (also while
they are offline), and the list of recent movements.

## Places

Stand there and type `/place add bank central`, or list them in `xel_core/config/places.luau`.

| Type | What it does |
|---|---|
| `bank` | Everything |
| `atm` | Deposit and withdraw only, up to `atmLimit` each time |

The limit is for one operation, not for a day: a patient player can repeat it.

With `gameAtms`, the server can't check that a machine is really where a player's game says. It only lets them move
their own money there, up to `atmLimit`, standing near that spot. A player with a changed game could use a cash machine
anywhere they stand.

## Settings (`config.luau`)

| Setting | Meaning |
|---|---|
| `locale` | `"en"` or `"fr"`, or a table you add to `Config.text` |
| `reach` | Metres someone may be from the counter |
| `atmLimit`, `transferMax` | Most per operation; 0 for no limit |
| `history`, `dateFormat` | How many movements are listed, and how their date is written |
| `pause` | Seconds between two operations of one player |
| `gameAtms`, `gameAtmReach` | `true`: the world's cash machines open the `atm` menu where the game's own doesn't move the character's money (xel_core's `money.game`), with no place to add (on by default). Needs a game with `atm.near` (build 197 and later). `gameAtmReach`: metres a player may stand from the machine their game found |

An app in the game's own phone (`phoneApp`) shows the balance and the last movements. With `empty_world` on, the phone needs
`block_phone = false` in `[empty_world_parts]` of server.toml.

A transfer shows the other person's name before it is confirmed, so a player who knows a citizen ID
can learn the name behind it.

No commands.
