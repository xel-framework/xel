# Installation

From nothing to a server you can play on. Most of the work is walking around the map to put things down.

You need:

- A FasterMP server, build 192 or later, on Windows or Linux. It needs neither the game nor a graphics card.
- The game with FasterMP, on your own PC, to build the map.
- [Node.js](https://nodejs.org) 22 or later for the installer. You can also [copy the files by
  hand](#by-hand).

## 1. A FasterMP server that runs

Follow [FasterMP's own guide](https://github.com/traidy2222/FasterMP/blob/main/apps/sixm-server/HOSTING.md): download
`sixm-server`, put it in a folder of its own, start it once, answer its two questions, and join it from the
game. Then stop it.

The folder now has `server.toml` and `resources/`. The rest of this page calls it `C:\my-server`.

## 2. Put XEL in

Download this repository (green button **Code**, then **Download ZIP**) and unzip it anywhere. In that folder,
open a terminal and type:

```text
node tools/install.mjs C:\my-server
```

It copies the `xel_...` resources into your server and switches off four of FasterMP's own that fight with a
roleplay server ([which and why](#fastermps-own-resources)). It also works for updates: files you changed are
never written over.

Add `--template` to also copy the example for script authors, and `--keep-stock` to leave FasterMP's own resources
as they are.

### By hand

Without Node.js:

1. Copy the folders `xel_core`, `xel_chat`, `xel_banking`, `xel_garage`, `xel_shops`, `xel_society`, `xel_jobs`, `xel_emotes`, `xel_clothing`, `xel_character`, `xel_id`, `xel_radio`, `xel_report`, `xel_keys`, `xel_repair`, `xel_fuel`, `xel_fishing`, `xel_delivery`, `xel_school`, `xel_ads`, `xel_dice` and, for a test server, `xel_bug` from
   `resources/` of this repository into `C:\my-server\resources\`. Only `xel_core` is needed; take the others
   you want.
2. In `C:\my-server\resources\`, open `resource.toml` in the folders `save`, `car`, `peds` and `chat`, and add this line
   at the end of each:

```toml
autostart = false
```

### FasterMP's own resources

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
| `crash`, `flight`, `stats`, `traffic`, `god`, `car-tools` | Keep | Nothing to do with XEL. `god` and `car-tools` are for admins |

### The game's own icons and story

FasterMP build 195 can take the game's own things off your server: the icons on its map, the story's tabs and
messages, its shops, its phone and its money on the screen. In `server.toml`, set `empty_world = true` (the line
is there, with `false`), add this at the very end of the file, then restart:

```toml
[empty_world_parts]
block_weapon_wheel = false
unlimited_stamina = false
```

| Part | What it takes away | On a roleplay server |
|---|---|---|
| `hide_map_icons` | The game's icons on the map | On: only XEL's places are left |
| `hide_map_tabs` | The map's story tabs | On |
| `hide_story_feeds` | The story's messages | On |
| `hide_cash` | The game's money on the screen and the map | On: XEL shows its own |
| `block_shops` | The game's own shops | On: XEL's shops sell instead |
| `block_phone` | The game's phone | On: XEL has no phone yet |
| `disable_focus` | The special ability | On |
| `unlock_doors` | Locked doors of the game | Your choice |
| `block_weapon_wheel` | The weapon wheel | **Off**: XEL puts a weapon in the hand from the pockets, and only the wheel puts it away |
| `unlimited_stamina` | Getting tired from running | Off, unless you want everyone to run for ever |

A part you don't name is on. With `empty_world`, everyone plays in Free Roam, and FasterMP no longer updates its own
resources in `resources/`: take new versions from its releases by hand. Games older than build 195 keep the usual map
([details](https://github.com/traidy2222/FasterMP/blob/main/docs/hosting/server-toml.md#empty-world-for-custom-gamemodes)).

Updates of FasterMP leave a file alone once you have changed it: the new version waits in `resources/.new/`, and
the console lists it at each start
([details](https://github.com/traidy2222/FasterMP/blob/main/docs/hosting/updates.md#the-default-resources)). Use
`autostart = false` rather than deleting a folder: in Docker, FasterMP puts missing ones back.

## 3. Start it

Start the server. The console should show a line such as:

```text
[xel_core] XEL 0.4.1 ready: 0 places
```

Type `xel` in that console. It says how many are playing, and `Database: working`. Type `resources` to see that
every `xel_...` one is running. If not: [when something doesn't work](updating.md#when-something-doesnt-work).

## 4. Make yourself the owner

1. Join your server from the game. The interface opens: make a character.
2. In the server's console, type `players` to see your number, then:

```text
admin add #1
```

You are now an admin of FasterMP (kicks, bans, weather) and of XEL (everything), until `admin remove`. For someone who should
run XEL's commands without being an admin of FasterMP, use a staff group instead, while they play:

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
