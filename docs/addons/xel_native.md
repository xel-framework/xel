# xel_native

The game's own money is XEL's. Its cash in hand is the character's `cash`, its bank (BuckMe) their `bank`. The game's
shops, cash machines, BuckMe and pumps then take and move XEL money, and what the game pays (a till, a fence, money
picked up) is booked in XEL as dirty money, within limits.

::: warning Needs FasterMP after p11.202
It works with FasterMP's `wallet` resource, which comes with the FasterMP version after p11.202 (the game's own money
for servers, FasterMP pull request 1318). Older games do nothing, and `xel_native` says so once in the server's console.
Not tried in the game yet.
:::

## Install

1. A FasterMP server after p11.202. An empty world (`empty_world = true`, as XEL servers run) doesn't install the
   `wallet` resource by itself: copy the folder `resources/wallet` of that FasterMP version into your `resources/`.
2. Copy `xel_native` into `resources/`.
3. Switch the game's money places back on in `server.toml`, the ones you want:

```toml
[empty_world_parts]
hide_cash = false     # the game's own money on screen: XEL's cash and bank
block_shops = false   # its shops and their counters
block_atms = false    # its cash machines
```

`block_rentals`, `block_world_systems` and `block_lockon` (holding up a clerk) bring back more of what costs or pays.
FasterMP's [list](https://github.com/traidy2222/FasterMP/blob/main/docs/dev/game-money.md) says which part does what.

Only one economy may set the game's money: don't run FasterMP's Online mode beside it.

## How it works

- When a player's game starts, and after every change of their cash or bank, their game is set to XEL's two
  balances. Dirty money stays XEL's own.
- Whatever the game then does by itself comes back as one change of the two:
  - **Both down: a spend.** Off the side the game took it from. If that side doesn't hold it all, the rest comes
    off the other one, as the game itself does.
  - **One up, the other down by as much: a move.** A cash machine. Nothing is spent or paid.
  - **More in all: a payment.** It goes to `money.earnings`, dirty money unless you change it, and the player is told.
    One payment of more than `money.earnOnce`, or more than `money.earnHour` in an hour, is refused, all of it.
- A refused or impossible change is put back: their game is set to XEL's balances again.
- The game keeps at most $20,000 in hand (`money.cashCap`, its own limit). A character with more keeps it in XEL: the
  game shows $20,000, and what is spent from it is booked all the same.
- Each change is in their history, as **The game's shops**, **Fuel** or **Cash machine**, and **Paid in the game**.

What the game gives for the money, clothes, food or a gun from its shops, stays the game's: XEL doesn't know what was
bought, only what it cost. XEL's own weapon rules may take away a gun bought at the game's counter: keep `block_shops`
on if that matters to you.

## Robberies

With [`xel_robbery`](xel_robbery.md), the cash the game gives during one of its shop robberies is that resource's: it
checks the robbery and pays marked bills. `xel_native` doesn't book it as well. It only sets the game's cash back to
XEL's, which takes the robbery's cash out of the game, and `xel_robbery` doesn't take it back a second time. What only
moved between cash and bank meanwhile is booked, and a purchase still costs.

Another resource can do the same as `money.robberies`: `provide("robbing", function(source) return ... end)`, true
while what the game pays that player is its own.

## Prices

`money.prices` sets what the game's shops charge, by item: `["1a2b3c4d"] = 150`. In the game, `/prices` writes every
item and its price to `prices.txt` in FasterMP's folder. Empty: the game's own prices.

## Configuration

`resources/xel_native/config.luau`. After a change: `restart xel_native`.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `locale` | string | `nil` | `nil`: the language of `xel_core`. Or one of `Config.text` |
| `money` | table | | The game's own money as XEL's |
| `money.enabled` | boolean | `true` | `false`: the game's money isn't touched |
| `money.cashCap` | number | `20000` | The most cash in hand the game shows: its own limit |
| `money.earnings` | string | `"dirty"` | Where what the game pays goes: `"dirty"`, `"cash"` or `"bank"`. `false`: refused |
| `money.earnOnce` | number | `5000` | The most the game may pay at once. A payment of more is refused, all of it |
| `money.earnHour` | number | `20000` | The most one character is paid by the game in an hour |
| `money.prices` | table | `{}` | What the game's shops charge, by item hash: `["1a2b3c4d"] = 150` |
| `money.robberies` | string | `"xel_robbery"` | The resource that pays the game's robberies. What the game pays a player while it says they rob is its own, not booked here. `false`: none |
| `log` | boolean | `true` | Write in the console what is refused, and a game that doesn't take a write |
| `Config.text` | table | | Every text players read, by language |

## For scripts

`call("xel_native", "money", source)` is `true` once that player's game wallet is kept here (FasterMP's `wallet`
resource said hello). `xel_robbery` asks it.

## Good to know

- What a player's game says it did is its claim. A spend can only take their own money. A payment is limited, and
  dirty money by default, as a till or a fence pays in the game. A changed game could still pay itself up to the
  limits: lower them, or set `money.earnings = false`.
- The game's pumps sell XEL fuel with [`xel_fuel`](xel_fuel.md#the-games-own-pumps) (`gamePumps`), and its cash
  machines can open XEL's bank with [`xel_banking`](xel_banking.md#the-games-own-cash-machines) (`gameAtms`) instead
  of their own screen.
- Free roam only: FasterMP never touches a player's story save.
