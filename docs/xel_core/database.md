# Database

XEL needs no database server. The platform gives each resource a file of its own, and everything XEL knows is in one:
`data/db/xel_core.db`, in your server's folder. It is made at the first start and brought up to date by
itself when a new version needs it.

## What is saved, and when

| | |
|---|---|
| Money, items, jobs, gangs, data of characters, vehicles, places, shared accounts | At once, each time they change |
| Where a player stands | When they leave, and every `saveSeconds` |
| Hunger and thirst | With the rest of the character, each minute |

Things that happen together are saved together. If the server is killed, the last fraction of a second may be lost,
but never half of something: either both sides of a payment have it or neither does.

When the disk refuses to save, the console says `CAN'T SAVE` and XEL tries again every 5 seconds. Nothing is
lost as long as the server runs: check the disk. [`/xel`](commands.md#xel) shows whether saving works and
how many changes are waiting.

Backups are a command of the platform: see
[backups and updates](../getting-started/updating.md#backups).

## The tables

For looking things up, with any program that opens SQLite files. Stop the server first, or open a backup.

| Table | What is in it |
|---|---|
| `xel_users` | People: their key, name on the platform, staff group, first and last visit |
| `xel_characters` | Characters: names, job, gang, position, metadata |
| `xel_accounts` | Money: one line per character and account |
| `xel_transactions` | Every movement of money: who, how much, why, which resource. Kept for `money.keepDays` days |
| `xel_inventories` | Pockets (`player:<citizen id>`) and stashes |
| `xel_vehicles` | Papers of vehicles |
| `xel_places` | Places put down with `/place` |
| `xel_zones` | Zones drawn with `/zone` |
| `xel_societies` | Shared accounts |
| `xel_meta` | The version of these tables, the starting point set with `/setspawn` |

Don't write in them while the server runs: XEL works from its memory and would write over you.

**Bringing back a deleted character.** It is hidden, not erased. With the server stopped:

```sql
UPDATE xel_characters SET deleted_at = NULL WHERE citizenid = 'K7RM2QXA';
```

## PostgreSQL

::: warning Not in a released platform build yet
The platform keeps its data in SQLite files. XEL is ready for
PostgreSQL: this section is for the version that has it.
:::

For servers that already run PostgreSQL, or want its backups and tools. In the `server.toml` of the server:

```text
[database]
url = "postgres://xel:password@localhost/xel"
```

Nothing changes in XEL. It asks the platform which database it has, and makes its tables there, in the schema `res_xel_core`.
To look at them: `SET search_path TO res_xel_core;`.

- **An existing server starts empty there.** Nothing moves the data of the SQLite file yet.
- The tables are the same, with one column more: `xel_transactions.seq`, the order of the lines.
- Back up with `pg_dump`.

## Your own data

Another resource can't open XEL's file. A script has three places for what it wants to keep:

| What | Where |
|---|---|
| A few values about a character | [`player:setMeta`](server/player.md#setmeta) |
| A list, a history, something to search | The platform's `db`, a file of your own |
| A handful of settings | The platform's `store.get` and `store.set` |

In your own tables, use `player.citizenid` as the key. Always give values apart from the SQL, never glued
into it:

```lua
db.run("CREATE TABLE IF NOT EXISTS catches(citizenid TEXT, weight INTEGER, at INTEGER)")

local function remember(player, weight)
	db.run("INSERT INTO catches VALUES(?, ?, ?)", { player.citizenid, weight, os.time() }, function(_, problem)
		if problem then
			print("catch not saved: " .. problem)
		end
	end)
end

-- Waits. Their heaviest catch, or nil.
local function best(player)
	return XEL.await(function(resolve)
		db.scalar("SELECT max(weight) FROM catches WHERE citizenid = ?", { player.citizenid }, resolve)
	end)
end
```

`db.scalar.await` and the like belong to the platform's own threads (`db.thread`). Inside `XEL.thread` and
everything XEL calls, use `XEL.await` as above.
