<div align="center">

XEL is free and open source. If someone sells it to you, you can get it for free at <https://github.com/xel-framework/xel>.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/xel-dark.svg">
  <img src="docs/images/xel-light.svg" alt="XEL" width="320">
</picture>

**A roleplay framework for multiplayer servers, written in Luau**

Characters, money, jobs, items and vehicles for your server,<br>and one object, `XEL`, to build your scripts on.

[Documentation](https://xel-framework.github.io/xel/) ·
[Installation](docs/getting-started/installation.md) ·
[Writing a script](docs/getting-started/scripting.md) ·
[Discord](https://discord.gg/hDVnQeczrK)

</div>

## What you get

| | |
|---|---|
| **Characters** | Several per player, made in game. They come back where they left, with what they had |
| **Money** | Cash, bank and dirty money, with a list of every movement. Salaries and company accounts |
| **Jobs, gangs, staff** | Grades, duty and permissions |
| **Items** | Slots, weight, data of their own, stashes. Weapons are items |
| **Vehicles** | Papers, garages, an impound, dealerships |
| **Police and ambulance** | Handcuffs, searches, fines, licences, rescues, calls for help |
| **A map you build by walking** | Banks, shops and garages go where you stand, with `/place`. No coordinates to look for |
| **Clothes** | A shop with about 7,400 pieces, tried on at once and paid at the end |
| **Chat** | Speech by distance under the character's name, `/me`, `/do`, `/ooc`, whispers |
| **Menus and forms** | Asked from the server: most scripts need no HTML and no client side |
| **Safe money** | A payment is whole or doesn't happen, even if the server is killed in the middle |

Players have it in English or French, with one setting.

## On screen

The interface speaks the game's own language. The HUD carries on the one that is already there: it shows what changes
or runs low, then leaves. The inventory keeps your character in view.

Colours, name and logo are yours to set, and there is a second style in smoked glass. See
[theme](docs/xel_core/configuration/main.md#theme).

## Install

To try it first, take the **ready-to-play server**: every resource and a city of 89 points already placed, unzipped
on your server and started, nothing to type. The [guide](docs/getting-started/ready-server.md) has the steps.

XEL is a set of resources for a multiplayer server platform scripted in Luau. The platform is a separate project: it is
not part of XEL and is not given here. To build your own city, you need a server of it that already runs, and
[Node.js](https://nodejs.org) 22. Download this repository, then in its folder:

```text
node tools/install.mjs C:\my-server
```

Start the server, join it, make a character, and type `admin add #1` in the server's console. Then walk to where the
bank should be and type `/place add bank central`.

The same command updates XEL later, and never writes over a file you changed. The
[installation page](docs/getting-started/installation.md) has the rest.

## A script

A place that sells coffee. `resource.toml` lists `xel.luau` (the SDK) and this file, and an admin puts the machine on
the map with `/place add coffee station`.

```lua
XEL.registerPlaceType("coffee", { label = "Coffee machine", prompt = "Buy a coffee" }, function(player, place)
	if not player:confirm("Coffee machine", "One coffee is $3. Buy it?") or not player:isNear(place, 5) then
		return
	end
	-- They pay only if it fits, and get it only if they paid.
	local ok, reason = player:buy({ { name = "coffee", count = 1, price = 3 } }, "cash", "Coffee machine")
	if not ok then
		return player:notify("No coffee: " .. reason, "error")
	end
	player:notify("Careful, it's hot.", "success")
end)

XEL.registerCommand("coffees", { help = "How many coffees you carry", playersOnly = true }, function(ctx)
	ctx.reply(`You carry {ctx.player:itemCount("coffee")} coffees.`)
end)
```

The [scripting guide](docs/getting-started/scripting.md) builds a fishing job step by step.

**Writing it with an AI?** Give it [AGENTS.md](AGENTS.md): how a script is built here, every function, and what people
get wrong most often.

## Resources

| | |
|---|---|
| [`xel_core`](docs/xel_core/overview.md) | The framework, with its HUD and [speedometer](docs/xel_core/speedometer.md). The only one you need |
| [`xel_banking`](docs/addons/xel_banking.md) | Banks and cash machines |
| [`xel_garage`](docs/addons/xel_garage.md) | Garages and the impound |
| [`xel_keys`](docs/addons/xel_keys.md) | Keys for owned vehicles: lend one, take one back, or force the ignition |
| [`xel_repair`](docs/addons/xel_repair.md) | Repair kits, and a workshop where mechanics work |
| [`xel_mechanic`](docs/addons/xel_mechanic.md) | Mechanics at work: repair, paint and fit parts, with a quote the client accepts |
| [`xel_fuel`](docs/addons/xel_fuel.md) | Fuel for owned vehicles: a tank each, pumps, jerrycans |
| [`xel_ground`](docs/xel_core/inventory.md#on-the-ground) | What is dropped, as real objects on the ground |
| [`xel_images`](docs/xel_core/configuration/items.md#your-own-picture) | The place for your own pictures of items |
| [`xel_vitals`](docs/xel_core/interface.md#health) | Health, for players who want a bar of it in their HUD |
| [`xel_shops`](docs/addons/xel_shops.md) | Shops and dealerships |
| [`xel_society`](docs/addons/xel_society.md) | Companies: the account, the staff, hiring |
| [`xel_jobs`](docs/addons/xel_jobs.md) | Police, ambulance, calls for help |
| [`xel_chat`](docs/addons/xel_chat.md) | Speech by distance, `/me`, `/do`, `/ooc`, whispers. Takes the place of the platform's chat |
| [`xel_emotes`](docs/addons/xel_emotes.md) | 1,994 gestures, in a menu or by name |
| [`xel_clothing`](docs/addons/xel_clothing.md) | A clothes shop: try on, pay, keep |
| [`xel_character`](docs/addons/xel_character.md) | The character screen: face, skin, hair, beard, body, tattoos, outfit |
| [`xel_tattoos`](docs/addons/xel_tattoos.md) | The pictures of more tattoos, for the character screen |
| [`xel_streetwear`](docs/addons/xel_streetwear.md) | The pictures of the street people's clothes, for the character screen |
| [`xel_id`](docs/addons/xel_id.md) | The ID card: look at yours, show it to someone close |
| [`xel_radio`](docs/addons/xel_radio.md) | The radio, in writing: frequencies, some kept for the police and the ambulance |
| [`xel_report`](docs/addons/xel_report.md) | Players ask the staff for help, the staff answers from a menu |
| [`xel_bug`](docs/addons/xel_bug.md) | For test servers: players report bugs, and the errors of every script are gathered |
| [`xel_fishing`](docs/addons/xel_fishing.md) | Fishing spots, and a market that buys the catch |
| [`xel_catch`](docs/addons/xel_fishing.md) | What players fish in the game itself, for `xel_fishing` |
| [`xel_grow`](docs/addons/xel_grow.md) | Cannabis grown as real objects: water, feed, stages, harvest, drying, a buyer; thieves and the police |
| [`xel_delivery`](docs/addons/xel_delivery.md) | Rounds of parcels to the places of your map, for anyone |
| [`xel_farm`](docs/addons/xel_farm.md) | Jobs that staff make in the game with `/farm`: steps, crews, levels. Post, pizzas, a mine, water, baggage as templates |
| [`xel_bills`](docs/addons/xel_bills.md) | Bills from a company to a person, paid now or later |
| [`xel_jail`](docs/addons/xel_jail.md) | Sentences: the police send someone to jail for some minutes |
| [`xel_jobcenter`](docs/addons/xel_jobcenter.md) | Take a public job, or apply to the companies people run |
| [`xel_school`](docs/addons/xel_school.md) | A driving school: the theory test, then a test for cars, motorbikes and trucks |
| [`xel_taxi`](docs/addons/xel_taxi.md) | Work for taxi drivers: calls, a meter, and fares when nobody calls |
| [`xel_gunparts`](docs/addons/xel_gunparts.md) | Suppressors, lights and sights on the gun in one's hand, drawn by the game itself |
| [`xel_housing`](docs/addons/xel_housing.md) | Houses, flats, hangars, shops and private areas that players buy, with keys, a storage, a garage and a till |
| [`xel_rope`](docs/addons/xel_rope.md) | Tie someone up with a rope, untie them, struggle free |
| [`xel_carry`](docs/addons/xel_carry.md) | Carry someone who is awake over the shoulder |
| [`xel_ads`](docs/addons/xel_ads.md) | Small ads in the chat, and a line for companies |
| [`xel_bag`](docs/addons/xel_bag.md) | Take somebody's bag: hands up, or from behind |
| [`xel_trunk`](docs/addons/xel_trunk.md) | Trunks and gloveboxes of vehicles, kept with the plate; the owner, who has a key, the police and staff |
| [`xel_wheel`](docs/addons/xel_wheel.md) | The weapons on a wheel as in the game, the pockets, the bag and every container in a grid |
| [`xel_dev`](docs/addons/xel_dev.md) | A dev mode: tests, errors, scripts, tryouts, for who makes the server |
| [`xel_dice`](docs/addons/xel_dice.md) | Dice and a coin, read by those nearby |
| [`xel_landmarks`](docs/addons/xel_landmarks.md) | The game's shops and petrol stations on the map. Each player chooses what they see |
| [`xel_decor`](docs/addons/xel_decor.md) | Your own pictures as map icons, and objects around a place from map files, chosen in `/place` |
| [`xel_doors`](docs/addons/xel_doors.md) | The city's doors, locked and opened by a job, a gang, a key or a code |
| [`xel_template`](docs/addons/xel_template.md) | An example to copy |

## Status

Version 1.2.1, for **build 197** of the platform (release p11.202) or newer. Older builds lack what the character creator,
the list beside the map and moving gestures need.

**Still experimental.** This is the first version for everyone: expect rough edges, and tell us what to fix on
[Discord](https://discord.gg/hDVnQeczrK) or in the [issues](https://github.com/xel-framework/xel/issues). What comes
next is on the [roadmap](docs/roadmap.md).

- Tested on build 215 of the platform, on a real server, with scripted players who join over the network,
  trade, work, get hurt, leave and send rubbish. Every hole found so far has a [test](docs/dev/testing.md) that keeps it
  shut.
- Played in the game itself since 15 December 2026: characters, HUD, inventory, bank, salaries, shops, garages, owned
  cars, the chat, police, and restarting the framework while playing. On the 1.0.0 build were checked in the game: the
  loading screen, the character creator making the player piece by piece, buying and cashing chips at the casino's cage,
  and a whole round of a job made with `/farm`.

Known limits:

- Controllers, and servers with many real players at once, are still to be tried.
- The newest parts, such as gestures and getting up after a fall, may still need fixing.
- What the platform can't do yet is listed in [limits](docs/limits.md).

[Contributing](CONTRIBUTING.md) · [Security](SECURITY.md) · [Changelog](CHANGELOG.md) · [Discord](https://discord.gg/hDVnQeczrK)

## Licence and credits

XEL is under the [LGPL-3.0-or-later](LICENSE). Scripts built on it may have any licence.

Every source file carries a header with this licence. If you share or sell XEL, or a version of it that you changed, keep
the notices and the licence, give the source of XEL with your changes, and say what you changed. You may not present it
as your own work. What that means in plain words is in [NOTICE](NOTICE).

- XEL contains none of the code of the platform it runs on. Only the test player in `tests/client` links the platform's
  network library (GPL-3.0-or-later), and is GPL-3.0-or-later for that reason.
- The hashes of vehicles and people come from [Kerosene](https://github.com/ACDevkit/Kerosene) (MIT).
- The positions of `xel_landmarks` come from a map its community fills in (CC BY 4.0), by way of Kerosene, whose
  [file](https://github.com/ACDevkit/Kerosene/blob/main/data/locations.txt) names its authors.
- The names of the clothes and of the animations come from the community hash database of [NotHGM](https://github.com/NotHGM) (MIT).
- The interface uses the fonts [Figtree](https://github.com/erikdkennedy/figtree),
  [Bungee](https://github.com/djrrb/Bungee) and [Barlow Condensed](https://github.com/jpt/barlow), under the SIL Open Font
  License. Their licences are next to them, in `resources/xel_core/ui/fonts`.
- The pictures of the items were made for XEL. Some are renders of 3D models under CC0 by the authors of [Poly Haven](https://polyhaven.com),
  [3dmodelscc0](https://3dmodelscc0.itch.io) and [MakeHuman](https://static.makehumancommunity.org). The revolver is rendered from
  [Revolver](https://loafbrr.itch.io/revolver) by loafbrr, under [CC BY 1.0](https://creativecommons.org/licenses/by/1.0/).

XEL is not affiliated with the platform it runs on, nor with the makers of the game.
