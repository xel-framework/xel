# xel_jobs

The working side of the police and the ambulance: duty, handcuffs, searches, fines, licences, the
armoury, reviving and treating people, and calls for help.

Commands go by the `type` of a job in `xel_core/config/jobs.luau` (`law`, `medical`), not by its name,
and all of them need the person to be **on duty**. `<player>` is a player number, a citizen ID, or the
start of a name.

## Commands

| Command | Who | What it does |
|---|---|---|
| `/duty` | Anyone with a job | On or off duty |
| `/cuff <player>`, `/uncuff <player>` | `law` | Sets or clears the `cuffed` mark. `/cuff` needs handcuffs, which are not used up |
| `/search <player>` | `law` | Opens the pockets of someone next to you. They are asked first, unless in handcuffs, tied up or on the ground |
| `/fine <player> <amount> [reason]` | `law` | They are asked. If they accept, the money goes to the officer's job account, whole or not at all |
| `/licence give\|remove <player> <type>` | `law`, from the licence's grade | `weapon` or `driver`. Any distance |
| `/rescue [player]` | `medical` | Brings back someone who is down (the closest one if you name nobody). Needs a defibrillator, or uses up a first aid kit |
| `/treat <player>` | `medical` | Full health for someone who isn't down. Uses up a bandage or a first aid kit. `me` works |
| `/putin <player>`, `/takeout <player>` | `law`, `medical` | Into the vehicle next to you, and out of one. The police: only someone in handcuffs or down. The ambulance asks the others |
| `/escort [player]` | `law` | Leads someone in handcuffs at your side; alone, lets go. Ends by itself when you part, either is down or in a vehicle, or the handcuffs come off |
| `/call911 <text>` | Everyone, also when down | Reaches the police and ambulance on duty, with the distance and direction |

When someone goes down, the ambulance on duty is told by itself. Using a defibrillator from the
inventory does the same as `/rescue`.

Alerts from other resources (a robbery's alarm, `call("xel_jobs", "alert", ...)`): a zone that flashes on the map of
those on duty, and *Respond? [Y] yes / [N] no*. Y sets the GPS route there and tells the others who goes. See
`docs/addons/xel_jobs.md`, "Alerts: the dispatch".

## Places

Stand there and type `/place add armoury police`, or list them in `xel_core/config/places.luau`.
Settings are given with the number it answers: `/place set <number> job police`.

| Type | Settings | What it does |
|---|---|---|
| `duty` | `job` | On or off duty |
| `armoury` | `stock`: a list of `Config.armouries`. `job`: who sees it | Free equipment, by grade, up to what one person may carry, and for the police up to three times that in 12 hours. Each item handed out is a line in the console |

## What handcuffs do, and don't

`cuffed` is a mark on the character. It is saved, so leaving and coming back doesn't remove it. Handcuffs go
on and come off at once (`cuffs.ms = 0`; more shows a bar). The core then holds them still as `/freeze` does
(no walking, running, jumping, getting into a vehicle or fighting; they can look around), keeps them out of
their pockets (no using, giving or moving items), out of every place (banks, shops, garages) and from handing
over cash; here they can't use the police and ambulance commands. `/putin` and `/takeout` still move them.
With `cuffs.freeze`, more of the game's controls are kept from them (its punches, grabbing, its actions on people and
things, the weapon wheel), their hits hurt nobody and their hand is emptied; with `cuffs.anims` they take a pose and the
officer a gesture (`Config.gestures`, not seen in the game yet). Someone handcuffed at the wheel can still drive. Other scripts can read it and act on it:

```lua
if player:getMeta("cuffed") then return player:notify("Your hands are tied.", "error") end
```

## Settings

All in `config.luau`, with a comment on each: distances, times, grades, the largest fine, the armoury
lists, which items serve for what, which jobs get the calls. `locale` picks the language of
`Config.text` (`"en"`, `"fr"`, or your own table).

To add a licence, add a line to `Config.licences` and its name to `licences` in `Config.text`. Shops
(`xel_shops`) ask for it with `licence = "<name>"` on an item.
