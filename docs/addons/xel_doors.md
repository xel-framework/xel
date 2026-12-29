# xel_doors

The doors of the city, locked, and opened by those you choose: a job, a gang, a key, or whoever knows the code.

They are the game's own doors. A locked one holds for everyone, players who come later too, and the game's own ways to force it
are put away until it is unlocked. A door that stands open swings shut before it locks.

Needs `empty_world = true` in `server.toml`, and platform p11.203 (build 198) or newer.

## A new lock

1. Stand in front of the door and type [`/door`](#door). You need a staff group with `command.door` (admins have it).
2. Give it a name. When another door stands right beside it, **Both leaves** makes one lock of the two.
3. The door is locked at once. Choose who opens it in the menu that follows. Until then nobody does.

| Line | What it does |
|---|---|
| **Unlock it**, **Lock it** | At once, for everyone |
| **Add a job**, **Add a gang** | Its members open the door, from the grade you say. As many as you like; choose a line to take it off |
| **The key: an item** | Whoever carries that item. It isn't used up |
| **Code** | Up to 12 letters and digits. Whoever types it |
| **Locks itself after** | Seconds after it was unlocked. `Never`: it stays as it was left |
| **Within** | How close one must be. More for a gate opened from a car |
| **Name** | What players read in the prompt |
| **Go there** | Takes you to it |
| **Take the lock off** | The door is as the game has it again |

One of them is enough: with a job and a code, a police officer isn't asked for the code.

`/door` in front of a door that has a lock opens the same menu again.

## For players

Whoever may open a door sees XEL's prompt in front of it: **Unlock**, or **Lock** once it is open. A door with a code asks
everyone else for it. Someone who may do nothing with it sees no prompt: the door is just locked.

Nobody opens a door while they are down or in handcuffs.

## Commands

### /door

```text
/door
```

Puts a lock on the door in front of you, or changes the one it has.

**Who may:** `command.door`

### /doors

```text
/doors
```

Every lock, by name, with how far it is. Choose one to change it, or to go there.

**Who may:** `command.door`

## Configuration

`resources/xel_doors/config.luau`. After a change: `restart xel_doors`.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `locale` | string | `nil` | `nil`: the language of `xel_core`. Or one of `Config.text` |
| `reach` | number | `2` | Metres. How close one must be, for a door without its own distance |
| `pair` | number | `3` | Metres. Another door this close to the one you choose is offered as its other leaf |
| `duty` | boolean | `true` | A job opens its doors only on duty |
| `code.tries` | number | `3` | Wrong codes in a row before a pause |
| `code.wait` | number | `60` | Seconds of that pause. It holds for every door |
| `code.remember` | boolean | `true` | Who typed the right code isn't asked again, until the code changes or the script restarts |
| `text` | table | | What players read |

## For scripts

```lua
local ok, why = call("xel_doors", "setDoor", "Vault", false) -- by its name or its number: unlocked

for _, door in call("xel_doors", "doors") do
	print(door.id, door.name, door.locked, door.x, door.y, door.z)
end

on("xel_doors:changed", function(id, name, locked, source)
	print(name, locked and "locked" or "unlocked", source or "by itself, or by a script")
end)
on("xel_doors:removed", function(id, name) end) -- its number may be given to another door one day
```

`setDoor` gives `true`, or `nil` and `unknown` or `invalid`. These work on the server.

## Limits

- 256 doors in all, each leaf counted: the platform's own limit.
- Only doors the game itself knows as doors: `/door` says so when there is none. Some shop fronts and gates are only scenery.
- Another resource that sets the same door keeps it: the console says which one was refused.
- **Not yet seen in the game**: the menus and the prompt in front of a real door. That the platform locks a door for everyone was.
