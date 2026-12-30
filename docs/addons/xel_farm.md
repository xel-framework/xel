# xel_farm

Jobs that staff make in the game, from menus, without a file or a restart: postal rounds, pizzas, a mine, the water
company, baggage at the airport, or one of your own. Each job is a list of steps that players do one after the other, alone
or as a crew, for pay, items, and levels.

Five jobs come ready as templates. They are made of the same steps as one you make yourself, and you can change anything
in them.

## Your first job in five minutes

You need a staff group with `command.farm` (admins have it).

1. Stand where the job begins, and type `/farm`.
2. **New job**, then **From nothing**. Give it a name: "Night watch". It is saved at once, switched off.
3. **The start: put it here**. Players will find it on their map there, and press the key to begin.
4. **Steps**, **Add a step**, **Do something**.
5. **Points**, **Add several**. Walk to a door and press the key of places (E). Walk to the next and press it again. Then
   the cancel key (X), and **Back**.
6. **Name, time, gesture**: "Check the door", 4 seconds, the gesture "Looking closely". **Pay and limits**: 15.
7. Back in the job: **Try it now**. You are a player now, in a test round with no money. The doors are on your map and on
   the ground; at each, the key and a bar. `/work` ends the test.
8. `/farm`, the job, **Switch it on**. It is on everyone's map.

A template goes faster: **New job**, **Postal round**, **Switch it on** once its start is down. **Place its points** walks
you through everything that has no point yet, one after the other: press where it goes, the cancel key for the next.

## What players do

At a job's place they read what it is, what it pays and their level, and choose:

- **Start**: alone.
- **Start with others**: people within `crewCall` metres who may do the job are told how to join: open the
  job's place and choose **Join** and the name. The line to join comes first in the place's menu, says who is in and
  how long it stays open, and shows in a menu that was open already. The one who started sees who joined and the time
  left, and says **Let's go**. A crew shares the work and every pay, in equal parts.
- **Buy**: what the job sells at its start, such as a pickaxe.

Then the HUD shows the work in hand under the money: the job, what to do now, how much of it is done, and the time left.
The points of the step are on the map, the nearest with a beam, and have a mark on the ground and a name over it. At a point,
XEL's prompt says what the key does. Where only being there counts, they just go there, on foot or driving. A step may
say on foot only, or in a vehicle only: they are told when they come the other way.

`/work` shows the round, and ends it. A crew member who leaves goes alone; the one who started ends it for everyone.
At another job's place they are told which round they are in, and shown it: one round at a time.

What they find is said each time. A step they have nothing for, such as a furnace without enough ore, is skipped, and they
are told so. At a sale, **Sell everything** is always the first line.

## Steps

| Kind | What one does at a point | What it can bring |
|---|---|---|
| Go somewhere | Be there, on foot or driving | Pay |
| Do something | A gesture and a bar: read a meter, clear a drain | Pay |
| Find items | A bar, then items: sure ones, and some drawn by luck. A point can give a number of times, then come back later | Items |
| Turn items into others | Some in, some out: a furnace, a kitchen. As many times as they have the things, up to a batch | Items |
| Load cargo | Cargo counted with the round, for the whole crew: parcels, bags, waste water | Pay |
| Unload cargo | The cargo goes down | Pay |
| Deliver | Cargo, or items from the pockets, handed over: pay for each one, by the distance, a tip that falls with the time, less when late or when the vehicle is battered | Pay, tip |
| Sell items | A list of prices. The price falls when much is sold, for everyone, and comes back with the minutes | Pay |

Every step has:

| Setting | What it does |
|---|---|
| Name, what the key does | What players read on the HUD and at the point |
| Points | Where it is done. A step without points is done at the start |
| Also the places of the map | The banks, shops and garages that are on the map already (`Config.mapTypes`), not those of a job or a gang |
| Which points | **One after the other**; **drawn by luck**, each once; or **any**, as often as they like |
| How many times | 0: each point once. For turning, unloading and selling, 0 is as long as there is something to do |
| Seconds, gesture, object in the hand | The bar and what the body does meanwhile |
| Tool, wear | An item one needs there, which wears by a percent each time and breaks at the end |
| From this level, points it gives | Levels: see below |
| Pay, per kilometre | For each one, and for each kilometre in a straight line from the point before |
| Ground marker | Its own mark at its points, else the job's (below) |
| On foot, in a vehicle | **On foot only**, **in a vehicle only**, or **on foot or in a vehicle**. Going somewhere is both unless you say otherwise; every other kind is on foot only. Checked by the server at the key, all through the bar, and on arrival. From a vehicle, a point is 2 metres wider and no gesture is played |

Rounds follow one another until players stop, or up to **Rounds in a row**. **Pay at the end of each round** is shared by
the crew. **Minutes for a round** ends one that takes too long. **Minutes before doing it again** keeps one person from the
same job for a while after a round.

## Levels

With **Points for a level** above 0, each action gives its points to everyone of the crew. Each level pays **Percent more
pay for each level**, up to **Highest level**. A step **From this level** is skipped by a crew whose starter is below it; a
line of a draw with a level is only drawn for someone at that level.

## The vehicle, the clothes, who may

**Work vehicle**: the one you sit in, or one found by its name. It appears beside the starter, or at one of its own points
(**Where it appears**, which also keeps the way it faces): a free one, never one where someone stands or a vehicle is
(`spotRoom`). When all of them are taken, nothing starts and nothing is taken: they are told, clear one and try again; a
crew stays together for it. A **deposit** is taken from cash, else from the bank, and comes
back when the round ends, however it ends: by the end, `/work`, leaving the server, another character, a crash, a restart.
A wreck keeps it. The vehicle goes a few seconds after. It shows on the map of its crew only, with its name, as long as
it is there. In a job **Only for this job**, whoever leaves that job or goes off duty is out of the round; when it is the
one who started it, the round ends for all, as with `/work`. Steps that load into the vehicle need it within `vehicleReach`: the server counts it
where someone of the crew last sat in it, since the platform doesn't tell a server where an object is. Drive it there.

**Clothes**: what you are wearing when you choose **What I am wearing now**, for men or women as you are. Players wear it for
the round, and their own afterwards. Only the two main bodies of the game can be dressed: see [Limits](../limits.md).

**Ground markers**: the mark at the job's points, a column, an arrow (the game's chevron, as it draws it:
it can't be turned yet), a pink column or none; then its colour and its size (small, normal, large: times the size of
the server's own). Each one left **As at the server's places** follows [`markers`](../xel_core/configuration/main.md) of
`xel_core`'s config, a small blue column at first. A step can have its own in **Ground marker**; what it leaves **As the
job's** is the job's. Choices marked "not seen in game yet" are listed by the platform but nobody saw them drawn.

**Who may do it**: anyone, or only a job from a grade. **A company that gets a part on top**: a job with a shared account,
which gets that percent of every pay, on top of it: nothing is taken from the workers. See
[`xel_society`](xel_society.md).

## The templates

None comes with points: nobody can know where things are on your map. What has no point is done at the start, and the
deliveries go to the places you have already, so the first two run as soon as their start is down.

| Template | Steps | Good to place |
|---|---|---|
| Postal round | Load the van (3 times 2 parcels), 6 doors drawn from the places of the map, the van back | The start at a depot. The van's spot |
| Pizza delivery | 4 pizzas, 4 doors in 4 minutes each for the tip, back to the shop | The start at a pizzeria |
| Miner | Rock with a pickaxe that wears (stone, coal, iron, copper; gold from level 3, gems from 5), a furnace, a buyer | Rocks in a quarry, the furnace, the buyer. The pickaxe is sold at the start, and a bag: the pockets don't take what a round brings |
| County Water and Sewage | Valves to read, drains to clear, tanks to empty into the truck, samples, the plant, the lab. Up to 4 together | Points for each step, around the city |
| Baggage handler | Bags from the belt into the tug, to the plane, into the hold, sign. 12 minutes a round | The belt, the plane |

The items they need (ores, bars, the pickaxe, water samples) are made by `xel_farm` itself: their names and descriptions
are in `words.luau`.

## Sharing a job

**Export** gives the job as a text, and writes it in the server's window. On another server, `/farm`, **New job**, **Paste a
job**; or `farm import <text>` in the server's window. A pasted job is looked at like anything from a stranger: the size
first, then every field, and it comes switched off. Its points are those of the other server: look at them, or place them
again.

## Commands

### /farm

```text
/farm
/farm list | export <id> | import <text> | on <id> | off <id>
```

The menus, for staff. In the server's window, without the menus: the list, a job as text, a text as a job, and switching
one on or off.

**Who may:** `command.farm`

### /work

```text
/work
```

The round one is in: what to do now, the crew, and ending it.

**Who may:** everyone

## Places

| Type | What players do there |
|---|---|
| `farm` | Begin a job. `/farm` puts these down and moves them: one for each job that is on, named after its id |

## Configuration

`resources/xel_farm/config.luau`. After a change: `restart xel_farm`. The jobs themselves are in the game, and in the
resource's own database (`data/db/xel_farm.db`, the table `farm_jobs`: one row a job, its fields as JSON).

| Setting | Type | Default | What it does |
|---|---|---|---|
| `locale` | string | `nil` | `"en"`, `"fr"`, or one you add to `Config.text` in `words.luau`. `nil`: xel_core's |
| `reach` | number | `2.5` | Metres from a point to work there |
| `vehicleReach` | number | `12` | Metres from the work vehicle to load it or unload it |
| `maxSpeed` | number | `70` | Metres a second, 250 km/h. Someone who got somewhere faster gets nothing for what they do there |
| `maxPay` | number | `5000` | The most one action pays, whatever a job says. Sales are what the job's prices say |
| `crewWait` | number | `180` | Seconds a crew waits for its people. Each one who joins gives it as long again |
| `crewCall` | number | `30` | Metres: who is this close to someone who starts a crew, and may join it, is told how |
| `carStays` | number | `6` | Seconds the vehicle stays after the round |
| `spotRoom` | number | `3.5` | Metres: someone, or a vehicle, this close to a spot of the work vehicle makes that spot taken |
| `Config.mapTypes` | list | banks, shops... | The types of place a step may use with **Also the places of the map** |
| `Config.items` | table | | The items of the templates, with their weight |
| `Config.text` | table | | In `words.luau`: every text, by language |

## Good to know

- The server decides everything: the step, the point, where the player stands, how long the bar took, what it brings. Their
  game only says that the key was pressed. Items and money come in one step with the change to the pockets
  ([`player:exchange`](../xel_core/server/player.md#exchange)): never one without the other.
- A pay goes to the account of the job, cash or bank. In a crew, the one who did it gets what is left after the division.
- Someone who got there faster than `maxSpeed` (a teleport, a cheat) still has it counted, but nothing comes of it.
- Changing a job, switching it off or deleting it ends its rounds at once: people are told, and get their deposit back.
- The price of a sale falls for everyone who sells there, and a point that gives a number of times is empty for everyone.
  Both come back by themselves; a restart brings them back at once.
- Nobody sees a box in anyone's hands: cargo is a number. The platform has no way yet to carry something while walking (the game
  has one, `TASK_CARRIABLE`, that it doesn't offer), nor to put an object on the ground or in a vehicle.
- Gestures need the platform after build 194 to move; before,
  the body holds the first pose. The object in the hand is shown to others only with held items on.
- The marks need platform build 193, and the prompt and the task of the HUD too. Without the page, the task comes as a
  message.
- Everyone sees a job's start. Its other points are sent only to the people of a round, and only those of their step;
  staff see all of a job's with **Show its points** or **Place its points**, until they close `/farm`.
- One mark a point: within a metre and a half of the job's place on the map (its start) or of a place of the map that
  everyone sees marked (another job's start, a bank: [`marked`](../xel_core/places.md#getplaces)), the job
  draws none, and points less than half a metre apart share one mark and one name.
- The names over the points are drawn by XEL's page, in the hand of its prompt ([names over the
  world](../xel_core/client/functions.md#names-over-the-world)). Without the page, or on a platform build without `camera.get`,
  the platform draws them (`label.set`).

## For scripts

Other resources talk to it with the platform's `call` and `emit`.

| | What it does |
|---|---|
| `call("xel_farm", "jobs")` | `{{id, label, live}}` |
| `call("xel_farm", "round", citizenid)` | What they are doing: `{job, label, step, kind, round, crew, leader, test}`, or nil |
| `on("xel_farm:finished", fn)` | After each round: `{job, label, round, members = {{source, citizenid, earned}}, test}` |
| `call("xel_farm", "addStepKind", def)` | A kind of step of your own (below) |

A kind of step of your own: the engine does the points, the key, the bar, the gesture, the tool, the pay, the levels and
the crew. You say yes or no once the bar is full, and can keep a few settings of your own with each step:

```lua
on("resource_started", function()
	call("xel_farm", "addStepKind", {
		resource = "my_casino",
		name = "deal",
		label = "Deal cards",
		fields = { { name = "table", label = "Table", type = "number", min = 1, max = 9, default = 1 } },
	})
end)

-- No waiting in here: it is called from another resource.
provide("farmStep", function(a)
	-- a = {kind, job, step, round, test, source, citizenid, level, spot = {x, y, z}, own = {table = 1}}
	if a.own.table == 9 then
		return false, "This table is closed."
	end
	return true
end)
```

It shows in **Add a step** as "Deal cards". `untilDone = true` makes 0 times mean "until you say so": answer `true, {done = true}`
to end the step.

| Metadata | What it is |
|---|---|
| `xel_farm` | `{xp = {job = points}, last = {job = when}, due = {amount, account}}`. Read it, don't change it |
