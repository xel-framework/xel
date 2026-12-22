# xel_bug

For a test server. Players report a bug with `/bug`, and the errors of every XEL script, on the server and in the players'
games, are gathered without anyone doing anything. All of it is in one list, which outlives a restart.

::: warning Turn off the platform's own `bug`
It has a `/bug` command too, and would answer in place of this one. In `resources/bug/resource.toml`, add `autostart = false`.
:::

## Commands

### /bug

```text
/bug [text]
```

Reports a bug. Without a text, a form opens: what it is about, what happened, and whether it happens again.

**Who may:** everyone

**Example:** `/bug the pump menu stays open after I pay`

### /bugs

```text
/bugs
```

What is open, the latest first. Choose one to read it, go to the place, or close it. In the server's window, `bugs` prints the
list and `bugs close B12` closes one. An error that comes back after it was closed is open again.

**Who may:** admin

## What goes with a report

- When, where, how many players were near, the job, the money, and the vehicle they were in
- The names of their last XEL commands. Never what they wrote after them
- The errors their game had in the last five minutes
- The version of XEL

## Errors

Each script that has the SDK (`xel.luau`) as its first file sends its errors: those of its commands, events, timers and threads.
The same error with other numbers or names in it is one error, with how often it came and how many players had it.

The error still goes to the log as before. From one script, the same words are sent once a minute at most, so the count is a
measure and not a sum. A player's game can send anything: what it says is kept short, limited and never run.

## Reading the list

The file is `store.json` in the folder `xel_bug` of the server's `data` (or of its `resources`).

```text
node tools/bugs.mjs store.json          what is open, the errors most players had first
node tools/bugs.mjs store.json B12      one of them in full, ready to paste into an issue
node tools/bugs.mjs store.json --all    the closed ones too
```

## What is kept about a player

The name of their character, the first eight signs of their key on the platform, and what is listed above. No address, no message.
Tell your players: the welcome line says that this is a test server.

## Configuration

`resources/xel_bug/config.luau`. After a change: `restart xel_bug`.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `locale` | string | `nil` | `nil`: the language of `xel_core`. Or one of `Config.text` |
| `group` | string | `"admin"` | The lowest [staff group](../xel_core/configuration/groups.md) that reads the list. `nil`: only those with the permission |
| `permission` | string | `"command.bugs"` | What a group needs to read it, whatever its place |
| `pause` | number | `30` | Seconds between two reports of the same player |
| `length` | number | `600` | Characters in a report |
| `keep` | number | `300` | Reports kept, and as many different errors. The closed ones go first, then the oldest |
| `trail` | number | `12` | How many of their last commands go with a report |
| `recent` | number | `300` | Seconds: the errors a player had within this time before a report go with it |
| `perMinute` | number | `30` | Errors taken from one player's game in a minute |
| `save` | number | `10` | Seconds between two writes of the list, when it changed. A report is written at once |
| `announce` | boolean | `true` | Tells those who arrive that this is a test server, and how to report |
| `Config.kinds` | list | four | What a report can be about. The words are in `Config.text` |
| `Config.text` | table | | Every text players read, by language |

## Limits

- An error before the SDK is loaded, a script without the SDK, and a game that crashes are not in the list. Crashes are in
  the platform's own log.
- A script that is stopped for taking too long may not be in it either.
