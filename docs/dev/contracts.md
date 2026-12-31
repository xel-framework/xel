# Internal contracts

How the pieces of XEL talk to each other. Script authors don't need this page: they use the
[SDK](../xel_core/server/functions.md). It is for people changing the core, the page or the SDK itself.

The platform: build 192 or later. A resource is one sandboxed
Luau VM per side. Most of what is below is events. On build 196 and later, resources of one side can also call
functions another provides (`provide` and `call`): synchronous, JSON copies, no waiting inside, at most 8 calls
inside each other. The SDK uses them for its calls to the core (section 1).

- Server `emit(name, ...)` reaches every server resource, in order, after the running handler. Players can't send these.
- Server `net.emit(id, name, ...)` reaches every client resource of that player.
- Client `net.emit(name, ...)` reaches every server resource. It is untrusted.
- Client `emit` stays in its own VM.

## 1. SDK to core (server)

| Event | Arguments | Meaning |
|---|---|---|
| `xel:rpc` | `resource, id, method, ...` | Call a core method. |
| `xel:rpc:<resource>` | `id, ok, ...` | The answer. `ok` false: the next value is the reason (a short code). |
| `xel:hello` | `resource` | A resource started and wants the current state. |

With the platform's calls between resources, the SDK asks first `call("xel_core", "rpc", resource, id, method, ...)`:

| Answer | Meaning |
|---|---|
| `"done", changes, ok, ...` | The method ended without waiting. `ok, ...` is what `xel:rpc:<resource>` would carry. `changes` is the list `{source, key, value, number}` of what it changed in the players' mirrors; the same changes still come as `xel:playerUpdated`. |
| `"later"` | The method waits (the database, a player's game). The answer comes as `xel:rpc:<resource>`. |
| `nil, why` | The call didn't go through: no such name (an older core), the core isn't running, 8 calls inside each other, a value that can't be passed, or an answer too big to come back. The SDK then calls `call("xel_core", "rpc.resend", resource, id)`: `true` when the core had answered that id and sends the answer again as `xel:rpc:<resource>`; else it sends `xel:rpc`. A method never runs twice. |

The core itself keeps to the events for its own copy of the SDK.
| `xel:sync:<resource>` | `version, players, shared` | The answer: every loaded player, and the shared data. |
| `xel:ready` | `version` | The core (re)started. Resources send `xel:hello` and their registrations again. |

## 2. Core to everyone (server)

`data` is the player mirror (section 4).

| Event | Arguments |
|---|---|
| `xel:playerLoaded` | `src, data` |
| `xel:playerUnloaded` | `src, data, reason` (`left`, `logout`) |
| `xel:playerUpdated` | `src, key, value, number` (one key of the mirror, whole value; `number` grows with each change, so that a mirror that has a newer value from a direct call keeps it) |
| `xel:sharedUpdated` | `key, value` |
| `xel:moneyChanged` | `src, account, balance, delta, reason` |
| `xel:jobChanged` / `xel:gangChanged` | `src, new, old` |
| `xel:itemUsed` | `src, {name, slot, count, metadata}` |
| `xel:placeUsed` | `src, place` |
| `xel:zoneChanged` | `name, shape` (`{kind = "poly", points, bottom, top}`, `{kind = "sphere", x, y, z, radius}`, or false: no zone has that name now) |
| `xel:jobAction` | `src, resource, name, target?, from?`: an action was chosen, in the job menu or on the game's targeting; only `resource`'s SDK runs it. `target`: a player's number, or `{kind, car?, npc?, model?, x, y, z}` `from`: the list it was chosen in, `person`, `jobmenu` or `actions` |
| `xel:actionBack` | `src, from, action, target?`: one step back from the first menu of an action, `action` being `resource/name`; the core shows the list `from` again, on its row |
| `xel:playerDown` / `xel:playerRevived` | `src, {killer?, weapon}` / `src` |
| `xel:vehicleEntered` / `xel:vehicleLeft` | `src, vehicle, isDriver` / `src, vehicle` |
| `xel:vehicleStored` | `src, vehicle`: put away once everyone was out |
| `xel:vehicleParked` | `vehicle`: it stands in the street with nobody to answer for it, just left or after a restart. Its `object` is new |
| `xel:weaponBlocked` | `src, target, weaponHash` |

## 3. Core to client

| Event | Arguments |
|---|---|
| `xel:client:load` | `data` (public mirror), `shared` |
| `xel:client:update` | `key, value` |
| `xel:client:shared` | `key, value` (jobs, gangs or items added while running) |
| `xel:client:unload` | |

`xel:client:alone` with `true` hides whoever stands at a place within 5 metres of the player, for a screen that shows
them from near; `false` brings them back.

`xel:client:vehicle` with a table (`{fuel = 62}`) says what the server knows of the vehicle a player sits in: `odometer`
comes from the core, the rest from scripts through `vehicleHud`. `client/drive.luau` keeps the fields it knows. Without a word
on `fuel`, or with `"game"`, it reads the game's own gauge.

`xel_fuel:read` with a car's number asks the game of who paid at a pump of the game's what that car's gauge says; it answers
with the same event, the number and a share from 0 to 1. Without a payment the answer counts for nothing.

`xel:body:freeze` with `true` keeps the player's walking and fighting from the game, and `false` gives them back
(`/freeze`). `xel:client:run` with a command's name runs it in the player's game as if typed: a tool of another
resource chosen in `/admin`. Only a name of letters, digits, `-` and `_` is run.

`xel:jobmenu` (client to server, no arguments) says that the key of the job menu went down. The server finds the
lines, shows them and picks the nearest player itself: anything else the game sends with it is ignored.

`xel:client:actions` (server to client, only with `Config.interaction = "native"`) lists the actions that aren't done
to nobody: `{id, label, icon, kind, jobs, types, grade, reach, model?, zone?, npc?, car?}`, never the function. Sent
with the character, and again a moment after an action is registered or removed. `client/interaction.luau` puts on
the platform's `target` those of the player's job, grade and duty, if the platform has it. `xel:target` (client to
server) with `id, what` says one was picked; `server/interaction.luau` checks it all again before `xel:jobAction`.

`xel:client:zone` (server to client) has the marks of a zone drawn on the ground for a member of the staff: `{points}` or
`{x, y, z, radius}`, and false for none.

`xel:client:again` tells every game that the core has started: each says hello (`xel:hello:player`) again.

`xel:client:again:<resource>` tells every game that the server half of that resource has started. What a client script gives to
[`XEL.onStart`](../xel_core/client/functions.md#onstart) runs again.

The game's own food in the hand (`server/meals.luau`, `client/meals.luau`). Client to server: `xel:meal:able` (this game can hold
it), `xel:meal:held` with `id, true, false or "busy"`, `xel:meal:taken` with the thing that came to the hand from elsewhere,
`xel:meal:away` (it was put away as asked) and `xel:meal:done` (the hand is empty). Server to client: `xel:meal:hold` with
`id, thing, way` and `xel:meal:put` with the thing. An item goes only once it is held; a thing becomes one only for a
payment of at least its `price`.

`xel:client:hello` (client to server) asks for `xel:client:load` again, for a client resource that started late.

`xel:client:init` has `language`, the core's `locale`.

In the player's game, `call("xel_core", "loadingScreen", up, quiet, arrive)` is for a loading screen of another resource
([`xel_loading`](../addons/xel_loading.md), or [one of your own](../addons/xel_loading.md#your-own-loading-screen)): `true` says it is up, and the core leaves it the mouse and keyboard for 3
seconds; `false` says it is gone, and the core takes them back now; `nil` only asks. With `quiet`, the
camera waits that many metres (1000 at most) above its place while the screen is up, out of hearing of the street: give
`0` just before the picture shows. With `arrive` too, once, the camera comes down from above in one shot of that many
milliseconds (10000 at most), and the list waits out of sight until it is there; `false` cuts it short. The answer: `{joined, language,
accent}`, `joined` true once the world was in sight since joining (the character list in its scene, or the character
where they play).

In the player's game, `call("xel_core", "inventoryScreen", name)` says that the resource `name` draws the inventory, for 3
seconds; `{ pad = true }` after it, that it knows a controller too. `xel:client:inventory` then goes to it with `call(name, "showInventory", view)`, and comes to the core's own page if
that doesn't answer `true`. `inventoryAct` brings back what the player did, and `call(name, "closeInventory")` takes its page off.
The key of the inventory, while that page is up, asks `call(name, "inventoryKey")`: `true` keeps it open, anything else closes it.
A notice goes to `call(name, "inventoryNotice", {text, type, title})` while its page is up, and to the core's own when that doesn't answer `true`.
A page of your own that shows items can have the server's own pictures: `call("xel_core", "itemImages", names)` gives
`{name = file}` and a number that changes when they do, `call("xel_core", "itemImage", file, part)` a part of a file in base64 and how many
there are. `ui/pictures.js` does the rest, and `xel_wheel` has a copy of it. The files are in `xel_images`: a page can't read those of
another resource, so they go from script to script inside the player's game, never over the network.

`call("xel_core", "glass", name, on)` puts the game out of focus, under the core's HUD: the game blurs itself where the platform has that effect, else the core's page draws it (`client/glass.luau`, `ui/glass.js`). The page
a player acts in is above every other, so what must stay sharp over the blur has to be drawn by the core.
See [an inventory of your own look](../xel_core/client/functions.md#an-inventory-of-your-own-look).

## 4. The player mirror

```
source, name, charId, citizenid, firstname, lastname, fullname, dob, sex, nationality,
group,
job  = { name, label, type, onDuty, grade = { level, name, label, salary, isBoss } },
gang = { name, label, grade = { level, name, label, isBoss } },
money = { cash, bank, dirty },
metadata = { hunger, thirst, isDead, ... },
items = { [itemName] = count } -- pockets, and what is in the bag on them but for weapons, things to wear and bags
```

## Commands

| Event, between server resources | Arguments | |
|---|---|---|
| `xel:command` | `name, permission or false, group or false` | The SDK says it for each command it registers |
| `xel:commands` | | Asks every resource to say them again. `xel_chat` does when it starts |

## 5. Interface requests (any server resource to the xel_core client)

The SDK wraps these: `player:menu`, `player:input`, `player:confirm`, `player:notify`, `player:progress`.

| Event | Direction | Arguments |
|---|---|---|
| `xel:ui:notify` | to client | `{text, type, title?, ms?}` |
| `xel:ui:menu` | to client | `requestId, def`. With `back` (another menu led here), `hold`, and `near`, `reach` for a menu of a place |
| `xel:ui:dialog` | to client | `requestId, def` |
| `xel:ui:progress` | to client | `requestId, {label, ms, cancel}` |
| `xel:ui:close` | to client | `requestId` |
| `xel:ui:result` | to server | `requestId, value` (nil or false: closed; `"back"`: one step back from a menu) |

`XEL.ask` and `player:ask` go to the client side of their own resource, not to the core's, and come back the same way:

| Event | Direction | Arguments |
|---|---|---|
| `xel:ask:<resource>` | to client | `requestId, {name, data?}` |
| `xel:ui:result` | to server | `requestId, true, ...` with what the function returned, or `requestId, false, reason` |

They are on no screen: they end no menu, and no `xel:ui:close` is sent when the time is up.

## 6. The page (`resources/xel_core/ui`)

One transparent page over the game, full window. Plain HTML, CSS and JS: no build step, no CDN, no
remote font or image. Opened with `SendNUIMessage(message)`; answers with
`fetch('/route', {method:'POST', body: JSON.stringify(...)})`, which returns JSON `{ok, error?}`.

### Messages to the page (`event.data.action`)

| action | Fields |
|---|---|
| `init` | `locale` (flat string table, the keys of `DEFAULT_STRINGS` in `main.js`), `currency` (`"$"`), `keys = {inventory, interact, hud, cancel}`, `theme?` (below), `hudMode?` (`auto`, `always`, `off`), `inventoryLayout?` (`stacked`, `belt`, `sides`), `safeZone?` (0 to 1), `hudShift?` (px at 1080 lines), `drive?` (`Config.speedometer`), `customize?` (false: no edit mode), `ui?` (what this player chose, below). It may come again at any time: what is open stays open. |
| `hud` | A patch: only changed fields. `visible, id, fullname, job, grade, onDuty, gang, cash, bank, dirty, hunger, thirst, health?` (needs from 0 to 100, 100 is full; `health` only with `xel_vitals`), `peek` (true while the player holds the show key), `along` (true while the game's own HUD shows: the same, without the player's number) |
| `drive` | What the HUD shows in a vehicle. A patch: `open, kind` (`car`, `boat`, `air`, `pedal`), `speed` (km/h), `body` and `fuel` (0 to 100), `odometer` (km), `height` (m), `headlights, beams, locked, engine, belt, peek` (booleans), `indicators` (`off`, `left`, `right`, `hazard`), `rpm` (0 to 1), `gear`. `false` for a number: not known, not shown. The speed comes ten times a second at most, and only when it changes |
| `glass` | `photo, first, last`: a picture of the game, in parts. Or `on, health, stamina`: drawn out of focus, with the two bars of the game that it covers |
| `pictures` | The server's own pictures of items may have changed: the page forgets those it has and asks again (`itemImages`) |
| `notify` | `text, type` (`info`, `success`, `warning`, `error`), `title?`, `ms` |
| `prompt` | `visible, key, text` |
| `task` | `open, title, text?, note?, done?, count?, seconds?`: the work in hand of another resource, under the money |
| `worldLabels` | `list` (texts): the names over points of the world, in this order. Sent again when it changes |
| `worldLabelsAt` | `at`: three numbers for each of `list`, up to thirty times a second and only when they change: from the middle of the screen in half-heights, right and up, then how solid from 0 to 1 (0: not shown) |
| `characters` | `open, max, canDelete, canLook?, onlyMade?, list = [{citizenid, fullname, dob, sex, job, cash, bank, lastPlayed}], models = {m:[{id,label,made?}], f:[{id,label,made?}]}`. `canLook`: `xel_character` runs, a look can be changed from the list. `onlyMade`: only the looks with `made` are offered |
| `charactersError` | `text` |
| `inventory` | `open, player = Inv, other = Inv or null, bag = Inv or null (the bag they carry, while `other` is something else), nearby = [{id, name}], drop` (true: things can be dropped on the ground), `free` (true: the player walks meanwhile, so the page has the pointer and no keys). Sent again on each change. |
| `menu` | `open, id, title, subtitle?, back, free, pad, items = [{label, description?, right?, disabled?, icon?, blip?, item?}]`. `item`: a thing the server has a picture of its own for. `icon` is a name from `icons.js` (`ICONS` or `ART`). `blip` is a map icon's name: its picture is cut out of `blips.webp`, and `blips.js` says which is whose (both made by `tools/blips.mjs`). `back`: there is a menu before. `free`: the player walks about meanwhile, so the page has no focus and takes none. `pad`: a controller is in use. |
| `edit` | `open, scene` (`inventory`, `hud`, `map`): the player arranges their screen (`edit.js`). `map`: the blips there are; `options`: the tabs of other resources, `{{owner, title, fields}}` (`client/options.luau`) |
| `typed` | `text?, keys?, pad?, free?`. What the Luau side read from the keyboard for the page. Ignored while the page has the keyboard itself, unless `free`. `keys`: `up, down, left, right, home, end, delete, tab, page_up, page_down, accept, back, close` |
| `dialog` | `open, id, title, text?, confirm?, cancel?, fields = [Field]` (no field: a yes/no question) |
| `progress` | `open, id, label, ms, cancel`. It takes no focus: with `cancel` the page names the key `keys.cancel`, and the Luau side listens for it. |
| `death` | `visible, seconds, fee, canRespawn` |

`theme = {style, accent, surface, text, glass, radius, font, displayFont, logo, name}`, all optional; a value
that isn't valid is left out and the skin's own default in `main.css` stays.

| Field | Value |
|---|---|
| `style` | The skin: `"game"`, the game's own tiles and strips, or `"glass"`, smoked rose glass. `DEFAULT_STYLE` in `main.js` says which one comes without it. |
| `accent`, `surface`, `text` | `"#rrggbb"`. In `game`, `surface` is the colour of the title bars and strips. Text on the accent is chosen by contrast; a `text` that can't be read on the surface is replaced. |
| `glass` | How solid the panels are, 0 to 1 (0.72). |
| `radius` | Corners of the cards, 0 to 40 px at 1080 lines (`game` 0, `glass` 26). |
| `font` | A font installed on the player's machine, by name. |
| `displayFont` | The font of the money, a file in the page's folder: `"fonts/mine.woff2"`. |
| `logo`, `name` | The server's, shown when choosing a character. `logo` is a file in the page's folder. |

Files named here also go in `files` of `resource.toml`.

The HUD carries the game's own on, at its places and measures: hunger and thirst under the game's three bars,
money and job at the top right. In `auto` nothing shows at rest. A change of bank, cash or dirty money shows
that line and the difference for 6 s, a change of job or duty shows the job for 6 s, and a need shows for 4 s
when it goes up and for as long as it is under 25. Values sent while `visible` is false are not news. `peek`
shows everything, and the player's id. `safeZone` is the game's own setting: it moves the HUD, the prompt and
the notifications inwards, by a tenth of the height at 1. `hudShift` moves only the money down.

`Inv = {id, label, slots, weight, maxWeight, items = [{slot, name, label, count, weight, description, usable, metadata, kind?, drawn?, held?}]}` (weights in grams, an item's for the whole stack). `id` is only good to tell one container from another, and `metadata` has what the page shows and nothing else. `held`: a weapon in their hand, which using puts away.
`kind` is `food`, `drink`, `care`, `weapon`, `gear` or `other`; without it the page tells it from the item's name, as it
does the picture (`ITEM_WORDS` in `icons.js`).
`Field = {name, label, type: "text"|"number"|"select"|"check", required?, min?, max?, placeholder?, default?, options?: [{value, label}]}`.

`ui = {layout?, at?, fade?, show?, status?, drive?, map?, options?}`: `at = {piece: [x, y, size]}`, x and y from 0 to 1 of the free room (1: at the right or
lower edge), size 0.6 to 1.5; `fade = {piece: 20 to 100}`; `show = {piece: "auto" | "always" | "never"}`; `status = {look: "bars" | "rings",
row, health, colours = {health, hunger, thirst}}`; `drive = {style, unit}`. `options = {[resource] = {[id] = number or boolean}}`: what they chose in the tabs of other resources. The pieces are `pockets, container, card, status, money, drive,
prompt, notes, news`. What is left out is as the server has it. The server cleans what it keeps (`server/ui.luau`), the page
cleans what it gets (`clean` in `edit.js`): a new choice goes in both.

### Routes from the page

| Route | Body |
|---|---|
| `ready` | `{}` once the listeners are in place |
| `characterSelect` | `{citizenid, look?}`. `look = true`: **Change look**, the character screen opens once they stand in the city |
| `characterDelete` | `{citizenid}` |
| `characterCreate` | `{firstname, lastname, dob: "YYYY-MM-DD", sex: "m"|"f", nationality, model}` |
| `inventoryMove` | `{from: "player"|"other", fromSlot, to: "player"|"other", toSlot, count}`. `toSlot` 0, to the other side: wherever it fits |
| `itemImages` | `{names}`, up to 100 items. Answers `{files = {name = file}}`, those that have a picture of the server's own |
| `itemImage` | `{file, part}`. Answers `{text, parts}`: that part of the file in base64, and how many there are. `text` false: this game doesn't have it. Nothing: not now |
| `itemImageBad` | `{file}`: it doesn't show. The server's console says so once |
| `inventoryUse` | `{slot}` |
| `inventoryGive` | `{slot, count, target}` |
| `inventoryDestroy` | `{slot, count}` |
| `inventoryDrop` | `{slot, count}`: on the ground where they stand |
| `inventoryClose` | `{}` |
| `inventoryKeys` | `{on}`: with `free`, the field of an amount needs the keyboard, or no longer does |
| `editOpen` | `{scene}`: the gear of the pockets |
| `editSave` | `{ui}`: what they chose, as above |
| `editOptions` | `{options}`: what they try in the tabs of other resources, `{[resource] = {[id] = value}}`, before it is kept |
| `editClose` | `{}` |
| `menuSelect` | `{id, index}` (from 1) |
| `menuBack` | `{id}`: one step back |
| `menuClose`, `dialogClose` | `{id}` |
| `progressCancel` | `{id}`, only when the cancel key is pressed while a screen of the page has the keyboard |
| `dialogSubmit` | `{id, values}` |
| `respawn` | `{}` |

The page also receives the platform's controller messages (`{type, action}`, see `ui/main.js`), whose `action` is one of `up, down, left, right, accept, back,
secondary, tertiary` while it has focus.

**The page never calls `window.focus()`.** `document.hasFocus()` then says it has the keyboard when it hasn't, and the
keys of `typed` are lost.

A menu that isn't held has no focus: `client/keys.luau` reads its keys, and keeps from the game only what they would do
there. To the game Enter is A, Backspace is B and the arrows are the D-pad, so `input.hide_pad` hides those. Escape is
the button of the game's own menu, which can't be hidden: `input.block` blocks what it does. Without these two
functions, on an old version of the platform, every menu is held. The same file keeps the pause menu away from Escape for whatever any resource has open.
