# Changelog

## Unreleased

Waits for a version of FasterMP that can make people (`skin.make`).

- `xel_emotes`: 1,982 gestures instead of 337: talking with the hands, greetings and other things two people do, sports,
  eating and drinking, machines, jobs, cars, drunk, hurt, scared, held up. The names you know haven't changed. Big groups
  open on their parts, a search takes several words, and a wave is done once instead of again and again. The names come
  from a public list: some 390 were tried in the game. They hold still until FasterMP [plays them](https://github.com/traidy2222/FasterMP/pull/638).
- `xel_character`: the character screen. 213 faces, skin tones, hair, eyebrows, beards and their colours, make-up, body, tattoos and an
  outfit, chosen with the mouse from pictures. `/face` opens it again for staff.
- A new look, "Your own face", first in the list. Players whose FasterMP can't make one don't see it.
- **Menus don't stop the player any more.** They walk, drive, look around, talk and write in the chat meanwhile; only the
  menu's own keys are kept from the game. `hold = true` in `player:menu` keeps them there with the mouse, as before. A menu
  of a place closes when they walk away from it (`near`, `reach`). Needs FasterMP build 193.
- **One step back in menus:** Backspace, or B on a controller, goes to the menu before, on the row they came from. Escape
  closes everything. Scripts whose menus are in loops have it without a change; `back` is for the others.
  See [menus in menus](docs/xel_core/interface.md#menus-in-menus).
- Going back works in the garage's impound, the staff of a company and the jobs of `/admin` too.
- An arrow held down in a menu goes on by itself.
- Fixed: the page could believe it had the keyboard and ignore the keys.
- Fixed: without the page, a script whose menu closed because the player went down waited for 15 minutes.
- Prompts and the death screen show the controller's button (`pad.*`) while a controller is in use, and the key
  again once the keyboard is used.
- The character list is a scene: someone choosing stands where the character in front was last, or at
  `characters.scene` (a rooftop; `/startspot` sets it in game) for a new player, under a still camera, behind a loading screen while they are moved. The character pointed at stands there
  as a person of its own (`peds.place`), so going through the list changes no model; Play changes it once.
- Playing the character in front is immediate. One who is somewhere else is reached through the clouds, with the
  game's own camera, instead of a black screen with a spinner. `characters.skyCamera = false`: a black screen.
- A character keeps the same clothes and face: the key of the look (`skin.preset`) is saved with them
  (`xel_characters.preset`) and given back on each spawn, in the list and with `/ped`.
- A new character picks a style and a person of that style, and spawns as that very person.
- `/logout` is never possible in a car or within `characters.fightSeconds` of a hit. A server can make it take
  `characters.logoutSeconds` standing still (a step stops it, `characters.logoutBar` shows it), and wait
  `characters.switchSeconds` before playing again.
- `player:progress` takes `stop`, a function: the bar goes at once when it gives true.
- Joining in a car: out of it first (`seat.leave`), as moves with the game's own car are cancelled.
- Joining is quicker and quiet: that move is one cut.
- `/wp`: staff go to the waypoint on their map. `/repair`: the vehicle they drive, as new.
- Blips in `/admin`: staff put marks on the map with the game's own icons, chosen by their pictures, in the game's
  colours, for everyone or one job. They show on the whole map and do nothing else. Scripts make the same with
  `mapOnly = true` in a place type, and a menu row can show a map icon (`blip`).
- The map takes 100 marks on FasterMP build 195 (20 before): blips first, then the nearest places.
- `/admin` in parts: Me, Players, Vehicles, Map, World, Server and Other tools, each line with an icon and the parts
  with a word on what is in them. New in it: finding a player, the nearest first, money, pockets (take an item, empty
  them) and work of one player in parts of their own, a kick, vehicles chosen from a list or found by a word, spawn
  points, the time, weather, traffic and wanted levels for everyone, the staff log, and the staff commands of other
  resources.
- `/freeze` keeps someone where they stand, `/dm` sends them a word from the staff. Moderators have both.
- Answers to staff commands, and the staff log, are in the server's language.
- Fixed: announcements had "announce" for a title.
- The arrows choose a character as they go, and a click on the list counts as soon as it is pressed.
- Fixed: the people who stand at shops were missing after the character list.
- Fixed: a menu opened from the pockets was under them.
- With `characters.isolate`, a new player starts in a world of their own (`set_join_zone`), and joins the others only
  once their spawn is done: nobody sees them stand where the game put them, move or change their look.
- Fixed: after `restart xel_core` with only a setting of the server changed, players already there were left without their character, or with an old list, until they joined again.
- Documentation: 1,539 [blips](docs/xel_core/blips.md) of the game, each with its picture, 497 with their name, to search and copy, and why some shrink to a square when you zoom out.

- Places have a [colour](docs/xel_core/blips.md#colours) on the map: `colour` in `registerPlaceType`, or `/place set <number> colour green`.
  Banks are green and garages teal. Blips without a pin are no longer black. After build 194 of FasterMP.
- A speedometer in the HUD, beside the mini-map: speed, fuel with `xel_fuel`, lights, damage, and the way an owned vehicle has gone. Two
  looks and two places (`speedometer` in the configuration). `call("xel_core", "vehicleHud", source, values)` puts something of your own on it.
- The papers of a vehicle have an `odometer`, in metres.

New scripts for everyday roleplay, each in a folder of its own, to take or leave:

- `xel_id`: the ID card, drawn as a card with the character's face, and a paper for each licence. New characters are born with one.
- `xel_school`: a driving school. The theory test on a tablet, with 40 questions, then a driving test for cars, motorbikes and trucks.
- `xel_fuel`: tanks that driving empties, pumps and jerrycans, for any vehicle, stolen ones too.
- `xel_keys`: only those with a key start a vehicle, and keys can be lent.
- `xel_repair`: a repair kit for the road, and a workshop that pays the mechanics.
- `xel_radio`: a radio with frequencies, in the chat.
- `xel_delivery` and `xel_fishing`: two ways to earn a living that anyone can start.
- `xel_report`: players ask the staff for help, and the staff answer.
- `xel_bug`: for test servers, `/bug` keeps what is needed to fix a problem. `tools/bugs.mjs` reads them.
- `xel_ads` and `xel_dice`: adverts, dice and coins.

And in what was there:

- The creator: tattoos, each part of the body, every colour of a garment, and the clothes shop for characters made with it.
- The character list shows a character from the creator as they are.
- `/licence` knows `bike` and `truck`.

## 0.4.1

- An owned vehicle keeps its colour and its parts each time it comes out (FasterMP build 193).
- Ready for PostgreSQL, for the version of FasterMP that will have it. Nothing changes on SQLite.

## 0.4.0

For FasterMP build 193. On build 192 XEL works as before, without what is new there.

New with build 193:

- A weapon leaves the hand when its item leaves the pockets, and when the player changes character.
- Handcuffs keep the player from aiming and fighting, not only from using things. They can still walk, and chat.
- Places have a mark on the ground, and shops and dealerships someone who stands there. `/place` has a setting for who.
- `xel_clothing`: a clothes shop. About 4,000 pieces, tried on at once and paid at the end, for the new look "Your own clothes".
- `/dv` with a radius also takes the game's own traffic and parked cars away.
- Any resource can ask the core about a player with `call("xel_core", "getPlayer", source)`, without the SDK.

On every version of FasterMP:

- With the game's own map or menu open, the prompt of a place is gone and its key does nothing.
- The key of a place no longer sends the player running to the nearest wall: it is also the game's own for taking cover (needs build 193).
- `player:setModel(model)` gives a character another body.

## 0.3.1

Played through in the game with real key presses: characters, gestures, places, garage, chat, going down and the hospital.

- Menus and the inventory take the keyboard even when the browser hasn't got it, as forms already did.
- The key that opens the chat no longer lands in the line.
- The names of gestures are readable in the menu; "Hospital" has its name in French.

## 0.3.0

- **Gestures:** `xel_emotes`, 337 of them in a menu (`/emotes`), by name (`/e dance_rock_high`) or by a word. Eating and
  drinking have theirs, with the burger or the bottle in the hand.
- **Going down:** people stay on the ground, with XEL's own screen, until someone revives them or they choose the hospital. The
  game used to bring them back by itself after nine seconds. They can still write in the chat.
- **Garages:** a car goes at once, with whoever sits in it put down beside it.
- **Chat:** Ctrl+A, shift and arrows to choose a part of the line, Ctrl+C and Ctrl+X.
- **Names:** the 1,950 people and animals of the game with their hash, and `/ped` to look like one.
- Menus opened again after a choice keep their place (`at`).

## 0.2.0

What the first evening in the game asked for.

- **Menus for the staff:** `/admin`, and `/place` alone to put down, change, move and remove places without typing.
- **Vehicles:** `/car` brings any vehicle of the game; `/dv 10` clears all around you; storing or removing one puts the people
  in it down instead of waiting for them; a vehicle bought at a dealership is handed over on the spot.
- **Characters:** the look you choose is shown on your character at once; no two have the same name; Enter confirms the form;
  typing works on every opening.
- **Inventory:** what comes in and goes out shows at the bottom of the screen; weapons you had taken out are there again after
  coming back, and marked in your pockets.
- **HUD:** bosses see the company's money; your gang is under your job.
- **Chat:** held arrow keys go on by themselves, and Ctrl+V pastes.
- **Map:** the game's own icons, by name, for when FasterMP lets scripts choose them.
- `/kill`, `/openinv me`, and a call to 911 also reaches its caller when they are on duty.

## 0.1.0

The first version. For build 192 of FasterMP. Tested on a real FasterMP server with scripted players, and played in the game
for the first time on 15 December 2026: see the status in the README for what is still to be tried.

- **Chat:** `xel_chat`, speech by distance under the character's name, typed without a click.
- **Core:** characters (several per player, with a look chosen from a list), cash, bank and dirty money with a list
  of movements, jobs, gangs, salaries, staff groups with permissions, items with slots, weight and metadata,
  stashes, weapons as items, vehicles with papers, hunger and thirst, going down and the hospital, places put down in
  game, the interface with a text version for games that can't show it, 31 commands, saving that survives a killed
  server.
- **SDK:** one file per resource, calls that wait for their answer, menus, forms and progress bars without HTML.
- **Resources:** `xel_chat`, `xel_banking`, `xel_garage`, `xel_shops`, `xel_society`, `xel_jobs`, and `xel_template` to start
  from.
- **Languages:** English and French.
- **Tools:** an installer that keeps your settings, tests on a real server, this documentation.
