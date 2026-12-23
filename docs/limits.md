# Platform limits

What the platform doesn't let a script do today, and what XEL does about it. The platform moves fast, and several of these are
being worked on there. This page is about build 197 (release p11.202), the oldest XEL runs on.

| What isn't possible | What XEL does |
|---|---|
| **A call that changes something and answers at once** | A script can [ask the core directly](getting-started/scripting.md#without-the-sdk), but such a call can't wait for the database. What changes something goes through the SDK, and answers within 10 seconds |
| **Dressing any body** | Only the two main characters of the game can be dressed. The other looks keep the clothes they came with |
| **Listing the parts and paints of a car** | A script can fit them (build 194), but not ask which ones a model takes, or which colour a paint is. [`xel_mechanic`](addons/xel_mechanic.md) has a list made from the game's names, and notices what a model refuses |
| **Reading the revs, the gear, or whether the engine runs** | The [speedometer](xel_core/speedometer.md) shows the speed instead, measured from the way the player goes |
| **Hiding the game's mini-map** | A full screen can ask XEL's HUD to [go away](xel_core/client/functions.md#a-screen-of-your-own), not the game's |
| **Plates on cars** | Plates are in the papers: menus, `/vehicleinfo`, scripts |
| **Two vehicles out for one person** | When a script gives a player another car, the platform takes the empty one before away. XEL sends it back to its garage |
| **Reading a player's health on the server** | The server knows "down" and "not down", because the player's game says so. It can ask for full health, not read it |
| **Trusting who hurt whom** | The player's own game reports it. XEL passes it on as a hint |
| **More than one page per resource**, or adding to another resource's page | Menus and forms from the server, so that most scripts need no page |
| **Being hurt by the people of the game** | The platform stops the blows of passers-by while you are on a server. Falls, crashes and other players do hurt |
| **Places that show from afar on the map** | Zoomed out, every icon of a script is a small square: the platform gives them all the same [style](xel_core/blips.md#zooming-out) |
| **More than 100 marks on the map from one resource** (500 from all together; 20 before build 194) | XEL shows the staff's [blips](xel_core/blips.md#blips-made-in-game) first, then the nearest places, 70 unless you change [`blips.max`](xel_core/configuration/main.md#blips), 100 in all at most |
| **Noclip keys that follow the keyboard** | The platform's noclip reads the letters W, A, S and D, not the keys in their places: on a French (AZERTY) keyboard forward is the key marked W, and Z does nothing. A script can't read a key by its place. [`/noclip`](xel_core/commands.md#noclip) says so, and only counts Space and Ctrl to tell whether noclip is stuck |
| **The made body and face of a character, seen by the others** | On p11.202, a look made to measure (the character creator) shows only in its own player's game. The others see the plain body and face of the model, and some of the clothes may stay the model's own. It is the platform's to fix: the clothes are corrected in its code since, not released yet; the body and face are being worked on |
| **Names of characters** over heads and in the player list | Those are the platform's and show the name people have there. XEL shows the character's name in its chat, menus and messages |

## Limits worth knowing as an author

| | |
|---|---|
| A question from the game (`XEL.callback`) | 15 seconds to answer |
| Events and commands a player may send | 60 at once, then 20 a second. The rest is dropped |
| A message to the page, so a menu | 32 KB |
| One run of a script on the server | Half a second, then it is stopped. Waiting doesn't count |
| What one resource sends to players (scripts, page, pictures) | 6 MB |
| Vehicles and objects made for one player | 16 |

They are the platform's.

## Limits of XEL itself, for now

- Phones are items without a use. Scripts can give them one.
- Owned cars don't lock yet: anyone can get in, though without a [key](addons/xel_keys.md) the engine stays off. The platform can lock one since
  build 197 (`car_lock`), and only the showroom uses it so far.
- There is no housing. The only phone is the game's own, with [the bank's app](addons/xel_banking.md#an-app-in-the-games-phone) in it: no calls or
  messages between characters.
- Handcuffs and ropes hold someone still as `/freeze` does: their own game keeps the controls from them, the server can't
  move them itself. What their game lets through anyway hurts nobody: the core cancels every hit of someone with the
  `cuffed` mark but a car's, and empties their hand when the mark comes. There is no pose of hands behind the back yet:
  [`Config.gestures`](addons/xel_jobs.md#gestures) uses names from the public list, not seen with handcuffs in the game.
- [`/escort`](addons/xel_jobs.md#escort) on build 196: there is no way to hang one player on another, so the led person's
  own game moves them a step from the officer ten times a second. Others see them slide along, a little behind, without
  walking; on stairs and slopes they may drop a little each step. After build 196, the platform's `attach_player` does it for
  every game and XEL uses it by itself. Neither has been watched in the game yet. They don't stop someone who was handcuffed at the wheel from driving. The way out of a vehicle is
  blocked for them too, but whether the game heeds that [isn't known yet](addons/xel_jobs.md#handcuffs).
- Where the platform has them (`cuff`, `seat_put`, `seat_leave`), the server handcuffs and seats people through the platform. It is still
  the player's own game that does it: the server looks where they sit, and can't look at their hands.
