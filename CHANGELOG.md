# Changelog

## Unreleased

Waits for a version of FasterMP (the new name of sixm) that can make people (`skin.make`).

- `xel_character`: the character screen. 213 faces, skin tones, hair, eyebrows, beards and their colours, make-up, body, tattoos and an
  outfit, chosen with the mouse from pictures. `/face` opens it again for staff.
- A new look, "Your own face", first in the list. Players whose FasterMP can't make one don't see it.
- Prompts and the death screen show the controller's button (`pad.*`) while a controller is in use, and the key
  again once the keyboard is used.
- The character list is a scene: someone choosing stands at `characters.scene` (a rooftop; `/startspot` sets it in
  game) under a still camera, behind a loading screen while they are moved. The character pointed at stands there
  as a person of its own (`peds.place`), so going through the list changes no model; Play changes it once.
- A character keeps the same clothes and face: the key of the look (`skin.preset`) is saved with them
  (`xel_characters.preset`) and given back on each spawn, in the list and with `/ped`.
- A new character picks a style and a person of that style, and spawns as that very person.
- `/logout` takes `characters.logoutSeconds` standing still (a step stops it), never in a car or within
  `characters.fightSeconds` of a hit; then `characters.switchSeconds` before playing again.
- `player:progress` takes `stop`, a function: the bar goes at once when it gives true.
- Joining in a car: out of it first (`seat.leave`), as moves with the game's own car are cancelled.
- Joining and pressing Play are quicker and quiet: every move XEL makes is one cut, never the game's sky camera.
- With `characters.isolate`, a new player starts in a world of their own (`set_join_zone`), and joins the others only
  once their spawn is done: nobody sees them stand where the game put them, move or change their look.
- The new-character form dresses the person picked: "Their own" clothes, or "Choose" a top, jacket, trousers or
  skirt, shoes, hat and glasses from `xel_clothing`'s catalogue (its `creator` parts), free. Saved with the
  character and put on at each spawn and in the list. `xel_clothing` dresses any model now.
- Fixed: after `restart xel_core` with only a setting of the server changed, players already there were left without their character, or with an old list, until they joined again.

## 0.4.1

- An owned vehicle keeps its colour and its parts each time it comes out (sixm build 193).
- Ready for PostgreSQL, for the version of sixm that will have it. Nothing changes on SQLite.

## 0.4.0

For sixm build 193. On build 192 XEL works as before, without what is new there.

New with build 193:

- A weapon leaves the hand when its item leaves the pockets, and when the player changes character.
- Handcuffs keep the player from aiming and fighting, not only from using things. They can still walk, and chat.
- Places have a mark on the ground, and shops and dealerships someone who stands there. `/place` has a setting for who.
- `xel_clothing`: a clothes shop. About 4,000 pieces, tried on at once and paid at the end, for the new look "Your own clothes".
- `/dv` with a radius also takes the game's own traffic and parked cars away.
- Any resource can ask the core about a player with `call("xel_core", "getPlayer", source)`, without the SDK.

On every version of sixm:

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
- **Map:** the game's own icons, by name, for when sixm lets scripts choose them.
- `/kill`, `/openinv me`, and a call to 911 also reaches its caller when they are on duty.

## 0.1.0

The first version. For build 192 of sixm. Tested on a real sixm server with scripted players, and played in the game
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
