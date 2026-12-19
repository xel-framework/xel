# Platform limits

What FasterMP doesn't let a script do today, and what XEL does about it. FasterMP moves fast, and several of these are
being worked on there. This page is about build 193; on build 192,
clothes, marks on the ground, people at places, icons on the map and taking weapons back are missing too.

| What isn't possible | What XEL does |
|---|---|
| **A call that changes something and answers at once** | A script can [ask the core directly](getting-started/scripting.md#without-the-sdk), but such a call can't wait for the database. What changes something goes through the SDK, and answers within 10 seconds |
| **Dressing any body** | Only the two main characters of the game can be dressed. The other looks keep the clothes they came with |
| **Taking ammunition away** | A script can add bullets to the weapon in hand, not remove any or count them. A weapon comes with what the game gives it |
| **Choosing the colour of a car** | The game picks one when a vehicle is new. It keeps it from then on (build 193), but nobody can choose another yet |
| **Plates on cars** | Plates are in the papers: menus, `/vehicleinfo`, scripts |
| **Reading the revs, the gear, or whether the engine runs** | The [speedometer](xel_core/speedometer.md) shows the speed instead, measured from the way the player goes |
| **Locking a car** | Anyone can get in. With [`xel_keys`](addons/xel_keys.md), only those with a key can start it. `vehicleEntered` tells a script who got in |
| **Two vehicles out for one person** | When a script gives a player another car, FasterMP takes the empty one before away. XEL sends it back to its garage |
| **Reading a player's health on the server** | The server knows "down" and "not down", because the player's game says so. It can ask for full health, not read it |
| **Trusting who hurt whom** | The player's own game reports it. XEL passes it on as a hint |
| **More than one page per resource**, or adding to another resource's page | Menus and forms from the server, so that most scripts need no page |
| **Being hurt by the people of the game** | FasterMP stops the blows of passers-by while you are on a server. Falls, crashes and other players do hurt |
| **Places that show from afar on the map** | Zoomed out, every icon of a script is a small square: FasterMP gives them all the same [style](xel_core/blips.md#zooming-out) |
| **More than 100 marks on the map** (20 before FasterMP build 195), for all resources together | XEL shows the staff's [blips](xel_core/blips.md#blips-made-in-game) first, then the nearest places, 12 unless you change `blips.max` |
| **Names of characters** over heads and in the player list | Those are FasterMP's and show the name in FasterMP. XEL shows the character's name in its chat, menus and messages |

## Limits worth knowing as an author

| | |
|---|---|
| A question from the game (`XEL.callback`) | 15 seconds to answer |
| Events and commands a player may send | 60 at once, then 20 a second. The rest is dropped |
| A message to the page, so a menu | 32 KB |
| One run of a script on the server | Half a second, then it is stopped. Waiting doesn't count |
| What one resource sends to players (scripts, page, pictures) | 6 MB |
| Vehicles and objects made for one player | 16 |

They come from [FasterMP's reference](https://github.com/traidy2222/FasterMP/blob/main/docs/modding/reference.md).

## Limits of XEL itself, for now

- Taxi drivers and car dealers have a job, but no work to do yet.
- Phones, lockpicks and ropes are items without a use. Scripts can give them one.
- There is no housing, no phone, no crafting and no drug trade.
- Handcuffs stop fighting, aiming and using things, not walking or driving.
