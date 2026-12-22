# Writing a script

This guide takes you from an empty folder to a small fishing job that works. It explains the few ideas you need
on the way. The exact list of functions is in the reference:
[server functions](../xel_core/server/functions.md), [player object](../xel_core/server/player.md),
[interface](../xel_core/interface.md), [places](../xel_core/places.md).

You need a server on your own PC with XEL on it: see [Installation](installation.md). Scripts are written in
[Luau](https://luau.org/syntax), which is Lua with a few additions.

## A resource

A resource is a folder in `resources/` with a file `resource.toml` and one script or more.

```text
resources/
  my_fishing/
    resource.toml
    xel.luau        the SDK: copied, never edited
    server.luau     your code
```

```toml
description = "Fishing"
version = "1.0.0"
server_scripts = ["xel.luau", "server.luau"]
```

`xel.luau` comes first in the list: it makes the global `XEL` that your own files use. Scripts run in the order
of the list and share their globals; `local` names stay in their file.

In the server's console: `refresh` finds the new folder, `start my_fishing` runs it, `restart my_fishing` runs
it again after a change. Errors are in that console. For a script in the player's game they are in the `F9`
console of the game.

[`xel_template`](../addons/xel_template.md) is a complete small resource to copy.

### The SDK

Calls that change something may wait for the core. So each resource carries a copy of the SDK,
`resources/xel_core/sdk/xel.luau`, and the copy talks to the core: straight through the platform's calls between
resources on build 196 or later, by events on an older one, and by events too for an answer the core can't give
at once. After an update of XEL, this brings every
copy in a folder up to date:

```text
node tools/sdk.mjs C:\my-server\resources
```

### Without the SDK

On platform build 193 or later, any server script can ask the core directly. The answer is there at once, as a copy:

```lua
local p = call("xel_core", "getPlayer", source)
if p and p.job.name == "police" then
	print(p.fullname, p.money.cash)
end
```

A resource with an `fxmanifest.lua` writes `exports.xel_core:getPlayer(source)`.

| Function | Answer |
|---|---|
| `getPlayer(source)` | The character they play, as in [player data](../xel_core/shared/data.md), or nil |
| `getPlayerByCitizenId(citizenid)` | The same, if that character is being played |
| `getSources(job?, onDuty?)` | The numbers of everyone playing a character, or only those with that job |
| `getItemCount(source, item)` | How many of an item they carry |
| `held(source)` | Why they may not leave where they are at will: `"down"`, `"cuffed"` or `"fight"`. `nil`: they may |
| `hasPermission(source, permission)` | Whether their staff group allows it, such as `"command.setjob"` |
| `getPlaces(type?)` | The places, or those of one type |
| `holdLooks(object, on)` | For a script that tries colours and parts on an owned vehicle. While it is held, XEL doesn't keep what the vehicle looks like: put away in the middle of it, it comes back as it was. `false` lets go, and keeps what it looks like then. Answers false for a vehicle without papers. `object` is the platform's number of the vehicle |
| `vehicleModels()` | Every vehicle of [`config/vehicles.luau`](../xel_core/configuration/vehicles.md): name -> `{model, label}`, for a menu of staff |
| `gesture(source, name)` | Plays a gesture of [`config/anims.luau`](../xel_core/configuration/anims.md) on someone, such as `"eat"`. False for a name it doesn't have |
| `vehicleHud(source, values)` | Puts fuel, a seatbelt and the like on someone's [speedometer](../xel_core/speedometer.md#from-your-own-script) |
| `interaction()` | `"native"` or `"menus"`: [`interaction`](../xel_core/configuration/main.md#interaction) of the config. A resource that puts the game's own prompt on its objects leaves it off with `"menus"`, and offers the same through menus |
| `placeOffers(owner, icons, decors)` | Brings map icons and decors to `/place`: see [below](#icons-and-decors-for-place) |
| `weapons()` | XEL's weapon names, with the platform's number of each |
| `fillWheel(source)` | Fills their weapon wheel again from their pockets, after their game lost weapons XEL didn't take |
| `isReady()`, `version()` | Whether the core has started, and which version it is |

The others only read, but for `gesture` and `placeOffers`. To give money, take an item or change anything, use the SDK: those calls may wait for the core, and a direct call can't wait.

These are the core's only names for other resources. The SDK uses two more, `rpc` and `rpc.resend`, which belong to
it: their arguments and answers may change with any version. `xel_core` has a
`resource.toml`, so it declares no `exports(...)`: the platform turns `exports.xel_core:name(...)` in a resource with an `fxmanifest.lua`
into the same call as `call("xel_core", "name", ...)`, which reaches every name above.

### Icons and decors for /place

What [`xel_decor`](../addons/xel_decor.md) does, a resource of yours can do: say every two seconds which map icons and decors it
brings, and hear which places want one of its decors. They leave `/place` ten seconds after it last said so.

```lua
set_interval(2000, function()
	local places = call("xel_core", "placeOffers", "my_art", { { name = "anchor", label = "Harbour" } }, { { name = "tent", label = "Tent" } })
	for _, place in places or {} do
		print(place.id, place.decor, place.x, place.y, place.z, place.heading) -- put your objects there
	end
end)
```

`"my_art"` is the name of your resource. `nil` means that the core isn't running: leave what stands there. A name is 1 to 32
small letters, digits, `_` and `-`; an icon's doesn't start with `blip_` or `0x`. 64 of each are taken.

The game lets only the resource that has a picture draw it. So its client script asks each second for the marks to draw, and
draws them itself:

```lua
-- client.luau
local anchor = map.icon("anchor", "icons/anchor.png")
set_interval(1000, function()
	local marks = {}
	for _, m in call("xel_core", "iconMarks", "my_art", anchor and { "anchor" } or {}) or {} do
		table.insert(marks, { x = m.x, y = m.y, z = m.z, kind = "place", label = m.label, icon = anchor, icon_colour = m.colour or "teal", listed = m.listed })
	end
	map.marks(marks)
end)
```

Name only the pictures you can draw now: a place with any other keeps the game's icon of its type.

### The two sides

`server_scripts` run on your server. `client_scripts` are sent to every player and run in their game, where
the player can change them. So the server decides, always. Menus, forms, places, messages and commands all work
from the server: most scripts have no client side at all.

## Waiting

A call that asks the core for something waits for the answer. The line simply takes a moment, and the next one
has the result:

```lua
XEL.registerCommand("coffee", { playersOnly = true }, function(ctx)
	local ok, reason = ctx.player:removeMoney("cash", 3, "Coffee")
	if ok then
		ctx.player:addItem("coffee")
	else
		ctx.reply("No coffee: " .. reason)
	end
end)
```

Meanwhile the rest of the server goes on. Two rules come with that.

On platform build 196 or later, most calls don't wait at all: the SDK asks the core straight through the
platform's calls between resources, and the answer is there on the same line. Only what the core can't answer at
once (a character who isn't connected, read from the database; a question to a player's game) still waits. On an
older platform build, every call waits for an event. Write each script as if every call waited: then it works either way.

### Only inside a thread

Waiting works inside anything XEL calls for you: events of `XEL.on`, commands, callbacks, places, usable
items. Anywhere else (the top of your file, a timer, an event of the platform) wrap it in `XEL.thread`:

```lua
set_interval(60000, function()
	XEL.thread(function()
		local balance = XEL.society.balance("ambulance")
		print("The ambulance has " .. XEL.money(balance or 0))
	end)
end)
```

Forget it, and the console says: *this waits for an answer: call it inside XEL.thread*.

### Things change while you wait

A menu can stay open for ten minutes. When it returns, the player may have walked away, spent their money, lost
their job or left the server. So after each wait, look again at what matters:

```lua
XEL.registerPlaceType("lemonade", { label = "Lemonade", prompt = "Buy a lemonade" }, function(player, place)
	if not player:confirm("Lemonade", "Two dollars. Want one?") then
		return
	end
	if not player:isNear(place, 5) then
		return player:notify("You walked away.", "warning")
	end
	player:buy({ { name = "water", count = 1, price = 2 } }, "cash", "Lemonade")
end)
```

If the player left, `player.source` is `nil`, `isNear` is `false` and every call about them is refused. Nothing
breaks; you only have to stop.

## Take, don't check

This looks right, and is a way to make money out of nothing:

```lua
XEL.registerCommand("badlunch", { playersOnly = true }, function(ctx)
	if ctx.player:getMoney("cash") >= 14 then -- wrong
		ctx.player:addItem("sandwich")
		ctx.player:removeMoney("cash", 14)
	end
end)
```

Between the look and the taking there is a wait. Someone who types the command ten times in a second is looked
at ten times before anything is taken, and gets ten sandwiches for the price of what they have.

Every call of XEL that takes something checks and takes in one go, and says no when it can't. So:

1. **Take first, give after.** If the taking is refused, stop.
2. **Use the calls that do both** when there is one: [`player:buy`](../xel_core/server/player.md#buy) for goods,
   [`player:buyVehicle`](../xel_core/server/player.md#buyvehicle),
   [`player:transferMoney`](../xel_core/server/player.md#transfermoney),
   [`XEL.society.deposit`](../xel_core/server/functions.md#societydeposit). They do everything or nothing, even
   if the server is killed at that moment.

`getMoney` and `hasItem` are for showing things: a greyed line in a menu, a hint.

## Asking the player

[`player:menu`](../xel_core/interface.md#menu), [`player:input`](../xel_core/interface.md#input),
[`player:confirm`](../xel_core/interface.md#confirm) and
[`player:progress`](../xel_core/interface.md#progress) put something on the player's screen and wait for the
answer. The answer was checked: a number is within your limits, a choice is one you offered.

```lua
XEL.registerUsableItem("idcard", function(player, item)
	local choice = player:menu({
		title = "ID card",
		items = {
			{ label = "Read it", value = "read" },
			{ label = "Show it", description = "To everyone close by", value = "show" },
		},
	})
	local words = (item.metadata and item.metadata.name) or "A blank card"
	if choice == "read" then
		player:notify(words)
	elseif choice == "show" then
		for _, other in XEL.nearbyPlayers(player.source, 5) do
			other:notify(player.fullname .. " shows you a card: " .. words)
		end
	end
end)
```

## Asking the server

When a script in the player's game needs to know something, it asks with
[`XEL.callback`](../xel_core/client/functions.md#callback), and the server answers with
[`XEL.registerCallback`](../xel_core/server/functions.md#registercallback):

```lua
-- server.luau
XEL.registerCallback("colleagues", function(player)
	return #XEL.getPlayersByJob(player.job.name, true)
end)
```

```lua
-- client.luau
register_command("colleagues", function()
	XEL.thread(function()
		local count = XEL.callback("colleagues")
		XEL.notify(count and count .. " on duty" or "No answer")
	end)
end)
```

## A whole example: fishing

A player with a rod goes to a fishing spot, waits for a bite and puts the fish in their pockets. Somewhere else,
someone buys it. The items `fishingrod` and `fish` come with XEL; `xel_shops` sells the rod.

### 1. A place

`server.luau`:

```lua
XEL.registerPlaceType("fishingspot", { label = "Fishing spot", prompt = "Fish", radius = 4 }, function(player)
	player:notify("Nothing bites yet.")
end)
```

Start the resource. In game, stand on a pier and type `/place add fishingspot pier`. The key works at once.

### 2. A rod and some patience

```lua
XEL.registerPlaceType("fishingspot", { label = "Fishing spot", prompt = "Fish", radius = 4 }, function(player)
	if not player:hasItem("fishingrod") then
		return player:notify("You need a fishing rod.", "error")
	end
	if player:progress({ label = "Fishing", ms = 8000 }) then
		player:notify("A bite!")
	end
end)
```

`progress` waits until the bar is full. It returns `false` when the player stopped it, and also when their game
claims to be done too early.

### 3. The catch

The player may have walked off during those 8 seconds, so the script looks again. Then it gives the fish, and
says so if it doesn't fit:

```lua
local function ready(player, place)
	return player:isNear(place, 8) and not player.metadata.isDead and not player.metadata.cuffed
end

local function catch(player, place)
	if not ready(player, place) then
		return
	end
	if math.random() < 0.4 then
		return player:notify("It got away.")
	end
	local ok, reason = player:addItem("fish", 1)
	if not ok then
		return player:notify(reason == "too_heavy" and "You can't carry more." or "No room for it.", "error")
	end
	player:notify("You caught a fish.", "success")
end
```

### 4. The buyer

Selling is the other way round: something leaves the pockets, money comes in. **Take the fish first.** If the
money can't be given, put the fish back.

### The finished file

```lua
-- my_fishing/server.luau: a rod, a spot, a bar, a catch, and someone who buys it.

local PRICE = 12 -- for one fish
local MS = 8000 -- for one try

-- Asked after every wait: still here, still at the place, still able to?
local function ready(player, place)
	return player:isNear(place, 8) and not player.metadata.isDead and not player.metadata.cuffed
end

local busy = {} -- player number -> true while their line is out

XEL.registerPlaceType("fishingspot", { label = "Fishing spot", prompt = "Fish", radius = 4 }, function(player, place)
	local source = player.source
	if busy[source] then
		return -- one line at a time
	end
	if not player:hasItem("fishingrod") then
		return player:notify("You need a fishing rod.", "error")
	end

	busy[source] = true
	local done = player:progress({ label = "Fishing", ms = MS })
	busy[source] = nil
	if not done or not ready(player, place) then
		return
	end

	if math.random() < 0.4 then
		return player:notify("It got away.")
	end
	local ok, reason = player:addItem("fish", 1)
	if not ok then
		return player:notify(reason == "too_heavy" and "You can't carry more." or "No room for it.", "error")
	end
	player:notify("You caught a fish.", "success")
end)

XEL.registerPlaceType("fishbuyer", { label = "Fish buyer", prompt = "Sell your fish" }, function(player, place)
	local carried = player:itemCount("fish")
	if carried == 0 then
		return player:notify("Come back with fish.", "warning")
	end
	local form = player:input({
		title = "Fish buyer",
		text = `{XEL.money(PRICE)} each. You carry {carried}.`,
		fields = {
			{ name = "count", label = "How many", type = "number", min = 1, max = carried, default = carried, required = true },
		},
	})
	if not form or not ready(player, place) then
		return
	end

	-- Take first: if they gave the fish away meanwhile, this says no and nothing is paid.
	if not player:removeItem("fish", form.count) then
		return player:notify("You don't have that many any more.", "error")
	end
	local paid, reason = player:addMoney("cash", form.count * PRICE, "Fish")
	if not paid then
		-- "timeout" isn't a no: the money may have arrived.
		if reason ~= "timeout" then
			player:addItem("fish", form.count)
		end
		return player:notify("The buyer has no money for you.", "error")
	end
	player:notify(`Sold for {XEL.money(form.count * PRICE)}.`, "success")
end)
```

In game: `/place add fishingspot pier`, `/place add fishbuyer market`, `/giveitem me fishingrod`.

From here: a job ([`XEL.registerJob`](../xel_core/server/functions.md#registerjob)) that is paid better, a
heavier fish with `metadata = {weight = 4200}`, a price in the settings of the place
([`fields`](../xel_core/places.md#registerplacetype)).

## Mistakes to avoid

| Mistake | What happens | Instead |
|---|---|---|
| Looking at the money, then giving | Goods for free | [Take, don't check](#take-dont-check) |
| Calling something that waits at the top of the file or in a timer | An error in the console | `XEL.thread` |
| Calling it at the top of the file, even in a thread | `not_ready` or `timeout`: the core may start after you | Do it in the [`ready`](../xel_core/server/events.md#ready) event |
| Not looking again after a menu | People act from the other side of town | `player:isNear(place, ...)` |
| Giving back on a `timeout` | Twice the money | `timeout` means "no answer", not "no" |
| Naming a variable `player` and then calling the platform's `player(id)` | An error: your variable hides it | Keep it at the top: `local record = player` |
| Keeping a player object in a table for ever | It stops changing when they leave | Keep the `citizenid`, and ask again with `XEL.getPlayerByCitizenId` |
| `db.all.await` in an XEL thread | An error | [`XEL.await`](../xel_core/shared/functions.md#await) |
| Leaving out an argument before a callback | An error about a function | Put `nil` in its place |

## Security checklist

Anyone can change what runs in their own game and send any event with any values. The server has to hold.

- Every price, reward and limit is in a server script.
- Every argument of a callback, and of any `net.on` of your own, is checked: its type, its limits, whether it
  is theirs. `XEL.int` helps. The first argument (the player) is the only one you can trust.
- Anything that gives something has a limit: a [`XEL.cooldown`](../xel_core/server/functions.md#cooldown), an
  item that is used up, a "busy" mark.
- What is taken is taken before something is given.
- After each wait, distance and state are looked at again.
- Staff commands have a `permission`.
- Nothing secret is in `client_scripts`, in `files`, or in a character's metadata: players receive all of it.
- Values go into SQL apart from it (`?`), never glued into the text.
- You tried it with two players at once, and by leaving in the middle of it.

## Sharing your script

Scripts built on XEL may have any licence, closed ones included. The copy of `xel.luau` inside them stays under
the LGPL: leave its first lines as they are. Say which version of XEL and which build of the platform you tested with.
