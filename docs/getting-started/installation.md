# Installation

From nothing to a server you can play on. Most of the work is walking around the map to put things down.

To try XEL first, the [ready-to-play server](ready-server.md) has a city already placed.

You need:

- A server of the platform XEL runs on, build 197 (release p11.202) or later, on Windows or Linux. It needs neither the game nor a graphics card.
- A PC that can join it, to build the map.
- [Node.js](https://nodejs.org) 22 or later for the installer. You can also [copy the files by
  hand](#by-hand).

## 1. A server that runs

XEL is a set of resources for a multiplayer server platform scripted in Luau. The platform is a separate project: it is not
part of XEL, and these pages don't say how to get it. Start from a server that already ran once and that you could join.
Then stop it.

The folder now has `server.toml` and `resources/`. The rest of this page calls it `C:\my-server`.

## 2. Put XEL in

Download this repository (green button **Code**, then **Download ZIP**) and unzip it anywhere. In that folder,
open a terminal and type:

```text
node tools/install.mjs C:\my-server
```

It copies the `xel_...` resources into your server and switches off four of the platform's own that fight with a
roleplay server ([which and why](#the-platforms-own-resources)). It also works for [updates](updating.md): files you changed
are never written over.

Add `--template` to also copy the example for script authors, and `--keep-stock` to leave the platform's own resources
as they are.

### By hand

Without Node.js:

1. Copy the folders `xel_core`, `xel_chat`, `xel_banking`, `xel_garage`, `xel_shops`, `xel_society`, `xel_jobs`, `xel_jobcenter`, `xel_emotes`, `xel_clothing`, `xel_character`, `xel_tattoos`, `xel_streetwear`, `xel_id`, `xel_radio`, `xel_report`, `xel_keys`, `xel_repair`, `xel_mechanic`, `xel_fuel`, `xel_vitals`, `xel_ground`, `xel_fishing`, `xel_catch`, `xel_grow`, `xel_delivery`, `xel_farm`, `xel_bills`, `xel_jail`, `xel_taxi`, `xel_rope`, `xel_bag`, `xel_trunk`, `xel_wheel`, `xel_images`, `xel_ads`, `xel_gunparts`, `xel_housing`, `xel_phone`, `xel_dice`, `xel_casino`, `xel_robbery`, `xel_school`, `xel_landmarks`, `xel_decor`, `xel_doors`, `xel_carry`, `xel_loading` and, for a test server, `xel_bug`, `xel_dev`, `xel_dev_list` and `xel_dev_tests` from
   `resources/` of this repository into `C:\my-server\resources\`. Only `xel_core` is needed; take the others
   you want.
2. In `C:\my-server\resources\`, open `resource.toml` in the folders `save`, `car`, `peds` and `chat`, and add this line
   at the end of each:

```toml
autostart = false
```

### The platform's own resources

| Resource | On a roleplay server | Why |
|---|---|---|
| `save` | **Off** | It puts players and their looks back by itself, and fights with XEL over it |
| `car` | **Off** | `/car` gives anyone a free car |
| `peds` | **Off** | `F3` gives anyone cars and other looks |
| `chat` | **Off** | [`xel_chat`](../addons/xel_chat.md) takes its place: speech by distance, characters' names, no click before typing. If you don't use `xel_chat`, keep this one: commands need a chat |
| `weapons` | Keep | Weapon items don't work without it. By default only admins can take weapons from it directly |
| `moderation`, `roster`, `voice`, `world` | Keep | Kicks and bans, the player list, voice, time and weather |
| `waypoint` | Keep, but change it | It lets **everyone** teleport with `/tp`. In `resources/waypoint/server.luau`, in the line that starts with `local access`, change each `"all"` to `"admin"` |
| `race` | Your choice | Races between players. It uses the key `E` at their start, as XEL does for places |
| `playerblips` | Your choice | Shows nearby players on everyone's map |
| `bug` | Off with `xel_bug` | Both have a `/bug` command |
| `wallet` | Keep | The game's own shops and pumps take the character's money through it ([`money.game`](../xel_core/configuration/main.md#money)) |
| `dialogs`, `rescue`, `traffic-cleanup` | Keep | They do nothing until a script or an admin uses them, or stay off |
| `party`, `anime` | Your choice | Temporary groups with a shared destination; a window to browse the game's animations |
| `crash`, `flight`, `stats`, `traffic`, `god`, `car-tools` | Keep | Nothing to do with XEL. `god` and `car-tools` are for admins |

**On a hosting panel**, where neither `preparer.cmd` nor `tools/install.mjs` runs, XEL stops `save`, `car`, `peds`, and
`chat` beside `xel_chat`, by itself each time it starts, and says so in the console ([`stockOff`](../xel_core/configuration/main.md#stockoff)).
Turn them off in the panel's list of resources, or with `autostart = false`, to stop it happening at every start. The
others in the table are your choice: `crews`, `events`, `race`, `sprint`, `passive`, `playerblips`, `waypoint`,
`car-tools`. Keep `weapons` on: XEL needs it.

Updates of the platform leave a file alone once you have changed it: the new version waits in `resources/.new/`, and
the console lists it at each start. Use
`autostart = false` rather than deleting a folder: in Docker, the platform puts missing ones back.

## 3. Start it

Start the server. The console should show a line such as:

```text
[xel_core] XEL 1.2.1 ready: 0 places
```

Type `xel` in that console. It says how many are playing, and `Database: working`. Type `resources` to see that
every `xel_...` one is running. If not: [when something doesn't work](updating.md#when-something-doesnt-work).

## 4. Make yourself the owner

1. Join your server from the game. The interface opens: make a character.
2. In the server's console, type `players` to see your number, then:

```text
admin add #1
```

You are now an admin of the platform (kicks, bans, weather) and of XEL (everything), until `admin remove`. For someone who should
run XEL's commands without being an admin of the platform, use a staff group instead, while they play:

```text
setgroup 1 admin
```

The groups and what each may do: [staff groups](../xel_core/configuration/groups.md).

## 5. Build your map

XEL comes without any place: where the bank stands is yours to decide. Walk there and say so. Each line works
at once, and the answer gives the number to use for settings.

First where people arrive and wake up:

```text
/setspawn
/place add hospital main
```

Then daily life:

```text
/place add bank central Central bank
/place add atm harbour
/place add shop corner Corner shop
/place add garage central Central garage
/place add impound city City impound
/place add dealership north North cars
/place add shop tools Hardware store
/place set <its number> stock hardware
```

Then the police, and the same for `ambulance`:

```text
/place add office police Police office
/place set <its number> job police
/place add duty station Front desk
/place set <its number> job police
/place add armoury station Armoury
/place set <its number> job police
```

Marks that are only on the map, such as a district or a beach, are [blips](../xel_core/blips.md#blips-made-in-game):
`/admin`, then **Blips**.

Keep at least one `garage` without a `job`: without one, nobody can buy a vehicle. Call it `central`, the name
vehicles given by staff go to. Every type and setting: [Places](../xel_core/places.md).

Give someone their first job with `/setjob <player> police 4`: grade 4 is the chief, who can then hire others.

## 6. First checks

1. Press `I`: the inventory opens. Use the bread.
2. At the bank, press `E` and deposit something.
3. Buy a vehicle, take it out at the garage, put it away again.
4. Leave and come back. You are where you were, with what you had.
5. Type `xel` in the console: `Database: working`, 0 given up.

## 7. Make it yours

Prices, salaries, keys, colours, the name of your server: [main settings](../xel_core/configuration/main.md), then
the page of each resource. For a French server, see [Languages](../xel_core/configuration/languages.md).

Before you open to the public, read [backups and updates](updating.md) and
[what the platform can't do](../limits.md).
