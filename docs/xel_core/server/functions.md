# Server functions

What `XEL` gives to a script that runs on the server. What concerns one player (their money, job, items)
is on the [player object](player.md).

**Waits** means that the call asks the core and may sleep until the answer comes. On platform build 196 or later
the SDK asks the core straight through the platform's calls between resources, and most answers are there at once,
without sleeping; what the core can't answer at once (the database, a player's game) still comes later. Write as if
each one slept: the rules are the same. Make such a call inside
something XEL runs for you (an event of `XEL.on`, a command, a place, a usable item, a callback) or inside
[`XEL.thread`](../shared/functions.md#thread). Elsewhere it stops with an error that says so. At the start of your
resource, wait for the [`ready`](events.md#ready) event: the core may start after you.

**When it is refused**, a call returns `nil` and a [reason](../reasons.md). Nothing was changed. The reasons
listed here are those of the call itself; any call that waits can also give `timeout`, `not_ready`,
`database` or `failed`.

**To go on without waiting**, pass a function as one more argument after all the others, with `nil` for
those you leave out. It gets what the call would have returned.

```lua
XEL.on("ready", function()
	XEL.society.balance("city", function(amount, reason)
		print(amount or reason)
	end)
end)
```

## Every function

| | |
|---|---|
| Players | [`getPlayer`](#getplayer), [`getPlayers`](#getplayers), [`getPlayerByCitizenId`](#getplayerbycitizenid), [`getPlayersByJob`](#getplayersbyjob), [`getCharacter`](#getcharacter), [`nearbyPlayers`](#nearbyplayers), [`nearestPlayer`](#nearestplayer), [`findPlayer`](#findplayer), [`notify`](#notify) |
| Commands and callbacks | [`registerCommand`](#registercommand), [`registerCallback`](#registercallback), [`ask`](#ask), [`registerTest`](#registertest), [`cooldown`](#cooldown), [`once`](#once) |
| Events | [`on`](#on) |
| Adding to the server | [`registerItem`](#registeritem), [`registerUsableItem`](#registerusableitem), [`registerJob`](#registerjob), [`registerGang`](#registergang) |
| Shared accounts | [`society.balance`](#societybalance), [`society.add`](#societyadd), [`society.remove`](#societyremove), [`society.deposit`](#societydeposit), [`society.withdraw`](#societywithdraw), [`society.history`](#societyhistory), [`society.members`](#societymembers) |
| Actions of jobs | [`registerAction`](../interaction.md#registeraction), [`removeAction`](../interaction.md#removeaction), [`registerJobAction`](../jobmenu.md#registerjobaction) |
| Places | [`registerPlaceType`](../places.md#registerplacetype), [`addPlace`](../places.md#addplace), [`removePlace`](../places.md#removeplace), [`getPlaces`](../places.md#getplaces) |
| Zones | [`zones.named`](../zones.md#zonesnamed), [`zones.names`](../zones.md#zonesnames), and [those made from coordinates](../shared/functions.md#zones) |
| Vehicles | [`vehicles.get`](../vehicles.md#vehiclesget) and the rest of `XEL.vehicles` |
| The core by name | [`call`](#call) |
| On both sides | [`thread`, `wait`, `await`, `texts`, `money`, `comma`, `distance`, `nearest`, `direction`, `int`, `trim`, `cleanText`](../shared/functions.md) |

## Players

### getPlayer

```luau
XEL.getPlayer(source: number): Player?
```

The player with that number. `nil` if they are not there, or have not chosen a character yet.

**Parameters**

- `source`: `number`. The player's number on the server

**Returns**

- The [player object](player.md), or `nil`

**Example**

```lua
on("player_died", function(p)
	local player = XEL.getPlayer(p.id)
	if player then
		print(player.fullname .. " died")
	end
end)
```

### getPlayers

```luau
XEL.getPlayers(): { Player }
```

Every player with a character, by number.

**Returns**

- A list of player objects

**Example**

```lua
for _, player in XEL.getPlayers() do
	player:notify("The bus leaves in five minutes.")
end
```

### getPlayerByCitizenId

```luau
XEL.getPlayerByCitizenId(citizenid: string): Player?
```

The player whose character has that identifier.

**Parameters**

- `citizenid`: `string`. The identifier, in capitals

**Returns**

- The player object, or `nil` if nobody is playing that character now

**Example**

```lua
local player = XEL.getPlayerByCitizenId("K7RM2QXA")
print(player and "here" or "away")
```

### getPlayersByJob

```luau
XEL.getPlayersByJob(job: string, onDuty: boolean?): { Player }
```

The players with a job.

**Parameters**

- `job`: `string`. The job's name
- `onDuty`: `boolean?`. `true`: only those on duty

**Returns**

- A list of player objects

**Example**

```lua
local medics = XEL.getPlayersByJob("ambulance", true)
print(#medics .. " on duty")
```

### getCharacter

```luau
XEL.getCharacter(citizenid: string): (Player?, string?)
```

Waits. A character, connected or not.

Money, job, gang, data, items and vehicles work the same on someone who is away. Menus, messages and
everything about the body don't: they give `nil`, `false` or `offline`.

For someone who is away, the object is a picture of the moment you asked. It doesn't change by itself, not
even after your own calls: ask again to see the new values.

**Parameters**

- `citizenid`: `string`. The identifier, in capitals

**Returns**

- The player object, with `source` at `nil` if they are away
- Or `nil` and a reason

**Reasons:** `not_found`

**Example**

```lua
XEL.registerCommand("bonus", {
	permission = "command.addmoney",
	args = { { name = "citizen", type = "string" } },
}, function(ctx, args)
	local character, reason = XEL.getCharacter(args.citizen:upper())
	if not character then
		return ctx.reply("No: " .. reason)
	end
	character:addMoney("bank", 1000, "Bonus")
	ctx.reply("Paid to " .. character.fullname)
end)
```

### nearbyPlayers

```luau
XEL.nearbyPlayers(source: number, radius: number): { Player }
```

The other players around one of them, in the same world (zone).

**Parameters**

- `source`: `number`. The player in the middle. They are not in the list
- `radius`: `number`. Metres

**Returns**

- A list of player objects

**Example**

```lua
XEL.registerUsableItem("lighter", function(player)
	for _, other in XEL.nearbyPlayers(player.source, 10) do
		other:notify(player.firstname .. " lights a lighter.")
	end
end)
```

### nearestPlayer

```luau
XEL.nearestPlayer(source: number, reach: number, fits: ((player: Player, distance: number) -> boolean)?): (Player?, number?)
```

The other player nearest to one of them, in the same world (zone), by where the server has everyone.

**Parameters**

- `source`: `number`. The player to look around
- `reach`: `number`. That many metres at most
- `fits`: `function?`. `fits(player, distance)`: only those it answers `true` for

**Returns**

- The player object and how far they are. `nil` for nobody

**Example**

```lua
XEL.registerUsableItem("bandage", function(player)
	local hurt = XEL.nearestPlayer(player.source, 3, function(other)
		return not other.metadata.isDead
	end)
	if hurt and player:removeItem("bandage", 1) then
		hurt:heal()
	end
end)
```

### findPlayer

```luau
XEL.findPlayer(text: string): Player?
```

The player a text means. Commands with an argument of type `player` do this for you.

**Parameters**

- `text`: `string`. A number (`"12"` or `"#12"`), an identifier, or the start of the character's name

**Returns**

- The player object. `nil` if nobody matches, or more than one

**Example**

```lua
local player = XEL.findPlayer("ann")
```

### notify

```luau
XEL.notify(source: number, text: string, type: string?, ms: number?)
```

A message on a player's screen. `player:notify` does the same.

**Parameters**

- `source`: `number`. The player's number. `-1`: everyone
- `text`: `string`. What they read
- `type`: `string?`. `"info"` (the default), `"success"`, `"warning"` or `"error"`
- `ms`: `number?`. How long it stays, in thousandths of a second (5000)

**Example**

```lua
XEL.notify(-1, "The harbour is closed tonight.", "warning")
```

## Commands and callbacks

### registerTest

```luau
XEL.registerTest(label: string, about: string?, fn: (player: Player) -> ())
```

Adds a button to the [dev menu](../../addons/xel_dev.md), to try out a script while it is being made. Only who may open that menu sees it.
Without the resource `xel_dev` it does nothing.

**Parameters**

- `label`: `string`. What the button says
- `about`: `string?`. What it does, in a few words. May be left out
- `fn`: `function`. `fn(player)`, with the [player](player.md) who pressed it. You can wait inside. An error in it is shown to them

**Returns:** nothing

**Example**

```lua
XEL.registerTest("Coffee for free", "Without paying, to see the gesture", function(player)
	player:addItem("coffee", 1)
end)
```

### registerCommand

```luau
XEL.registerCommand(name: string, def: CommandDef, fn: (ctx, args, raw) -> ())
```

Adds a command. Who may use it and what they typed are checked before your function runs. A wrong command
gets an answer that says how to type it.

**Parameters**

- `name`: `string`. The word after the slash
- `def`: `table`. See below
- `fn`: `function`. `fn(ctx, args, raw)`. You can wait inside

| In `def` | Type | Meaning |
|---|---|---|
| `help` | string | One line for `/help` |
| `args` | list | The arguments, in order (below) |
| `permission` | string | Only people whose staff group has it, such as `"command.fix"` |
| `group` | string | Only people of that staff group or above |
| `playersOnly` | boolean | Not from the server's console |
| `allowUnloaded` | boolean | Also before choosing a character. `ctx.player` is then `nil` |

Without `permission` and `group`, everyone may. With either, the server's own admins and the console always
may.

| In an argument | Meaning |
|---|---|
| `name` | The key in `args`, and its name in the help |
| `type` | `"player"`, `"int"` (whole number), `"number"`, `"string"` (one word) or `"text"` (the rest of the line) |
| `min`, `max` | Limits of a number. For a text, `max` is its length in bytes (500 without it) |
| `optional` | `true`: may be left out, and is then `nil`. Put these last |
| `help` | What it is, for `/help <command>` |

A `player` argument gives you a player object. People type a number, an identifier or the start of a first
name, in one word; `me` is oneself.

| In `ctx` | |
|---|---|
| `source` | Who typed it. 0 for the console |
| `player` | Their player object. `nil` for the console |
| `isConsole` | `true` for the console |
| `reply(text)` | Answers in the chat, or in the console |

`raw` is the whole line, without the slash. Which names are free: see
[names already taken](../commands.md#names-already-taken).

**Example**

```lua
XEL.registerCommand("wake", {
	help = "Wake someone up",
	permission = "command.wake",
	args = {
		{ name = "player", type = "player" },
		{ name = "words", type = "text", optional = true },
	},
}, function(ctx, args)
	args.player:notify(args.words or "Wake up!", "warning")
	ctx.reply(args.player.fullname .. " was told.")
end)
```

### registerCallback

```luau
XEL.registerCallback(name: string, fn: (player, ...) -> ...)
```

Answers [`XEL.callback`](../client/functions.md#callback) from a player's game.

`player` is always a loaded character, and it is really them. Every other argument was sent by their game
and can be anything: check it. There is no limit of our own on how often a game asks: use
[`cooldown`](#cooldown) if an answer costs something.

**Parameters**

- `name`: `string`. The question's name, in your resource
- `fn`: `function`. `fn(player, ...)`. What it returns is the answer. You can wait inside, up to 15 seconds
  in all

**Example**

```lua
local prices = { water = 4, bread = 5 }
XEL.registerCallback("price", function(player, name)
	return type(name) == "string" and prices[name] or nil
end)
```

### ask

```luau
XEL.ask(source: number, name: string, seconds: number?, data: any?): ...any
```

Waits. The other way round: asks a player's game something only the game knows or can do. The client side of your resource
answers with [`XEL.registerCallback`](../client/functions.md#registercallback). For a character you hold, there is
[`player:ask`](player.md#ask).

**A player's game can answer anything.** Check every value, and never let it decide about money or items. The answer of
another player is never taken. What is on their screen stays: a question closes no menu.

**Parameters**

- `source`: `number`. The player's number
- `name`: `string`. The question's name, in your resource
- `seconds`: `number?`. How long to wait (15), to the second or so
- `data`: `any?`. One value to send with it: a table for several

**Returns**

- What the function in their game returned
- Or `nil` and one of the reasons below

| Reason | Meaning |
|---|---|
| `timeout` | No answer in time |
| `offline` | They aren't connected, or left before they answered. Also when they went back to their characters |
| `unknown callback` | The client side has no function of that name |
| `failed` | That function stopped on an error |

**Example**

```lua
-- client.luau: XEL.registerCallback("street", function() return "a name only the game knows" end)
XEL.registerCommand("where", { playersOnly = true }, function(ctx)
	local street = XEL.cleanText(XEL.ask(ctx.source, "street", 5), 1, 40)
	ctx.reply(street or "Your game doesn't say.")
end)
```

### cooldown

```luau
XEL.cooldown(source: number, key: string, seconds: number): boolean
```

Stops a player from repeating something.

**Parameters**

- `source`: `number`. The player's number
- `key`: `string`. A name of your choice. Other resources have their own
- `seconds`: `number`. How long to refuse

**Returns**

- `true` the first time, then `false` until the seconds have passed. Forgotten when they leave the server

**Example**

```lua
XEL.registerCommand("horn", { playersOnly = true }, function(ctx)
	if not XEL.cooldown(ctx.source, "horn", 30) then
		return ctx.reply("Not so fast.")
	end
	XEL.notify(-1, "A horn sounds in the distance.")
end)
```

### once

```luau
XEL.once(key: any, fn: () -> ()): boolean
```

Runs something, unless the same thing is already under way. A second click, or a second person, can't do it twice while
the first one waits for a menu or for the core.

**Parameters**

- `key`: `any`. What must not happen twice at once, such as `"pay:" .. player.citizenid`. Other resources have their own
- `fn`: `function`. What to do. It may wait. If it stops on an error, the key is free again and the error goes on to you

**Returns**

- `true` once it is done, `false` at once if it was under way already

**Example**

```lua
XEL.registerPlaceType("chest", { label = "Chest", prompt = "Open the chest" }, function(player, place)
	local free = XEL.once(place.id, function()
		if player:progress({ label = "Opening", ms = 5000 }) and player:isStillAt(place) then
			player:addItem("goldbar", 1)
		end
	end)
	if not free then
		player:notify("Somebody is at it.", "warning")
	end
end)
```

## Events

### on

```luau
XEL.on(name: string, fn: (...) -> ()): () -> ()
```

Calls your function at each [event](events.md). You can wait inside.

**Parameters**

- `name`: `string`. The event
- `fn`: `function`. Gets the event's arguments

**Returns**

- A function that stops it

**Example**

```lua
local stop = XEL.on("playerLoaded", function(player)
	player:notify("Good to see you, " .. player.firstname .. ".")
end)
```

## Adding to the server

These take the same tables as the config files. They don't wait and return nothing. When a table is wrong, a
line in the console says what. They are sent again by themselves when `xel_core` restarts. A name that
already exists is replaced.

### registerItem

```luau
XEL.registerItem(name: string, def: ItemDef)
```

Adds an item.

**Parameters**

- `name`: `string`. Letters, digits, `-` and `_`, up to 40
- `def`: `table`. `label`, `weight`, `description`, `stack`, `use`, `image`: see [items](../configuration/items.md). `image` is a file of
  `resources/xel_images/images`, as for the owner's [own pictures](../configuration/items.md#your-own-picture)

**Example**

```lua
XEL.registerItem("shell", { label = "Sea shell", weight = 30, description = "You can hear the sea." })
```

### registerUsableItem

```luau
XEL.registerUsableItem(name: string, fn: (player, item) -> ())
```

Says what happens when a player uses an item from the inventory.

The item is not taken away: do it yourself. The exception is an item whose definition has a `use` of its
own: the core has already used one up (unless `keep = true`), and `count` is what is left.

Register the item first, or have it in `config/items.luau`. If two resources do this for the same item, both
functions run.

**Parameters**

- `name`: `string`. The item
- `fn`: `function`. `fn(player, item)`. `item` is `{name, slot, count, metadata}`, with how many are in that
  slot

**Example**

```lua
XEL.registerUsableItem("goldwatch", function(player, item)
	if player:removeItem(item.name, 1, item.slot) then
		player:addMoney("cash", 400, "Gold watch")
	end
end)
```

### registerJob

```luau
XEL.registerJob(name: string, def: JobDef)
```

Adds a job. While your resource doesn't run, people who have it play with the starting job, and get theirs back as
soon as it is registered again.

**Parameters**

- `name`: `string`. Letters, digits, `-` and `_`, up to 40
- `def`: `table`. `label`, `type`, `society`, `defaultDuty`, `offDutyPay`, `grades`: see
  [jobs](../configuration/jobs.md)

**Example**

```lua
XEL.registerJob("fisher", {
	label = "Fisher",
	grades = {
		{ name = "deckhand", label = "Deckhand", salary = 250 },
		{ name = "captain", label = "Captain", salary = 500, isBoss = true },
	},
})
```

### registerGang

```luau
XEL.registerGang(name: string, def: GangDef)
```

Adds a gang.

**Parameters**

- `name`: `string`. Letters, digits, `-` and `_`, up to 40
- `def`: `table`. `label` and `grades`: see [gangs](../configuration/gangs.md)

**Example**

```lua
XEL.registerGang("dockers", {
	label = "Dockers",
	grades = { { name = "member", label = "Member" }, { name = "boss", label = "Boss", isBoss = true } },
})
```

## Shared accounts

Money that belongs to a company, a gang or the city. An account exists as soon as you name it. The name is up
to 40 letters, digits, `-` or `_`. The account of a job has the job's name.

### society.balance

```luau
XEL.society.balance(name: string): (number?, string?)
```

Waits. What the account holds.

**Parameters**

- `name`: `string`. The account

**Returns**

- The amount, 0 for an account nobody has used
- Or `nil` and a reason

**Reasons:** `unknown_society`

**Example**

```lua
XEL.registerCommand("treasury", { permission = "command.treasury" }, function(ctx)
	ctx.reply("The city has " .. XEL.money(XEL.society.balance("city") or 0))
end)
```

### society.add

```luau
XEL.society.add(name: string, amount: number, reason: string?): (true?, string?)
```

Waits. Adds money.

**Parameters**

- `name`: `string`. The account
- `amount`: `number`. A whole number from 1
- `reason`: `string?`. A short text for the list of movements

**Returns**

- `true`, or `nil` and a reason

**Reasons:** `invalid_amount`, `account_full`, `unknown_society`

**Example**

```lua
XEL.on("playerDown", function(player)
	XEL.society.add("ambulance", 100, "Call for " .. player.fullname)
end)
```

### society.remove

```luau
XEL.society.remove(name: string, amount: number, reason: string?): (true?, string?)
```

Waits. Takes money, or refuses when there isn't enough.

**Parameters**

- `name`: `string`. The account
- `amount`: `number`. A whole number from 1
- `reason`: `string?`. A short text for the list of movements

**Returns**

- `true`, or `nil` and a reason

**Reasons:** `not_enough_money`, `invalid_amount`, `unknown_society`

**Example**

```lua
XEL.registerCommand("lamps", { permission = "command.lamps" }, function(ctx)
	local ok, reason = XEL.society.remove("city", 1200, "Street lamps")
	ctx.reply(ok and "Paid." or "No: " .. reason)
end)
```

### society.deposit

```luau
XEL.society.deposit(name: string, player: Player, account: string, amount: number, reason: string?): (true?, string?)
```

Waits. From a character to the shared account: both sides, or neither.

**Parameters**

- `name`: `string`. The shared account
- `player`: `Player`. Who pays. They may be away
- `account`: `string`. Theirs: `"cash"`, `"bank"` or `"dirty"`
- `amount`: `number`. A whole number from 1
- `reason`: `string?`. A short text for the list of movements

**Returns**

- `true`, or `nil` and a reason

**Reasons:** `not_enough_money`, `account_full`, `invalid_amount`, `unknown_account`, `unknown_society`, `not_found`

**Example**

```lua
XEL.registerCommand("donate", {
	playersOnly = true,
	args = { { name = "amount", type = "int", min = 1 } },
}, function(ctx, args)
	local ok, reason = XEL.society.deposit("ambulance", ctx.player, "bank", args.amount, "Donation")
	ctx.reply(ok and "Thank you." or "No: " .. reason)
end)
```

### society.withdraw

```luau
XEL.society.withdraw(name: string, player: Player, account: string, amount: number, reason: string?): (true?, string?)
```

Waits. The other way round: from the shared account to a character. Parameters and reasons are those of
[`society.deposit`](#societydeposit).

**Returns**

- `true`, or `nil` and a reason

**Example**

```lua
XEL.on("playerRevived", function(player)
	XEL.society.withdraw("city", player, "bank", 50, "Get well soon")
end)
```

### society.history

```luau
XEL.society.history(name: string, limit: number?): ({ Movement }?, string?)
```

Waits. The last movements of the account, newest first.

**Parameters**

- `name`: `string`. The account
- `limit`: `number?`. 20 unless you say otherwise, 200 at most

**Returns**

- A list of `{account, delta, balance, reason, at}`. The name of the person is added to the reason of
  deposits and withdrawals

**Example**

```lua
XEL.registerCommand("accounts", { permission = "command.accounts" }, function(ctx)
	for _, line in XEL.society.history("city", 5) or {} do
		ctx.reply(os.date("%d/%m ", line.at) .. XEL.money(line.delta) .. " " .. line.reason)
	end
end)
```

### society.members

```luau
XEL.society.members(job: string): ({ Member }?, string?)
```

Waits. Everyone with a job, connected or not, highest grade first. 500 at most.

**Parameters**

- `job`: `string`. The job

**Returns**

- A list of `{citizenid, fullname, grade, gradeLabel, online}`
- Or `nil` and a reason

**Reasons:** `unknown_job`

**Example**

```lua
XEL.registerCommand("medics", {}, function(ctx)
	for _, member in XEL.society.members("ambulance") or {} do
		ctx.reply(member.fullname .. ", " .. member.gradeLabel .. (member.online and " (here)" or ""))
	end
end)
```

## The core by name

### call

```luau
XEL.call(method: string, ...: any): ...any
```

Waits. Every call above that waits goes through this one. You only need it for the few methods that have no
function of their own: see [stashes by script](../inventory.md#stashes-by-script).

It asks the core through the platform's calls between resources where it can, and by event where it can't: an older
platform build or core, more than 8 calls inside each other, an answer too big for a call. The answer is the same either
way, and a method is never run twice. After a change to a player, `player.money` (and the rest of the player
object) already has the new value when the call returns.

The core has 10 seconds to answer. After that you get `nil` and `timeout`. **That is not a no**: the core may
have done it. Don't repeat a payment, or give something back, on a `timeout` without looking first.

**Parameters**

- `method`: `string`. Such as `"inventory.get"`
- `...`: `any`. Its arguments

**Returns**

- What the method returns, or `nil` and a reason

**Reasons:** `unknown_method`

**Example**

```lua
XEL.registerCommand("locker", { permission = "command.locker" }, function(ctx)
	local locker, reason = XEL.call("inventory.get", "evidence:12")
	ctx.reply(locker and #locker.items .. " things" or "No: " .. reason)
end)
```
