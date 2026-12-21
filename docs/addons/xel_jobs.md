# xel_jobs

The working side of the police and the ambulance: duty, handcuffs, searches, fines, licences, the armoury,
reviving and treating people, and calls for help.

Commands go by the `type` of a job (`law`, `medical`) in
[`config/jobs.luau`](../xel_core/configuration/jobs.md), not by its name. A second police force with
`type = "law"` has them too. Apart from `/duty` and `/call911`, all of them need the person to be **on duty**.

The same work is in the [job menu](../xel_core/jobmenu.md) (F5): handcuff, search, fine, licences, put in and take out
and escort for the police; revive, treat, put in and take out for the ambulance. It acts on the nearest person and runs the same
checks as the commands. **Put into the vehicle** takes the nearest person on foot who is in handcuffs or down (for the
ambulance, anyone on foot), and **Take out of the vehicle** the nearest one in a vehicle, not simply whoever stands
nearest: a colleague beside you is never the one. **Escort** too takes the nearest in handcuffs. On the game's own
[targeting](../xel_core/interaction.md), where FasterMP has it, the same actions are done to the one looked at, with the
same checks. Its words are the `menu...` lines of `Config.text`.

## Commands

`<player>` is a number, an identifier or the start of a first name: see
[Commands](../xel_core/commands.md).

### /duty

```text
/duty
```

On or off duty. Salaries and the commands below go by it.

**Who may:** anyone with a job, except those in `duty.never` and the jobs with
[`duty = false`](../xel_core/configuration/jobs.md#settings): those are always on duty, and need no `duty` place

### /cuff

```text
/cuff <player>
```

Puts someone next to you in handcuffs, at once. You need handcuffs; they aren't used up. What that does is
[below](#handcuffs).

**Who may:** `law`, from grade `cuffs.grade`

**Example:** `/cuff 12`

### /uncuff

```text
/uncuff <player>
```

Takes them off, at once.

**Who may:** `law`, from grade `cuffs.grade`

### /search

```text
/search <player>
```

Opens the pockets of someone next to you. What you take is gone from them.

**Who may:** `law`, from grade `search.grade`

### /fine

```text
/fine <player> <amount> [reason]
```

Asks someone next to you to pay. If they accept, the money goes to the officer's company account. They can
refuse.

**Who may:** `law`, from grade `fine.grade`

**Example:** `/fine 12 250 Parked on the beach`

### /licence

```text
/licence give <player> <type>
/licence remove <player> <type>
```

Gives or takes a licence, from any distance: `weapon`, `driver`, `bike` or `truck`.

**Who may:** `law`, from the grade of the licence (2 for `weapon`, 1 for `driver`)

**Example:** `/licence give 12 weapon`

### /rescue

```text
/rescue [player]
```

Brings back someone who is down, next to you; the closest one if you name nobody. Takes a defibrillator, which
stays, or a first aid kit, which is used up. Using a defibrillator from the inventory does the same.

**Who may:** `medical`, from grade `rescue.grade`

### /treat

```text
/treat <player>
```

Full health for someone next to you who isn't down. `me` works. Uses up a bandage or a first aid kit.

**Who may:** `medical`, from grade `treat.grade`

### /putin

```text
/putin <player>
```

Puts someone into the vehicle you sit in or stand next to, on the first free seat of `Config.seatOrder`: the back first,
then any free passenger seat. Only seats the vehicle has are tried, as their game counts them: in a vehicle of fewer than
three passenger seats, which has no back bench, the seat next to the driver comes first. The server's console says which
seat their game used, of how many (`putin: #2 in seat 0 of 1 passenger seats`). All three of you have to be close together, and the vehicle has to stand still. Standing next
to several, it is the one you last sat in, else the nearest.

| | Who can be put in |
|---|---|
| `law` | Someone in handcuffs, or down |
| `medical` | The same, and anyone who says yes: the others are asked |

From FasterMP build 196 the server knows where every vehicle of a player or a script is, also one nobody has sat in since
a restart; the game's own parked cars don't count. On an older server it only knows a vehicle once somebody has sat in it,
and the officer is told so.

When it doesn't work, the officer reads what is missing: no vehicle next to them, the person too far from them or from the
vehicle, the vehicle still moving, an older FasterMP, or a person who couldn't get in (no free seat, or the vehicle not
close enough in their game).

Needs FasterMP build 194 in the game of the person who is moved. On an older one the officer is told.

**Who may:** `law` and `medical`, from grade `seat.grade`

**Example:** `/putin 12`

### /takeout

```text
/takeout <player>
```

Takes someone out of the vehicle they sit in, in any seat. The same rules. Once out, their game sets them down a step
from the officer (or medic), facing them, so they are within reach for `/uncuff` and the job menu. Not when they already
stand that close, or are more than 12 m away.

**Who may:** `law` and `medical`, from grade `seat.grade`

### /escort

```text
/escort <player>
/escort
```

Leads someone in handcuffs (or tied up) who stands next to you: you walk, they follow at your side. `/escort` alone, or
**Stop escorting** in the job menu, lets go. It also ends by itself, and the officer reads why, when:

- one of you leaves, or the officer goes off duty, is down or in handcuffs;
- the handcuffs come off, or the one led is down;
- either of you gets into a vehicle. [`/putin`](#putin) lets go first, without a word;
- you are more than `escort.far` metres apart (10): you ran or drove off.

The server checks that twice a second, and decides who may lead whom: the police on duty, from `escort.grade`, next to
someone in handcuffs, both on foot, one officer for one person.

How they follow depends on FasterMP:

- **After build 196** (`attach_player`): the platform hangs them on the officer, at their right, for every game. No
  walking animation is played on them yet.
- **Build 196:** their own game moves them a step from the officer, ten times a second while the officer walks, in one cut
  each time (`teleport.to` with `exact`), turned towards the officer. The others see them slide along rather than walk, a
  little behind; on stairs and steep slopes they may drop a little after each step. Nobody has watched it in the game yet.
- **Before build 196** their game can't, and the officer is told.

**Who may:** `law`, from grade `escort.grade`

**Example:** `/escort 12`

### /call911

```text
/call911 <text>
```

Reaches the police and the ambulance on duty, with how far you are and in which direction. Works while you are
down too.

**Who may:** everyone

**Example:** `/call911 Car crash, two people hurt`

## Places

| Type | What players do there |
|---|---|
| `duty` | Go on or off duty |
| `armoury` | Take equipment for their job, free, up to what one person may carry |
| `fleet` | Take a [service vehicle](#service-vehicles) of their job, or put theirs back |

| Setting | For | What it does |
|---|---|---|
| `job` | all | Only people with this job see it |
| `stock` | `armoury` | Which list of `armouries` it hands out. Without it, the one with the name of the player's job |

```text
/place add duty station Front desk
/place set 6 job police
/place add armoury station Armoury
/place set 7 job police
```

More on putting places down: [Places](../xel_core/places.md).

## Configuration

`resources/xel_jobs/config.luau`. After a change: `restart xel_jobs`. A `grade` is always the lowest grade
allowed, from 0. Times called `ms` are in thousandths of a second.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `locale` | string | `"en"` | `"en"`, `"fr"`, or one you add to `Config.text` |
| `reach` | number | `3` | Metres between two people, for anything one does to the other |
| `duty.command` | boolean | `true` | `/duty` works anywhere. `false`: only at a `duty` place |
| `duty.never` | table | `{ unemployed = true }` | Jobs without duty here. Better: [`duty = false`](../xel_core/configuration/jobs.md#settings) in the job, which keeps them always on duty for every resource |
| `duty.pause` | number | `10` | Seconds between two changes |
| `cuffs.grade`, `cuffs.item`, `cuffs.ms` | | `0`, `"handcuffs"`, `0` | Who may handcuff, what it takes, how long. `0`: at once, without a bar; more shows a bar to the officer for `/cuff` and `/uncuff` |
| `search.grade`, `search.ms` | number | `0`, `4000` | Who may search, how long |
| `fine.grade` | number | `0` | Who may fine |
| `fine.max` | number | `10000` | The largest fine |
| `fine.accounts` | list | `{ "bank", "cash" }` | Where it is taken, tried in this order |
| `fine.pause` | number | `10` | Seconds between two fines by one officer |
| `licences` | table | `weapon`, `driver`, `bike`, `truck` | The licences that exist, each with the `grade` that may give it. For a new one, add a line here and its name in `Config.text` |
| `armouries` | table | `police`, `ambulance` | What an armoury hands out, by list (below) |
| `rescue.grade`, `rescue.ms` | number | `0`, `8000` | Who may bring someone back, how long |
| `rescue.items` | list | `defib` (kept), `medkit` | What it takes: the first of these they carry. `keep = true`: not used up |
| `treat.grade`, `treat.ms` | number | `0`, `4000` | Who may treat, how long |
| `treat.items` | list | `bandage`, `medkit` | What it takes |
| `seat.grade`, `seat.ms` | number | `0`, `2500` | Who may put people into vehicles and take them out, how long |
| `seat.reach` | number | `6` | Metres from the vehicle, for both people, and between them |
| `seat.seconds` | number | `12` | How long the person's game may try, before the officer reads that it didn't work |
| `Config.seatOrder` | list | `{ 1, 2, 3, 0 }` | Which seats `/putin` uses, the first free one that the vehicle has. `0` is next to the driver, `1` and `2` are in the back. With fewer than three passenger seats, `0` comes first |
| `escort.grade` | number | `0` | Who may lead someone in handcuffs ([`/escort`](#escort)) |
| `escort.far` | number | `10` | Metres apart at which it ends by itself |
| `fleet.jobs` | table | `police`, `ambulance` | The [service vehicles](#service-vehicles) of each job |
| `fleet.most` | number | `1` | How many one person may have out at once |
| `fleet.alone` | number | `600` | Seconds a service vehicle may stand with nobody in it before it goes back |
| `dispatch.command` | string | `"call911"` | What one types to call for help |
| `dispatch.call` | list | `{ "law", "medical" }` | Types of jobs that get those calls |
| `dispatch.down` | list | `{ "medical" }` | Types of jobs told when someone goes down. `{}`: nobody |
| `dispatch.pause` | number | `20` | Seconds between two calls by one player |
| `dispatch.length` | number | `150` | Characters in a call |
| `dispatch.ms` | number | `12000` | How long the notice stays. It is in the chat too |
| `Config.text` | table | | Every text players read, by language |

### armouries

```lua
Config.armouries.sheriff = {
	job = "sheriff",
	items = {
		{ name = "handcuffs", grade = 0, max = 2 },
		{ name = "bandage", grade = 0, max = 10, count = 5 },
		{ name = "pistol", grade = 1, max = 1 },
	},
}
```

| In a list | What it does |
|---|---|
| `job` | Who it is for |
| `items` | Each with a `name`, a `grade`, a `max` (how many one person may carry) and a `count` (how many come at a time, 1 if you leave it out) |

Everything handed out is a line in the console.

## Service vehicles

The police and the ambulance take their cars from the job, not from their own garage. In
[`/place`](../xel_core/places.md#the-menu), the job's checklist has **Service vehicles**: put one down, then where its
vehicles appear.

There, someone on duty picks one of their job's list, up to their grade. It comes out at the place's `vehiclespawn`
(with `xel_garage`), else in front of them. It belongs to nobody: never in a garage list, it can't be sold, there is
nothing to pay to get it back. With [`xel_keys`](xel_keys.md), it starts for them and their colleagues on duty, and
for nobody else.

It goes back, and is gone from the street:

- when they choose **Put it back** at the place;
- when they go off duty, change job or leave the server;
- when nobody sat in it for `fleet.alone` seconds, destroyed or not.

```lua
Config.fleet.jobs.sheriff = {
	{ name = "policegranger", grade = 0 },
	{ name = "policebuffalo", grade = 2, version = "a5088879" },
}
```

| In a line | What it does |
|---|---|
| `name` | A vehicle of [`xel_core/config/vehicles.luau`](../xel_core/configuration/vehicles.md) |
| `grade` | The lowest grade that may take it |
| `version` | A preset of the model, such as a police livery, as eight hex digits. Leave it out if you don't know one |

Plates can't be written yet (FasterMP has no call for it). Who took which, and when it went back and why, are lines
in the console.

## Handcuffs

`cuffed` is a mark on the character. It is saved, so leaving and coming back doesn't remove it.

Someone tied up with a rope by [`xel_rope`](xel_rope.md) has the same mark, with `"rope"` in it instead of `true`. The table
below is true for them too. `/uncuff` frees them, and `/cuff` puts handcuffs on them in place of the rope.

| In handcuffs, someone can't | They still can |
|---|---|
| Walk, run, sprint or jump | Look around |
| Get into a vehicle, fight, aim or use a weapon | Talk, write in the chat, use their voice |
| Open their inventory, use, move or give an item | Be put into a vehicle and taken out with [`/putin`](#putin) and [`/takeout`](#takeout), and led with [`/escort`](#escort) |
| Use a bank, a shop, a garage or any other place | Drive, if they were handcuffed at the wheel |
| Hand over cash, use the police and ambulance commands | |

They are held still the way [`/freeze`](../xel_core/commands.md#freeze) holds someone: their game keeps those controls from
them for as long as the server's mark says so. It follows the mark, so it comes back when they rejoin and ends with `/uncuff`.
It and `/freeze` don't mix: letting a frozen person go doesn't take their handcuffs off, and taking them off doesn't let
a frozen person move.

Someone in handcuffs who sits in a vehicle has the key to get out kept from them too (`input.block`, FasterMP build 193).
**Don't count on it:** the platform takes the name of that control without promising that the game listens, and nobody has
seen it work yet. So when someone put in by `/putin` gets out in handcuffs, the officer who did it is told at once.

The server can't move a player's character itself: their own game holds them still, and moves them only to follow an
officer who [leads them](#escort). See [limits](../limits.md). Other
scripts can read the mark and act on it:

```lua
XEL.on("vehicleEntered", function(player, vehicle, isDriver)
	if isDriver and player:getMeta("cuffed") then
		print(player.fullname .. " drives off in handcuffs, plate " .. vehicle.plate)
	end
end)
```

## For scripts

| Metadata | What it is |
|---|---|
| `cuffed` | `true` in handcuffs, `"rope"` when tied up with a rope. Ask `if player.metadata.cuffed`, not `== true` |
| `licences` | `{weapon = true, driver = true}` |

When someone goes down, the ambulance on duty is told by itself. To call for help from a script, tell the
people on duty yourself:

```lua
for _, medic in XEL.getPlayersByJob("ambulance", true) do
	medic:notify("The alarm of the pharmacy rings.", "warning", 12000)
end
```
