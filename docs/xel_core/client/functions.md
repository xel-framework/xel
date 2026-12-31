# Client functions

What `XEL` gives to a script that runs in a player's game.

**The player can change anything that runs here.** Use this side for what only the game can do: keys,
sounds, drawing, showing. Never let it decide about money, items or rights. It asks, the server answers.

Most scripts need no client script at all: menus, forms, places, commands and messages all work from the
server.

| | |
|---|---|
| The character | [`XEL.player`](#xelplayer), [`isLoaded`](#isloaded) |
| Starting | [`onStart`](#onstart) |
| The server | [`callback`](#callback), [`registerCallback`](#registercallback) |
| Messages | [`notify`](#notify), [`prompt`](#prompt) |
| On both sides | [`thread`, `wait`, `await`, `texts`, `money`, `comma`, `distance`, `nearest`, `direction`, `int`, `trim`, `cleanText`](../shared/functions.md) |
| The game's own menus | [`changeGameMenu`](#changegamemenu) |
| Events | [`on`](#on) |
| On both sides | [`thread`, `wait`, `await`, `money`, `comma`, `distance`, `int`, `trim`](../shared/functions.md), [`XEL.shared`](../shared/data.md) |

## XEL.player

The character this player is playing, or `nil` before it is loaded. The fields are those of the
[player object](../server/player.md#fields), but there are no functions: this is for showing things. It is
kept up to date.

```lua
register_command("wallet", function()
	if XEL.player then
		XEL.notify("Cash: " .. XEL.money(XEL.player.money.cash))
	end
end, { help = "What you carry" })
```

## A screen of your own

A page that covers the whole screen doesn't want XEL's HUD behind it. On platform build 193 or later, a client script asks for it:

```lua
set_interval(1000, function()
	if my_screen_is_open then
		call("xel_core", "clearScreen", "my_shop", true)
	end
end)
```

The HUD, the speedometer and the prompts of places go, and the keys of places and of the inventory do nothing. Give the name of your
resource, and say it again at least every three seconds: if your script stops, everything comes back by itself. `false` in place of
`true` brings it back at once. With two resources, it comes back when both have let go.

Menus, forms and messages still show. The game's own mini-map does too: the platform has no way to hide it.

## Escape

While anything is open, Escape closes it or goes one step back, and the game's pause menu stays away until the key is up again. `xel_core` sees to
it for every resource, in one place:

- **A page that has the keyboard** (`SetNuiFocus(true, ...)`) **or keys taken with `input.capture`**: nothing to do but close it on Escape.
- **What leaves the player their keys** (`SetNuiFocusKeepInput(true)`, something in their hands): read Escape yourself, and say while it is there that
  the key is yours, at least every three seconds:

```lua
set_interval(1000, function()
	if my_thing_is_open then
		call("xel_core", "keepEscape", "my_resource", true)
	end
end)
```

Call it at once as it opens too, and with `false` as it closes. Nothing is remembered: when a page closes or crashes, or its resource stops, Escape is the
game's again by itself. A key held down longer than ten seconds is let go of too. The Menu button of a controller closes nothing of XEL's, and does what it
did. While the player lies on the ground all their keys are held, Escape's too, as before.

## A sound that goes on

A phone that rings, or the tone of a call: XEL's page plays it over and over, with nothing on the screen. Only that player hears it. From a
client script:

```lua
set_interval(1000, function()
	if it_rings then
		call("xel_core", "sound", "my_phone", "ring", 0.6)
	end
end)
```

Give the name of your resource, `"ring"` or `"tone"`, and how loud, from 0 to 1. Say it again at least every three seconds: if your script
stops, so does the sound. `false` in place of the name stops it at once. It answers `true` when the page has it, `false` when another
resource's sound is playing or the page isn't there. The files are in `ui/sounds/` of `xel_core`: put yours in their place.

## An inventory of your own look

Your resource can draw the inventory in place of XEL's page. What is in it, the weights, who may reach what: all of that
stays with XEL's server, so nothing can appear or vanish by it. In a client script:

```lua
local function mine()
	-- true: the inventory is yours. false: another resource has it. nil: an older xel_core, leave it to XEL.
	return call("xel_core", "inventoryScreen", "my_inventory") == true
end
mine()
set_interval(1000, mine)

provide("showInventory", function(view)
	SendNUIMessage({ inventory = view }) -- take the focus the first time
	return true -- anything else: XEL shows its own
end)

provide("closeInventory", function()
	-- XEL needs the screen, or they can't reach it any more: take yours off
end)
```

Say `inventoryScreen` at least every three seconds: if your script stops, XEL's own inventory is back by itself. It is also
what a player with a controller gets, unless you say that yours knows one: `call("xel_core", "inventoryScreen", "my_inventory", { pad = true })`.
`view.pad` is then true for them.

The mouse doesn't turn the view while your page is up, and the view comes along when they walk: nothing to do for it.

`view` is `{ player, other?, carried?, bag?, only?, nearby, drop?, wear? }`. `player` and `other` are `{ label, slots, weight, maxWeight, items }`,
an item is `{ slot, name, label, count, weight, description?, usable, drawn?, held?, weapon?, weaponKind?, metadata? }`. `weapon`: its number in
the game, and `weaponKind` what it is: `"handguns"`, `"longGuns"`, `"melee"`, `"thrown"` or `"tools"`. `carried`: `other` is the bag they
wear. `bag`: that bag, shaped like `other`, while `other` is something else. `only`, in `other`: `"weapons"` for a weapon locker. `nearby`: who can be given something, `{ id, name }`. `drop`: things can be put on the ground. `wear`: [what they wear](../inventory.md#what-they-wear), `{ part, label, item }`
for each place, where an item whose `wear` is that `part` goes. It comes again, whole, after
every change.

What the player does on your page goes back with `call("xel_core", "inventoryAct", "my_inventory", what, ...)`:

| `what` | Arguments |
|---|---|
| `"open"` | |
| `"close"` | when they closed your page |
| `"move"` | `from, fromSlot, to, toSlot, count`, with `"player"`, `"other"` or `"bag"`. `toSlot` 0: wherever it fits |
| `"use"` | `slot`. Also with nothing open, for a key of your own |
| `"hand"` | with nothing open: puts the weapon in the hand away, or takes the last one again |
| `"give"` | `slot, count, player` |
| `"drop"`, `"destroy"` | `slot, count` |
| `"fold"`, `"partoff"` | folds the clothes they have on, takes a part off the gun in the hand (`partoff` of its item says there is one) |

`true`: it was sent. The server decides, and the next `view` shows what became of it.

The inventory key closes your page. If it has a use for that key, provide `inventoryKey`, and return `true` to stay open.

Your page lies over XEL's notices. To show them on it, provide `inventoryNotice`: it gets `{ text, type, title }`, and `true` says that you
showed it. Anything else, and XEL shows it as usual.

### Frosted glass behind it

`call("xel_core", "glass", "my_inventory", true)` puts the game out of focus, as its own wheel does, with XEL's HUD sharp over it. The game
does it with the effect of that wheel, as smoothly as it moves; on a platform build that doesn't have it, it is made of small pictures of the game,
a few a second. `true` as the answer: it is there. `false`: this build can do neither.
Say it again at least every three seconds, and `false` at the end.

## Not over XEL's menus

A page of your own drawn on the left of the screen would cover XEL's menus, and they it. A client script can ask whether a
menu, a form or a page of XEL is open now, and hide its own meanwhile (`xel_dev`'s live panel does):

```lua
set_interval(250, function()
	local ok, open = pcall(call, "xel_core", "menuOpen")
	SendNUIMessage({ hidden = ok and open == true })
end)
```

It answers `true` or `false`. With an older `xel_core`, which doesn't have it, the call fails: `pcall` keeps your script going.

## Taking a notice off early

A notice stays for its `ms`. One that a question is asked with should go as soon as it is answered: send it with a `tag`
(`net.emit(source, "xel:ui:notify", { text = "...", ms = 20000, tag = "my_question" })`), and on the player's own game:

```lua
pcall(call, "xel_core", "closeNotice", "my_question")
```

The notice with that tag leaves the screen, or is dropped if it was still waiting its turn. Nothing happens if it is
already gone, or with an older `xel_core` (`pcall` keeps your script going).

## One of the game's actions, for a while

`weapons.gameActions` switches some of the game's own interactions off, each a preset of several actions. A client script that needs one of them
for a moment asks for it, and says when it is done:

```lua
pcall(call, "xel_core", "freeAction", "my_resource", "cbea2bf0", true)
pcall(call, "xel_core", "freeAction", "my_resource", "cbea2bf0", false)
```

The action is its id, 8 hex digits, never a preset. It stays given back as long as one resource needs it; a resource that stops needs it no more.
`false`: what was asked isn't an id.

## Blips of your own in the Map tab

A client script that puts blips on the map with the platform's `map.marks` can let players choose them in [the Map
tab](../interface.md#the-map) of `/ui`. Give the kinds it has, and say them again every few seconds: they go after ten.

```lua
local kinds = {
	{ id = "shops", label = "Shops", icon = "blip_store_convenience", colour = "teal", count = 27, now = "on" },
	{ id = "banks", label = "Banks", icon = "blip_location_bank", colour = "green", count = 14, now = "always" },
}
local function draw(chosen)
	-- chosen.kinds.shops: "off", "on", "always", or nil while they have not chosen: `now` counts then.
	-- chosen.nearest: whether the nearest of each kind should stay at the edge of the small map.
end
provide("blipsChosen", draw) -- called as soon as the player changes something
set_interval(2000, function()
	local chosen = call("xel_core", "blipKinds", "my_shops", "Around town", kinds)
	if chosen then
		draw(chosen)
	end
end)
```

`"my_shops"` is the name of your resource. An `id` is up to 30 letters, digits, `_` and `-`. What a player chose is kept by XEL.

The platform takes 100 marks from one resource. With more, let `xel_core` draw the rest on the platform's second list, which it has
for everybody: give it all of them, with `far`, metres from the player, and draw those it leaves you. Say them again every half
minute, as it forgets them after 70 seconds. A call passes 4096 values, so over 400 marks or so give each as one text:
`"x|y|z|far|icon|colour|label"`.

```lua
local function draw_all(marks)
	-- Places in `marks`, 100 at most. Nil: it draws none, on a platform without `tint`.
	local mine = call("xel_core", "moreBlips", "my_shops", marks)
	local list = {}
	for i = 1, if mine then #mine else math.min(#marks, 100) do
		list[i] = marks[if mine then mine[i] else i]
	end
	map.marks(list)
end
```

### An area on the map

`call("xel_core", "areas", "my_police", list)` draws discs, the game's own: dark red, or turning from red to blue with `flashing`. `list`: up to 50
`{ x, y, z, radius, label?, flashing? }`, with `radius` in metres. It replaces the list before, and an empty one takes them off. Say it
again every half minute, as they go after 70 seconds. `true`: they are there. Nil: this platform draws none, so show the place another way.

`call("xel_core", "blipHasPin", icon)` says whether the game draws that icon on a pin: such a mark takes its colour as
`colour`, one without a pin as `icon_colour`. A mark given both is refused.

## A tab of your own in /ui

A client script can put its own settings in `/ui`, as a tab beside Inventory, HUD and Map: `xel_chat` does, for the size
of the chat. Give the fields, and say them again every few seconds: the tab goes after ten.

```lua
local fields = {
	{ id = "size", label = "Text size", kind = "range", min = 70, max = 150, step = 10, now = 100, unit = "%" },
	{ id = "sound", label = "Sound", kind = "check", now = true },
}
local function use(values)
	-- values.size: a number from min to max, values.sound: true or false. `now` while they have not chosen.
end
provide("screenChosen", use) -- called as soon as the player changes something, and again if they cancel
set_interval(3000, function()
	local values = call("xel_core", "screenOptions", "my_radio", "Radio", fields)
	if values then
		use(values)
	end
end)
```

`"my_radio"` is the name of your resource, `"Radio"` the name of the tab. A field is a `range` (a number, with the `step`
the + and - buttons take, and the `unit` shown after it) or a `check` (on or off); 20 at most, ten tabs in all. What a
player chose is kept by XEL, with the rest of their screen.

## A prompt and a task of your own

A round of work, a race: what your script asks of a player can look like the rest of XEL. On platform build 193 or later,
a client script shows XEL's own prompt, and a task under the money on the HUD:

```lua
set_interval(100, function()
	if XEL.prompt(near_the_door and "Knock" or false) then
		net.emit("my_job:knock") -- the server looks where they are before it believes it
	end
end)

set_interval(1000, function()
	call("xel_core", "task", "my_job", { title = "Night watch", text = "Try the doors", done = 2, count = 5, seconds = 90 })
end)
```

[`XEL.prompt`](#prompt) shows the text beside the key of places, and answers `true` once after the key was pressed. In a
script without XEL's SDK it is `call("xel_core", "prompt", "my_job", text)`, with the name of your resource. A fourth value, `true`,
says that the prompt is about a player, and that an action on players does the same: it isn't shown while the button on them is.
A fifth, `{ x, y, z }`, is where in the world the game's own button stands; without it, it is in the corner of the screen. It stands at the height
of their chest; with `exact = true` in it, at `z` itself, if that is within a metre of theirs: in the boot of a car.

`task` shows a few lines in the HUD's own hand. `title` and `text` are what it is and what to do now; `note` is a line
more; `done` of `count` fills a bar; `seconds` counts down to nothing. Say it again at least every three seconds; `false`
takes it away. It answers `false` when the player's game can't show the page: tell them another way. The time runs on the
page, so the same values again change nothing.

## Names over the world

A text over a point of the world, in the hand of XEL's prompt rather than the platform's nameplates. A client script gives
its list; XEL's page puts each one where the camera sees it, every frame:

```lua
set_interval(1000, function()
	local shown = call("xel_core", "worldLabels", "my_job", { { x = 120, y = -40, z = 31, text = "Break the rock", range = 20 } })
	if not shown then
		-- No page, or no camera.get in this platform build: label.set draws it.
	end
end)
```

Each label is `{x, y, z, text, range?}`: `text` up to 64 characters, `range` in metres (20 by default, 50 at most), past
which it is gone, fading over its last quarter. Give the name of your resource, and the list again at least every three
seconds: if your script stops, they go by themselves. `false` takes them away at once. Up to 32 for a resource, 64 in all.
They hide behind the camera, over the game's map and menus, and behind XEL's screens and `clearScreen`. It answers `true`
when the page draws them. Needs the platform's `camera.get`.

## Functions

### isLoaded

```luau
XEL.isLoaded(): boolean
```

Whether a character is loaded.

**Returns**

- `true` or `false`

**Example**

```lua
on("tick", function()
	if XEL.isLoaded() and input.pressed("k") then
		XEL.notify(XEL.player.fullname)
	end
end)
```

### onStart

```luau
XEL.onStart(fn: () -> ()): ()
```

Runs `fn` when this client script starts, and again each time the server half of your resource starts. Use it for what your server has to know
about each player's game.

When a resource restarts and its client files haven't changed, the platform leaves the client script running, so `resource_started` isn't
called there. The server half starts from nothing all the same. `fn` can run twice in a row: when both halves are new, for example.

```lua
XEL.onStart(function()
	net.emit("my_shop:hello", type(SendNUIMessage) == "function")
end)
```

### callback

```luau
XEL.callback(name: string, ...: any): ...any
```

Waits. Asks a question that your resource's server side answers with
[`XEL.registerCallback`](../server/functions.md#registercallback).

It must run inside `XEL.thread` or an event of `XEL.on`. To do without, pass a function last: it gets the
answer.

**Parameters**

- `name`: `string`. The question. `"other_resource/name"` to ask another resource
- `...`: `any`. What to send with it

**Returns**

- What the server's function returned
- Or `nil` and one of the reasons below

| Reason | Meaning |
|---|---|
| `unknown callback` | The server side has no callback of that name |
| `not loaded` | This player has not chosen a character yet |
| `failed` | The callback stopped on an error. The server's console says which |
| `timeout` | No answer within 15 seconds, or that resource isn't running |

A callback that opens a menu on the server can easily take more than 15 seconds. For that, send an event
and answer with another one.

**Example**

```lua
register_command("waterprice", function()
	XEL.thread(function()
		local price, reason = XEL.callback("price", "water")
		XEL.notify(price and XEL.money(price) or "No answer: " .. tostring(reason))
	end)
end)
```

### registerCallback

```luau
XEL.registerCallback(name: string, fn: (data: any) -> ...any)
```

Answers [`XEL.ask`](../server/functions.md#ask) and [`player:ask`](../server/player.md#ask) of your resource's server side.

**Parameters**

- `name`: `string`. The question's name, in your resource. A second one of the same name takes the place of the first
- `fn`: `function`. `fn(data)`. What it returns is the answer. It may wait, as long as the server does

**Example**

```lua
XEL.registerCallback("heading", function()
	local self = me()
	local here = self and player(self.id)
	return here and math.floor(here.heading) % 360
end)
```

### notify

```luau
XEL.notify(text: string, ms: number?)
```

A short message drawn by the platform. It looks different from the messages the server sends with
`player:notify`, which go through XEL's interface.

**Parameters**

- `text`: `string`. What they read
- `ms`: `number?`. How long it stays (4000)

**Example**

```lua
XEL.notify("Press K to whistle.", 8000)
```

### prompt

```luau
XEL.prompt(text: string | false): boolean
```

XEL's own prompt with the key of places, for a spot that isn't a place. It needs platform build 193 or later.

Say it again at least once a second while it should stay: it goes by itself when your script stops. It goes before the prompt
of a place, and one resource has it at a time.

**Parameters**

- `text`: `string or false`. What the key does. `false` takes the prompt away at once

**Returns**

- `true` once after the key was pressed. The server still has to look where they are

**Example**

```lua
local DOOR = { x = 12, y = 40, z = 9 }
set_interval(100, function()
	local self = me()
	local here = self and player(self.id)
	if XEL.prompt(here and XEL.distance(here.pos, DOOR) < 2 and "Knock") then
		net.emit("my_job:knock")
	end
end)
```

### changeGameMenu

```luau
XEL.changeGameMenu(menu: string, rows: { Row }?): boolean
```

Changes a menu the game itself opens, from the next time it opens: a row of the game's left out, with other words or doing something of
yours, and rows of yours under the game's. The game has its menu back when your resource stops.

**Parameters**

- `menu`: `string`. `"station"`: what a driver gets beside a pump of a petrol station of the game's. The only one for now
- `rows`: `table?`. All you want changed there: calling it again takes the place of what your resource said before. `nil`: nothing any more

| In a row | |
|---|---|
| `row` | The game's row it is about: `"refuel"`, `"repair"`, the id of one of the game's texts, or the words it begins with. Without it, the row is one of yours |
| `remove` | `true`: the row is left out |
| `label` | What the row says. A row of yours needs it |
| `event` | Choosing the row sends this event to your server side |
| `onSelect` | Choosing it runs this function, in the player's game. It may wait |

**Returns**

- `false` when the platform can't change these menus. Nothing happens then, so keep another way for what matters

**Example**

```lua
-- client.luau
XEL.changeGameMenu("station", {
	{ row = "repair", remove = true },
	{ label = "Wash the car ($10)", event = "my_wash:pay" },
})
```

```lua
-- server.luau
net.on("my_wash:pay", function(source)
	XEL.thread(function() -- removeMoney waits for its answer
		local player = XEL.getPlayer(source)
		if player and player:removeMoney("cash", 10, "car wash") then
			player:notify("Washed.", "success")
		end
	end)
end)
```

- **The server checks everything again**: who asks, where they stand, what it costs. A changed game can send the event from anywhere.
- Everyone sees the same rows. A row that isn't for everyone says so when it is chosen.
- A row of the game's under one you left out can't be chosen any more, unless it does something of yours. In `"station"`, `"repair"` is the last.
- The menu has 12 rows at the most.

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
XEL.on("playerLoaded", function(data)
	XEL.notify("Welcome, " .. data.firstname .. ".")
end)
```

## The platform's functions

`ui`, `input`, `map`, `teleport`, `skin`, `anim`, `net`, `on`, `set_timeout` and the rest are
the platform's own. They work next to
XEL. A few things to know:

- The game has 20 map marks for all resources together. XEL uses up to `blips.max` of them.
- XEL keeps players down after a death. To bring someone back, use
  [`player:revive`](../server/player.md#revive) on the server rather than `health.revive` here.
- XEL has two keys: one opens the inventory, one uses a place. They are in `XEL.shared.config.keys`: look
  there before you take a key for yourself.
- Your resource can have its own page (`ui_page`), one per resource. It can't add anything to XEL's page.
