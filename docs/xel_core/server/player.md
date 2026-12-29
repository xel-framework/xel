# Player object

A character someone is playing. You get it from events, commands, places and callbacks, or with
[`XEL.getPlayer`](functions.md#getplayer).

```lua
XEL.on("playerLoaded", function(player)
	print(player.fullname, player.job.label, player.money.bank)
end)
```

Reading a field never waits, and neither do the functions that only look (`getMoney`, `hasItem`, `hasJob`,
...). Those that change something wait for the core's answer: the text of each one says so, and
[how waiting works](../../getting-started/scripting.md#waiting) is in the guide. When a call that changed
something returns, the fields already show the change.

## Fields

| Field | Type | What it is |
|---|---|---|
| `source` | number | The player's number on the server. `nil` once they have left or changed character |
| `name` | string | Their name on the platform, not the character's |
| `citizenid` | string | The character's identifier: 8 letters and digits. Use it as the key of anything you save |
| `charId` | number | The character's number in the database |
| `firstname`, `lastname`, `fullname` | string | The character's name |
| `dob` | string | Date of birth, `"1994-03-14"` |
| `sex` | string | `"m"` or `"f"` |
| `nationality` | string | What they typed |
| `model` | string | The look they chose, as a hash |
| `group` | string | Their staff group, such as `"user"`. The server's own admins may do everything whatever it says: ask with [`can`](#can) |
| `job` | table | `{name, label, type, onDuty, grade = {level, name, label, salary, isBoss}}` |
| `gang` | table | `{name, label, grade = {level, name, label, isBoss}}`. `name` is `"none"` without a gang |
| `money` | table | `{cash, bank, dirty}` |
| `metadata` | table | [Data kept with the character](#data-kept-with-the-character) |
| `items` | table | How many of each item they carry: `{water = 2}` |

Don't write in these fields: that changes your copy only, and the next update overwrites it.

**After they leave**, `source` is `nil` and the object no longer changes. If they come back, you get another
object. To know that a player is still there after a wait:

```lua
local function still_here(player)
	return player.source ~= nil and XEL.getPlayer(player.source) == player
end
```

## Every function

| | |
|---|---|
| Money | [`getMoney`](#getmoney), [`addMoney`](#addmoney), [`removeMoney`](#removemoney), [`setMoney`](#setmoney), [`transferMoney`](#transfermoney), [`moveMoney`](#movemoney), [`getTransactions`](#gettransactions) |
| Job, gang, staff | [`setJob`](#setjob), [`setDuty`](#setduty), [`hasJob`](#hasjob), [`setGang`](#setgang), [`hasGang`](#hasgang), [`setGroup`](#setgroup), [`can`](#can), [`isAtLeast`](#isatleast) |
| Look | [`setModel`](#setmodel) |
| Data | [`getMeta`](#getmeta), [`setMeta`](#setmeta), [`addMeta`](#addmeta) |
| Items | [`itemCount`](#itemcount), [`hasItem`](#hasitem), [`addItem`](#additem), [`removeItem`](#removeitem), [`giveItem`](#giveitem), [`canCarry`](#cancarry), [`getInventory`](#getinventory), [`getItems`](#getitems), [`buy`](#buy), [`stow`](#stow), [`getBag`](#getbag), [`exchange`](#exchange), [`openStash`](#openstash) |
| Vehicles | [`getVehicles`](#getvehicles), [`giveVehicle`](#givevehicle), [`buyVehicle`](#buyvehicle) |
| Body | [`position`](#position), [`isNear`](#isnear), [`isStillHere`](#isstillhere), [`isStillAt`](#isstillat), [`revive`](#revive), [`heal`](#heal), [`teleport`](#teleport), [`kick`](#kick) |
| Screen | [`notify`](../interface.md#notify), [`menu`](../interface.md#menu), [`input`](../interface.md#input), [`confirm`](../interface.md#confirm), [`progress`](../interface.md#progress) |
| Their game | [`ask`](#ask) |

`XEL.Player` is the table behind every player object of your resource. A function you add to it becomes a
method:

```lua
function XEL.Player:isAdult()
	return self.metadata.adult == true
end
```

## Money

Accounts are `"cash"`, `"bank"` and `"dirty"`. Amounts are whole numbers from 1. Each movement is written
down with its reason and your resource's name. The reason is a short text for people, up to 100 characters;
without one it is `unspecified`.

### getMoney

```luau
player:getMoney(account: string): number
```

What an account holds.

**Parameters**

- `account`: `string`. `"cash"`, `"bank"` or `"dirty"`

**Returns**

- The amount. 0 for an account that doesn't exist

**Example**

```lua
XEL.on("playerLoaded", function(player)
	if player:getMoney("bank") < 100 then
		player:notify("Your account is nearly empty.", "warning")
	end
end)
```

### addMoney

```luau
player:addMoney(account: string, amount: number, reason: string?): (true?, string?)
```

Waits. Gives money.

**Parameters**

- `account`: `string`. `"cash"`, `"bank"` or `"dirty"`
- `amount`: `number`. A whole number from 1
- `reason`: `string?`. What for

**Returns**

- `true`, or `nil` and a reason

**Reasons:** `invalid_amount`, `unknown_account`, `account_full`

**Example**

```lua
XEL.on("playerRevived", function(player)
	player:addMoney("bank", 50, "Insurance")
end)
```

### removeMoney

```luau
player:removeMoney(account: string, amount: number, reason: string?): (true?, string?)
```

Waits. Takes money, or refuses when they can't afford it: then nothing is taken.

Don't look at their money first. Take it, and see whether it worked:
[take, don't check](../../getting-started/scripting.md#take-dont-check).

**Parameters**

- `account`: `string`. `"cash"`, `"bank"` or `"dirty"`
- `amount`: `number`. A whole number from 1
- `reason`: `string?`. What for

**Returns**

- `true`, or `nil` and a reason

**Reasons:** `not_enough_money`, `invalid_amount`, `unknown_account`

**Example**

```lua
XEL.registerCommand("busticket", { playersOnly = true }, function(ctx)
	local ok, reason = ctx.player:removeMoney("cash", 3, "Bus ticket")
	ctx.reply(ok and "Have a good trip." or "No ticket: " .. reason)
end)
```

### setMoney

```luau
player:setMoney(account: string, amount: number, reason: string?): (true?, string?)
```

Waits. Sets an account to an amount. For staff tools only: it ignores what happened meanwhile. To pay or
charge, use the two functions above.

**Parameters**

- `account`: `string`. `"cash"`, `"bank"` or `"dirty"`
- `amount`: `number`. A whole number from 0
- `reason`: `string?`. What for

**Returns**

- `true`, or `nil` and a reason

**Reasons:** `invalid_amount`, `unknown_account`

**Example**

```lua
XEL.registerCommand("washall", {
	permission = "command.setmoney",
	args = { { name = "player", type = "player" } },
}, function(ctx, args)
	args.player:setMoney("dirty", 0, "Fresh start")
end)
```

### transferMoney

```luau
player:transferMoney(to: Player | string, account: string, amount: number, reason: string?): (true?, string?)
```

Waits. From one character to another, same account on both sides: both, or neither.

**Parameters**

- `to`: `Player or string`. Who receives: a player object, or an identifier. They may be away
- `account`: `string`. `"cash"`, `"bank"` or `"dirty"`
- `amount`: `number`. A whole number from 1
- `reason`: `string?`. What for

**Returns**

- `true`, or `nil` and a reason

**Reasons:** `not_enough_money`, `account_full`, `same_person`, `invalid_amount`, `unknown_account`, `not_found`

**Example**

```lua
XEL.registerCommand("tip", {
	playersOnly = true,
	args = { { name = "player", type = "player" }, { name = "amount", type = "int", min = 1, max = 100 } },
}, function(ctx, args)
	local ok, reason = ctx.player:transferMoney(args.player, "bank", args.amount, "Tip")
	ctx.reply(ok and "Sent." or "No: " .. reason)
end)
```

### moveMoney

```luau
player:moveMoney(from: string, to: string, amount: number, reason: string?): (true?, string?)
```

Waits. Between two accounts of the same character, such as a deposit: both, or neither.

**Parameters**

- `from`: `string`. The account it leaves
- `to`: `string`. The account it goes to
- `amount`: `number`. A whole number from 1
- `reason`: `string?`. What for

**Returns**

- `true`, or `nil` and a reason

**Reasons:** `not_enough_money`, `account_full`, `invalid_amount`, `unknown_account`

`unknown_account` also when both accounts are the same.

**Example**

```lua
XEL.registerCommand("stash50", { playersOnly = true }, function(ctx)
	local ok, reason = ctx.player:moveMoney("cash", "bank", 50, "Deposit")
	ctx.reply(ok and "Paid in." or "No: " .. reason)
end)
```

### getTransactions

```luau
player:getTransactions(account: string?, limit: number?): ({ Movement }?, string?)
```

Waits. The last movements, newest first.

**Parameters**

- `account`: `string?`. One account. Without it, all of them
- `limit`: `number?`. 20 unless you say otherwise, 200 at most

**Returns**

- A list of `{account, delta, balance, reason, at}`. `delta` is below zero when money left, `balance` is
  what the account held afterwards, `at` is a time for `os.date`
- Or `nil` and a reason

**Reasons:** `unknown_account`

**Example**

```lua
XEL.registerCommand("lastpaid", { playersOnly = true }, function(ctx)
	for _, line in ctx.player:getTransactions("bank", 3) or {} do
		ctx.reply(XEL.money(line.delta) .. " " .. line.reason)
	end
end)
```

## Job, gang and staff group

### setJob

```luau
player:setJob(name: string, grade: number?): (true?, string?)
```

Waits. Gives a job. A new job starts on or off duty as its `defaultDuty` says. Changing only the grade keeps
the duty.

**Parameters**

- `name`: `string`. The job
- `grade`: `number?`. Counted from 0, which is also the one used when you leave it out

**Returns**

- `true`, or `nil` and a reason

**Reasons:** `unknown_job`, `unknown_grade`

**Example**

```lua
XEL.registerPlaceType("jobcentre", { label = "Job centre", prompt = "Look for work" }, function(player)
	if player:confirm("Job centre", "Drive a taxi?") then
		player:setJob("taxi")
	end
end)
```

### setDuty

```luau
player:setDuty(onDuty: boolean): (true?, string?)
```

Waits. Puts them on or off duty. In a job with [`duty = false`](../configuration/jobs.md#settings) they are always on
duty: `false` is refused.

**Parameters**

- `onDuty`: `boolean`. `true`: on duty

**Returns**

- `true`, or `nil` and a reason

**Reasons:** `no_duty`

**Example**

```lua
XEL.on("playerDown", function(player)
	player:setDuty(false)
end)
```

### hasJob

```luau
player:hasJob(name: string, minGrade: number?): boolean
```

Whether they have a job. It doesn't look at duty: for that, read `player.job.onDuty`.

**Parameters**

- `name`: `string`. The job
- `minGrade`: `number?`. That grade or above

**Returns**

- `true` or `false`

**Example**

```lua
XEL.registerUsableItem("repairkit", function(player)
	if not player:hasJob("mechanic") or not player.job.onDuty then
		return player:notify("Leave that to a mechanic.", "error")
	end
end)
```

### setGang

```luau
player:setGang(name: string, grade: number?): (true?, string?)
```

Waits. Puts them in a gang. `"none"` takes them out.

**Parameters**

- `name`: `string`. The gang
- `grade`: `number?`. Counted from 0

**Returns**

- `true`, or `nil` and a reason

**Reasons:** `unknown_gang`, `unknown_grade`

**Example**

```lua
XEL.registerCommand("leavegang", { playersOnly = true }, function(ctx)
	ctx.player:setGang("none")
end)
```

### hasGang

```luau
player:hasGang(name: string, minGrade: number?): boolean
```

Whether they are in a gang.

**Parameters**

- `name`: `string`. The gang
- `minGrade`: `number?`. That grade or above

**Returns**

- `true` or `false`

**Example**

```lua
XEL.registerCommand("hideout", { playersOnly = true }, function(ctx)
	ctx.reply(ctx.player:hasGang("causeway") and "Behind the bait shop." or "What hideout?")
end)
```

### setGroup

```luau
player:setGroup(group: string): (true?, string?)
```

Waits. Gives a staff group. It belongs to the person, not the character: all their characters get it.

**Parameters**

- `group`: `string`. The group's name, such as `"mod"`

**Returns**

- `true`, or `nil` and a reason

**Reasons:** `unknown_group`

**Example**

```lua
XEL.registerCommand("stepdown", { playersOnly = true }, function(ctx)
	ctx.player:setGroup("user")
end)
```

### can

```luau
player:can(permission: string): boolean
```

Whether they have a permission, from their staff group. The server's own admins have all of them. The names are
yours to choose; `"command.*"` in a group covers `"command.anything"`. See
[staff groups](../configuration/groups.md).

**Parameters**

- `permission`: `string`. Such as `"vault.open"`

**Returns**

- `true` or `false`

**Example**

```lua
XEL.registerPlaceType("vault", { label = "Vault", prompt = "Open the vault" }, function(player)
	if not player:can("vault.open") then
		return player:notify("It is locked.", "error")
	end
	player:openStash("vault", { label = "Vault", slots = 60, maxWeight = 200000 })
end)
```

### isAtLeast

```luau
player:isAtLeast(group: string): boolean
```

Whether their staff group is that one or a higher one. Always `true` for the server's own admins.

**Parameters**

- `group`: `string`. The group's name

**Returns**

- `true` or `false`

**Example**

```lua
XEL.on("playerLoaded", function(player)
	if player:isAtLeast("mod") then
		player:notify("Two reports are waiting.")
	end
end)
```

## Data kept with the character

Anything you want to keep with a character: a number, a text, `true` or `false`, or a table of those. It is
saved, and is there at the next visit. Its name is metadata.

XEL uses the keys `hunger`, `thirst`, `isDead`, `cuffed` and `licences`. Start yours with your resource's
name if another script could use the same word. Setting `cuffed` (to anything but `false` or `nil`) does more than keep
it: the core empties the hand and cancels that player's hits on others, but a car's, for as long as it stays.

The player's own game receives all of it. Don't keep secrets there.

### getMeta

```luau
player:getMeta(key: string): any
```

Reads a value. If it is a table, change a copy (`table.clone`), then save the copy with `setMeta`.

**Parameters**

- `key`: `string`. The name you gave it

**Returns**

- The value, or `nil`

**Example**

```lua
XEL.on("playerLoaded", function(player)
	local visits = (player:getMeta("visits") or 0) + 1
	player:setMeta("visits", visits)
end)
```

### setModel

```luau
player:setModel(model: string): (true?, string?)
```

Waits. Gives the character another body, for good. `player.model` has the one they have.

**Parameters**

- `model`: `string`. The hash of a person of the game, in hex: those of [`config/models.luau`](../configuration/looks.md) and [`config/peds.luau`](../configuration/peds.md)

**Returns**

- `true`, or `nil` and a reason

**Reasons:** `unknown_model`

**Example**

```lua
XEL.registerCommand("biker", { playersOnly = true }, function(ctx)
	ctx.player:setModel("3276f5c8fe1c1571")
end)
```

### setMeta

```luau
player:setMeta(key: string, value: any): (true?, string?)
```

Waits. Saves a value.

**Parameters**

- `key`: `string`. 1 to 60 characters
- `value`: `any`. `nil` removes it. About 16,000 characters at most, once written as JSON

**Returns**

- `true`, or `nil` and a reason

**Reasons:** `invalid_metadata`

**Example**

```lua
XEL.registerCommand("motto", {
	playersOnly = true,
	args = { { name = "words", type = "text" } },
}, function(ctx, args)
	ctx.player:setMeta("motto", args.words:sub(1, 100))
end)
```

### addMeta

```luau
player:addMeta(key: string, delta: number, min: number?, max: number?): (number?, string?)
```

Waits. Adds to a number and keeps it within limits. A missing value counts as 0.

**Parameters**

- `key`: `string`. The name you gave it
- `delta`: `number`. What to add. Below zero to take away
- `min`: `number?`. 0 unless you say otherwise
- `max`: `number?`. 100 unless you say otherwise

**Returns**

- The new value, or `nil` and a reason

**Reasons:** `invalid_amount`, `invalid_metadata`

**Example**

```lua
XEL.registerUsableItem("cola", function(player)
	if player:addMeta("stress", -10) == 0 then
		player:notify("You feel calm.")
	end
end)
```

## Items

How slots, weight and stacks work is in [Inventory](../inventory.md).

### itemCount

```luau
player:itemCount(name: string): number
```

How many of an item they carry: in the pockets, and in the [bag](../inventory.md#bags) on them. Weapons, things to wear and bags count
only outside the bag.

**Parameters**

- `name`: `string`. The item

**Returns**

- The number

**Example**

```lua
XEL.registerCommand("myfish", { playersOnly = true }, function(ctx)
	ctx.reply("Fish: " .. ctx.player:itemCount("fish"))
end)
```

### hasItem

```luau
player:hasItem(name: string, count: number?): boolean
```

Whether they carry an item, as [`itemCount`](#itemcount) counts. Good for choosing what to show. Before taking something, it proves nothing:
[take, don't check](../../getting-started/scripting.md#take-dont-check).

**Parameters**

- `name`: `string`. The item
- `count`: `number?`. At least that many (1)

**Returns**

- `true` or `false`

**Example**

```lua
XEL.registerUsableItem("scrap", function(player)
	player:notify(player:hasItem("lockpick") and "You have all you need." or "Scrap alone won't do.")
end)
```

### addItem

```luau
player:addItem(name: string, count: number?, metadata: table?): (true?, string?)
```

Waits. Gives items: all of them, or none. What doesn't fit the pockets goes into the [bag](../inventory.md#bags) they carry; a
weapon, a thing to wear or a bag never does.

**Parameters**

- `name`: `string`. The item
- `count`: `number?`. 1 unless you say otherwise
- `metadata`: `table?`. Data kept with these items, such as `{note = "From Ann"}`. About 4,000 characters at
  most, and not too many tables inside tables

**Returns**

- `true`, or `nil` and a reason

**Reasons:** `unknown_item`, `too_heavy`, `no_room`, `invalid_amount`, `invalid_metadata`

**Example**

```lua
XEL.registerCommand("sample", { playersOnly = true }, function(ctx)
	if not XEL.cooldown(ctx.source, "sample", 3600) then
		return ctx.reply("One per hour.")
	end
	local ok, reason = ctx.player:addItem("coffee", 1)
	ctx.reply(ok and "On the house." or "No: " .. reason)
end)
```

### removeItem

```luau
player:removeItem(name: string, count: number?, slot: number?): (true?, string?)
```

Waits. Takes items: all of them, or none. Out of the pockets, then out of the bag they carry.

**Parameters**

- `name`: `string`. The item
- `count`: `number?`. 1 unless you say otherwise
- `slot`: `number?`. From that slot of the pockets only

**Returns**

- `true`, or `nil` and a reason

**Reasons:** `not_enough_items`, `invalid_amount`

**Example**

```lua
XEL.registerPlaceType("scrapyard", { label = "Scrapyard", prompt = "Sell ten pieces" }, function(player)
	if player:removeItem("scrap", 10) then
		player:addMoney("cash", 150, "Scrap metal")
	else
		player:notify("Bring me ten.", "error")
	end
end)
```

### giveItem

```luau
player:giveItem(to: Player | string, name: string, count: number?): (true?, string?)
```

Waits. Hands items to another character, all or nothing: they leave one's pockets and reach the other's in one
step, with their metadata. The bags count, on both sides, as for `addItem` and `removeItem`. Looking at the distance is up to you.

**Parameters**

- `to`: `Player | string`. A player object or a citizen id
- `name`: `string`. The item
- `count`: `number?`. 1 unless you say otherwise

**Returns**

- `true`, or `nil` and a reason

**Example**

```lua
XEL.registerCommand("passwater", { playersOnly = true, args = { { name = "player", type = "player" } } }, function(ctx, args)
	if not ctx.player:isNear(args.player, 3) then
		return ctx.reply("Too far.")
	end
	local ok, reason = ctx.player:giveItem(args.player, "water")
	ctx.reply(ok and "Given." or `Not given: {reason}`)
end)
```

### canCarry

```luau
player:canCarry(name: string, count: number?): (true?, string?)
```

Waits. Whether `addItem` would accept it now, to tell them early. `addItem` looks again.

**Parameters**

- `name`: `string`. The item
- `count`: `number?`. 1 unless you say otherwise

**Returns**

- `true`, or `nil` and a reason

**Reasons:** `too_heavy`, `no_room`, `unknown_item`, `invalid_amount`

**Example**

```lua
XEL.registerCommand("roomforfish", { playersOnly = true }, function(ctx)
	local ok, reason = ctx.player:canCarry("fish", 5)
	ctx.reply(ok and "Yes." or "No: " .. reason)
end)
```

### getInventory

```luau
player:getInventory(): (Inventory?, string?)
```

Waits. Everything in their pockets, slot by slot. With what is in their bag: [`getItems`](#getitems).

**Returns**

- `{id, label, slots, weight, maxWeight, items}`. `items` is a list of `{slot, name, label, count, weight,
  description, usable, metadata}`. Weights are in grams; an entry's `weight` is for the whole stack
- Or `nil` and a reason

**Example**

```lua
XEL.registerCommand("pockets", { playersOnly = true }, function(ctx)
	local pockets = ctx.player:getInventory()
	for _, item in pockets and pockets.items or {} do
		ctx.reply(item.count .. " " .. item.label)
	end
end)
```

### getItems

```luau
player:getItems(): ({ Item }?, string?)
```

Waits. Every stack that [`itemCount`](#itemcount) counts: those of the pockets, then those of the bag they carry, but for the
weapons, things to wear and bags in it. In the form of [`getInventory`](#getinventory)'s `items`; one in the bag has `inBag = true`.

To take a certain stack, give [`exchange`](#exchange) its `slot`, its `inBag` and its `metadata`.

**Returns**

- the list, or `nil` and a reason

### buy

```luau
player:buy(cart: { CartLine }, account: string, reason: string?): (number?, string?)
```

Waits. Goods for money in one step: they pay only if everything fits, in the pockets or the bag, and receive only if they paid.

The prices are yours. Never use one that a player's game sent.

**Parameters**

- `cart`: `list`. 1 to 50 lines `{name, count, price, metadata?}`. `price` is for one, and can be 0
- `account`: `string`. `"cash"`, `"bank"` or `"dirty"`
- `reason`: `string?`. What for

**Returns**

- The total paid, or `nil` and a reason

**Reasons:** `not_enough_money`, `too_heavy`, `no_room`, `unknown_item`, `invalid_amount`, `unknown_account`, `invalid_metadata`

**Example**

```lua
XEL.registerCommand("lunch", { playersOnly = true }, function(ctx)
	local paid, reason = ctx.player:buy({
		{ name = "sandwich", count = 1, price = 14 },
		{ name = "water", count = 1, price = 4 },
	}, "cash", "Lunch")
	ctx.reply(paid and "Enjoy. " .. XEL.money(paid) or "No: " .. reason)
end)
```

### stow

```luau
player:stow(name: string, count: number?): (number?, string?)
```

Waits. As many of an item as fit, into the [bag](../inventory.md#bags) they carry first, then the pockets. What doesn't fit isn't given:
compare what comes back with what you asked for.

**Returns**

- how many went in, from 0 to `count` (1 when left out), or `nil` and a reason

**Reasons:** `offline`, `not_found`, `unknown_item`, `invalid_amount`

### getBag

```luau
player:getBag(): (table?, string?)
```

Waits. What is in the bag they carry, in the form of [`getInventory`](#getinventory).

**Returns**

- the bag's content, or `nil` and a reason: `not_found` without a bag, `offline`

### exchange

```luau
player:exchange(deal: Deal, reason: string?): (true?, string?)
```

Waits. Several changes to one character in one step: things out and in, money, data kept with them, a company's part.
All of it is checked first; then everything happens, or nothing does. For work that turns one thing into another, a sale,
a pay that comes with points of experience.

The prices are yours. Never use one that a player's game sent.

**Parameters**

- `deal`: `table`. Every part may be left out:

| In `deal` | Type | What it does |
|---|---|---|
| `take` | list | Up to 50 `{name, count, slot?, metadata?, inBag?}` that leave the pockets, and what they lack the [bag](../inventory.md#bags). Their room counts for what comes. A `slot` is one of the pockets, or of the bag with `inBag = true`. With a `slot` and the `metadata` you saw there, another stack put in that slot since is refused (`not_enough_items`); an item without any has `{}` |
| `give` | list | Up to 50 `{name, count, metadata?, inBag?}` that come in: into the pockets, and what doesn't fit into the bag. With `inBag = true` the bag comes first |
| `money` | number | Whole. Above 0 it is paid to them, below 0 it is taken |
| `account` | string | `"cash"` (the default), `"bank"` or `"dirty"` |
| `society` | table | `{name, amount}`: paid to that shared account, on top. Nothing is taken from them for it |
| `meta` | table | `{key = value}`: kept with the character, as [`setMeta`](#setmeta) does |
| `bag` | boolean | `true`: things leave the bag first and go into it first, then the pockets |

- `reason`: `string?`. What for, in the journals

**Returns**

- `true`, or `nil` and a reason

**Reasons:** `not_enough_items`, `not_enough_money`, `account_full`, `too_heavy`, `no_room`, `unknown_item`, `invalid_amount`, `unknown_account`, `unknown_society`, `invalid_metadata`

**Example**

```lua
XEL.registerPlaceType("smelter", { label = "Smelter", prompt = "Melt three ores" }, function(player)
	local ok, reason = player:exchange({
		take = { { name = "iron_ore", count = 3 } },
		give = { { name = "ironbar", count = 1 } },
		money = -5,
	}, "Smelter")
	player:notify(ok and "One bar." or "No: " .. reason)
end)
```

### openStash

```luau
player:openStash(id: string, options: StashOptions?): (true?, string?)
```

Waits. Opens their pockets with a [stash](../inventory.md#stashes) beside them. It returns as soon as the
window is open, not when it closes.

Who may open it is your business: anyone you call this for can.

**Parameters**

- `id`: `string`. The stash, 1 to 80 characters. `"player:<citizen id>"` is someone's pockets
- `options`: `table?`. `label` (the name shown; the id without it), `slots` (1 to 200), `maxWeight` (grams).
  Without the last two, those of the `inventory` settings. They don't apply to someone's pockets. `object`: the number of
  the shared vehicle or object the stash is in. It goes where that goes and closes when it is gone; without it, the stash
  stays where the player opened it. `only = "weapons"`: it takes weapons, their rounds and [`arms`](../configuration/items.md), and nothing else

**Returns**

- `true`, or `nil` and a reason

**Reasons:** `offline`, `not_found`, `same_person`, `too_far`

`offline` also for the pockets of someone who isn't there, `too_far` for those of someone, or an `object`, more
than 8 metres away.

**Example**

```lua
XEL.registerPlaceType("wardrobe", { label = "Wardrobe", prompt = "Open your wardrobe" }, function(player)
	player:openStash("wardrobe:" .. player.citizenid, { label = "Wardrobe", slots = 20 })
end)
```

## Vehicles

The papers of a vehicle, and everything else one can do with it, are in [Vehicles](../vehicles.md).

### getVehicles

```luau
player:getVehicles(): ({ Vehicle }?, string?)
```

Waits. The vehicles they own, 200 at most.

**Returns**

- A list of [papers](../vehicles.md#papers), or `nil` and a reason

**Example**

```lua
XEL.registerCommand("mycars", { playersOnly = true }, function(ctx)
	for _, vehicle in ctx.player:getVehicles() or {} do
		ctx.reply(vehicle.label .. " " .. vehicle.plate .. ": " .. vehicle.state)
	end
end)
```

### giveVehicle

```luau
player:giveVehicle(model: string, options: VehicleOptions?): (Vehicle?, string?)
```

Waits. A new vehicle in their name, parked in a garage.

XEL doesn't know whether the model exists in the game. A wrong hash is accepted here, and no car appears
later.

**Parameters**

- `model`: `string`. A name of the [list](../configuration/vehicles.md), such as `"tulip"`, or the model's hash in hex
- `options`: `table?`. `label` (`"Vehicle"` without it), `garage` (`"central"`), `plate` (2 to 8 letters,
  digits or spaces; one at random without it)

**Returns**

- Its [papers](../vehicles.md#papers), or `nil` and a reason

**Reasons:** `unknown_model`, `invalid_plate`, `plate_taken`

**Example**

```lua
XEL.registerCommand("prize", {
	permission = "command.givevehicle",
	args = { { name = "player", type = "player" } },
}, function(ctx, args)
	local car, reason = args.player:giveVehicle("3d45e1e69ec09232", { label = "First prize" })
	ctx.reply(car and "Plate " .. car.plate or "No: " .. reason)
end)
```

### buyVehicle

```luau
player:buyVehicle(model: string, price: number, account: string, options: VehicleOptions?): (Vehicle?, string?)
```

Waits. As `giveVehicle`, and the money leaves in the same step: they get the papers only if they paid.

**Parameters**

- `model`: `string`. A name of the [list](../configuration/vehicles.md), such as `"tulip"`, or the model's hash in hex
- `price`: `number`. A whole number from 0
- `account`: `string`. `"cash"`, `"bank"` or `"dirty"`
- `options`: `table?`. As above

**Returns**

- Its [papers](../vehicles.md#papers), or `nil` and a reason

**Reasons:** `not_enough_money`, `invalid_amount`, `unknown_account`, `unknown_model`, `invalid_plate`, `plate_taken`

**Example**

```lua
XEL.registerPlaceType("usedcar", { label = "Used car", prompt = "Buy this one" }, function(player)
	local car, reason = player:buyVehicle("3d45e1e69ec09232", 4500, "bank", { label = "Old coupe" })
	player:notify(car and "It waits at the garage." or "No: " .. reason)
end)
```

## Body

The server can't read or set a player's health: it asks their game. `true` means that the request was sent.

### position

```luau
player:position(): Point?
```

Where they are.

**Returns**

- `{x, y, z}`, or `nil` when it isn't known

**Example**

```lua
XEL.registerCommand("where", { playersOnly = true }, function(ctx)
	local at = ctx.player:position()
	ctx.reply(at and string.format("%.0f, %.0f", at.x, at.y) or "Nobody knows.")
end)
```

### isNear

```luau
player:isNear(target: Player | Point, radius: number): boolean
```

Whether they are close to something. Ask again after each wait.

**Parameters**

- `target`: `Player or point`. A player object, or `{x, y, z}`. A place works
- `radius`: `number`. Metres

**Returns**

- `true` or `false`. `false` when a position isn't known

**Example**

```lua
XEL.registerPlaceType("fountain", { label = "Fountain", prompt = "Make a wish" }, function(player, place)
	local wish = player:input({ title = "Your wish", fields = { { name = "text", label = "Wish" } } })
	if wish and player:isNear(place, 5) then
		player:removeMoney("cash", 1, "Fountain")
	end
end)
```

### isStillHere

```luau
player:isStillHere(): boolean
```

Whether they are still connected, and still play this character. A player object you kept over a wait may be of someone who
left, or who chose another character since.

**Returns**

- `true` or `false`. Always `false` for a character who is away

**Example**

```lua
XEL.registerCommand("lateword", { playersOnly = true }, function(ctx)
	XEL.wait(60000)
	if ctx.player:isStillHere() then
		ctx.player:notify("A minute has passed.")
	end
end)
```

### isStillAt

```luau
player:isStillAt(place: Place | Point | Player, reach: number?): boolean
```

The same, and whether they are still there: at a place, at a point, or beside another player. Ask it after each wait at a
place. What else matters (are they down, in handcuffs, on duty?) is yours to ask.

**Parameters**

- `place`: `Place, point or player`. What they were at
- `reach`: `number?`. How many metres away they may be. A place that an admin made bigger (`radius`, with `/place set`) lets them be
  further: 3 metres past its circle. Without it: as far as a menu of that place stays open, which is 3 metres past its circle,
  or 5 metres for a point

**Returns**

- `true` or `false`

**Example**

```lua
XEL.registerPlaceType("well", { label = "Well", prompt = "Drink" }, function(player, place)
	if player:confirm("Well", "Is it clean? Drink anyway?") and player:isStillAt(place) then
		player:addMeta("thirst", 30)
	end
end)
```

### revive

```luau
player:revive(position: Point?): (true?, string?)
```

Waits. Brings back someone who is down, where they lie or somewhere else. If they are not down, it heals
them.

**Parameters**

- `position`: `point?`. `{x, y, z}`

**Returns**

- `true`, or `nil` and a reason

**Reasons:** `offline`, `invalid_place`

**Example**

```lua
XEL.registerCommand("miracle", { permission = "command.revive" }, function()
	for _, player in XEL.getPlayers() do
		if player.metadata.isDead then
			player:revive()
		end
	end
end)
```

### heal

```luau
player:heal(): (true?, string?)
```

Waits. Full health.

**Returns**

- `true`, or `nil` and a reason

**Reasons:** `offline`, `is_down`

**Example**

```lua
XEL.registerPlaceType("spring", { label = "Warm spring", prompt = "Take a bath" }, function(player)
	if player:progress({ label = "Bathing", ms = 10000 }) then
		player:heal()
	end
end)
```

### teleport

```luau
player:teleport(position: Point): (true?, string?)
```

Waits. Moves them.

**Parameters**

- `position`: `point`. `{x, y, z}`

**Returns**

- `true`, or `nil` and a reason

**Reasons:** `offline`, `invalid_place`

**Example**

```lua
XEL.registerPlaceType("ferry", { label = "Ferry", prompt = "Cross the bay" }, function(player)
	local ports = XEL.getPlaces("ferry") or {}
	if #ports > 1 then
		player:teleport(ports[math.random(#ports)])
	end
end)
```

### kick

```luau
player:kick(reason: string?): boolean
```

Disconnects them.

**Parameters**

- `reason`: `string?`. What they read

**Returns**

- `true` if it worked

**Example**

```lua
XEL.registerCommand("bye", { playersOnly = true }, function(ctx)
	ctx.player:kick("See you soon.")
end)
```

## Their game

### ask

```luau
player:ask(name: string, seconds: number?, data: any?): ...any
```

Waits. Asks their game something, as [`XEL.ask`](functions.md#ask) does: the same answers, the same reasons, and the same
warning. A player's game can answer anything.

**Parameters**

- `name`: `string`. The question's name, in your resource
- `seconds`: `number?`. How long to wait (15)
- `data`: `any?`. One value to send with it

**Returns**

- What the function in their game returned, or `nil` and a reason

**Example**

```lua
XEL.registerUsableItem("compass", function(player)
	local heading = XEL.int(player:ask("heading", 5), 0, 359)
	player:notify(heading and `{heading} degrees` or "The needle turns and turns.")
end)
```

## Screen

### notify

```luau
player:notify(text: string, type: string?, ms: number?)
```

A message. See [Interface](../interface.md#notify).

### menu

```luau
player:menu(def: MenuDef): (any, MenuItem?, boolean?)
```

A list to choose from. See [Interface](../interface.md#menu).

### input

```luau
player:input(def: FormDef): { [string]: any }?
```

A form. See [Interface](../interface.md#input).

### confirm

```luau
player:confirm(title: string, text: string?): boolean
```

A question with yes and no. See [Interface](../interface.md#confirm).

### progress

```luau
player:progress(def: ProgressDef): boolean
```

A bar that fills. See [Interface](../interface.md#progress).
