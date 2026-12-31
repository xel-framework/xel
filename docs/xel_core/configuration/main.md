# Main settings

The file `resources/xel_core/config/config.luau`. Open it with any text editor, change what you want, save,
then type `restart xel_core` in the server's console. Players go on as the character they were; the other
resources don't need a restart.

**How to write in it.** Text goes between quotes: `"Corner shop"`. Numbers have no quotes and no spaces:
`15000`. `true` is yes, `false` is no, `nil` means "nothing". Every line inside `{ }` ends with a comma. What
follows `--` is a note for you. If you make a mistake, the resource doesn't start and the console names the
file and the line.

Players' games receive what their screen has to show. The rest of this file stays on the server.

| | |
|---|---|
| General | [`locale`](#locale), [`currency`](#currency), [`debug`](#debug), [`updates`](#updates), [`banner`](#banner), [`stockOff`](#stockoff), [`saveSeconds`](#saveseconds), [`noclip`](#noclip) |
| Interface | [`theme`](#theme), [`hud`](#hud), [`ui`](#ui), [`keys`](#keys), [`blips`](#blips), [`markers`](#markers), [`people`](#people) |
| Characters | [`start`](#start), [`characters`](#characters), [`needs`](#needs), [`death`](#death) |
| Money | [`money`](#money), [`paycheck`](#paycheck) |
| Things | [`inventory`](#inventory), [`vehicles`](#vehicles), [`weapons`](#weapons) |

## General

### locale

Type: string. Default: `"en"`.

The language of the core and the interface: `"en"`, `"fr"`, or one you add. The other resources have their own
setting: see [Languages](languages.md).

### currency

Type: string. Default: `"$"`.

The sign put in front of amounts.

### debug

Type: boolean. Default: `false`.

`true` writes more lines in the console.

### updates

Type: boolean. Default: `true`.

Says in the console, and in `/xel`, when a newer XEL is out, or when a resource was left behind by an update. The server
reads one file, `versions.json` in XEL's repository on GitHub, at the start and every twelve hours. Nothing about your server is
sent, and nothing is downloaded or changed by itself. The platform lets scripts out only to the hosts you name, so add this to `server.toml`
and restart the server; without it, the console says so once at each start:

```toml
[network.resources]
xel_core = ["raw.githubusercontent.com"]
```

`false`: never asked.

### banner

Type: string. Default: `"colour"`.

The XEL written in the console when the core starts. `"plain"` writes it without colours, for a hosting panel that shows
signs like `[97m` around it. The log of a player's game always has it plain.

### stockOff

Type: boolean. Default: `true`.

The platform's own `save`, `car` and `peds` fight with XEL: `save` puts a new player straight into the world, without
making a character; `car` and `peds` give anyone cars and looks. `chat` does too beside
[`xel_chat`](../../addons/xel_chat.md), which takes its place, and `bug` beside [`xel_bug`](../../addons/xel_bug.md), as its
`/bug` and `/bugs` would come first. With `true`, XEL stops those that run when it starts, and every ten seconds after
(`chat` only while `xel_chat` runs, `bug` only while `xel_bug` does), and the console says which:

```text
xel_core stopped the platform's save, car, peds, chat (...). It does so at every start, as their resource.toml still starts them: ...
```

It doesn't change their files, so it happens again at each start: turn them off for good with `autostart = false`
([installation](../../getting-started/installation.md#the-platforms-own-resources)) or in your hosting panel. With
`false`, they run, and the console has a warning for each at every start.

### saveSeconds

Type: number. Default: `60`. Never less than 10.

How often the place where players stand is saved. Money and items don't wait for it:
[they are saved at once](../database.md#what-is-saved-and-when).

### noclip

How fast staff fly with [`/noclip`](../commands.md#noclip), in metres a second.

| Key | Type | Default | What |
|---|---|---|---|
| `noclip.normal` | number | `12` | No key held |
| `noclip.fast` | number | `36` | Shift held |
| `noclip.slow` | number | `3` | Alt held |

Needs a platform build after build 197; an older one flies at its own speeds, the same as these defaults. Each is kept
between 0.1 and 200, but a step is at most 1 m a frame, so a high speed is reached only at high frame rates.

## Interface

### theme

The look of the interface. In the file these lines start with `--`, so they do nothing: take the two dashes off a line
to use it. What you leave out keeps the built-in look. A value that isn't valid is ignored.

| Setting | Type | What it does |
|---|---|---|
| `theme.accent` | string | The main colour: what is selected, the main button. `#` and six digits, such as `"#d9822b"` |
| `theme.surface` | string | The background of windows. With a light one, the text turns dark by itself |
| `theme.text` | string | The colour of text. Replaced when it can't be read on the background |
| `theme.style` | string | `"game"`: square tiles, as the game's own menus (the default). `"glass"`: rounded smoked glass |
| `theme.radius` | number | How round the corners are with the style `"glass"`, 0 to 40 |
| `theme.glass` | number | How solid the windows are, from 0 (clear) to 1 |
| `theme.font` | string | A font for the other texts, which players must have on their PC, such as `"Segoe UI"` |
| `theme.displayFont` | string | A font file for the money's numbers, such as `"fonts/mine.woff2"` |
| `theme.name` | string | The server's name, shown when choosing a character. Up to 60 characters |
| `theme.logo` | string | A picture shown there too: png, jpg, webp, gif or svg |

A logo or a font goes in `xel_core/ui/`. Add its path to `files` in `xel_core/resource.toml` (`"ui/logo.png"`), and
write it here without the `ui/`.

```lua
Config = {
	-- ...
	theme = {
		accent = "#d9822b",
		name = "Harbour Roleplay",
		logo = "logo.png",
	},
}
```

### hud

Type: string. Default: `"auto"`.

When money, job, hunger and thirst are on screen. They carry on the game's own display, which also shows things only
when they change.

| Value | |
|---|---|
| `"auto"` | Each shows when it changes or runs low. All of them while the key `keys.hud` is held |
| `"always"` | All the time |
| `"off"` | Never |

`hudWithGame` (boolean, `true`): with `"auto"`, all of them also come and go with the game's own HUD: one press of the game's key for it
shows its map, its bars and ours together. It needs a platform with `hud.visible`. `false`: only the key `keys.hud`.

`hudShift` (number, `0`) moves the money down, in pixels of a 1080-line screen. Use it if the game's own money
shows in the same place on your server. Each player can also move their whole HUD in from the edges with
[`/hudzone`](../commands.md#hudzone), to match the safe zone they set in the game.

### ui

| Setting | Type | Default | What it does |
|---|---|---|---|
| `ui.customize` | boolean | `true` | Players may [arrange their own screen](../interface.md#each-players-own-screen) with `/ui` or the gear of their pockets. `hud`, `speedometer` and `inventory.layout` are then where they begin. `false`: everyone has it as it is set here |

### speedometer

What players see in a vehicle: [what it shows](../speedometer.md).

| Setting | Type | Default | What it does |
|---|---|---|---|
| `speedometer.enabled` | boolean | `true` | `false`: none |
| `speedometer.style` | string | `"dial"` | `"dial"`: round. `"bars"`: the number over straight bars, like hunger and thirst |
| `speedometer.side` | string | `"map"` | `"map"`: beside the mini-map. `"right"`: above the button prompts |
| `speedometer.unit` | string | `"kmh"` | `"kmh"` or `"mph"`. Boats and aircraft show knots |
| `speedometer.passengers` | boolean | `true` | `false`: only the driver sees it |
| `speedometer.full.car` | number | `260` | The speed at which the band is full, in km/h, for cars and motorbikes |
| `speedometer.full.boat` | number | `120` | The same for boats |
| `speedometer.full.air` | number | `500` | The same for aircraft |
| `speedometer.full.pedal` | number | `60` | The same for bicycles |

### interaction

Type: string. Default: `"native"`.

One choice for all the ways players reach things: the [actions of their job](../interaction.md), other players, places and short menus.

| Value | |
|---|---|
| `"native"` | The game's own way, on builds of the platform that have it (after build 198). No [job or actions menu](../jobmenu.md) on F5 and F6. On an older build: the game's targeting where it is there, and those two menus |
| `"menus"` | XEL's own menus and prompts for everything, with F5 and F6. Nothing of the game's |

What `"native"` brings:

- **The button on a player** ("F  Interact"): [what can be done to them](../interaction.md#the-menu-on-a-person). Turn off the platform's own
  button on players in `server.toml` (`gestures = false`), else there are two.
- **The game's targeting** (hold Left Alt, look, pick) for things, such as a vehicle or an object.
- **The button of a place** ("F  Garage") stands on the person or the spot it is about once the player is within a step or two and turned
  to it. In a vehicle it is in the corner of the screen, with the key the game gives it there, so that the key to get out stays free; it
  counts once the vehicle stands still. [`keys.interact`](#keys) works as well.
- **The menus whose script asks for it** ([`game = true`](../interface.md#in-the-games-own-list)) are the game's list: petrol, whom to carry, a bag on
  the ground, whom to lend keys to, the ID card.

- **Aiming** (`aimToAct`, `true` unless set): on builds that can, the mouse's right button with empty hands does what Left Alt does, on
  [the server's people](../interaction.md#aiming-to-act) only. `aimToAct = false` leaves Left Alt alone.
- **The passers-by** (`passersBy`, `true` unless set): aimed at with empty hands, they have [the game's own buttons](../interaction.md#the-passers-by),
  greet and taunt. Players never do. It needs `block_lockon = false` in `server.toml`; `passersBy = false` leaves it out.

The other menus, such as the vehicles of a dealership, are XEL's page in any case.

Actions done to nobody, or to someone in a vehicle, have no button: they are reached by their commands, such as `/takeout`, `/glovebox`,
`/uniform` and `/fares`.

### `hidePrompts`

Type: list. Default: `{ "tactical_rifles", "assault_rifles", "hunting_rifles", "sniper_rifles", "gun_finishes", "clothes", "weapon_locker" }`.

The game's own buttons that nobody sees or can press. Needs a build of the platform with `interaction.hide_prompts`; on another they stay.

| Name | The button |
|---|---|
| `"tactical_rifles"`, `"assault_rifles"`, `"hunting_rifles"`, `"sniper_rifles"` | Those racks of the game's gun shops |
| `"gun_finishes"` | The glass cases of the gun shops, with one gun in a finish of its own at up to three times the price. In the pockets it is the plain gun: the finish isn't kept |
| `"clothes"` | The garments in the game's clothes shops and gun shops, with their changing rooms. A character made here can't wear them: `xel_clothing` sells its own there |
| `"weapon_locker"` | The game's weapon lockers, such as the green one of the gun shops, which know nothing of the pockets, with the inventory key shown in front of them |
| `"shop_outfits"` | "Take the outfit", in a clothes shop of the game's once its people were attacked: an outfit for nothing. Always hidden, in the list or not |
| `"shop_ammo"` | "Take the ammunition", on the gun shops' shelf of rounds once their seller was attacked: free rounds of the game's own. Always hidden with [`weapons.groundRounds = false`](guns.md#rounds-of-the-games-own), in the list or not |

Any other button goes by the id of its words, 8 hex digits, the same in every language. `"type:"` and 8 hex digits is a kind of hint the game draws by itself, everywhere it does. `{}` hides only what is said above to be hidden always.

### keys

| Setting | Type | Default | What it does |
|---|---|---|---|
| `keys.inventory` | string | `"i"` | Opens the inventory, and closes it. With [`xel_wheel`](../../addons/xel_wheel.md), its items |
| `keys.interact` | string | `"e"` | Uses a place, and goes to the hospital when the wait is over |
| `keys.hud` | string | `"u"` | While held: shows money, job, hunger and thirst |
| `keys.cancel` | string | `"x"` | Stops a progress bar that may be stopped |
| `keys.actions` | string | `"f5"` | Opens the [actions menu](../jobmenu.md#the-actions-menu): what anyone can do, whatever their job (take a bag, the plant here). Not with [`interaction = "native"`](#interaction) on a build that has the button on players. `""` for none |
| `keys.jobmenu` | string | `"f6"` | Opens the [job menu](../jobmenu.md), for those whose job has lines and who are on duty. `""` for none. The same key as `keys.actions`: one menu with both, as before |
| `pad.inventory` | string | `"rb+down"` | The same on a controller: opens the pockets. `""` for none |
| `pad.interact` | string | `"right"` | The same on a controller: uses a place. The game keeps its own use of the button |
| `pad.actions` | string | none | The same on a controller: opens the actions menu. Not in the file: add it, such as `actions = "lb+right"` |
| `pad.jobmenu` | string | none | The same on a controller: opens the job menu. Not in the file: add it, such as `jobmenu = "lb+left"` |

Keyboard keys: a letter, a digit, `f1` to `f12`, `tab`, `space`, `insert`, `home` and so on. The
platform's list has them all.
Avoid those the platform uses: `T`, `F3`, `F8`, `F9`, `F11` and the key under Escape.

### blips

| Setting | Type | Default | What it does |
|---|---|---|---|
| `blips.enabled` | boolean | `true` | The places near the player are marked on the map. [Blips](../blips.md#blips-made-in-game) made in `/admin` show either way |
| `blips.style` | string | `"icon"` | `"icon"`: the game's own [icon](../blips.md) for each kind of place (a plain point on build 192). `"dot"`: always a plain point. `"race"`: the race flag, with a ring on the ground. Blips made in `/admin` always show their icon |
| `blips.listed` | boolean | `true` | 12 marks, places or blips, also have a row in the list beside the game's map, from where a player goes to them: the nearest of each kind, then the nearest of the rest. After build 194 of the platform |
| `blips.game` | boolean | `true` | `false`: the game's own icons come off the map, where the platform has it (`map.hide_game_icons`). All of them or none: its shops, and its gangs and strangers too. XEL's stay. A server with `empty_world` hides them already, unless its `hide_map_icons` is off. See [Two icons at one shop](../blips.md#two-icons-at-one-shop) |
| `blips.max` | number | `400` | How many places are on the map: the nearest ones. Blips made in `/admin` come first, then these; 400 at most in all on a platform whose `map.blips` has `tint`. Another takes 100, or `map_marks_per_resource` in `server.toml`, and 20 before build 194 |

`xel_core` puts the staff's blips and the places on the map: the first 100 as the platform's marks, the rest with `map.blips`,
which shows the 400 nearest of one resource at a time. A resource of yours that calls `map.blips` takes the place of
these: give yours to [`moreBlips`](../client/functions.md#blips-of-your-own-in-the-map-tab) instead. The platform takes 100 marks from each resource, 500 from all together; XEL's other resources draw theirs from
their own 100:

| Resource | Marks | When |
|---|---|---|
| [`xel_farm`](../../addons/xel_farm.md) | 20 | The points of a job in hand |
| [`xel_delivery`](../../addons/xel_delivery.md) | `most`, 6 | The places of a round |
| [`xel_school`](../../addons/xel_school.md) | 1 | The next point of a driving test |
| [`xel_taxi`](../../addons/xel_taxi.md) | 1 | Where the driver goes |

On a platform without `map.blips`, with many blips made in `/admin`, lower `blips.max` so that they all fit with the places.

### markers

A mark on the ground where a place is. It needs platform build 193; before that, nothing is drawn and the prompt on the screen does its work.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `markers.enabled` | boolean | `true` | Places are marked on the ground, unless [someone stands there](../places.md#settings-any-place-can-have) |
| `markers.distance` | number | `25` | From how far they are seen, in metres. 75 at most |
| `markers.kind` | string | `"cylinder"` | `"cylinder"`, `"chevron"` or `"pink_cylinder"` |
| `markers.colour` | string | `"blue"` | A colour name of the game, such as `"red"` or `"green"` |
| `markers.scale` | number | `0.3` | The size, 0.1 to 10. One place can be smaller or larger: [its marker](../places.md#the-menu) |

### people

Type: list. Default: eleven shop and counter staff of [`config/peds.luau`](peds.md).

Who stands at a place set in `/place` to **Someone** without a model: one of these, picked by the place's number, so
everyone sees the same person there, and still after a restart. Names of [`config/peds.luau`](peds.md), or hashes.

```lua
Config = {
	-- ...
	people = { "s_m_x_aa_shopkeeperbodega_00", "s_f_x_aa_shopkeeperbodega_00" },
}
```

## Characters

### start

What a new character begins with.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `start.money` | table | 500 cash, 2,500 bank, 0 dirty | Their money |
| `start.items` | list | 2 water, 2 bread, 1 phone, 1 ID card | What is in their pockets. An `idcard` in this list is filled in with their name, date of birth and identifier |
| `start.job` | table | `unemployed`, grade 0 | Their job. Also the one people play with while theirs doesn't exist |

Money and items are given for as many characters as `characters.slots` allows, deleted ones included. So nobody gets
rich by deleting and starting again.

```lua
Config = {
	-- ...
	start = {
		money = { cash = 200, bank = 1500, dirty = 0 },
		items = { { name = "idcard", count = 1 }, { name = "water", count = 1 } },
		job = { name = "unemployed", grade = 0 },
	},
}
```

### characters

Choosing and making a character.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `characters.slots` | number | `3` | Characters per player, 20 at most |
| `characters.canDelete` | boolean | `true` | Players may delete their own. It is hidden, not erased: [it can be brought back](../database.md#the-tables) |
| `characters.uniqueNames` | boolean | `true` | Nobody can take a first and last name someone else has. A deleted character frees theirs |
| `characters.isolate` | boolean | `true` | Someone who is choosing is alone in a world of their own, so nobody sees them |
| `characters.minAge`, `characters.maxAge` | number | `18`, `90` | Ages allowed |
| `characters.spawn` | table | `nil` | Where characters without a saved position start: `{ x = 0, y = 0, z = 0 }` |
| `characters.scene` | table or `false` | a rooftop | Where someone choosing a character stands, and the still camera on them: `characters.scene.at` (`{ x, y, z }`), `characters.scene.heading` (degrees), and the camera: `characters.scene.camera.distance` (metres in front), `characters.scene.camera.height` (below them when negative), `characters.scene.camera.side` (positive: they stand right of the middle) and `characters.scene.camera.fov`. `false`: where they are, with the game's camera. While the characters stand there as people of their own, the player's own character waits out of the picture, and is hidden on their own screen where the platform can (`ped.hide`). Should the game take the view back from the still camera (as a long move ends), XEL sets it again within a second |
| `characters.skyCamera` | boolean | `true` | A character who is more than 60 metres away is reached through the clouds, with the game's own camera. Closer, they are there at once. `false`: a black screen, in one cut |
| `characters.scene.lastPlace` | boolean | `true` | The scene is where the character in front was last: the first of the list, or the one just left with `/logout`. Playing them is then immediate. The camera turns around them, or comes closer, when a wall is in the way. `characters.scene.at` is for a new player. `false`: always at `characters.scene.at` |
| `characters.logoutSeconds` | number | `0` | How long [`/logout`](../commands.md#logout) takes, standing still. `0`: at once |
| `characters.logoutBar` | boolean | `true` | Shows that time as a bar. `false`: the wait alone |
| `characters.fightSeconds` | number | `60` | No `/logout` for this long after a hit given or taken |
| `characters.switchSeconds` | number | `0` | After a `/logout`, this long before a character can be played again |

[`/setspawn`](../commands.md#setspawn) in game does the same as `characters.spawn`, and wins over it. With
neither, they stay where the game puts them.

Where a character starts: where they last stood (noted every 5 s, saved every `saveSeconds`); for a new
one, the `/setspawn` place, then `characters.spawn`. A respawn after being down goes to the nearest
`hospital` place.

[`/startspot`](../commands.md#startspot) sets the place and way of `characters.scene` in game. The
camera needs a platform build with `camera.set`; without one they stand there with the game's camera.

### needs

Hunger and thirst.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `needs.enabled` | boolean | `true` | `false`: no hunger, no thirst |
| `needs.hungerMinutes` | number | `100` | Minutes of play from full to empty |
| `needs.thirstMinutes` | number | `70` | The same for thirst |
| `needs.deadly` | boolean | `true` | At zero, hunger or thirst hurts each minute; `false`: it only warns them. On a platform without `health.get`, needs the resource `xel_vitals` |
| `needs.hurt` | number | `5` | Percent of their most health lost each minute at zero (1 to 100) |
| `needs.least` | number | `0` | It never takes them below this percent of their health. `0`: until they collapse (they go down like any other death). `30` keeps them alive |
| `needs.remind` | number | `10` | Minutes between two reminders at zero. `0`: they are told once |
| `needs.game` | table or `false` | | The game's own food and drink count too, on a platform build that tells of it (`item_consumed`, after build 198). On build 198, what is bought counts instead (`bought`, below). `false`: only what is in the pockets counts |
| `needs.game.food.hunger` | number | `15` | What each portion gives. A `thirst` beside it counts too, as it does for the two below. The game says the kind, not the thing: an apple gives as much as a bag of chips |
| `needs.game.drink.thirst` | number | `20` | The same for a drink |
| `needs.game.alcohol.thirst` | number | `5` | The same for alcohol |
| `needs.game.bought` | table or `false` | | Where the platform doesn't tell what is eaten: something cheap paid in a shop of the game's counts as soon as it is paid. It needs [`money.game`](#money), and stops by itself for a player whose game does tell |
| `needs.game.bought.upTo` | number | `12` | Dollars: what costs more isn't food |
| `needs.game.bought.hunger` | number | `15` | What it gives. The game tells the price, not the thing, so it is a little of both |
| `needs.game.bought.thirst` | number | `10` | The same for thirst |
| `needs.game.most` | number | `10` | Portions that count for one character in 10 minutes, for hunger and for thirst apart. The game tells each bite and each sip; one that changes nothing isn't counted. Only the player's game says that they ate, so a changed one could say it at will |

Players are warned below 20, and at zero.

### death

| Setting | Type | Default | What it does |
|---|---|---|---|
| `death.enabled` | boolean | `true` | Someone who dies stays down until somebody helps, or until they give up. `false`: the game's own respawn. Then there is nobody to rescue, no bill of any kind, not even the game's own, and no call to the ambulance |
| `death.seconds` | number | `180` | How long before they may give up and go to the hospital. 600 at most: after 10 minutes the platform gets people up by itself |
| `death.fee` | number | `500` | What that costs. If they have less, all they have. Getting up without help in any other way costs the same: only a rescue, `/revive` or a script's revive is free |
| `death.account` | string | `"bank"` | Where it is taken |
| `death.loseItems` | boolean | `false` | `true`: giving up empties their pockets, but for what they wear. Being rescued doesn't |
| `death.rejoinDead` | boolean | `true` | Someone who leaves while down comes back down, and the wait starts again. `false`: they come back on their feet |
| `death.carry` | boolean | `true` | Anyone may pick up someone who is down and carry them on their shoulders, with the game's own key and gestures. `false`: nobody can |

They wake up at the nearest [`hospital`](../places.md#hospital) place. Without one, where they lie.

`death.fee` is all that dying costs. The game has a bill of its own: see
[What the game takes by itself](#what-the-game-takes-by-itself).

Someone down lies there as a body, for everyone, and the platform keeps them there. Whoever stands by them gets the game's own
key to pick them up; the same one puts them down. They are still down wherever they are put. Someone in handcuffs carries nobody.
Carrying needs platform build 198 or later. A platform build that can't keep someone down has them lie in a pose, as before, and
nobody can pick them up.

## Money

### money

| Setting | Type | Default | What it does |
|---|---|---|---|
| `money.max` | number | `1000000000000` | The most an account can hold |
| `money.keepDays` | number | `60` | Days the list of money movements is kept. `0`: for ever |
| `money.giveDistance` | number | `5` | Metres, to hand over cash or items |
| `money.game` | boolean | `true` | The game's own shops and pumps use the character's cash. See below |

With `money.game = true`, as it comes, there is one money: the platform's own `wallet` resource (build 198 and later) keeps the
game's cash and bank at the character's. What a player spends at the game's counters or pumps is taken from the character,
and the game's ATMs move money between the two; each is a line of the journal. The purchase has already happened in the player's game
and only that game says so, so XEL books what goes down, and puts back what goes up: nobody earns money this way. Marked money
is not concerned.

Seen in the game on build 198: the cash works both ways. **The bank doesn't**: the body of a XEL character has no bank account in
the game, which stays at 0 there, and the game's shops then refuse what costs more than about $1,000. Later builds of the platform open one.
Without it, ask for the game's own ATMs to be off (`block_atms = true`): they open XEL's menu instead
([`gameAtms`](../../addons/xel_banking.md)). A thing taken from a shelf of the game's stores is paid
with the character's cash, at the price the game shows. **A gun bought at a counter of the city's gun shops** becomes the item in the pockets
([`weapons.counter`](#weapons)), for whoever has the licence that `xel_shops` asks for it, and when the game took a price worth
it. Else it is taken off, and **the money doesn't come back by itself**: only the player's game says what was bought and that the gun is
gone, and a changed game could keep both. The player is told to ask the staff, whose log (`/admin`, Server, Staff log, and the console) says who
paid how much, for which gun and why it was refused, for each payment of $100 or more. `/addmoney` gives it back.

#### What the game takes by itself

Whoever is killed by one of the game's people, or arrested by its police, is billed by the game: all their cash, and $15,000 of the bank
(seen in the game on build 215). That is no purchase. XEL doesn't book it, and gives the game its money back within about half a second, with
`death.enabled` and without. Dying costs [`death.fee`](#death), an arrest by the game's police nothing. If you want one to cost something, do it in a
script, with the platform's `player_busted`. Each time, the server's console says who, and how much.

The platform says how much changed, not why, so XEL goes by the moment: what goes between a death, or an arrest, and the instant
they are back is the bill, as nobody can buy anything then. What was bought just before is paid, even told late, and so is what they buy once they are up.
It is done for a death or an arrest the platform tells of. Money the game would take in any other way can't be told from a purchase, and is booked as one.

#### The game's gun shops

The game keeps the guns bought there in a locker of its own. With a platform that has `items.list` and `shop.hide`, XEL works with it:

- **The counters show what `xel_shops` sells** on its `guns` shelf, and only that. A gun the player
  couldn't keep is hidden from them: one that asks for a licence they lack, a handgun or long gun when they carry as many as they may
  ([`weapons.most`](#weapons)), any gun they have no room for. Standing at the counter they read why, once a visit. It changes with what
  they carry while they are there, within about a second. On a page of the shop that is open already, such a gun still shows, and the game refuses to
  sell it. Guns bought there, rounds, parts and vests stay. What is in a bag isn't counted, as everywhere in `weapons.most`.
- **A gun bought is the item in the pockets** at once, with its serial number, and the game's own menu goes on: the player can fit parts to
  it there. The guns they own show as owned.
- **A gun they no longer have** (given, sold, seized) leaves the locker too, also while they stand there, and can be bought again. Where the platform's `items.remove`
  doesn't take a gun out of the locker (seen on 30 December 2026), that one stays "owned" there, and only the others can be bought.
- **Rounds** bought there stay in the gun: XEL counts more of them after a payment at a gun shop, within a quarter of an hour. Armour is the
  game's own.

The game's prices are its own, and are what the player pays. Without `shop.hide` everything shows, and what XEL doesn't sell
them, or they can't keep, is taken off once paid, with a line in the staff's log. So is a second gun bought in the same instant as the last one there was room for.

**On a server with `empty_world = true`, the platform doesn't add its own resources, `wallet` included**: copy the folder
`wallet` of your release of the platform into
`resources/`, then `refresh` and `start wallet` in the console. Until then XEL says at each start that it is missing.

The game's counters must be open (`block_shops = false` in `server.toml`), and
`hide_cash = false` shows the game's own figures. On an older platform build the setting does nothing.

### paycheck

| Setting | Type | Default | What it does |
|---|---|---|---|
| `paycheck.minutes` | number | `15` | Minutes of play between two salaries. `0`: no salaries |
| `paycheck.account` | string | `"bank"` | Where salaries go |
| `paycheck.fromSociety` | boolean | `false` | `true`: jobs with a shared account pay from it. When it is empty, the player is told that there is no salary |

The salary goes to whoever is on duty when the time is up, and to jobs with
[`offDutyPay`](jobs.md#settings) in any case. The amounts are in [jobs](jobs.md).

## Things

### inventory

| Setting | Type | Default | What it does |
|---|---|---|---|
| `inventory.slots` | number | `6` | Places of a character's pockets. What doesn't fit goes into the [bag](../inventory.md#bags) they carry |
| `inventory.maxWeight` | number | `5000` | Grams the pockets take |
| `inventory.apart.wear` | number | `24` | What they have on them has places of its own and weighs nothing there: how many things to wear, with the bag. `inventory.apart = false`: all of it is in the pockets |
| `inventory.apart.weapons` | number | `14` | The same for weapons, with `weapons.wheel` |
| `inventory.layout` | string | `"stacked"` | Where it stands on the screen. `"stacked"`: on the right, a stash or a trunk over the pockets. `"belt"`: along the bottom, wide and low. `"sides"`: larger, the pockets on the left and the other on the right |
| `inventory.walk` | boolean | `true` | On foot, with mouse and keyboard, players walk, run and jump while their inventory is open; the pointer does the rest. `false`: they stand still, and the inventory has its keys |
| `inventory.stillView` | boolean | `true` | While the inventory, or the edit mode of `/ui`, is open on foot, the view doesn't turn and the mouse only moves the pointer. It comes along with who walks. `false`: the game keeps its camera, which with some ways to run the game follows the mouse |
| `inventory.drop.enabled` | boolean | `true` | Players can drop things [on the ground](../inventory.md#on-the-ground). `false`: only give or destroy them |
| `inventory.drop.minutes` | number | `15` | How long something lies there |
| `inventory.drop.perPlayer` | number | `8` | Piles one character may have lying around at once |

If you lower them, nothing is lost. Someone over the weight limit keeps what they have and can't add to it.
Things in slots that no longer exist are kept too: players can take them out, and put nothing in their place.

### vehicles

| Setting | Type | Default | What it does |
|---|---|---|---|
| `vehicles.plate` | string | `"AAA 000"` | The shape of plates: each `A` becomes a letter, each `0` a digit. Keep it to 8 letters, digits and spaces: the platform can then draw it on the vehicle |
| `vehicles.onLeave` | string | `"street"` | Where a vehicle goes when the person who took it out leaves, once nobody is in it. `"street"`: [nowhere](../vehicles.md#left-in-the-street). `"garage"` or `"impound"`: there, and a restart of the server counts too |
| `vehicles.street.max` | number | `1` | How many vehicles each person may leave in the street. One more, and the one left longest ago goes back to its garage |
| `vehicles.street.hours` | number | `48` | Nobody has sat in it for so many hours: it goes to the impound. `nil`: never |
| `vehicles.impoundFee` | number | `500` | What the impound asks, unless a script says otherwise |

Each person can take one vehicle out at a time, beside those they left in the street. That is the platform's rule, not a setting.

### weapons

| Setting | Type | Default | What it does |
|---|---|---|---|
| `weapons.enforce` | boolean | `true` | A hit with a weapon that isn't in the attacker's pockets does nothing. The game itself gives weapons away, and a changed game could do the same: this is what makes weapon items worth something |
| `weapons.blockUnknown` | boolean | `false` | `true`: also cancels bullets from weapons this server has no item for |
| `weapons.wheel` | boolean | `true` | `true`: every weapon in the pockets is in the game's weapon wheel, the long ones on the back, also after joining, and none that isn't: one that goes into a bag, a trunk or to somebody else leaves it. A [small one](weapons.md) may still be seen there, and leaves the hand at once. A [melee one](weapons.md), such as a bat, isn't put in the wheel: it comes to the hand when used. Platform p11.201 can add one only by putting it in the hand for a moment; a later platform build (with `select_weapon`, and a player's game that has it) adds it without, and empties the hand without a spare weapon. A spare weapon that XEL hands over only to empty the hand is put away again at once, and is not told to the player as a weapon that left their pockets. `false`: only the one that is out is there. One is out at a time: using another puts the first back in the pockets, and using the one that is out puts it away |
| `weapons.most.handguns` | number | `2` | How many pistols, revolvers and stun guns somebody has in the pockets, as in the game. More go in a bag, a trunk or a stash. Those already there stay. Left out: no limit. `weapons.most = false`: no limit for any gun |
| `weapons.most.longGuns` | number | `2` | The same for all the other guns |
| `weapons.most.thrown` | number | `10` | Grenades, molotovs and the like, all together |
| `weapons.strip` | boolean | `true` | A weapon in the hand that no item in the pockets backs is taken off at once, out of the game's weapon wheel too where the game lets it: one taken from a person the player fought (a police officer's gun), one off the ground, one the game or the platform's `/weapon` handed out. Each time it is picked again it goes again, and the player reads "Only weapons in your pockets can be used here". With the wheel on or off. XEL's own weapons stay: those in the pockets, a thrown one for two minutes, and the spare it hands over for a moment to empty a hand. A weapon only seen in the wheel, never picked, can't be seen by the server: it goes the first time it comes to the hand. `false`: only the damage of such a weapon is cancelled (`enforce`, and `blockUnknown` for one with no item at all) |
| `weapons.keep` | list | `{}` | Hashes, as `player(id).weapon` gives them (`"1b06d571"`), of things the game holds like a weapon that `strip` never takes off. Empty unless something of the game's own is taken that shouldn't be |
| `weapons.loose` | boolean | `false` | `true`: a thing the game holds like a weapon that this server has no item for at all, such as a bottle, stays in the hand, to swing or throw; `strip` leaves it. The server can't tell a bottle from a gun it doesn't know, so bullets and explosions of anything without an item never hurt anyone while this is on. It isn't an item: it can't be put in the pockets or given. A weapon on the [list](weapons.md) with no item in the pockets still goes. The first time each one is held, its number is said in the server's console (50 of them at most), so that it can be given an item. Not checked in the game yet |
| `weapons.gameActions` | list | `{ "pickup", "hand_over_weapon" }` | The game's own interactions switched off in every player's game, so that a weapon isn't picked up in the first place: names of the platform's `interaction.block` presets. Only on a platform build that has `interaction.block` (after build 196); on build 196 nothing is switched off and `strip` does the work. A name that the platform doesn't know is left out, said once in the player's F9 console. `{}` for none. `pickup` also stops the notes and jewels of a robbed shop: `xel_robbery` gives those back [during a robbery](../../addons/xel_robbery.md#the-bag) |
| `weapons.groundRounds` | boolean | `false` | Rounds of the game's own: walking over somebody it killed, or over rounds on the ground, fills the guns one carries. `false`: they are taken out again, and only the rounds that come from this server count: its [items](guns.md#rounds-of-the-games-own), and what is paid at a counter of the game's gun shops (with [`money.game`](#money)). `true`: the game's rounds stay in the gun, until the character leaves or has a new body: they aren't written down. Needs a platform that can take rounds out of a gun; elsewhere they stay |
| `weapons.thrownMinutes` | number | `10` | The game lets a player throw a melee weapon held in the hand (aim to show its arc, attack to throw), and drops one as another weapon comes to the hand; it then lies on the ground as the game's own. One that leaves the hand without XEL putting it away leaves the pockets, with or without `weapons.wheel`, and its item waits: the thrower who picks the game's one up gets it back, wherever it went (also at once, while XEL is still making sure it left); someone else gets it within 50 m of where it left the hand (the item moves, it is never two). While it waits, the game's own key to pick a weapon up works for the thrower and for whoever is that near, also where `weapons.gameActions` keeps it from everyone. Only the thrower's game has the one on the ground: where the platform can find it, it becomes an XEL pile as soon as it lies still, which everyone sees and can pick up, and the thrower's is put out of sight. Elsewhere the others see nothing until the time below is over. One pick-up each; any other copy picked up leaves the hand again (`strip`). Put away before anyone picks it up, it doesn't come back. This setting is how long the item waits. After that it lies where it went as an XEL pile (`inventory.drop`), for its usual minutes; with drops off, or no room for another pile, the item is gone. Kept in memory: a restart of the core loses the ones waiting |
| `weapons.worldPickup` | text | `"xel"` | What a weapon of the game picked up in the world becomes: one lying in the map, dropped by someone the game moves. `"xel"`: only weapons that are items count; such a one is taken off at once (`strip`), but for a melee weapon a player threw, which comes back with its item (`thrownMinutes`). `"melee"`: as `"xel"`, and a melee one (bat, crowbar, golf club, machete, sledgehammer...) becomes an item in the pockets of whoever picked it up, with a serial of its own, marked as in the hand. `"all"`: guns too (config/guns.luau); its rounds are the game's with `weapons.groundRounds`, unless the character already has a count for that kind of rounds, which wins; without it, the gun comes empty or with that count. Throwables never. Seen by the server once their game says the weapon is in the hand with no item behind it. Pockets full, or over `worldPickupMax`: taken off, and the player is told why. Each one is in the staff log (/admin, Server, Staff log) and the server's console |
| `weapons.worldPickupMax` | number | `5` | With `worldPickup` `"melee"` or `"all"`: at most so many weapons of the world made items for one character in 10 minutes; more are taken off. Kept in memory |
| `weapons.counter` | number or `false` | `0.2` | With [`money.game`](#money): a gun paid at a counter of the game's gun shops ([`config/cityshops.luau`](../places.md)) becomes the item. The number is the least part of `xel_shops`' price the game must have taken: `0.2` is a fifth. `false`: none does, and the staff's log says what was paid |
