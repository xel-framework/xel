# XEL, for AI coding agents

XEL is a roleplay framework for multiplayer servers scripted in sandboxed **Luau**. What runs those servers is called
"the platform" here: it is a separate project. This page is what an agent needs to write a correct script for it, or to change XEL itself.
People: give this file to your assistant, or point it here.

All of the documentation in one file: <https://xel-framework.github.io/xel/llms-full.txt>.

**First, find out which job you have:**

- *A script for a server* (a job, a shop, a drug trade): read [Writing a resource](#writing-a-resource). Never edit
  `xel_core` or the other `xel_` resources for it.
- *A change to XEL*: read [Changing XEL](#changing-xel) too.

## Writing a resource

### What is different here

Habits from other roleplay frameworks don't carry over. How it works in XEL:

| You want | Here |
|---|---|
| The framework's object | Each resource carries its own copy of `xel.luau`, which gives the global `XEL` |
| The description of a resource | `resource.toml` |
| To know whether money or an item was given | Every change returns `true`, or `nil` and a short reason. Check it |
| To keep data | Never touch XEL's database. Use the functions. Your own data goes in your own database, `db` |
| An event from a player's game | A callback or a place. Whatever comes from a player's game can be a lie |
| Vehicles and coordinates | Vehicles have names in `xel_core/config/vehicles.luau`. Coordinates come from `/coords` in game |
| A marker and a key to press | `XEL.registerPlaceType`: the core shows the prompt, reads the key and checks the distance |
| A menu | `player:menu`, `player:input`, `player:confirm`, `player:progress`, all from the server |
| A loop | Rarely needed. `set_interval(ms, fn)`, `set_timeout(ms, fn)` |

If a function isn't on this page or in the documentation, it doesn't exist. Don't invent one: say what is missing.

### The folder

```text
resources/my_coffee/
  resource.toml
  xel.luau        a copy of resources/xel_core/sdk/xel.luau, never edited
  config.luau     settings and every text players read
  server.luau
  client.luau     only if you really need one
```

```toml
description = "Coffee machines"
version = "1.0.0"
server_scripts = ["xel.luau", "config.luau", "server.luau"]
```

Other keys that exist: `client_scripts`, `files`, `ui_page`, `autostart`. Any other key is an error. The files of one
side share their globals; there is no `require`. `resources/xel_template` is a complete example to copy.

### Waiting, the one thing to get right

A function that asks the core **waits** for the answer. It works by itself inside everything XEL calls for you: places,
commands, usable items, callbacks, `XEL.on`. Anywhere else (the platform's `on`, `set_interval`, the top of a file),
wrap it in `XEL.thread(function() ... end)`.

**After a wait, the world has changed.** A menu can stay open for minutes: the player may have walked away, spent the
money, changed job or left. Check again whatever matters, after each wait. `player.source` is `nil` once they left.

### A complete script

```lua
-- server.luau. An admin puts a machine down with: /place add coffee station
XEL.registerItem("espresso", { label = "Espresso", weight = 200, description = "Short." })

XEL.registerUsableItem("espresso", function(player, item)
	if player:removeItem("espresso", 1, item.slot) then
		player:addMeta("thirst", 15, 0, 100)
		player:notify("That helps.", "success")
	end
end)

XEL.registerPlaceType("coffee", { label = "Coffee machine", prompt = "Buy a coffee", radius = 2 }, function(player, place)
	local form = player:input({
		title = place.label,
		fields = { { name = "count", label = "How many", type = "number", min = 1, max = 5, default = 1, required = true } },
	})
	-- They may have closed it, or walked away meanwhile.
	if not form or not player:isNear(place, 5) then
		return
	end
	-- One step: they pay only if it fits, and get it only if they paid. Never check the money first, then take it.
	local total, reason = player:buy({ { name = "espresso", count = form.count, price = 3 } }, "cash", "Coffee machine")
	if not total then
		return player:notify("No coffee: " .. reason, "error")
	end
	player:notify(`{form.count} for {XEL.money(total)}.`, "success")
end)

XEL.registerCommand("coffeebreak", {
	help = "Give everyone on duty an espresso",
	permission = "command.coffeebreak", -- leave it out for everyone; staff groups are in xel_core/config/permissions.luau
	args = { { name = "job", type = "string" } },
}, function(ctx, args)
	local given = 0
	for _, player in XEL.getPlayersByJob(args.job, true) do
		if player:addItem("espresso", 1) then
			given += 1
		end
	end
	ctx.reply(`{given} served.`)
end)
```

### Rules

1. **The server decides.** Check distance, job, grade and amounts there. Never take a price, an item name or a player
   number from a player's game without checking it.
2. **Use the calls that do it in one step**: `player:buy`, `player:exchange`, `player:buyVehicle`, `player:giveItem`,
   `player:transferMoney`, `player:moveMoney`, `XEL.society.deposit`, `XEL.society.withdraw`. Doing it in two makes money
   or items appear or vanish.
3. **Look at the result** of every change: `local ok, reason = ...`. After `"timeout"` you don't know whether it
   happened: look before you give anything back.
4. **Limit what can be repeated**: `if not XEL.cooldown(player.source, "my_thing", 5) then return end`.
5. Amounts are whole numbers. Accounts are `"cash"`, `"bank"`, `"dirty"`.
6. `player.money`, `player.job`, `player.metadata`, `player.items` are copies to **read**. Writing to them changes nothing.
7. Names of metadata keys, items and events of your own start with your resource's name when they could clash.
8. Every text a player reads goes in `config.luau`, so that owners can translate it. A label may be a function:
   `label = function() return say("title") end`.
9. Don't send or listen to events that start with `xel:`. They are the core's own and will change.

### Server API

Functions that return `(value?, string?)` wait, and give `nil` and a reason when the answer is no.

```text
Players
  XEL.getPlayer(source)                        XEL.getPlayers()
  XEL.getPlayerByCitizenId(id)                 XEL.getCharacter(id)            -- even someone who is away
  XEL.getPlayersByJob(job, onDuty?)            XEL.nearbyPlayers(source, radius)
  XEL.findPlayer(text)                         player:position()   player:isNear(playerOrPoint, radius)
  XEL.nearestPlayer(source, reach, fits?)      player:isStillHere()   player:isStillAt(place, reach?)   -- ask after each wait
  player.source .name .citizenid .fullname .firstname .lastname .group .metadata .items
  player.job  {name, label, type, onDuty, grade = {level, name, label, salary, isBoss}}
  player.gang {name, label, grade = {level, name, label, isBoss}}
Money
  player:getMoney(account)                     player:addMoney(account, amount, reason?)
  player:removeMoney(account, amount, reason?) player:transferMoney(to, account, amount, reason?)
  player:moveMoney(from, to, amount, reason?)  player:getTransactions(account?, limit?)
Items
  player:hasItem(name, count?)                 player:itemCount(name)
  player:addItem(name, count?, metadata?)      player:removeItem(name, count?, slot?)
  player:giveItem(to, name, count?)            player:canCarry(name, count?)
  player:buy({{name, count, price, metadata?}}, account, reason?)
  player:exchange({take?, give?, money?, account?, society?, meta?}, reason?)   -- all of it, or nothing
  player:openStash(id, {label?, slots?, maxWeight?})   player:getInventory()
Work
  player:setJob(name, grade?)                  player:hasJob(name, minGrade?)
  player:setDuty(onDuty)                       player:setGang(name, grade?)   player:hasGang(name, minGrade?)
  player:can(permission)                       player:isAtLeast(group)
  XEL.society.balance(name)  .add(name, amount, reason?)  .remove(...)  .members(job)  .history(name, limit?)
  XEL.society.deposit(name, player, account, amount, reason?)   .withdraw(...)
Data
  player:getMeta(key)   player:setMeta(key, value)   player:addMeta(key, delta, min?, max?)
Vehicles
  player:getVehicles()   player:giveVehicle(model, {label?, garage?, plate?})
  player:buyVehicle(model, price, account, options?)    -- model: a name of config/vehicles.luau, or a hash
  XEL.vehicles.takeOut(player, id, {at?, heading?})     XEL.vehicles.store(player, garage, id?)
  XEL.vehicles.get(id)  .byPlate(plate)  .impound(id, fee?, reason?)  .release(id, garage?)  .transfer(id, to)
Screen
  player:notify(text, type?, ms?)              -- type: info, success, warning, error
  player:confirm(title, text?)                 -> boolean
  player:progress({label, ms, cancel?})        -> boolean, false when they stopped it
  player:menu({title, subtitle?, items = {{label, description?, right?, icon?, blip?, disabled?, value?}}, hold?, back?}) -> value, item
      They walk and drive meanwhile; hold = true keeps them there with the mouse. Put a menu that leads to others in a
      `while` loop that returns on nil: one step back then shows it again, and closing it all ends every loop by itself.
  player:input({title, text?, fields = {{name, label, type, required?, min?, max?, default?, options?}}}) -> table or nil
      type: text, number, check, select (options = {{value, label}})
Body
  player:revive(position?)   player:heal()   player:teleport({x, y, z})
Registering
  XEL.registerItem(name, {label, weight, description?, stack?, image?})      XEL.registerUsableItem(name, fn(player, item))
  XEL.registerPlaceType(type, {label, prompt, radius?, icon?, blip?, hidden?, mapOnly?, fields?}, fn(player, place))
  XEL.zones.named(name, {onEnter = fn(player, zone), onLeave = fn(player, zone, why)})   -- an area staff drew with /zone
  XEL.zones.poly({points, bottom?, top?, onEnter?, onLeave?})   XEL.zones.box({from, to, ...})   XEL.zones.sphere({x, y, z, radius, ...})
      zone:contains(player or point)   zone:players()   zone:remove()   -- a zone is an area, a place is one point with a key
  XEL.placePose(id, act?)   -- the person of a place: "hands_up", "cower", "stand"
  XEL.registerCommand(name, {help, permission?, group?, playersOnly?, args?}, fn(ctx, args))
      args: {name, type, optional?, min?, max?}   type: player, int, number, string, text
  XEL.registerJob(name, {label, type?, society?, grades = {{label, salary?, isBoss?}}})   XEL.registerGang(...)
  XEL.registerCallback(name, fn(player, ...))  -- answers XEL.callback of the client half
  XEL.ask(source, name, seconds?, data?)   player:ask(name, seconds?, data?)   -- the other way: asks a player's game. Waits.
      Its client half answers with XEL.registerCallback(name, fn(data)). Check every value: a game can answer anything
  XEL.registerAction(name, {label, jobs?, types?, grade?, target?, reach?, icon?, order?, zone?, model?, npc?, car?}, fn(player, target?))
      an action of a job, on the game's targeting and in the job menu (F6); everyone = true: anyone's, in the actions
      menu (F5). target: "player" (the one looked at, or
      the nearest within reach), "self", "zone", "car", "npc", "model". Check everything again in fn
  XEL.removeAction(name)   XEL.registerJobAction(name, def, fn)   -- the older form: target = true for "player"
Tools
  XEL.cooldown(source, key, seconds)   XEL.once(key, fn)   -- once: false when the same key is already under way
  XEL.money(n)   XEL.int(value, min?, max?)   XEL.cleanText(text, min, max)   -- nil when it doesn't fit
  XEL.distance(a, b)   XEL.nearest(list, at, reach?, fits?) -> item, distance   XEL.direction(from, to)   -- 1 north ... 8 north-west
  XEL.thread(fn)   XEL.wait(ms)   XEL.language()
  XEL.texts(Config.text, Config.locale?)   -> {say(key, values?), why(reason), get(key, id?)}, in the server's language
```

Events, all with `XEL.on(name, fn)`: `ready`, `playerLoaded(player)`, `playerUnloaded(player, reason)`,
`playerUpdated(player, key, value)`, `moneyChanged`, `jobChanged(player, new, old)`, `gangChanged`, `itemUsed`,
`placeUsed(player, place)`, `placeAimed(player, place)`, `playerDown(player, death)`, `playerRevived(player)`,
`vehicleEntered(player, vehicle, isDriver)`, `vehicleLeft`, `vehicleStored`, `weaponBlocked`.
[What each one gives](docs/xel_core/server/events.md). [Every reason](docs/xel_core/reasons.md).

### Client API

Small on purpose: `XEL.player` (the same fields, read only), `XEL.callback(name, ...)` (waits), `XEL.notify(text, ms?)`,
`XEL.isLoaded()`, `XEL.on`, `XEL.registerCallback(name, fn(data))` (answers `player:ask`), `XEL.prompt(text or false)` (XEL's
prompt and key at a spot that isn't a place; say it again while it should stay). For anything else, the platform's own functions.

### What can't be done yet

Read [limits](docs/limits.md) before you promise something. The usual ones: exports between resources answer at once and
can't wait, no plate text on cars, no locked doors, clothes only on the two main characters, rounds can be added to a
weapon but not taken out of it.

### Check your work

```text
luau-compile --null server.luau      from github.com/luau-lang/luau/releases
```

Then, in the window of the server (not in the game): `refresh`, `ensure my_coffee`, and after a change
`restart my_coffee`. Errors show there. Tell the person what you could not try yourself.

## Changing XEL

| Where | What |
|---|---|
| `resources/xel_core/server`, `client`, `sdk` | The core. `sdk/xel.luau` is the public API |
| `resources/xel_core/ui` | The page. `index.html?demo=inventory` opens it in a browser |
| `resources/xel_*` | The other resources. They use only the SDK, like anyone's |
| `docs/dev/architecture.md`, `docs/dev/contracts.md` | How it is built, and how the pieces talk. Read both first |
| `tests/` | Real server, scripted players. `docs/dev/testing.md` says how to run them |

- What is released stays: names, arguments and reasons of the SDK, and the steps of `server/schema.luau` (add one at
  the end, never change one).
- Nothing waits between a check and the change it allows. Changes that belong together go in `Core.db.atomic`.
- The platform is GPL-3.0 and XEL is LGPL-3.0: read its code to understand it, never copy from it.
- Don't write the game's name, its publisher's or its places' anywhere in this repository. Say "the platform" for what runs the
  servers: no name and no link to it.
- A bug comes with a test that fails before the fix.

Before a pull request, all of these pass:

```text
node tools/sdk.mjs                copies sdk/xel.luau to the other resources
node tools/defaults.mjs           after a change to config/config.luau
node tools/names.mjs              after a change to config/vehicles.luau
node tools/emotes.mjs             after a change to xel_emotes/emotes.luau
node tools/blips.mjs              after a change to docs/.vitepress/theme/blips.json
node tools/files.mjs              after a change to a file of xel_core/ui: their sizes, for the page's check
node tools/parts.mjs names.txt    only for new names of vehicle parts: writes xel_mechanic/parts.luau
node tools/check-docs.mjs         every function, setting, command and reason is documented
node tests/client.test.mjs        needs LUAU, the luau program
node tests/page.test.mjs          needs CHROME, Chrome or Edge
node tests/emotes.test.mjs
node tests/core.test.mjs          needs SERVER_PROGRAM and SERVER_RESOURCES, as do the two below
node tests/evening.test.mjs
node tests/attacks.test.mjs
```

Style: tabs, short plain names, comments that say why. Plain English in documentation: short sentences, the result first.
