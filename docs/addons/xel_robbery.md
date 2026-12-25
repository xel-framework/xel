# xel_robbery

Robberies are **the game's own**, in its shops: a player threatens the clerk with a gun, empties the register, takes the
bundles of notes, as the game lets them. XEL adds two things. The police on duty get the alarm through
[the dispatch of `xel_jobs`](xel_jobs.md#alerts-the-dispatch): a zone that flashes on their map, and a question answered
with a key that sets their GPS route there (a robbery XEL refuses raises none). And the cash the game gives the robber
there becomes **dirty money** ([`native.money`](#a-robbery-of-the-games-step-by-step), off by default). The game's own cash is taken
back, so that it is never money twice.

XEL's own scripted hold-ups (a Hold up prompt, registers, cases, safes and vaults as points of XEL's, banks with a crew)
are still here, off by default: [`holdups = true`](#scripted-hold-ups) brings them back.

Everything is decided on the server. A player's game only says "I threatened the clerk here" and "the game gave me this
much cash here", and neither is believed as it is.

## What the server needs

The game's shops are off in an empty world. In `server.toml`:

```toml
ambient = true          # the game's people: the platform follows a shop robbery only with them on

[empty_world_parts]
block_shops = false     # the game's shops, their clerks and their robberies
```

Keep `hide_cash` on (the default of an empty world): the game's own cash isn't XEL's money and players shouldn't see it.
With `block_shops = false` the game's counters sell again: on the character's cash from platform build 198 on
([`money.game`](../xel_core/configuration/main.md#money)), for the game's own cash before.

What each part needs from the platform:

| Part | Platform |
|---|---|
| The robbery is one of XEL's: police, alarm, map mark, cooldown | p11.202 (build 197) and after: the robber's game hears the robbery event |
| The cash taken becomes dirty money | Build 198 and after: `money_changed`, and `shop_robbery` on the server |
| The game's cash is taken back | Build 198 and after: `wallet.add` |

On p11.202 a robbery of the game's is told to the police and starts XEL's cooldown, but pays nothing: the game's
cash stays the game's, hidden.

## A robbery of the game's, step by step

1. **The clerk is threatened.** The platform tells the games near the shop every second while the robbery lasts. The
   robber's game tells the server where. The server makes it a robbery of XEL's: at the nearest `robbery` place or shop
   of [`xel_shops`](xel_shops.md) within `native.reach` metres, of that place's kind. With none there, at the shop
   itself, of kind `native.kind` (`native.anywhere`). Every check of a hold-up applies: a gun of theirs in hand, police
   on duty (`police` of the kind), the crew, the cooldown. See [a refused robbery](#a-refused-robbery) for what happens
   when one fails.
2. **The police are told**, `alarm` seconds after it began (the kind's), in a message, in the chat and on their map, for
   `alertSeconds`, through [the dispatch](xel_jobs.md#alerts-the-dispatch): a flashing zone and *Respond? [Y] yes /
   [N] no*. With `dispatch = false`, or without `xel_jobs`, a mark on the map as before; those who come on duty later
   get it within 15 seconds. The robbers read that the alarm went off.
3. **The money.** Each time the game gives the robber cash there (`money_changed`), their game tells the server how
   much. The server pays it in dirty money (or in [marked bills](#marked-bills)) if all of this holds: a robbery of XEL's
   is under way there (or ended less than `native.grace` seconds ago), they are or were in its crew, they are near the
   site, and the robbery has paid less than `native.max` so far. Their
   game then takes the same cash back from the game's wallet.
4. **Leaving the shop's zone** (`zone` of the kind) ends the robbery for them. With nobody left it ends; the cooldown
   goes on, through restarts.

Where the game's cash is the character's ([`money.game`](../xel_core/configuration/main.md#money)), step 3 is left out: the core puts
back what the game gives, and only what the server itself hears (`shop_robbery`) is paid.

**`native.money` is off by default, and step 3 does nothing until you turn it on.** A player's game can lie about the
cash, and about the robbery: the server knows where the player stands, not whether they rob anyone there. With
`native.anywhere`, a changed game could be paid for robberies in an empty field: one an hour (`native.elsewhere`), and more beside the city's shops. What holds it back
when you turn `native.money` on: police on duty, a gun of theirs in hand, `native.max` for one robbery, and
`native.perHour` for one character, kept through restarts. Set both to what you can live with. With `native.anywhere =
false` it also takes a `robbery` place or a shop of `xel_shops` nearby, with its cooldown. At most `native.reports`
claims in 10 seconds are heard from one player.

**A server with `shop_robbery`** (build 198 and after) tells scripts of these robberies itself. `xel_robbery` listens; there is nothing to add. The
start is step 1, with every check and the police dispatch, whatever `native.money` says. What is taken is step 3, and
is paid only with `native.money` on. The server checks that the player is near and tells each thing once, but that a
shop is there is still the game's word, so the limits above hold here too.

The game doesn't say how much a bundle of notes held: each is worth `native.bundle`, and each register emptied
`native.register`. Once the server has told of one robbery, the players' own cash claims are no longer paid, so nothing
is paid twice. On a server without `shop_robbery` nothing changes.

## The bag

Nobody robs without a bag: any item with `holds`, as the `duffelbag` the shops sell. Without one they are told to buy one, no robbery
begins and nothing is paid. The game would go on and hang a bag of its own on their back, so in the shop they rob its button on tills and jewels is
off, and a bag of the game's is taken off at once. It ends the moment they carry one.

What is taken goes into the bag first, then the pockets, and a fence buys from both. Whoever takes the bag has what is in it.

`xel_core` switches the game's "pick up" off (`weapons.gameActions`), and with it the two that take the notes of a till and jewels. During a
robbery the server accepted, `xel_robbery` gives those two back to the robber, and only those.

`Config.bag = false`: a robbery needs no bag, and the game's own stays on their back.

## Jewels

Where the server tells of the game's robberies (`shop_robbery`, build 198 and after), what is taken in one of the game's **jewellers** comes into the
robber's bag as `robbery_jewels`: one for each thing emptied (a tray at a small jeweller, up to seven in one case at a grand one), up to `native.maxThings` for the whole robbery. A
[fence](#places) buys them. With bag and pockets full, what doesn't fit stays behind, and they are told.

This works whatever `native.money` says. Money in an empty field is only what a player's game says; here the server itself knows where the
city's jewellers are (`Jewellers` in `shops.luau`, from the game's map) and that the robber stands there, with a gun of theirs and the police told.
A `robbery` place of the kind `jewellery` counts as one too. What a fence pays for them counts in `native.perHour`, as money does.

What is given is a setting, by kind of shop or by the model of the thing taken:

```lua
Config.native.takes = {
	jewellery = { name = "robbery_jewels", count = { 1, 1 } },
	pawn = { name = "goldwatch", count = { 0, 1 } }, -- at a `robbery` place of the kind pawn
	["1a2b3c"] = false,                             -- a thing of this model is worth nothing, wherever it is
}
```

To learn the models, set `native.tell = true` and rob the place once: the server's console names each thing taken or emptied. The models of a till, of its notes and of a jeweller's
tray are there already: add yours, `Config.native.takes["1a2b3c"] = …`, and they stay. The game's own copy of the
jewels stays in the game's inventory, where it is worth nothing to XEL.

## A refused robbery

XEL can't stop the game's robbery: when the server says no (too few police, the cooldown, a gun that isn't theirs, the
crew...), the game's robbery goes on. The robber is told once, at the start, why and that it brings nothing: "Too quiet:
not enough police on duty (0 of 1 needed). Nothing you take here will be worth anything." It stays refused while that
robbery of the game's lasts (its site heard again within 30 seconds), even if police come on duty meanwhile. The police
aren't told. The cash the game gives there is never paid in bills or dirty money, and the robber's game takes it back
(`wallet.add`, build 198 and after). On p11.202 the game's cash isn't taken back: it stays the game's, hidden by `hide_cash`,
and XEL pays nothing for it either way.

## Marked bills

The cash of a till is plain cash: it is paid straight to the dirty money account. A bank's notes are marked, as the game
itself calls them: they are paid in marked bills (`native.payBank`). A bank is one of the city's (`Banks` in `shops.luau`),
or a `robbery` place of the kind `bank`. For the shops, with `native.pay = "item"` it is paid
in marked bills too. With no room in the bag nor the pockets, it is dirty money either way.

`markedbills`, one for each dollar, 1 gram each. A `fence` buys them for dirty money (`Config.fence.markedbills`, 1 by
default: one dollar of dirty money for each). Another resource can take them as it likes (`player:removeItem`), for a
laundering job of its own.

## Scripted hold-ups

Off by default. `holdups = true` brings them back: XEL's prompt, aiming at XEL's clerk, and XEL's own registers, cases,
safes and vaults. A robbery of the game's at one of these places then has XEL's spots too. Where the game has a clerk of
its own behind the counter, that one is there instead of XEL's: threatening them starts the game's robbery.

### How players do it

1. **Hold the place up.** With a gun of theirs in hand (`guns`), they walk up to the counter: XEL's prompt **Hold up**
   shows within `start` metres of the counter or the clerk while a weapon is in hand, on every platform build and in both
   [modes](../xel_core/interaction.md#the-two-modes). Any weapon: if it can't do it, pressing the key says why. While it
   shows, it takes the place of a shop's own prompt. Two more ways start it on the platform after build 196, without the key:
   aiming at the person XEL put at the place, and threatening the game's own clerk in one of the game's shops (the platform
   shares those robberies and tells the robber's game, the robbery event; the nearest place within `native.reach` metres is
   held up, with every check below). Neither has been tried in the game yet: the prompt is there in case they don't work.
2. **Work the spots.** XEL's prompt shows at each register, case, safe or vault that can be worked now, with a red mark on
   the ground. On platform builds with the game's targeting (after build 196), the same spots are on it too, unless the
   owner chose menus. The HUD says how many are left.
3. **Get out.** Leaving the zone ends the robbery for them. What they took is theirs already.

The clerk raises their hands in every player's game where the platform can do it (after build 196); elsewhere they stand on.

### Places

| Type | What it is |
|---|---|
| `robbery` | Where a clerk can be held up. Someone stands there (move them with **Where they stand** in `/place`), with no key and no mark on the ground. Its setting `kind` is `store`, `pawn`, `jewellery` or `bank` (`store` without it) |
| `robbery_spot` | A register, a case, a safe, a vault or its cash. Settings: `robbery`, the name of the `robbery` it belongs to (or `shop`, the name of a shop of `xel_shops`), and `what`: `register`, `case`, `safe`, `vault` or `cash`. Players never see it until a robbery begins |
| `fence` | Buys what robberies give, marked bills too, for dirty money. Leave `fence` empty in the config and there is none |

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

### A hold-up, step by step

- The one who holds the place up needs the gun's item in their pockets and that gun in hand, and must be within `start`
  metres of the clerk or the point. Police on duty can't, unless `lawCanRob`.
- It begins only with `police` officers on duty, `crew` players in the zone, and the place's cooldown over. The cooldown
  starts at once, and stays through restarts.
- Everyone in the zone who isn't police on duty is in the crew. Someone who comes in later and aims at the clerk, or works a
  spot, joins it.
- Each spot is worked once, by one player at a time. The bar stops if they move more than `reach` metres away. A spot with
  `after` waits until every spot of that kind is done, and their `opens` seconds have passed (the vault's door).
- `alarm` seconds after the start, the police on duty are told, in a message, in the chat and on their map, for
  `alertSeconds`: through [the dispatch](xel_jobs.md#alerts-the-dispatch) (a zone that flashes, *Respond? [Y] yes /
  [N] no*, Y sets their GPS route there and tells the others who goes). With `dispatch = false`, or without `xel_jobs`
  running, a mark on their map only, as before. Those who come on duty later get the mark within 15 seconds.
- A robbery ends when nobody of the crew is left in the zone, or after `limit` seconds. The clerk stands again.

## Why nothing happens

Every refusal is said to the player who tried. If nothing at all is said, go down this list.

A robbery of the game's: no clerk or nothing told at all, look at `block_shops = false` and `ambient = true` in
`server.toml` ([above](#what-the-server-needs)). The alarm but no bills: the server's build is p11.202 or older, or
`native.money` is off, as it is by default. A refusal is in the table below. For XEL's own hold-ups:

1. **Is `holdups = true`?** Then, **is there anything to hold up?** `/place list` must show `shop` places whose `stock`
   is `general` (or none set), or `robbery` places. Shops of other stocks (`guns`, `hardware`) are not robbed unless
   `shops` says so.
2. **Does the prompt show?** Walk up to within `start` metres (8) of the counter or the clerk with a weapon in hand, and
   look for **Hold up**, then press the key. A place just put down with `/place add` reaches players' games within 5
   seconds. No prompt with a weapon in hand: `restart xel_robbery` in the server's window, and look at its errors there.
3. **What the player is told, and what to do:**

| Told | Why | What to do |
|---|---|---|
| You need a gun in your hand | Nothing in hand | Take out a gun |
| That won't scare anyone | A knife, a bat, a torch: no gun, and not one of `weapons` | Hold a pistol or a rifle |
| That gun isn't yours | That gun is in hand but its item isn't in the pockets: one picked up, or given by the platform's own weapons menu | Buy or get the item, then use it from the inventory |
| Not while on duty | Police on duty can't rob (`lawCanRob`) | Go off duty |
| Too quiet: not enough police on duty (0 of 1) | The kind needs `police` officers on duty; a store needs 1 | Someone of a `law` job goes on duty, or set `police = 0` for the kind to try alone |
| You need 2 people | The kind needs `crew` players in the zone | Bring someone |
| Nothing to take here yet. Come back in N min | The place's cooldown, kept through restarts | Wait, or try another place |
| Too far away | Farther than `start` metres from the clerk and the point | Walk closer |
| Nothing to hold up here | The place was taken away or changed meanwhile | Check `/place list` |
| Not now: on foot, free to move | In a car, cuffed, down, or in another world | Get out, get free |
| Hold-ups aren't ready yet | The database of `xel_robbery` couldn't be read or written | Look at the server's window: it says why |

4. **The alarm and the map mark** come only once a robbery has begun, `alarm` seconds after it (20 for a store), and
   only to police on duty.

## Configuration

`resources/xel_robbery/config.luau`. After a change: `restart xel_robbery`.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `locale` | string | `nil` | `"en"`, `"fr"`, or one you add to `Config.text`. `nil`: the language of `xel_core` |
| `holdups` | boolean | `false` | XEL's own scripted hold-ups: the Hold up prompt, aiming at XEL's clerk, the spots. `false`: only the game's own robberies |
| `police` | list | `{ "law" }` | Job types that are told, and count as police |
| `lawCanRob` | boolean | `false` | `true`: police on duty may rob too |
| `alertSeconds` | number | `300` | How long the robbery stays on the police's map after the alarm, at most |
| `alertAfter` | number | `60` | And once the robbers are gone: seconds more, for the officers on their way. `0`: off the map at once |
| `dispatch` | boolean | `true` | The alarm through [`xel_jobs`' dispatch](xel_jobs.md#alerts-the-dispatch). `false`: a mark on the map only |
| `alertRadius` | number | `nil` | Metres of the flashing zone. `nil`: `xel_jobs`' `dispatch.alerts.radius` (60) |
| `guns` | boolean | `true` | Any gun that takes rounds does it, of [`xel_core`'s `config/guns.luau`](../xel_core/configuration/guns.md). `false`: only those of `weapons` |
| `weapons` | table | | These too: item name and the weapon in hand that goes with it, in hex as in `xel_core`'s `config/weapons.luau` |
| `weapons.pistol` | string | `"362c337e"` | The pistol |
| `weapons.rifle` | string | `"13a8dc79"` | The rifle |
| `shops` | table | | Shops of `xel_shops` robbed as a kind, by their `stock`. `{}`: none |
| `shops.general` | string | `"store"` | Shops that sell `general` are held up as stores |
| `start` | number | `8` | Metres from the clerk or the point to hold it up. XEL's prompt **Hold up** shows that far too. A robbery of the game's begins from further: `native.reach` |
| `reach` | number | `2` | Metres from a spot to work it |
| `bag` | boolean | `true` | No robbery without a [bag](#the-bag) |
| `pause` | number | `1` | Seconds between two things one player does |
| `native.reach` | number | `15` | Metres from a `robbery` place or a shop within which a robbery of the game's is that place's |
| `native.elsewhere` | number | `3600` | With `anywhere`: seconds before a character can begin another robbery away from every shop of the city (`shops.luau`). 0: no wait |
| `native.anywhere` | boolean | `true` | A robbery of the game's far from any place is one of XEL's at that shop, of `native.kind`. `false`: only at places |
| `native.kind` | string | `"store"` | The kind of those: its police, alarm, cooldown, zone |
| `native.money` | boolean | `false` | The cash the game gives in its robbery becomes dirty money (the platform after p11.202). [What it trusts](#a-robbery-of-the-games-step-by-step) |
| `native.pay` | string | `"dirty"` | `"dirty"`: dirty money. `"item"`: `native.item`, one for each dollar |
| `native.payBank` | string | `"item"` | The same in one of the game's banks, whose notes the game itself calls marked bills |
| `native.item` | string | `"markedbills"` | The item of the marked bills |
| `native.takeBack` | boolean | `true` | The robber's game takes the same cash back from the game's wallet (the platform after p11.202) |
| `native.max` | number | `2000` | The most one robbery pays |
| `native.perHour` | number | `4000` | The most one character is paid for the game's robberies in an hour, wherever they are. `0`: no limit |
| `native.grace` | number | `20` | Seconds after a robbery ends that cash the game gives still counts |
| `native.reports` | number | `10` | Claims of cash one player's game may make in 10 seconds |
| `native.bundle` | list | `{ 60, 140 }` | With `shop_robbery` and `native.money`: dollars for each bundle of notes taken, `{least, most}`. `{ 0, 0 }`: nothing |
| `native.register` | list | `{ 0, 0 }` | With `shop_robbery` and `native.money`: dollars for each register emptied |
| `native.things` | boolean | `true` | With `shop_robbery`: what is taken at a jeweller is [jewels](#jewels). `false`: worth what notes are |
| `native.takes` | table | | What a thing taken is, by kind of shop or by its model in hex, which goes first: `{name, count = {least, most}}`, `"money"` or `false` |
| `native.takes.jewellery.name` | string | `"robbery_jewels"` | The item for each thing taken at a jeweller |
| `native.takes.jewellery.count` | list | `{ 1, 1 }` | How many, `{least, most}` |
| `native.takes.3c9505901757566a` | item, `"money"` or `false` | `false` | The other half of a tray, always emptied with it |
| `native.takes.4ac0c875d0ca22b7` | item, `"money"` or `false` | `"money"` | A bundle of notes |
| `native.takes.7b6fee9fca26241b` | item, `"money"` or `false` | `"money"` | A till |
| `native.maxThings` | number | `12` | The most items one robbery gives this way, to all its robbers together |
| `native.tell` | boolean | `false` | The server's console names the model of each thing taken |
| `Config.kinds` | table | | The kinds of robbery (below) |
| `Config.items` | table | | Things this resource makes: `markedbills`, `robbery_jewels`, `robbery_goldbar`, with their weight in grams |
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
| `steps` | XEL's own hold-ups: what can be done, by the `what` of the spots: `register`, `case`, `safe`, `vault`, `cash` |

| In a step | What it does |
|---|---|
| `ms` | How long the bar takes |
| `dirty` | `{least, most}` dirty money |
| `items` | `{ { name, count = { least, most } } }`: things, in the bag, then the pockets. With no room, nothing is given and the spot stays to do |
| `item` | An item needed for it. `use = true`: it is used up |
| `after` | A kind of spot to finish first |
| `opens` | Seconds after it is done before what is `after` it can be reached |

The defaults: a store (register, safe), a pawn shop (register, cases of gold watches, safe), a jeweller (cases of jewels)
and a bank (registers, a vault with a two-minute door, then the cash and gold bars; three police, a crew of two).

## For scripts: telling of a robbery

A resource that learns of one of the game's robberies another way can pass it on, with the same checks:

```lua
-- server.luau of that resource, once it has heard of a robbery and checked what it can
call("xel_robbery", "nativeRobbery", source, "start", x, y, z)        -- they threatened the clerk at this site
call("xel_robbery", "nativeRobbery", source, "loot", x, y, z, amount) -- they took this much money there
```

`true` when it was taken in, `false` for wrong values. Then, in its own time: `"start"` is step 1 above, `"loot"` is step
3 (paid as `native.pay` says, up to `native.max` for one robbery and `native.perHour` for one character, the same counts as the cash
`xel_robbery` hears itself). It is paid even with `native.money = false`, which is only about what players' games say:
check the amount before you pass it on. Anything else is ignored.

## Limits
- Not tried in the game yet: the robber's game hearing the robbery event, the amounts `money_changed` gives for a bundle of
  notes, and `wallet.add` taking it back during a robbery. The game may put some of the take in its stash instead of the
  cash; only a rise of the cash is counted.
- With `block_shops = false`, the game's counters sell for the character's cash; on build 197, or with `money.game = false`, for the game's own, which players can't see (`hide_cash`).
  Robbery cash is taken back, so they have little of it.
- A robbery the server refuses goes on in the game: XEL can't stop it, it only pays nothing and tells the police nothing.
  A "suspicious activity" call to the police for those could come later; there is none.
- The cooldown is of a place or a shop, not of a player. A shop with no place of ours is known by where it is, in
  squares of 20 metres.
- XEL's own hold-ups: aiming at XEL's clerk, the clerk's raised hands and the game's targeting need the platform after
  build 196. The game's own registers, cases and safes don't open for XEL's spots: their models aren't known to scripts.
  There is no sound of an alarm.
