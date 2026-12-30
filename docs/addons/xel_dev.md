# xel_dev

A dev mode for who makes the server: [`/dev`](#dev), or **Dev mode** in [`/admin`](../xel_core/commands.md#admin). It needs two small
resources beside it: `xel_dev_list`, which can read which scripts run, and `xel_dev_tests`, where your own tests go. Without
them the rest still works. A server without the three has no dev mode at all.

| In the menu | |
|---|---|
| **Tests** | Buttons that your scripts offer, and those of `xel_dev_tests/tests.luau`. Change that file and press **Load the tests again** |
| **Errors** | What went wrong in any script, on the server or in a player's game, since the menu was started |
| **Scripts** | Restart, stop and start them from the game. It says whether one has errors, or kept its old version because the new one has a mistake |
| **Try things out** | Gestures and clips of the game by name, with something in the hand; where the bag hangs on the back; messages and forms |
| **My character** | **Remember me as I am**, do anything, **Put everything back**. And a test kit, hunger, being down, handcuffs, the weapon wheel |
| **Look into** | What XEL knows about you, the nearest player, and the places around |
| **Live panel** | Position, speed, vehicle, weapon in hand, nearest place, and how the server does. It hides while a menu or a page of XEL is open, which is drawn at the same place, and is back when it closes |
| **Tell me about errors** | Each one on your screen the moment it happens |
| **Show what happens** | Money, items, places, vehicles and work, as scripts hear of it |

## Who may

Who has the permission `dev`: the owner, and the server's own admins. Nobody else has it until you
[give it to their group](../xel_core/configuration/groups.md). It can do anything to the server, so give it to people you would
give the server to. What is done there is written to the server's window.

## Your own tests

In any script of the server, with [`XEL.registerTest`](../xel_core/server/functions.md#registertest):

```lua
XEL.registerTest("Coffee for free", "Without paying, to see the gesture", function(player)
	player:addItem("coffee", 1)
end)
```

It can stay in a script that is finished: players never see it. For something quick, write it into
`resources/xel_dev_tests/tests.luau` instead.

## Put everything back

Remembered are the pockets, the bag and what is in it, money, job, gang, hunger and the like, and where you stood. It is kept through
leaving and restarts, until you put it back or say that you don't want to.

Things with a number of their own, such as a weapon or a bag, come back from wherever they went. Food, rounds and other things that stack
can't: what you gave away stays with who has it, and you have yours again. Vehicles and companies are not remembered.

## Commands

### /dev

```text
/dev [panel|errors|watch|restart] [script]
/dev anim <dictionary> <clip>
```

Opens the dev menu. `panel`, `errors` and `watch` switch those three on and off, and `restart` restarts a script.
`anim` plays an animation of the game, with its menu to play it again, stop it or keep it. Its two names
are the game's own, or their numbers: `/dev anim ambient@scenarios@stand@police@guard@male_a@average@base base`.
The [list of animations](https://xel-anims.37-27-148-191.sslip.io/) has them all, with a search, and copies this command for each.

**Who may:** the permission `dev`

**Examples:** `/dev`, `/dev panel`, `/dev restart xel_shops`

## Configuration

`resources/xel_dev/config.luau`. After a change: `restart xel_dev`.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `locale` | string | `nil` | `nil`: the language of `xel_core`. Or one of `Config.text` |
| `permission` | string | `"dev"` | Who may open it |
| `kit` | list | | What the test kit has: `{item, how many}` |
| `cash` | number | `1000` | And the money with it |
| `things` | list | | What can be held while a clip plays: `{name, number of its model}` |
| `hand` | number | `371` | The bone of the right hand |
