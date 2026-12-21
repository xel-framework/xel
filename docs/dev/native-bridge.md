# Native bridge: the game's own shops, food, ATMs and robbery money in XEL

Status: **plan, help wanted.** This page says what is needed and what is known. Whoever takes a part writes the code in
this branch (or a branch from it) and changes this page to say what was done.

The game has its own economy: shop clerks and counters, food and drinks, vending machines, ATMs, banks, and
robberies with their own registers, safes and loot. A XEL server keeps its own money and items instead (the wallet,
the bank accounts, the pockets). The goal is that what a player does with the game's own things counts in XEL: buying
at a counter takes XEL money and gives a XEL item, eating restores XEL's hunger, an ATM opens the XEL bank, money taken
in a robbery is XEL dirty money. The game's own money is never used.

Planned shape: one resource, `xel_native`, with every part optional in its config, and nothing in it that a server
can't turn off. With `Config.interaction = "menus"` in `xel_core`, each part falls back to a menu at the same place.

## What is known

- **The game's world systems are off on XEL's servers.** XEL's servers run `empty_world = true`, which switches off the
  game's `Shops` world system (`block_shops`, and `block_world_systems`). With it off, the shops, clerks and the game's
  own robberies don't exist at all. Part 1 below finds out what can be switched on alone.
- **The game's own shop robberies are shared since FasterMP PR #1116** (merged 2026-12-20). The parts are the clerk at
  gunpoint, registers, safes, the alarm panel, the camera recorder and a stash bag, and banks with teller cash and a
  safe. A client resource can read `sixm:robbery` (site, robber, place, loot). Server resources don't hear it, and the
  money taken is the game's own (hidden by `hide_cash`).
- **The game's money is hidden, not removed.** `hide_cash` hides it. What the game pays or takes still changes it.
- **XEL already has** the wallet (cash, bank, dirty money), items and their uses (eat, drink), hunger and thirst
  (`xel_vitals`), shops at places (`xel_shops`), and the bank (`xel_banking`). Read
  [architecture](./architecture.md) and the `xel_core` docs first.
- **The robberies themselves are being written in `xel_robbery`** (separate PR). This bridge only gives it the game's
  own parts: the money, the clerk, the register.

## Found so far (FasterMP main at f9c9ed5, 2026-12-20; release p11.201 is build 196)

Read from FasterMP's `docs/modding/reference.md` and `docs/hosting/server-toml.md`, and seen on a live XEL 1.0 server
(build 196) that ran with the game's shops on for a day.

| Part | What FasterMP has | What is missing (a FasterMP PR) |
|---|---|---|
| 1. Shops on alone | Yes. Keep `empty_world = true` and set `block_shops = false` in `[empty_world_parts]`: the stock shop interaction and Refuel come back, everything else stays off. `block_world_systems` (build 197) only switches the `Shops` world system off while `block_shops` is on too, so it can stay on. Traffic and crowds are not empty-world parts: `ambient = false` at the top level. | Not seen yet: whether clerks still stand behind counters with `ambient = false`. To check in game. |
| 2. Game money into XEL | Nothing reads or sets the game's wallet. `hide_cash` / `hud.hide("cash")` only hide its figures. | A client read of the game's money (cash and bank), and a way to set it back (or an event when it changes). Without it nothing can be watched or taken back. |
| 3. Counters and clerks | The shops work, but they spend the game's wallet. With `hide_cash` the player sees no money and can't buy: XEL cash never reaches the counter. Seen on the live server. | An event when the game's own purchase happens (item, price), or a way to refuse it. Until then the workable route is `block_shops` on and XEL shops (`xel_shops` places, or `npc.create` clerks with `interact`) where the game's stores are. |
| 4. Food and drinks | Nothing tells a script that the player ate or drank with the game's own animation. Seen: the game's food and water picked up in the world change nothing in XEL. | An event for the game's own consumption (what, how much). |
| 5. ATMs | Yes, on main (build 197, not released yet): `block_atms` switches the game's ATMs off on any server, and client `atm.near(radius)` finds the one the player stands at (`{x, y, z, heading, model}`). Nothing is missing: `xel_banking` can open its cash machine menu there, gated on `type(atm) == "table"` so build 196 stays as it is. | The server can't check that an ATM is there (a client's claim). Acceptable for deposit and withdraw of the player's own money, with `atmLimit` and the usual distance and rate checks. |
| 6. Robbery money | `sixm:robbery` reaches client resources: `"start"`, `"loot"` (`done` 1 used, 2 emptied, 3 taken) and the server's `"site"` every second within 400 m. Server resources never hear it. | The amount of money taken isn't in it, and the game pays it into the game's wallet (part 2). `xel_robbery` can count `"loot"` items with `done = 3` on registers and safes and pay its own amounts, checked on the server against an open robbery at that place. |

So parts 1, 5 and 6 can be written now; 2, 3 and 4 wait for FasterMP (or take the XEL-shops route for 3).

**Done: part 5.** `xel_banking`'s `gameAtms` (off by default): see [xel_banking](../addons/xel_banking.md#the-games-own-cash-machines).

**Done: part 6**, and part 2 for robbery cash. `xel_robbery` makes the game's own shop robbery one of XEL's from
`sixm:robbery` in the robber's game (police, alarm, cooldown), and pays the cash `money_changed` shows there in marked
bills, taking it back with `wallet.add` (both after p11.202): see [xel_robbery](../addons/xel_robbery.md).

**Done: part 2, with FasterMP after p11.202.** FasterMP's `wallet` resource (its pull request 1318, merged 2026-12-21)
keeps the game's cash and bank (BuckMe) at a server's balances, and reports what the game then does with them by
itself (`wallet:game`). `xel_native` sets them to the character's XEL cash and bank and books each report: a spend off
the account it came from, a cash machine as a move, a payment as dirty money within `earnOnce` and `earnHour`. See
[xel_native](../addons/xel_native.md). This is not the game's money used beside XEL's: XEL's balances stay the only
truth, the game shows them and says what it did, and a refused report puts it back. So the game's own shops, cash
machines, BuckMe and robberies' tills can be on (part 1), and what they cost or pay counts in XEL. The two work
together: what the game pays a robber during a robbery is `xel_robbery`'s (`call("xel_robbery", "robbing", source)`),
paid in marked bills and not booked by `xel_native`, whose next balances take the cash out of the game; and
`xel_robbery` doesn't take it back itself where `xel_native` keeps the player's wallet (`call("xel_native", "money",
source)`), so it never leaves twice.

The game's pumps sell XEL fuel with `xel_fuel`'s `gamePumps` (`pump.near`, same version).

Still open: part 3's goods. A purchase at the game's counter is booked as money, but what it gave stays the game's:
FasterMP doesn't know yet which item a purchase bought (its "purchase audit", open in
[game money](https://github.com/traidy2222/FasterMP/blob/main/docs/dev/game-money.md)). Part 4 (food) is as above.

## Parts (take one, say so in the PR)

1. **Which of the game's systems can be on.** Find out, with FasterMP's server settings and code, whether shops and
   their clerks can run with `empty_world = true` and no traffic or crowds, and what each `block_*` switch removes. If
   FasterMP has no switch for "shops on, the rest off", write down exactly what is missing: that's a FasterMP PR.
2. **Money: the game's into XEL's.** Watch the game's own money in the player's game. When it goes up (loot, a
   robbery, a pickup), set it back and ask the server to add the same amount to XEL. Dirty money for robbery loot, and
   cash otherwise (config). The server decides. It trusts nothing from the client: it checks the amount against what
   the player could have taken (a robbery in progress at that place, its loot), how fast, and how far. Add cases to
   `tests/attacks.test.mjs`.
3. **Counters and clerks.** Buying from the game's shop counter or a vending machine takes XEL money and gives the XEL
   item. Map the game's goods to XEL items in config, by model or name. If the game's own purchase can't be stopped,
   take it back right after. The server holds prices and stock.
4. **Food and drinks.** When the player eats or drinks with the game's own animation (bought, or from a machine), XEL's
   hunger and thirst go up through `xel_vitals`, the same as XEL's items.
5. **ATMs and bank counters.** Use the game's ATM models and bank tellers as places for `xel_banking`: the game's own
   prompt or aim on them (FasterMP `prop.place` with `interact`, `target`), which opens XEL's bank.
6. **Robbery money for `xel_robbery`.** Give `xel_robbery` the game's loot and clerk events (from `sixm:robbery` on the
   client, sent to the server and checked there), so a robbery at a game shop pays XEL dirty money and alerts the
   police.

## Rules for each part

- Follow [AGENTS.md](https://github.com/xel-framework/xel/blob/main/AGENTS.md) and
  [CONTRIBUTING.md](https://github.com/xel-framework/xel/blob/main/CONTRIBUTING.md): tests, docs, CHANGELOG, player
  texts in English and French.
- The server decides everything about money and items. Every client message is checked (place, rate, amount).
- Off by default if it changes how a server plays. Each part can be turned off alone.
- Say in the PR what was seen in the game and what was not.
