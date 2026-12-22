# xel_report

Players ask the staff for help, and the staff answers from a menu. The player is told when someone takes the report, answers
it and closes it.

## Commands

### /report

```text
/report <text>
```

Goes to everyone of the staff who is here, and waits in the list until one of them closes it.

**Who may:** everyone

**Example:** `/report I am stuck under the bridge`

### /reports

```text
/reports
```

The reports that wait, oldest first. Choose one to go to the player, bring them, answer, or close it.

**Who may:** helper

## Who is staff

The group of `group` and the ones above it, and every group with the permission `command.reports`. With the default setup:
helpers, moderators, admins and the owner. Groups are in
[`config/permissions.luau`](../xel_core/configuration/groups.md).

Going to a player needs the permission of [`/tpto`](../xel_core/commands.md#tpto), and bringing them the one of
[`/tphere`](../xel_core/commands.md#tphere). Who hasn't got it doesn't see the line: with the default setup, a helper can go to
a player but not bring them.

## Configuration

`resources/xel_report/config.luau`. After a change: `restart xel_report`. The reports are forgotten then.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `locale` | string | `nil` | `nil`: the language of `xel_core`. Or one of `Config.text` |
| `group` | string | `"helper"` | The lowest [staff group](../xel_core/configuration/groups.md) that gets the reports. `nil`: only those with the permission |
| `permission` | string | `"command.reports"` | What a group needs to get them, whatever its place |
| `keep` | number | `40` | Open reports at once, for the whole server |
| `open` | number | `2` | Open reports at once for one player, all their characters together |
| `pause` | number | `60` | Seconds between two reports of the same player |
| `length` | number | `300` | Characters in a report, or in an answer |
| `names` | boolean | `true` | Tells the player who of the staff it is, by their name on the platform. `false`: "The staff" |
| `ms` | number | `12000` | How long the notices stay, in milliseconds. The lines in the chat stay longer |
| `log` | boolean | `true` | Writes what happens in the server's console |
| `Config.text` | table | | Every text players read, by language |

## Good to know

- The first one to go, bring or answer has the report, and the others are told. They can still act on it. If that person
  leaves, the next one to act has it.
- Reports are kept in memory, not saved: a restart of the server or of `xel_report` empties the list.
- When the list is full, the oldest report of someone who left makes way. If everyone is still here, new ones are refused.
- A report stays when its author leaves. They can only be reached, or answered, once they are back with the same character.
- Staff who arrive are told how many reports wait.
- Nobody can be reached in another world, such as story mode.
