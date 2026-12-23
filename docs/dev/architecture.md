# Architecture

How the core is built, for people who change it. The messages between its pieces are in
[Internal contracts](contracts.md).

## The pieces

```text
resources/xel_core/
  sdk/xel.luau    what every resource carries a copy of: the global XEL
  config/         settings
  locales/        texts
  server/         the core
  client/         the half in the player's game: the page, the body, places, the text fallback
  ui/             the page: plain HTML, CSS and JavaScript, without a build step
```

| File in `server/` | What it does |
|---|---|
| `util.luau` | Small tools. Makes `Core`, the table the other files share |
| `db.luau` | Saving and reading |
| `schema.luau` | The tables, and how an older database becomes a newer one |
| `registry.luau` | Jobs, gangs, items, staff groups: from the config and from other resources |
| `money.luau`, `society.luau` | Money of characters, shared accounts, the list of movements |
| `inventory.luau` | Slots, weight, stashes, and what players ask of them |
| `characters.luau` | One object per character |
| `vehicles.luau`, `weapons.luau`, `places.luau`, `zones.luau` | What their names say |
| `sessions.luau` | From connecting to playing, and back |
| `life.luau` | What goes on by itself: hunger, salaries, going down, saving positions |
| `rpc.luau` | What other resources can ask |
| `commands.luau` | The commands |
| `main.luau` | Starting and stopping |

## Resources and the core

Resources on the platform share nothing: no memory, no exports, only events. On the server, `emit` reaches every resource
in order, after the running handler. Players can't send those events.

The SDK builds its calls on that. `player:addMoney(...)` sends `xel:rpc` with a number, and sleeps. The core
does the work and sends the answer back with the same number; the SDK wakes the thread. If 10 seconds pass, it
wakes with `timeout`.

Since build 196 the platform also has synchronous calls between resources of one side (`provide`, `call`). The SDK
asks the core that way first (`rpc`, in [contracts](contracts.md#1-sdk-to-core-server)). A method that ends without
waiting, as most do for a connected player, answers on the spot, and the thread never sleeps. One that waits goes on
in its own thread in the core and answers by the event, as before. Anything the call can't carry falls back to the
events, without running the method twice.

Each resource also keeps a **mirror** of every player. The core sends each change before it sends the answer to
the call that caused it, so a script that reads `player.money` after its own call sees the new amount. A direct
call's answer carries the changes it made; the events of those changes come after and are numbered, so the mirror
never goes back to an older value.

When the core starts, it says `xel:ready`. Each resource answers `xel:hello`, gets every player and all shared
data, and registers its items, jobs and places again. That is why either side can be restarted alone, and why
the starting order doesn't matter.

## Sessions

A connection is a session: *joined*, *choosing*, *loading*, *playing*, and back to *choosing*. Players leave at
any moment, also while the database is being asked. So every wait in `sessions.luau` is followed by a check that
the session is still the same one.

The player's game says hello every few seconds until it gets an answer. That covers a core that is still opening
its database, and a core that was restarted: for two minutes it remembers who played which character, and puts
everyone back in it.

## One object per character

A character in use is one Lua table, whoever uses it: its player, or a script that pays someone who is away.
Two requests for the same character at once wait for the same load. There is never a second copy that could be
saved over the first.

Characters nobody plays or pays leave the memory after two minutes; stashes nobody opens, after ten. A weak table
remembers them for as long as a waiting script still holds one, so that it gets the same object back.

Nothing waits between checking and changing. The functions of `money.luau` check first, then change the tables in
memory in one go. In between, no other code can run. That is what makes a transfer, a purchase or an exchange with
a company whole: both halves are checked, then both are applied, inside one `Db.atomic`.

## Saving

Memory is right; the database follows, a fraction of a second behind.

- Each change is noted when it happens, with its value at that moment, in **one list kept in order**.
- What belongs together is one **operation** (`Db.atomic`): the two sides of a payment and its line in the journal, the
  money and the goods of a purchase, a new character with their money and their things.
- The list is cut into transactions **between operations, never inside one** (60 statements at most, the platform's limit
  is 64). So at any instant the disk holds the state of some past moment. A server killed there loses the last fraction of
  a second, never half a payment.
- Inside one transaction, only the last value of each thing is written.
- A transaction that fails goes back to the front of the list, in order. Then its operations are tried one by one, to find
  the one that is wrong. If even a test write fails, the disk is the problem: the core keeps everything and tries again
  every 5 seconds.
- Lines of the journal carry their own id. Written twice, they count once.
- A **read waits for the writes asked before it**. Someone who leaves and comes straight back reads what was just
  saved.

`core.test.mjs` kills the server in the middle of trades, three times in a row, and counts the money.

## What comes from players

Every event of a player's game is untrusted: the sender's number is the only thing known. The game says "slot 4,
three of them, to player 12". The server looks at what is in slot 4, whether there are three, and how far player 12
stands. Each kind of request has a pause of its own.

Menus and forms work the same way. The page sends the number of the row, or the values; the SDK of the resource
that asked checks them against what it offered.

## Places

Places live in the core, and what happens there in the resource that registered the type. The player's game gets
the list, shows the prompt and the marks, and says when the key is pressed. The core checks the distance, the job
and the state, then tells every resource; the one that owns the type runs its function.

## Zones

The core keeps the zones staff draw, and gives their shapes by name. Who goes in and out is worked out by the SDK, in
each resource: functions can't go from one resource to another, `zone:contains` answers without waiting, and what a
resource made goes with it when it stops. `xel:zoneChanged` tells every resource of a change. While a member of the staff draws, only
their game gets the shape, and the page draws its walls where the camera sees them (`client/walls.luau`). Where the camera
can't be read, `client/zones.luau` shares the game's 16 marks between it and the places.

## Changing things

- **A method of the SDK** keeps its name and arguments once it was released. Add, don't change.
- **A step of `schema.luau`** is never edited once released: add one at the end.
- After a change in `sdk/xel.luau`: `node tools/sdk.mjs`.
- A new function, reason, command or setting goes in the documentation in the same change:
  `node tools/check-docs.mjs` says what is missing.
