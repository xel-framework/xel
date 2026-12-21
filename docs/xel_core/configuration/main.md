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
| General | [`locale`](#locale), [`currency`](#currency), [`debug`](#debug), [`stockOff`](#stockoff), [`saveSeconds`](#saveseconds) |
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

### stockOff

Type: boolean. Default: `true`.

FasterMP's own `save`, `car` and `peds` fight with XEL: `save` puts a new player straight into the world, without
making a character; `car` and `peds` give anyone cars and looks. `chat` does too beside
[`xel_chat`](../../addons/xel_chat.md), which takes its place. With `true`, XEL stops those that run when it starts,
and every ten seconds after (`chat` only while `xel_chat` runs), and the console says which:

```text
xel_core stopped FasterMP's save, car, peds, chat (...). It does so at every start, as their resource.toml still starts them: ...
```

It doesn't change their files, so it happens again at each start: turn them off for good with `autostart = false`
([installation](../../getting-started/installation.md#fastermps-own-resources)) or in your hosting panel. With
`false`, they run, and the console has a warning for each at every start.

### saveSeconds

Type: number. Default: `60`. Never less than 10.

How often the place where players stand is saved. Money and items don't wait for it:
[they are saved at once](../database.md#what-is-saved-and-when).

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

How players reach the [actions of their job](../interaction.md).

| Value | |
|---|---|
| `"native"` | The game's own targeting (hold Left Alt, look, pick in the game's list) on builds of FasterMP that have it, and the [job menu](../jobmenu.md) as well. On a build without it, the job menu alone |
| `"menus"` | The job menu, places and commands only |

With `"native"`, `keys.jobmenu = ""` leaves the game's targeting alone; actions done to nobody are then reached by
their commands.

### keys

| Setting | Type | Default | What it does |
|---|---|---|---|
| `keys.inventory` | string | `"i"` | Opens the inventory |
| `keys.interact` | string | `"e"` | Uses a place, and goes to the hospital when the wait is over |
| `keys.hud` | string | `"u"` | While held: shows money, job, hunger and thirst |
| `keys.cancel` | string | `"x"` | Stops a progress bar that may be stopped |
| `keys.jobmenu` | string | `"f5"` | Opens the [job menu](../jobmenu.md), for those whose job has lines and who are on duty. `""` for none |
| `pad.inventory` | string | `"rb+down"` | The same on a controller: opens the pockets. `""` for none |
| `pad.interact` | string | `"right"` | The same on a controller: uses a place. The game keeps its own use of the button |
| `pad.jobmenu` | string | none | The same on a controller: opens the job menu. Not in the file: add it, such as `jobmenu = "lb+left"` |

Keyboard keys: a letter, a digit, `f1` to `f12`, `tab`, `space`, `insert`, `home` and so on. The
[platform's list](https://github.com/traidy2222/FasterMP/blob/main/docs/modding/reference.md#input) has them all.
Avoid those the platform uses: `T`, `F3`, `F8`, `F9`, `F11` and the key under Escape.

### blips

| Setting | Type | Default | What it does |
|---|---|---|---|
| `blips.enabled` | boolean | `true` | The places near the player are marked on the map. [Blips](../blips.md#blips-made-in-game) made in `/admin` show either way |
| `blips.style` | string | `"icon"` | `"icon"`: the game's own [icon](../blips.md) for each kind of place (a plain point on build 192). `"dot"`: always a plain point. `"race"`: the race flag, with a ring on the ground. Blips made in `/admin` always show their icon |
| `blips.listed` | boolean | `true` | The 12 nearest marks, places or blips, also have a row in the list beside the game's map, from where a player goes to them. After build 194 of FasterMP |
| `blips.max` | number | `70` | How many places are on the map: the nearest ones. Blips made in `/admin` come first, then these; 100 at most in all. Fewer when the platform takes fewer: 20 before build 194 |

FasterMP takes 100 marks on the map from each resource, 500 from all together. `xel_core`'s 100 hold the staff's
blips and the places: 70 places leave room for 30 blips before the farthest places are cut. XEL's other resources
draw their own marks, from their own 100:

| Resource | Marks | When |
|---|---|---|
| [`xel_farm`](../../addons/xel_farm.md) | 20 | The points of a job in hand |
| [`xel_delivery`](../../addons/xel_delivery.md) | `most`, 6 | The places of a round |
| [`xel_school`](../../addons/xel_school.md) | 1 | The next point of a driving test |
| [`xel_taxi`](../../addons/xel_taxi.md) | 1 | Where the driver goes |

With many blips made in `/admin`, lower `blips.max` so that they all fit with the places.

### markers

A mark on the ground where a place is. It needs FasterMP build 193; before that, nothing is drawn and the prompt on the screen does its work.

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
| `characters.scene` | table or `false` | a rooftop | Where someone choosing a character stands, and the still camera on them: `characters.scene.at` (`{ x, y, z }`), `characters.scene.heading` (degrees), and the camera: `characters.scene.camera.distance` (metres in front), `characters.scene.camera.height` (below them when negative), `characters.scene.camera.side` (positive: they stand right of the middle) and `characters.scene.camera.fov`. `false`: where they are, with the game's camera |
| `characters.skyCamera` | boolean | `true` | A character who is more than 60 metres away is reached through the clouds, with the game's own camera. Closer, they are there at once. `false`: a black screen, in one cut |
| `characters.scene.lastPlace` | boolean | `true` | The scene is where the character in front was last: the first of the list, or the one just left with `/logout`. Playing them is then immediate. `characters.scene.at` is for a new player. `false`: always at `characters.scene.at` |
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
| `needs.deadly` | boolean | `true` | At zero, hunger or thirst hurts each minute; `false`: it only warns them. Needs the resource `xel_vitals` |
| `needs.hurt` | number | `5` | Percent of their most health lost each minute at zero (1 to 100) |
| `needs.least` | number | `30` | It never takes them below this percent of their health. `0`: until they collapse |
| `needs.remind` | number | `10` | Minutes between two reminders at zero. `0`: they are told once |

Players are warned below 20, and at zero.

### death

| Setting | Type | Default | What it does |
|---|---|---|---|
| `death.enabled` | boolean | `true` | Someone who dies stays down until somebody helps, or until they give up. `false`: the game's own respawn. Then there is nobody to rescue, no bill, and no call to the ambulance |
| `death.seconds` | number | `180` | How long before they may give up and go to the hospital. 600 at most: after 10 minutes FasterMP gets people up by itself |
| `death.fee` | number | `500` | What that costs. If they have less, all they have. Getting up without help in any other way costs the same: only a rescue, `/revive` or a script's revive is free |
| `death.account` | string | `"bank"` | Where it is taken |
| `death.loseItems` | boolean | `false` | `true`: giving up empties their pockets. Being rescued doesn't |
| `death.rejoinDead` | boolean | `true` | Someone who leaves while down comes back down, and the wait starts again. `false`: they come back on their feet |

They wake up at the nearest [`hospital`](../places.md#hospital) place. Without one, where they lie.

## Money

### money

| Setting | Type | Default | What it does |
|---|---|---|---|
| `money.max` | number | `1000000000000` | The most an account can hold |
| `money.keepDays` | number | `60` | Days the list of money movements is kept. `0`: for ever |
| `money.giveDistance` | number | `5` | Metres, to hand over cash or items |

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
| `inventory.slots` | number | `30` | Slots of a character's pockets, and of a stash that doesn't say |
| `inventory.maxWeight` | number | `30000` | Grams they can carry |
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
| `vehicles.plate` | string | `"AAA 000"` | The shape of plates: each `A` becomes a letter, each `0` a digit. Keep it to 8 characters |
| `vehicles.onLeave` | string | `"garage"` | Where a vehicle goes when the person who took it out leaves, once nobody is in it: `"garage"` or `"impound"`. A restart of the server counts too |
| `vehicles.impoundFee` | number | `500` | What the impound asks, unless a script says otherwise |

Each person can have one vehicle out at a time. That is the platform's rule, not a setting.

### weapons

| Setting | Type | Default | What it does |
|---|---|---|---|
| `weapons.enforce` | boolean | `true` | A hit with a weapon that isn't in the attacker's pockets does nothing. The game itself gives weapons away, and a changed game could do the same: this is what makes weapon items worth something |
| `weapons.blockUnknown` | boolean | `false` | `true`: also cancels bullets from weapons this server has no item for |
| `weapons.wheel` | boolean | `false` | `true`: every weapon in the pockets is in the game's weapon wheel, also after joining, and none that isn't: one that goes into a bag, a trunk or to somebody else leaves it. A [small one](weapons.md) may still be seen there, and leaves the hand at once. A [melee one](weapons.md), such as a bat, isn't put in the wheel: it comes to the hand when used. FasterMP p11.201 can add one only by putting it in the hand for a moment; a later FasterMP (with `select_weapon`, and a player's game that has it) adds it without, and empties the hand without a spare weapon. `false`: a weapon enters the wheel when it is first used |
