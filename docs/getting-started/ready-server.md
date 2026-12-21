# Ready-to-play server

The quickest way to try XEL: a pack with every resource and a city already set up. You unzip it on a FasterMP server,
start it, and play. Nothing to type to install it, no database to create.

::: warning Experimental
XEL 1.0 is the first version for everyone, and it is still experimental. Things will break, some menus will feel rough, and
numbers (prices, pay, timers) are first guesses. That is why the pack exists: play it, and tell us what is wrong or
missing on [Discord](https://discord.gg/hDVnQeczrK) or in the [issues](https://github.com/xel-framework/xel/issues).
Every report helps.
:::

## What is in the pack

- Every XEL resource, set up for a roleplay server.
- A city already placed, 89 points, all of them made in the game with [`/place`](../xel_core/places.md):
  - a bank and an ATM, five garages, an impound and where their vehicles come out, a car dealership;
  - four fuel stations, three shops, a clothes shop, a hospital, a repair shop, a fish market, a parcel depot;
  - the job centre, and for each job (police, ambulance, mechanic, taxi, car dealer, events, fisher, courier) a duty point
    and a company office; armouries and service vehicles for police and ambulance;
  - a jail and its exit, a driving school with its whole route;
  - a casino: a cage for chips, roulette, two blackjack tables, slot machines and a wheel of fortune.
- Two jobs made with [`/farm`](../addons/xel_farm.md): a mine and a postal round.
- No players, no characters, no money. Everyone starts from zero.

The city comes in the folder `city`, and `preparer.cmd` puts it in place on a server that has none yet: `data/db/`, in SQLite
files. XEL needs no database server.

## What you need

- A Windows PC or a Windows or Linux server (a small VPS will do). The server needs neither the game nor a graphics card,
  and can be the PC you play on.
- The game with FasterMP **p11.202 (build 197)**, for you and for every player
  ([how to install it](https://github.com/traidy2222/FasterMP#readme)). A game on another build is refused.
- About 15 minutes.

## 1. Make a FasterMP server

FasterMP is the platform XEL runs on. It is not in the pack: you take it from its own release.

1. Open FasterMP's release [p11.202](https://github.com/traidy2222/FasterMP/releases/tag/p11.202) and download
   **`sixm-server-p11.zip`** (on Linux: `sixm-server-linux-x64.tar.gz`).
2. Unzip it into a folder of its own, for example `C:\xel-server`. The rest of this page calls it the server's folder.
3. Double-click **`start.bat`**. A window opens: it is the server's **console**. The first time, it asks two things:
   - who may join: answer **2** (`friends`, people you send a code to). You can change it later with `who`;
   - the server's name.
4. It writes `server.toml`, `admins.txt`, `resources\` and the server's identity (`sixm-server.key` and
   `sixm-server.cert`). Keep those two files and never share them: players' games know your server by them.
5. Try it: start the game with FasterMP, press **F8**, and join your server. Then **stop the server**: close its window,
   or press Ctrl+C in it.

On Linux: `tar -xzf sixm-server-linux-x64.tar.gz && cd sixm-server && ./sixm-server`, the same two questions.
[FasterMP's hosting guide](https://github.com/traidy2222/FasterMP/blob/main/apps/sixm-server/HOSTING.md) has every
detail, Docker included.

## 2. Put XEL in

1. Download **`xel-serveur.zip`** from the [latest XEL release](https://github.com/xel-framework/xel/releases/latest).
2. Unzip it **into the server's folder**. `resources\xel_...`, `city\` and `preparer.cmd` land beside `start.bat`. This is
   for a **first install**: to update a server that already has XEL, see [Updating](updating.md).
3. Double-click **`preparer.cmd`**. It puts the city and the pack's `server.toml` in place, unless there is a
   database of XEL's already: then it leaves both alone. It switches off four of FasterMP's own resources that fight with a roleplay
   server ([why](installation.md#fastermps-own-resources)), and links the six small resources that show dropped items on
   the ground ([`xel_ground`](https://github.com/xel-framework/xel/tree/main/resources/xel_ground)).
4. Open `server.toml` in a text editor and give your server its name: `name = "..."` under `[list]`. The pack's file
   replaced the one FasterMP wrote (kept as `server.toml.before`), so the answers of the first start are gone: `who` is
   `friends` again.
5. Start the server with `start.bat`. The console says `XEL 1.1.1 ready: 89 places`.

On Linux, step 3 is `sh preparer.sh`. On a hosting panel where neither runs, and only on a new server: put the files of
`city/data` in `data`, and `city/server.toml` in the place of `server.toml`.

## 3. Play, and let others in

1. **Join it** from the game (F8) and make your character.
2. **Become admin.** In the console, type `players` to see your number, then `admin add #1` with your number. For staff
   who aren't FasterMP admins: `setgroup 1 admin`.
3. **Friends:** type `invite` in the console and send them the line it shows (`connect ...`). They type it in the game's
   F9 console.
4. **Everyone:** type `who everyone`. The server goes on the public list, under F8 in every game.

**On a hosting panel** (a rented server where you upload files and can't run `preparer.cmd`): XEL stops FasterMP's
`save`, `car`, `peds`, and `chat` beside `xel_chat`, by itself at every start, and the console says so. Without that, a
new player would skip making a character and appear somewhere at random. Turn them off for good in the panel's list of
resources, or with `autostart = false` at the end of their `resource.toml`. Optional, your choice: `crews`, `events`,
`race`, `sprint`, `passive`, `playerblips`, `waypoint` (it lets everyone teleport), `car-tools`. Keep `weapons` on: XEL
needs it. [Why each](installation.md#fastermps-own-resources).

If players stay on the loading screen and never see the list of characters, part of XEL didn't reach the server, often a
file that a hosting panel's upload cut short or left out. After `giveUp` (90 seconds) the screen goes by itself, the player
reads that the interface didn't start, and the server's console names them and the likely cause, and any file of
`resources\xel_core\ui` that reached their game short. Upload those files again, whole. No file of XEL is above 1 MB, so a
panel that stops uploads there takes them all.

If friends can't get in, type `who`: it says what is in the way. Most often it is the router: turn on **UPnP** in its
settings, or forward **UDP** port 30120 to the server's PC. On a rented server, let UDP 30120 through its firewall and
set `open_port = false` in `server.toml`.

The language is `locale` in `resources\xel_core\config\config.luau`: `"en"` or `"fr"`.

## Change everything in the game

The city in the pack is a start, not a rule. Almost all of it is changed in the game, by staff, without restarting
anything.

| Command | What it does |
|---|---|
| [`/place`](../xel_core/commands.md#place) | Every point of the map. A menu by job and by service shows what each one has and what is missing. **Put one here** adds a point where you stand; each one can be moved, renamed, copied elsewhere (**Duplicate here**, for fuel pumps), and get its own map icon, ground marker and someone standing there. |
| [`/farm`](../addons/xel_farm.md) | Jobs made of steps: go there, do this, load, deliver, sell. A vehicle, clothes, levels, a crew, pay. Five templates to start from (post, pizzas, a mine, the water company, baggage); a job can be exported as text and pasted on another server. |
| [`/admin`](../xel_core/commands.md#admin) | The staff menu: players, money, items, vehicles, and the tools of the other resources. |
| [`/ui`](../xel_core/commands.md#ui) | For every player: move, size and restyle their own HUD and inventory. |

What isn't in a menu yet (prices, pay, items, jobs and their grades) is in the `config` files of each resource, with
comments. [Configuration](../xel_core/configuration/main.md) explains them.

## What comes next

Drugs and robberies are here since 1.1. Still to come in **illegal activities**: stolen cars, a black market, gangs and their turf. It
will use what the game already has, and be made in the game like the rest.

Until then, the most useful thing is your feedback on what is there. Tell us on
[Discord](https://discord.gg/hDVnQeczrK) what you would change first.
