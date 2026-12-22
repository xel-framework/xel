# xel_jail

Sentences in minutes. The police send someone in handcuffs to jail. They stay there until they have served their time, and
only the time they play counts.

Needs a jail on the map:

```text
/place add jail main City jail
/place add jail_exit main Way out
```

## Places

| Type | What it is for |
|---|---|
| `jail` | Prisoners are taken here, and stay within `range` of it. With several, the one nearest to the officer is used |
| `jail_exit` | Where they go at the end, the nearest to the jail. Without one they stay where they are, free to go |

Nobody presses a key at either, and they aren't on the map of the players.

| Setting | For | What it does |
|---|---|---|
| `range` | `jail` | Metres a prisoner may go from there, instead of `range` in the configuration |

```text
/place set 9 range 60
```

More on putting places down: [Places](../xel_core/places.md).

## Commands

### /jail

```text
/jail [player] <minutes> <reason>
```

Sends someone in [handcuffs](xel_jobs.md#handcuffs) next to you to jail. Without a player: the nearest one in handcuffs.
With no jail on the map the officer is told, and nothing happens.

If the reason begins with a number, name the player: `/jail 12 10 2 robberies`.

**Who may:** jobs of the type `law`, on duty, from grade `grade`

**Example:** `/jail 12 10 Robbed the shop`

### /unjail

```text
/unjail <player>
```

Lets someone out who is connected, from any distance.

**Who may:** jobs of the type `law`, on duty, from grade `releaseGrade`. Staff with the permission `command.unjail`: admins have
it, for others add it in [`config/permissions.luau`](../xel_core/configuration/groups.md). The console

### /jailtime

```text
/jailtime
```

How long you still have to stay, and why.

**Who may:** everyone

## Configuration

`resources/xel_jail/config.luau`. After a change: `restart xel_jail`.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `locale` | string | `"en"` | `"en"`, `"fr"`, or one you add to `Config.text` |
| `type` | string | `"law"` | Jobs of this type put people in jail |
| `grade` | number | `1` | The lowest grade that may |
| `releaseGrade` | number | `2` | The lowest grade that may let someone out |
| `permission` | string | `"command.unjail"` | What staff needs to let someone out |
| `reach` | number | `4` | Metres between the officer and the person |
| `min`, `max` | number | `1`, `60` | Minutes of a sentence |
| `length` | number | `60` | Characters of the reason |
| `pause` | number | `10` | Seconds between two sentences by the same officer |
| `range` | number | `40` | Metres a prisoner may go from the jail |
| `uncuff` | boolean | `true` | The handcuffs come off in there |
| `weapons` | boolean | `false` | `true`: prisoners may use their weapons |
| `tell` | number | `5` | Prisoners read what is left every so many minutes, and one minute before the end. `0`: only then |
| `Config.text` | table | | Every text players read, by language |

## How time is served

- The server looks once a second. Someone too far from the jail, or in another world of the platform, is brought back. The time
  outside doesn't count.
- A game that won't be brought back gains nothing: its clock stands still, and the police on duty are told.
- Logging out, leaving and restarts stop the clock and keep the rest. If the server is killed, up to 15 seconds have to be
  served again.
- Going down doesn't stop it. Whoever wakes up in a hospital is brought back, and whoever is down at the end goes once they are up.

## Weapons

A weapon a prisoner takes out leaves their hand within a few seconds, and what it hits isn't hurt. The item stays in their
pockets, and they take it out again once they are free. It comes as the game gives it, so loose ammunition can be lost.

This uses `take_weapon`, which needs platform build 194 or later and its resource `weapons`. The platform says that pistols are put
away rather than taken. Without it, weapons stay in the hand and still hurt nobody.

## For scripts

| Metadata | What it is |
|---|---|
| `xel_jail` | `{left, reason, by, jail}` while there is a sentence, with `left` in seconds. Read it, don't change it |

```lua
XEL.registerCommand("prisoners", { permission = "command.prisoners" }, function(ctx)
	for _, player in XEL.getPlayers() do
		local sentence = player:getMeta("xel_jail")
		if sentence then
			ctx.reply(player.fullname .. ": " .. math.ceil(sentence.left / 60) .. " min")
		end
	end
end)
```
