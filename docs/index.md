# XEL

XEL is a roleplay framework for multiplayer servers scripted in Luau. It gives a server characters, money, jobs, items and vehicles, and gives script authors one
object, `XEL`, to build on.

XEL is free and open source. If someone sells it to you, you can get it for free at <https://github.com/xel-framework/xel>.

## Where to start

| You want to | Read |
|---|---|
| Try it in five minutes | [Ready-to-play server](getting-started/ready-server.md) |
| Open a server | [Installation](getting-started/installation.md), then [Places](xel_core/places.md) |
| Change a setting | [Main settings](xel_core/configuration/main.md) |
| Run a server day to day | [Commands](xel_core/commands.md), [Backups and updates](getting-started/updating.md) |
| Write a script | [Writing a script](getting-started/scripting.md) |
| Look up a function | [Server functions](xel_core/server/functions.md), [Player object](xel_core/server/player.md) |
| See what comes next | [Roadmap](roadmap.md) |

## What is in it

| Resource | What it does |
|---|---|
| [`xel_core`](xel_core/overview.md) | Characters, money, jobs, gangs, staff groups, items, vehicles, hunger and thirst, going down, the interface, the [speedometer](xel_core/speedometer.md) |
| [`xel_banking`](addons/xel_banking.md) | Banks and cash machines |
| [`xel_garage`](addons/xel_garage.md) | Garages and the impound |
| [`xel_keys`](addons/xel_keys.md) | Keys for owned vehicles: lend one, take one back, or force the ignition |
| [`xel_repair`](addons/xel_repair.md) | Repair kits, and a workshop where mechanics work |
| [`xel_mechanic`](addons/xel_mechanic.md) | Mechanics at work: repair, paint and fit parts, with a quote the client accepts |
| [`xel_fuel`](addons/xel_fuel.md) | Fuel for owned vehicles: a tank each, pumps, jerrycans |
| [`xel_shops`](addons/xel_shops.md) | Shops and dealerships |
| [`xel_society`](addons/xel_society.md) | Companies: the account, the staff, hiring |
| [`xel_jobs`](addons/xel_jobs.md) | Police, ambulance, calls for help |
| [`xel_chat`](addons/xel_chat.md) | Speech by distance, `/me`, `/do`, whispers |
| [`xel_emotes`](addons/xel_emotes.md) | 1,994 gestures, in a menu or by name |
| [`xel_clothing`](addons/xel_clothing.md) | A clothes shop: try on, pay, keep |
| [`xel_character`](addons/xel_character.md) | The character screen: face, skin, hair, beard, body, tattoos, outfit |
| [`xel_tattoos`](addons/xel_tattoos.md) | The pictures of more tattoos, for the character screen |
| [`xel_streetwear`](addons/xel_streetwear.md) | The pictures of the street people's clothes, for the character screen |
| [`xel_id`](addons/xel_id.md) | The ID card: look at yours, show it to someone close |
| [`xel_radio`](addons/xel_radio.md) | The radio, in writing: frequencies, some kept for the police and the ambulance |
| [`xel_report`](addons/xel_report.md) | Players ask the staff for help, the staff answers from a menu |
| [`xel_bug`](addons/xel_bug.md) | For test servers: players report bugs, and the errors of every script are gathered |
| [`xel_fishing`](addons/xel_fishing.md) | Fishing spots, and a market that buys the catch |
| [`xel_robbery`](addons/xel_robbery.md) | The game's own shop robberies: the police told, the money paid in dirty money. XEL's own hold-ups of stores, pawn shops, jewellers and banks, off by default |
| [`xel_grow`](addons/xel_grow.md) | Cannabis grown as real objects: water, feed, stages, harvest, drying, a buyer; thieves and the police |
| [`xel_delivery`](addons/xel_delivery.md) | Rounds of parcels to the places of your map, for anyone |
| [`xel_farm`](addons/xel_farm.md) | Jobs that staff make in the game with `/farm`: steps, crews, levels. Post, pizzas, a mine, water, baggage as templates |
| [`xel_bills`](addons/xel_bills.md) | Bills from a company to a person, paid now or later |
| [`xel_jail`](addons/xel_jail.md) | Sentences: the police send someone to jail for some minutes |
| [`xel_jobcenter`](addons/xel_jobcenter.md) | Take a public job, or apply to the companies people run |
| [`xel_school`](addons/xel_school.md) | A driving school: the theory test, then a test for cars, motorbikes and trucks |
| [`xel_taxi`](addons/xel_taxi.md) | Work for taxi drivers: calls, a meter, and fares when nobody calls |
| [`xel_rope`](addons/xel_rope.md) | Tie someone up with a rope, untie them, struggle free |
| [`xel_carry`](addons/xel_carry.md) | Carry someone who is awake over the shoulder |
| [`xel_gunparts`](addons/xel_gunparts.md) | Suppressors, lights and sights on the gun in one's hand, drawn by the game itself |
| [`xel_housing`](addons/xel_housing.md) | Houses, flats, hangars, shops and private areas that players buy, with keys, a storage, a garage and a till |
| [`xel_phone`](addons/xel_phone.md) | Numbers on SIM cards, contacts, messages, voice calls, photos, a players' network and notices, kept on the server; emergency calls, a taxi, one's vehicles and small ads in the game's own phone; a script can add its own app |
| [`xel_ads`](addons/xel_ads.md) | Small ads in the chat, and a line for companies |
| [`xel_bag`](addons/xel_bag.md) | Take somebody's bag: hands up, or from behind |
| [`xel_trunk`](addons/xel_trunk.md) | Trunks and gloveboxes of vehicles, kept with the plate; the owner, who has a key, the police and staff |
| [`xel_wheel`](addons/xel_wheel.md) | The weapons on a wheel as in the game, the pockets, the bag and every container in a grid |
| [`xel_dev`](addons/xel_dev.md) | A dev mode: tests, errors, scripts, tryouts, for who makes the server |
| [`xel_dice`](addons/xel_dice.md) | Dice and a coin, read by those nearby |
| [`xel_landmarks`](addons/xel_landmarks.md) | The game's shops and petrol stations on the map. Each player chooses what they see |
| [`xel_casino`](addons/xel_casino.md) | A casino: chips, roulette, blackjack, slot machines and a wheel of fortune, on screens of their own |
| [`xel_decor`](addons/xel_decor.md) | Your own pictures as map icons, and objects around a place from map files, chosen in `/place` |
| [`xel_doors`](addons/xel_doors.md) | The city's doors, locked and opened by a job, a gang, a key or a code |
| [`xel_template`](addons/xel_template.md) | An example to start your own script from |

Only `xel_core` is needed. The others are ordinary scripts that use nothing you can't use.

## Status

Version 1.2.0, for build 197 of the platform (release p11.202) or newer. It is tested on build 215 with
scripted players, who join over the network, trade, work, get hurt and leave in the middle of it, and played in the game
since 15 December 2026. It is new: the newest parts, such as gestures and getting up after a fall, may still need fixing,
and controllers and servers with many real players are still to be tried. It is still experimental: tell us what to fix on
[Discord](https://discord.gg/hDVnQeczrK). What comes next is on the [roadmap](roadmap.md).

What the platform itself can't do yet is in [Limits](limits.md).

XEL is not affiliated with the platform it runs on, nor with the makers of the game.
