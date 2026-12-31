# Interface

What players have on screen, and how a script puts something there without writing any HTML.

XEL has one page over the game. It works with the mouse, the keyboard and a controller.

**A menu doesn't stop the player.** They go on walking, driving, looking around, talking and writing in the chat. Only
the keys of the menu are its own. Forms, questions, the inventory and the characters do hold the player, and show the
mouse.

## What the screens do

| Screen | What it is for |
|---|---|
| Characters | Choosing, making and deleting a character, when they arrive and after `/logout` |
| Status | Carries on the game's own: money, dirty money and job beside the game's money, hunger and thirst with its bars. Like the game's, it shows only what changes or runs low; holding a key shows everything, the player's number included. This is a [setting](configuration/main.md#hud) |
| [Speedometer](speedometer.md) | In a vehicle: speed, fuel, lights, what is wrong |
| Inventory | Pockets, and a [stash](inventory.md#stashes) beside them: use, move, split, give, destroy |
| Prompt | The key to press at a [place](places.md), and what it does |
| Menu and form | What scripts ask, with the functions below |
| Progress bar | Something that takes time |
| Messages | News from the server and from scripts. The same message twice is counted, not repeated |
| Down | How long until they may give up, what it costs, and the button to go to the hospital |

Colours, corners, name and logo are settings: see [theme](configuration/main.md#theme). So are the
[keys](configuration/main.md#keys).

**Without the page.** A player's game may not be able to show it (no WebView2, some Linux setups). Then menus
and forms appear as text, worked with the keys; characters are chosen with
[`/char`](commands.md#char); messages are drawn by the platform. Only the inventory doesn't open.

**A page that doesn't load.** The page has 20 seconds to answer once the server has greeted the player. If it doesn't, a
file of `resources/xel_core/ui` is most likely missing or cut short on the server: the player reads that the interface
didn't open, their F9 console says which folder to check, and the server's console says it once with their name. When
the page does load, it measures its files once a visit against their sizes in this version (`files.luau`, made by
`node tools/files.mjs`), and the server's console names each one that reached a game short:

```text
xel_core: resources/xel_core/ui/blips.webp reached #3 Ann's game with 1000000 bytes instead of 982148. Upload that file again, whole: a hosting panel may have cut it short.
```

The platform already refuses to start a resource with a missing file, and says which; a server script can't read files, so
one cut short only shows in a player's game. A file you changed yourself and made smaller is named too.

## Each player's own screen

Every player can arrange their screen, with [`/ui`](commands.md#ui) or the gear of their pockets. The pieces get a
frame: drag one to move it, drag its corner to size it. It snaps to the edges and middle of the screen and to the other pieces; hold
Alt to stop that. Without a mouse, Space goes to the piece, the arrows move it, and Page Up and Page Down size it.

| Piece | What can be changed besides its place, size and opacity |
|---|---|
| Pockets, trunk or stash, chosen item | The layout they start from: stacked, belt or sides |
| Status bars | When they show, bars or rings, one above the other or side by side, the colour of each, and [health](#health) |
| Money and job | When they show: when needed, always, never |
| Speedometer | Dial or bars, km/h or mph, not at all |
| Button prompt, notifications | |
| Items you get | Not at all |

**Done** (or Escape) keeps it, **Cancel** takes it back, **Reset** puts the open page as the server has it. It is kept for the player,
for all their characters, and follows them to another computer. What you set in [the configuration](configuration/main.md)
is what everyone starts with. `ui.customize = false` switches all of this off.

The game's own three bars at the top left, its map and its phone are drawn by the game. The platform has no way to move or
recolour them.

### The map

The **Map** tab, or [`/blips`](commands.md#blips), lists every kind of blip the player has on their map, with a switch for each. The
map follows while they choose. Blips that another resource draws by itself can be there too, with a third choice, **Always**: a script
says which ones it has with [`blipKinds`](client/functions.md#blips-of-your-own-in-the-map-tab).

### Health

XEL can draw health too, like hunger and thirst. It is off until a player switches it on in `/ui`, because the
game goes on showing its own when they are hurt. It is read from the game; on a
platform without `health.get`, by the resource `xel_vitals`, and without that one the choice isn't there.

## The keys of a menu

| Key | Controller | What it does |
|---|---|---|
| Up, Down | D-pad | The row before, the next one. Held down, it goes on |
| Page up, Page down, Home, End | | Further at once |
| Enter | A | Chooses |
| Backspace | B | One step back, to the menu before. In the first menu, closes it |
| Escape | | Closes everything |

The game doesn't get these keys while a menu is open, nor Left and Right, and gets them back once they are up again. So
Enter makes nobody jump, the arrows don't take out the phone, and Escape doesn't open the game's own menu. A key that
does the same as one of them for the game goes on working, such as Shift to run. Keys already held, such as W, are not
interrupted: someone who walks goes on walking.

A menu closes by itself when the player goes down, opens the game's map, or walks away from the [place](places.md) it
belongs to. While they write in the chat, the menu waits.

In a menu that holds the player, and in forms, a key held when it opens is let go for the game: they stop. Backspace
erases in a form; Escape cancels it.

Needs platform build 193. On build 192 every menu holds the player.

A menu [in the game's own list](#in-the-games-own-list) has the game's keys instead: the arrows, or W and S; Enter or the key shown beside
the row; and the key shown for going back. Escape closes it, all of it. The player stands still meanwhile, as with the game's own.

## Asking something

One menu, form or question is open at a time, and one progress bar. A newer one replaces it, and the script that asked
first gets `nil` (or `false`).

Each of these waits for the player. That can take minutes: they may have walked away, spent their money or
left. **Look again at whatever matters when it returns.** See
[things change while you wait](../getting-started/scripting.md#things-change-while-you-wait).

What comes back was checked on the server: a player can't choose a row you disabled or type a number outside
your limits, even with a modified game.

### menu

```luau
player:menu(def: MenuDef): (any, MenuItem?, boolean?)
```

Waits. A list to choose from.

**Parameters**

- `def`: `table`. See below

**Returns**

- The `value` of the chosen item, or its place in the list (from 1) when it has none
- The item itself, as you gave it
- `nil` when they close it, go one step back or walk away, when time runs out, or for someone who is away
- A third value, `true`, when they went one step back

| In `def` | Type | Meaning |
|---|---|---|
| `title` | string | Needed |
| `subtitle` | string | A line under it |
| `items` | list | Needed |
| `at` | number | The row it opens on, from 1. For a menu you open again after each choice. One they step back to opens on the row they had chosen |
| `hold` | boolean | `true`: the player can't move meanwhile, and has the mouse |
| `back` | boolean | Only when XEL can't tell by itself whether there is a menu before this one: see [menus in menus](#menus-in-menus) |
| `near` | position or `false` | It closes when they are further than `reach` from there. In the function of a place: that place, unless you say otherwise |
| `reach` | number | In metres. The radius of the place and 3 more, or 5 |
| `timeout` | number | Seconds before it closes by itself (900) |
| `moved` | function | `function(row, item)`, called when they stop on a row, before they choose any: to show what it is about. Not where the game's own list draws the menu, nor where it is written as text |
| `game` | boolean | `true`: [in the game's own list](#in-the-games-own-list), where the platform has it |

| In an item | Type | Meaning |
|---|---|---|
| `label` | string | Needed |
| `value` | any | What the menu returns |
| `description` | string | A second line |
| `right` | string | At the end of the row: a price, a count |
| `icon` | string | One of the [icons](#icons) |
| `blip` | string | An icon of the game's map, by its [name](blips.md#all-of-them): its picture, at the start of the row |
| `item` | string | The name of the item the row is about: if the server has [a picture of its own](configuration/items.md#your-own-picture) for it, the row shows that, else its `icon` if it has one |
| `disabled` | boolean | Shown, can't be chosen |
| `onSelect` | function | `function(player, item)`, called first when it is chosen |
| `short` | string | What its row says in the game's own list, instead of `label` and `right` in brackets |

Keep a menu under about 200 rows: the platform refuses a message to the page over 32 KB.

**Example**

```lua
XEL.registerCommand("drinks", { playersOnly = true }, function(ctx)
	local choice = ctx.player:menu({
		title = "Drinks",
		items = {
			{ label = "Water", right = XEL.money(4), icon = "water", value = "water" },
			{ label = "Coffee", right = XEL.money(6), icon = "coffee", value = "coffee" },
		},
	})
	if choice then
		ctx.reply("You chose " .. choice)
	end
end)
```

#### In the game's own list

With `game = true` a menu is the list the game itself uses to choose between things, in the world, instead of XEL's page. Use it for a
short choice about what the player stands at or looks at: what to do with it, whom to give it to, how to pay.

```lua
player:menu({
	title = "Petrol station",
	game = true,
	items = {
		{ label = "Fill up", right = XEL.money(45), value = "full" }, -- the row says: Fill up ($45)
		{ label = "Cash", right = XEL.money(player:getMoney("cash")), short = "Pay in cash ($45)", value = "cash" },
	},
})
```

It shows the rows and nothing else: say in the row what the player has to know. The title, the subtitle, descriptions and icons aren't
shown, and a `disabled` row is left out. The value that comes back is the same.

XEL's page draws the menu, with all of it, when the platform has no such list (build 198 and older), when
[`interaction`](configuration/main.md#interaction) is `"menus"`, with more than 12 rows to choose from, with none, and with `hold`.

#### Menus in menus

A menu you open after a choice in another is under it, and has a key for going back. You say nothing: XEL follows what
one thread asks one player. Going back gives `nil`, as closing does, so put the first menu in a loop:

```lua
XEL.registerCommand("wardrobe", { playersOnly = true }, function(ctx)
	local colours = { Hats = { "Red", "Blue" }, Shoes = { "Black", "White" } }
	while true do
		local kind = ctx.player:menu({ title = "Wardrobe", items = {
			{ label = "Hats", value = "Hats" },
			{ label = "Shoes", value = "Shoes" },
		} })
		if not kind then
			return
		end
		local items = {}
		for i, colour in colours[kind] do
			items[i] = { label = colour, value = colour }
		end
		local colour = ctx.player:menu({ title = kind, items = items })
		if colour then
			return ctx.reply(`{colour} {kind}`)
		end
	end
end)
```

- One step back in "Hats": `colour` is `nil`, the loop starts again, and "Wardrobe" opens on the row they came from.
- Closing it all in "Hats": `colour` is `nil`, the loop starts again, and the menu before gives `nil` without being
  shown. The script ends. This holds for 2 seconds after they close it.

Menus are told apart by their title. The same title again is the same menu opened again, so give a menu under another a
title of its own.

| Your script | What to do |
|---|---|
| Asks one menu after another without a loop | Put a loop around them. Without one, going back closes it all |
| Asks questions in a row, with no way back | `back = false`: a new start. Closing one doesn't close the next |
| Opens a menu after a form, and goes back to the form | `back = true`, and look at the third value |

### input

```luau
player:input(def: FormDef): { [string]: any }?
```

Waits. A form with one or more fields. A form taller than the screen scrolls between its title and its buttons, which
stay in sight: with the mouse wheel, and with the arrows or the controller, which go field by field.

**Parameters**

- `def`: `table`. See below

**Returns**

- A table of values by field name. A field left empty is missing from it
- `nil` when they cancel, when time runs out, or when a value is wrong

| In `def` | Type | Meaning |
|---|---|---|
| `title` | string | Needed |
| `fields` | list | Needed |
| `text` | string | A line above the fields |
| `confirm`, `cancel` | string | The words on the buttons |
| `timeout` | number | Seconds before it closes by itself (900) |

| In a field | Type | Meaning |
|---|---|---|
| `name` | string | The key in the result. Needed |
| `label` | string | What the player reads |
| `type` | string | `"text"` (the default), `"number"`, `"select"` or `"check"` |
| `required` | boolean | Can't be left empty |
| `min`, `max` | number | A number's limits, or a text's length (200 at most unless you give `max`) |
| `decimals` | boolean | For a number: accepts 1.5. Otherwise whole numbers only |
| `default` | any | What is filled in at first |
| `placeholder` | string | A hint in an empty field |
| `options` | list | For `select`: `{value, label}` each |

A `check` is always `true` or `false` in the result. `required` on it is only looked at by the player's
game: if it matters, test it yourself.

**Example**

```lua
XEL.registerPlaceType("postbox", { label = "Post box", prompt = "Write a letter" }, function(player)
	local form = player:input({
		title = "A letter",
		fields = {
			{ name = "text", label = "Your words", required = true, max = 120 },
			{ name = "speed", label = "Stamp", type = "select", default = "slow", options = {
				{ value = "slow", label = "Slow" },
				{ value = "fast", label = "Fast" },
			} },
		},
	})
	if form then
		print(player.fullname .. " wrote: " .. form.text)
	end
end)
```

### confirm

```luau
player:confirm(title: string, text: string?): boolean
```

Waits. A question with yes and no.

**Parameters**

- `title`: `string`. The question
- `text`: `string?`. More about it

**Returns**

- `true` only for yes. No answer within 60 seconds counts as no

**Example**

```lua
XEL.registerUsableItem("weed", function(player)
	if player:confirm("Throw it away?", "Nobody will know.") then
		player:removeItem("weed", 1)
	end
end)
```

### progress

```luau
player:progress(def: ProgressDef): boolean
```

Waits. A bar that fills while the player does something. They can walk and act meanwhile: check their
position again when it returns.

This one has no version with a function as last argument.

**Parameters**

- `def`: `table`. `label` (what they read), `ms` (how long, in thousandths of a second), `cancel` (`false`:
  without a button to stop it), `stop` (a function, looked at five times a second: the bar goes at once, and gives
  `false`, when it returns `true`, for example when they moved)

**Returns**

- `true` when it reached the end. `false` when it was stopped, when their game said "done" too early, or
  when it said nothing for 5 seconds after the end

**Example**

```lua
XEL.registerPlaceType("orangetree", { label = "Orange tree", prompt = "Pick oranges" }, function(player, place)
	if player:progress({ label = "Picking", ms = 4000 }) and player:isNear(place, 5) then
		player:addItem("orange", math.random(1, 3))
	end
end)
```

## Saying something

### notify

```luau
player:notify(text: string, type: string?, ms: number?)
```

A message. Doesn't wait, and does nothing for someone who is away.

**Parameters**

- `text`: `string`. What they read
- `type`: `string?`. `"info"` (the default), `"success"`, `"warning"` or `"error"`
- `ms`: `number?`. How long it stays (5000)

**Example**

```lua
XEL.on("playerLoaded", function(player)
	player:notify("The market is open until six.", "info", 10000)
end)
```

## Icons

For the `icon` of a menu row: `parcel`, `water`, `drop`, `food`, `bread`, `coffee`, `beer`, `phone`, `radio`,
`card`, `id`, `key`, `cash`, `bank`, `bandage`, `medkit`, `pills`, `pick`, `tool`, `toolbox`, `gun`,
`knife`, `ammo`, `bag`, `paper`, `fuel`, `fish`, `fruit`, `smoke`, `ring`, `shirt`, `leaf`, `ore`, `rope`,
`mask`, `hat`, `glasses`, `gloves`, `light`, `rifle`, `club`, `bomb`, `flame`, `bolt`, `cuffs`, `binoculars`, `car`, `person`, `people`,
`home`, `shop`, `gear`, `heart`, `pin`, `star`, `clock`, `lock`, `trash`, `plus`, `check`, `cross`, `info`, `alert`,
`search`, `left`, `right`, `wallet`, `work`, `move`, `split`, `send`.

An item in the inventory gets one of these from its name: anything with `fish` in it gets the fish. There is
no setting for it.
