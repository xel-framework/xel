# xel_banking

Banks and cash machines. Players deposit, withdraw, send money to another character (also while they are
away), and look at their last movements.

## Places

| Type | What players do there |
|---|---|
| `bank` | Everything |
| `atm` | Deposit and withdraw only, up to `atmLimit` each time |

```text
/place add bank central Central bank
/place add atm harbour
```

More on putting places down: [Places](../xel_core/places.md).

### The game's own cash machines

With [`money.game`](../xel_core/configuration/main.md#money), as it comes, the game's own cash machines move the character's money, and they
are used as they are.

#### Our page on their screen

With `screen = true`, as it comes, a page of XEL's takes the place of what the game shows on the machine's screen. The rest is the game's: its
button, the walk up to the machine, the camera and the hand. On it: withdraw and deposit up to `atmLimit` each time, the last movements, and
transfers, with the other person's name before anything is sent (`screenTransfer = false` leaves them to the banks). It is used with the mouse, the
keys (arrows, Enter, Escape, or the game's own keys) or a controller. A controller can't type an identifier: transfers need a keyboard.
After **Leave**, one more press of the game's key steps back from the machine.

It needs a platform with `atm.near` and `camera.get`: elsewhere the game's own screen stays. With `screen = false` too, and that one has no `atmLimit`.
The page is `ui/`: its colours are at the top of `screen.css`.

### When the game's machine can't do it

Where the game's menu can't do it, every cash machine the world has opens the `atm` menu instead, with no place to put down
(`gameAtms = true`, as it comes). XEL sees it by itself, in each player's game: the bank the game shows isn't the character's (build 198, where
that account doesn't exist in the game), or `money.game` is off. An account that has been empty since they came in says nothing yet: both
prompts show until there is money on it. The prompt shows when a player stands at
one. It needs a game with `atm.near` (build 197 and later): on older games nothing shows.

Without `money.game`, ask for the game's machines to be off in server.toml, so its money can't come out of them. Try it on your
server: in our last trial the game's machines still opened with it.

```toml
block_atms = true
```

The server can't check that a machine is really where a player's game says it is. It only lets them move their own
money there, up to `atmLimit`, standing within `gameAtmReach` of that spot. A player with a changed game could use a
cash machine anywhere they stand. Set `gameAtms = false` if that matters to you, and put `atm` places down instead.

### An app in the game's phone

With `phoneApp = true`, as it comes, the phone the game gives every player has one more app: what they have at the bank and on
them, the identifier others need to send them money, and their last movements (11 at most, as many as `history` if that is less).
It is to read only: money moves at a bank or a cash machine.

It is not a page of ours but one of the phone's own screens with other words in it, so it uses the platform's
`phone.app_add`. Where a game's phone can't be changed, nothing shows. The tile comes the next time the phone is opened.
Its icon is `phone_icon.luau`, a PNG as text: put your own there.

A server with `empty_world = true` keeps the game's phone away from players. Let it out in server.toml:

```toml
[empty_world_parts]
block_phone = false     # the game's own phone (arrow up)
```

## Configuration

`resources/xel_banking/config.luau`. After a change: `restart xel_banking`.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `locale` | string | `"en"` | `"en"`, `"fr"`, or one you add to `Config.text` |
| `reach` | number | `5` | Metres. Someone who walks further away is done |
| `atmLimit` | number | `2000` | Most per operation at a cash machine. `0`: no limit. Not a daily limit: they can do it again |
| `transferMax` | number | `1000000` | Most per transfer. `0`: no limit |
| `history` | number | `20` | Movements shown, 200 at most |
| `dateFormat` | string | `"%d/%m %H:%M"` | How dates are written. `"%m/%d %I:%M %p"` for month first |
| `pause` | number | `1` | Seconds between two operations |
| `screen` | boolean | `true` | Our page on the screen of the game's cash machines. `false`: the game's own |
| `screenTransfer` | boolean | `true` | Transfers on that page too |
| `gameAtms` | boolean | `true` | The world's cash machines open the `atm` menu where the game's own doesn't move the character's money. Needs platform build 197 or later |
| `gameAtmReach` | number | `2.5` | Metres a player may stand from the machine their game found |
| `phoneApp` | boolean | `true` | An app in the game's phone |
| `phoneHide` | table | `{ "daaf4950" }` | Apps of the phone to take off, by id. Contacts is off because opening it on a server crashes the player's game. Add `"0c727881"` for the game's own bank. Only with `phoneApp` |
| `Config.text` | table | | Every text players read, by language |

## Good to know

- A transfer needs the other person's identifier: `/whoami` shows one's own.
- The name behind it is shown before the player confirms. So someone who knows an identifier can learn the name.
- There are no commands.

## For scripts

Banking is [`player:moveMoney`](../xel_core/server/player.md#movemoney),
[`player:transferMoney`](../xel_core/server/player.md#transfermoney) and
[`player:getTransactions`](../xel_core/server/player.md#gettransactions). The reason you give with a payment is
what players read in their movements.
