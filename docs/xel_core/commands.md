# Commands

Type them in the chat with a slash in front: `/whoami`. In the server's console, type them without it:
`setgroup 1 owner`.

- `<...>` is needed, `[...]` can be left out.
- **`<player>`** is the number shown next to a name in the player list, an identifier (8 letters and digits),
  or the start of the character's first name if only one person matches. `me` is yourself. One word only: for
  Ann Moss, type `Ann`.
- `/help <command>` says how to type one.

**Who may** names a [staff group](configuration/groups.md) of the default setup: that group and the ones above
it. You can change it. The server's own admins (`admin add` in the console) and the console itself may use
everything.

| | |
|---|---|
| Everyone | [`/whoami`](#whoami), [`/givecash`](#givecash), [`/logout`](#logout), [`/ui`](#ui), [`/blips`](#blips), [`/hudzone`](#hudzone), [`/char`](#char) |
| Staff: people | [`/playerinfo`](#playerinfo), [`/revive`](#revive), [`/heal`](#heal), [`/tpto`](#tpto), [`/goto`](#goto), [`/wp`](#wp), [`/tpcoords`](#tpcoords), [`/tphere`](#tphere), [`/noclip`](#noclip), [`/freeze`](#freeze), [`/dm`](#dm), [`/broadcast`](#broadcast), [`/setgroup`](#setgroup), [`/setjob`](#setjob), [`/setgang`](#setgang) |
| Staff: money and items | [`/addmoney`](#addmoney), [`/removemoney`](#removemoney), [`/setmoney`](#setmoney), [`/giveitem`](#giveitem), [`/removeitem`](#removeitem), [`/clearinventory`](#clearinventory), [`/openinv`](#openinv) |
| Staff: vehicles | [`/vehicleinfo`](#vehicleinfo), [`/impound`](#impound), [`/dv`](#dv), [`/repair`](#repair), [`/givevehicle`](#givevehicle), [`/deletevehicle`](#deletevehicle) |
| Staff: the map | [`/place`](#place), [`/zone`](#zone), [`/coords`](#coords), [`/setspawn`](#setspawn), [`/startspot`](#startspot), [`/startwait`](#startwait) |
| The framework | [`/xel`](#xel), [`/saveall`](#saveall) |
| Speech, from `xel_chat` | [`/me`](../addons/xel_chat.md#me), [`/do`](../addons/xel_chat.md#do), [`/ooc`](../addons/xel_chat.md#ooc), [`/w`](../addons/xel_chat.md#w), [`/r`](../addons/xel_chat.md#r), [`/players`](../addons/xel_chat.md#players), [`/say`](../addons/xel_chat.md#say), [`/help`](../addons/xel_chat.md#help), [`/clear`](../addons/xel_chat.md#clear) |
| Identity, from `xel_id` | [`/id`](../addons/xel_id.md#id) |
| Radio, from `xel_radio` | [`/radio`](../addons/xel_radio.md#radio), [`/rt`](../addons/xel_radio.md#rt) |
| Help from the staff, from `xel_report` | [`/report`](../addons/xel_report.md#report), [`/reports`](../addons/xel_report.md#reports) |
| Bugs, from `xel_bug` | [`/bug`](../addons/xel_bug.md#bug), [`/bugs`](../addons/xel_bug.md#bugs) |
| Company, from `xel_society` | [`/company`](../addons/xel_society.md#company) |
| Parcels, from `xel_delivery` | [`/delivery`](../addons/xel_delivery.md#delivery) |
| Jobs made in the game, from `xel_farm` | [`/farm`](../addons/xel_farm.md#farm), [`/work`](../addons/xel_farm.md#work) |
| Bills, from `xel_bills` | [`/bill`](../addons/xel_bills.md#bill), [`/bills`](../addons/xel_bills.md#bills) |
| Jail, from `xel_jail` | [`/jail`](../addons/xel_jail.md#jail), [`/unjail`](../addons/xel_jail.md#unjail), [`/jailtime`](../addons/xel_jail.md#jailtime) |
| Applications, from `xel_jobcenter` | [`/applications`](../addons/xel_jobcenter.md#applications) |
| Taxi, from `xel_taxi` | [`/taxi`](../addons/xel_taxi.md#taxi), [`/fares`](../addons/xel_taxi.md#fares) |
| Small ads, from `xel_ads` | [`/ad`](../addons/xel_ads.md#ad), [`/advert`](../addons/xel_ads.md#advert), [`/ads`](../addons/xel_ads.md#ads) |
| Doors, from `xel_doors` | [`/door`](../addons/xel_doors.md#door), [`/doors`](../addons/xel_doors.md#doors) |
| Chance, from `xel_dice` | [`/roll`](../addons/xel_dice.md#roll), [`/coin`](../addons/xel_dice.md#coin) |
| Ropes, from `xel_rope` | [`/untie`](../addons/xel_rope.md#untie), [`/struggle`](../addons/xel_rope.md#struggle) |
| Carrying, from `xel_carry` | [`/carry`](../addons/xel_carry.md#carry) |
| Work, from `xel_jobs` | [`/duty`](../addons/xel_jobs.md#duty), [`/cuff`](../addons/xel_jobs.md#cuff), [`/uncuff`](../addons/xel_jobs.md#uncuff), [`/search`](../addons/xel_jobs.md#search), [`/fine`](../addons/xel_jobs.md#fine), [`/licence`](../addons/xel_jobs.md#licence), [`/rescue`](../addons/xel_jobs.md#rescue), [`/treat`](../addons/xel_jobs.md#treat), [`/putin`](../addons/xel_jobs.md#putin), [`/takeout`](../addons/xel_jobs.md#takeout), [`/escort`](../addons/xel_jobs.md#escort), [`/call911`](../addons/xel_jobs.md#call911), [`/code4`](../addons/xel_jobs.md#code4) |

## Everyone

### /whoami

```text
/whoami
```

Your name, identifier, job and money.

### /givecash

```text
/givecash <player> <amount>
```

Hands cash to someone next to you, within `money.giveDistance` (5 metres).

**Example:** `/givecash 12 50`

### /logout

```text
/logout
```

Back to your list of characters, where you stand. Not while you are down, in handcuffs or tied up, in a vehicle, or within
`characters.fightSeconds` (60 s) of a hit given or taken. A server can make it take
`characters.logoutSeconds`, standing still, and then wait `characters.switchSeconds` before anyone is played
again. Both are 0.

### /ui

```text
/ui
```

Opens the edit mode of [your screen](interface.md#each-players-own-screen): where the inventory, the bars, the money,
the speedometer and the messages stand, how large they are, and how they look. Kept for you.

**Who may:** everyone, unless [`ui.customize`](configuration/main.md#ui) is off

**Example:** `/ui`

### /blips

```text
/blips
```

Opens [the Map tab](interface.md#the-map) of your screen: which blips you see on your own map. Kept for you.

**Who may:** everyone, unless [`ui.customize`](configuration/main.md#ui) is off

**Example:** `/blips`

### /hudzone

```text
/hudzone <percent>
```

Moves your HUD in from the edges of the screen, from 0 to 100, to match the safe zone you set in the game. Kept
with the character.

**Who may:** everyone

**Example:** `/hudzone 30`

### /char

```text
/char [action] [details]
```

Choosing a character from the chat, for games that can't show the interface.

**Arguments**

- `action`: nothing: lists your characters. A number: plays that one. `new`: makes one
- `details`: with `new`: first name, last name, date of birth as year-month-day, then `m` or `f`

**Example:** `/char new Ann Moss 1994-03-14 f`

## Staff: people

### /admin

```text
/admin
```

The staff's menu, in parts. A line does what the command of its name does, and shows only to those who may use that
command; a part shows only when it has a line for them.

| Part | What is in it |
|---|---|
| **Me** | Going to your waypoint, reviving and healing yourself, where you stand, another look |
| **Players** | Find someone by name, number or citizen ID, or pick them from the list, the nearest first in distance. For one: go to them, bring them, revive, heal, [freeze](#freeze), [a message](#dm), their money, their pockets, their job, gang and group, a vehicle, put down, everything about them, and kick |
| **Vehicles** | Bring one, chosen from the list, found by a word or typed; repair, take away, papers, impound, delete for good |
| **Map** | [Places](places.md), [blips](blips.md#blips-made-in-game), [zones](zones.md), and where people start: [new characters](#setspawn), [the character list](#startspot) |
| **World** | The time, the clock, the weather, traffic, people on foot, names over heads, wanted levels: for everyone, until the server restarts |
| **Server** | An announcement, saving everyone, the state of XEL, and the staff log: the last 100 things staff did, newest first |
| **Other tools** | The staff commands of the other resources that need nothing typed after them, such as [`/reports`](../addons/xel_report.md#reports). Chosen, it runs as if typed, with the command's own rights |

Three lines have no command behind them, and their own rights: **Kick** (`admin.kick`), the **World** part
(`admin.world`) and the **staff log** (`admin.log`). Admins have them. Nobody can freeze or kick someone of a higher
group.

**Who may:** helper

These, and the ones that follow, work on people who are connected and playing a character.

### /playerinfo

```text
/playerinfo <player>
```

Name, identifier, group, job, gang and money.

**Who may:** helper

**Example:** `/playerinfo 12`

### /revive

```text
/revive [player]
```

Brings someone back; yourself if you name nobody. Someone who isn't down is healed.

**Who may:** helper

**Example:** `/revive 12`

### /suicide

```text
/suicide [player]
```

Puts someone down, or you: to try what happens then.

**Who may:** admin

### /heal

```text
/heal [player]
```

Full health, no hunger, no thirst. Not for someone who is down.

**Who may:** helper

**Example:** `/heal 12`

### /tpto

```text
/tpto <player>
```

Takes you to them.

**Who may:** helper

**Example:** `/tpto 12`

### /goto

```text
/goto <player>
```

The same as [`/tpto`](#tpto), under the name most people try first.

**Who may:** helper

### /wp

```text
/wp
```

Takes you to the waypoint on your map, out of your vehicle first.

**Who may:** mod

### /tpcoords

```text
/tpcoords <x> <y> [z]
```

Takes you to coordinates. With `x` and `y` alone, your game finds the ground there, and you get out of your vehicle first. With
`z` too, you go to that height. Paste them as you have them: with commas, as [`/coords`](#coords) says them, or as a map on the web
writes them, `X: 1,200, Y: -350`. Also in `/admin`, **Me**.

**Who may:** mod

**Examples:** `/tpcoords 1200 -350`, `/tpcoords 1200, -350, 12`, `/tpcoords x = 1200.00, y = -350.00, z = 12.00`

### /repair

```text
/repair
```

Repairs the vehicle you drive, standing still: its body, windows and doors.

**Who may:** mod

### /tphere

```text
/tphere <player>
```

Brings them to you.

**Who may:** mod

**Example:** `/tphere 12`

### /noclip

```text
/noclip
```

Flies you, or the vehicle you drive, where the camera looks, through everything: the letters W, A, S and D, Space up,
Ctrl down, Shift faster, Alt slower. Again to stop. How fast: [`noclip`](configuration/main.md#noclip).

- Off in the air, you fall, and a long fall kills: nothing puts you on the ground. Fly down first, or
  [`/revive`](#revive) yourself.
- The platform reads the letters, not their places: on a French (AZERTY) keyboard forward is the key marked W, not Z
  (see [limits](../limits.md)).
- If the game stops moving you while noclip is on (Space or Ctrl held for 6 seconds and you don't move), it goes off by
  itself and says so. The staff log has a line for it. Only Space and Ctrl count, being the same on every keyboard: a
  letter held while nothing moves may just be the wrong letter. When that stop comes from a fault the platform caught, the
  game refuses every move by script until it is restarted, teleports too: restart the game if you are stuck.
- It goes off when you go back to the characters, leave the server or `xel_core` stops.
- Needs a platform build with noclip; otherwise it says so.

**Who may:** admin

### /freeze

```text
/freeze <player>
```

Keeps someone where they stand: they can't walk or fight, and still talk, write and use their phone. Again to let them
go. It also ends when they leave or go back to their characters. They are told both times. Nobody can freeze someone
of a higher group. Someone in [handcuffs](../addons/xel_jobs.md#handcuffs) is held the same way, but on its own: letting them go
here doesn't take the handcuffs off.

It is their own game that holds them: a modified one can ignore it, and going back to the list of characters ends it. It is
a way to talk to someone, not to stop a cheater: kick them.

**Who may:** mod

**Example:** `/freeze 12`

### /dm

```text
/dm <player> <text>
```

A private message from the staff: a notice on their screen, and a line in their chat to read again. Up to 200
characters.

**Who may:** mod

**Example:** `/dm 12 Come to the front desk, please`

### /broadcast

```text
/broadcast <text>
```

A notice on everyone's screen.

**Who may:** mod

**Example:** `/broadcast Restart in ten minutes`

### /setgroup

```text
/setgroup <player> <group>
```

Gives a staff group. Never one above your own, and not to someone above you or to an admin of the server.

**Arguments**

- `group`: a name from [`config/permissions.luau`](configuration/groups.md): `user`, `helper`, `mod`, `admin` or `owner`

**Who may:** admin

**Example:** `/setgroup 12 mod`

### /setjob

```text
/setjob <player> <job> [grade]
```

Gives a job.

**Arguments**

- `job`: a name from [`config/jobs.luau`](configuration/jobs.md)
- `grade`: counted from 0, which is also the one used when you leave it out

**Who may:** admin

**Example:** `/setjob 12 police 2`

### /setgang

```text
/setgang <player> <gang> [grade]
```

Puts someone in a gang.

**Arguments**

- `gang`: a name from [`config/gangs.luau`](configuration/gangs.md). `none` takes them out
- `grade`: counted from 0

**Who may:** admin

**Example:** `/setgang 12 causeway 1`

## Staff: money and items

### /addmoney

```text
/addmoney <player> <account> <amount>
```

Gives money.

**Arguments**

- `account`: `cash`, `bank` or `dirty`

**Who may:** admin

**Example:** `/addmoney 12 bank 1000`

### /removemoney

```text
/removemoney <player> <account> <amount>
```

Takes money. Refused when they have less.

**Arguments**

- `account`: `cash`, `bank` or `dirty`

**Who may:** admin

**Example:** `/removemoney 12 cash 50`

### /setmoney

```text
/setmoney <player> <account> <amount>
```

Sets an account to an amount, 0 included.

**Arguments**

- `account`: `cash`, `bank` or `dirty`

**Who may:** admin

**Example:** `/setmoney 12 dirty 0`

### /giveitem

```text
/giveitem <player> <item> [count]
```

Gives items, if they fit.

**Arguments**

- `item`: a name from [`config/items.luau`](configuration/items.md)
- `count`: 1 if you leave it out

**Who may:** admin

**Example:** `/giveitem 12 water 3`

### /removeitem

```text
/removeitem <player> <item> [count]
```

Takes items. Refused when they have fewer.

**Who may:** admin

**Example:** `/removeitem 12 pistol`

### /clearinventory

```text
/clearinventory <player>
```

Empties their pockets. There is no way back.

**Who may:** admin

**Example:** `/clearinventory 12`

### /openinv

```text
/openinv <player>
```

Opens their pockets beside yours. You can move things both ways, while you are within 8 metres of them. With `me`, your own.

**Who may:** mod

**Example:** `/openinv 12`

## Staff: vehicles

### /vehicleinfo

```text
/vehicleinfo [plate]
```

The papers of a plate, or of the vehicle you sit in: number, owner, where it is.

**Who may:** mod

**Example:** `/vehicleinfo KTR 482`

### /impound

```text
/impound [number]
```

Impounds a vehicle by its number, or the one you sit in.

**Who may:** mod

**Example:** `/impound 7`

### /givevehicle

```text
/givevehicle <player> <model> [label]
```

A vehicle in their name, waiting in the garage called `central`. If no garage has that name, they can take it out at any.

**Arguments**

- `model`: a name of the [list](configuration/vehicles.md), such as `tulip`, or the hash of a model in hex
- `label`: what it is called in menus. Without it, the name in the list

**Who may:** admin

**Example:** `/givevehicle 12 thrax`, or `/givevehicle 12 tulip Family car`

### /car

```text
/car <model>
```

Brings any vehicle of the game in front of you: car, boat, plane or helicopter. It has no papers, and goes when you leave
or type `/dv`. Ask again and you have one more: the others stay, and so does a vehicle of your own that is out. The game's
server stops at 16 things for one player; then you are told there is no room, and `/dv 50` makes some. Players taking out
their own vehicles still have one at a time.

**Arguments**

- `model`: a name of the [list](configuration/vehicles.md), such as `thrax` or `maverick`, or a hash

**Who may:** admin

**Example:** `/car maverick`

### /dv

```text
/dv [radius]
```

Takes away the vehicle you sit in, or the nearest one within 10 metres. With a radius in metres, all of them around you.
People inside are put down first. One with papers isn't lost: it goes back to its garage.

With a radius, the game's own traffic and parked cars go too, up to 100 metres around you (platform build 193). New traffic comes as usual.

**Who may:** mod

**Example:** `/dv 10`

### /deletevehicle

```text
/deletevehicle <number>
```

Takes a vehicle from its owner for good. The number is in `/vehicleinfo`.

**Who may:** admin

**Example:** `/deletevehicle 7`

## Staff: the map

### /place

```text
/place add <type> <name> [label]
/place set <number> <setting> [value]
/place list [type]
/place goto <number>
/place remove <number>
/place city [kind] [remove]
```

Puts banks, garages, shops and the rest on the map. [Places](places.md) explains it, with every type and
setting.

**`/place` alone opens a menu** that does all of it without typing: a new place where you stand, with its settings in a
form, and the list of those that exist, the nearest first, to go there, change, move or remove.

`/place help` shows the types that exist. `list` shows 40 at most: give a type to see the others.

**Who may:** admin

**Example:** `/place add bank central Central bank`

A `vehiclespawn` keeps the way you face. `/place add vehiclespawn dealer` makes it a spot of the nearest dealership
within 100 metres, which can have two: bought vehicles appear on the first free one.

### /zone

```text
/zone
/zone list
/zone show <name>
/zone hide
/zone rename <name> <new name>
/zone remove <name>
```

Draws areas for scripts. **`/zone` alone opens a menu**: walk round the area and put a corner at each turn,
or take a rectangle or a sphere. [Zones](zones.md) explains it.

`show` marks one on the ground for you alone, until `hide`.

**Who may:** admin (whoever has `command.place`, as for [`/place`](#place))

**Example:** `/zone show harbour`

On a server that kept the platform's own `chat` instead of [`xel_chat`](../addons/xel_chat.md), `/zone` is that chat's, for
moving between worlds: use `/admin`, **Map**, **Zones** there.

### /coords

```text
/coords
```

Where you stand, ready to paste in a config file.

**Who may:** admin

### /setspawn

```text
/setspawn
```

New characters start where you stand.

**Who may:** admin

### /startspot

```text
/startspot
```

Players choosing a character stand where you stand, facing the way you face, with the camera of
`characters.scene` on them. Kept in the database, and wins over the place in the config.

**Who may:** admin

### /startwait

```text
/startwait [clear]
```

While the character pointed at stands on the scene as a person of its own, the player choosing waits
where you stand, out of the camera's picture, and hidden on their own screen where the platform can. Kept in the database. `clear`: a couple of metres behind the
camera again.

**Who may:** admin

## The framework

### /xel

```text
/xel
```

How many play, whether the database is saving, how many changes wait, which types of places exist, and
[what the platform does without](../limits.md#what-yours-does-without).

**Who may:** admin

### /ped

```text
/ped [name]
```

Gives you the look of anyone in the game, animals included. `/ped` alone gives yours back.

**Arguments**

- `name`: a name of the [list](configuration/peds.md), or a hash of 16 hex digits

**Who may:** admin

**Example:** `/ped a_m_x_aa_daywear_casual_mixed_mid_00`

### /saveall

```text
/saveall
```

Saves every character now. Not needed in daily use.

**Who may:** admin

## Names already taken

When two resources have a command of the same name, only one of them gets it:

1. A command of a script in the player's game goes before one of the server.
2. On the server, the first resource in alphabetical order has it. The platform's resources (`car`, `chat`,
   `moderation`, ...) come before `xel_...`, so **the platform's names win**.

The commands of `xel_chat` replace those of the platform's `chat`, [`/zone`](#zone) replaces the `/zone` of that chat, and
`/car` and `/dv` those of its `car`: both are switched off. No other command of XEL has the name of a stock command today. If you add one, avoid the
platform's names: `tp`, `goto`,
`bring`, `kick`, `ban`, `time` and so on. In the server's console, its own words (`players`,
`stop`, `restart`, `remove`, `time`, ...) go before any resource.

`/goto`, `/bring`, `/kick`, `/ban` and `/announce` belong to the platform's `moderation` resource. They work for
the server's own admins, not for XEL's staff groups.
