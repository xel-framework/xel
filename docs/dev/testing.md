# Testing

Nothing is faked but the game. The tests start a real server in a temporary folder, with XEL on it, and
players join it over the network and send what their games would.

| Test | What it covers | Needs |
|---|---|---|
| `tests/core.test.mjs` | The core: characters, money, items, weapons, going down, restarts, and a server killed in the middle of trades | A server and the test player |
| `tests/attacks.test.mjs` | Every way in that was once found open: things had twice, rights kept too long, a server killed at any instant with a look at what is on the disk | The same, and Node.js with SQLite inside: 22.13 or later, or 24 |
| `tests/evening.test.mjs` | Every resource together, as on an evening of play: an admin builds the map, people buy, work, get hurt, and one sends rubbish | The same |
| `tests/start.test.mjs` | A computer that stands still for a moment while the server starts, at each step: the core starts all the same, or `xel_loading` starts it again, three times at most | A server and the test player |
| `tests/down.test.mjs` | Someone down: kept there by the platform, carried by another player with the game's own pick-up, up again, back after leaving while down, `death.carry = false`, and the way of before for a platform build without `down` | The same |
| `tests/id.test.mjs` | `xel_id`: what the card says, who can be shown it | The same |
| `tests/radio.test.mjs` | `xel_radio`: who hears what, and when a radio goes off | The same |
| `tests/report.test.mjs` | `xel_report`: from the player to the staff and back, and who may do what | The same |
| `tests/bug.test.mjs` | `xel_bug`: reports, the errors of scripts and games, and what reads the list | The same |
| `tests/keys.test.mjs` | `xel_keys`: who can start a vehicle, lent keys, lockpicks. `tests/cars.mjs` has what it shares with other tests about vehicles | A server and the test player; `LUAU` for its client script |
| `tests/repair.test.mjs` | `xel_repair`: kits, prices, who is paid, and every way a repair can fall through | A server and the test player |
| `tests/mechanic.test.mjs` | `xel_mechanic`: trying parts, the quote, who is paid, what is put back when somebody leaves, and the camera | A server and the test player; `LUAU` for its client script |
| `tests/ground.test.mjs` | `xel_ground` on a platform build with `prop.place` (a stand-in for it): one object a pile with the game's prompt and none of XEL's, everything into the bag on a press then the pockets, presses from too far or for what is gone, and `interaction = "menus"` | A server and the test player |
| `tests/trunk.test.mjs` | `xel_trunk`: who opens a trunk or a glovebox and from where, sizes, what stays with the plate, vehicles without papers, the boot. It also keeps who sits where from the script, as a platform build before build 197 does | The same as `keys.test.mjs` |
| `tests/fuel_game.test.mjs` | `xel_fuel` with the game's own gauge: it falls, rises by itself, is filled at a pump of the game's and lied about | The same as `keys.test.mjs` |
| `tests/fuel.test.mjs` | `xel_fuel` where the game says no gauge: what driving uses, empty tanks, pumps, jerrycans, and the engine held by two resources at once | The same as `keys.test.mjs` |
| `tests/garage.test.mjs` | `xel_garage`: the menu comes at once after a person's first look, with a database made slow on purpose, and it follows a vehicle taken out, brought back and given away | The same as `keys.test.mjs` |
| `tests/street.test.mjs` | `vehicles.onLeave = "street"`: a vehicle stays where it was left, locked and only once, through a restart of the core | The same as `keys.test.mjs` |
| `tests/fishing.test.mjs` | `xel_fishing`: the wait, the catch, the market, the game's own fishing, and the ways round them | The same |
| `tests/lab.test.mjs` | `xel_grow`'s chemistry and mixing: steps read right, wrong or let go, effects added and turned, identical products that stack, the price, and the ways round it | A server and the test player |
| `tests/grow_use.test.mjs` | Taking `xel_grow`'s products: the bar, the item, the effect, toxicity; purity and mixed effects that change a dose; mixing products, the warning, the overdose; going down. Ported from #46 by BlackPhantomm | A server and the test player |
| `tests/grow.test.mjs` | `xel_grow`: planting, care, stages, harvest, drying, the buyer, thieves, the police, limits, a crash in the middle of a harvest, and `interaction = "menus"`. With a platform build that has server props (and a test player built for it), the objects and the game's own prompt on them too | A server and the test player |
| `tests/delivery.test.mjs` | `xel_delivery`: a round from beginning to end, through restarts, and the ways to be paid without driving it | The same |
| `tests/farm.test.mjs` | `xel_farm`: a job made in the menus and worked, every kind of step, crews, levels, deposits through crashes, pasted jobs, and the ways to be paid without the work. `tests/farm.mjs` has what it shares with the next one | A server and the test player |
| `tests/farm_templates.test.mjs`, `tests/farm_templates_more.test.mjs` | `xel_farm`: every template placed as staff would and worked for a round, half of them each, because a round takes minutes | A server and the test player |
| `tests/dispatch.test.mjs` | `xel_jobs`' alerts: who is asked, yes and its GPS route, no, one question at a time, too late, off duty while asked, the same alert again, and lies from a game | A server and the test player |
| `tests/robbery.test.mjs` | `xel_robbery`: a clerk held up by aim or prompt, registers, cases, a vault and its door, the police told, cooldowns through restarts, a fence, the game's own robberies passed on by another resource, the alarm through the dispatch and without it, and the ways round them | A server and the test player |
| `tests/bills.test.mjs` | `xel_bills`: written, paid, refused, cancelled, and a server killed while someone pays | The same, on SQLite |
| `tests/dealer.test.mjs` | `xel_shops`: a car dealer sells to himself and, by a bill, to the nearest person; who gets what, refusals, and prices from a lying game | A server and the test player |
| `tests/phone_lines.test.mjs` | `xel_phone`: whose line a number is, a lost card replaced and the old one blocked, a line handed over, phones and cards taken from others, with requests at once and stops half way | The same |
| `tests/phone_keep.test.mjs` | `xel_phone`: what one keeps and others can't push out, with many SIM cards, calls, likes and comments; what was there before an update | The same |
| `tests/phone.test.mjs` | `xel_phone`: numbers that go with their SIM card, contacts, messages, calls, photos in parts, the players' network, notices, and games that lie, hurry or send rubbish | The same, and Node.js with `zlib.crc32`: 22.2 or later |
| `tests/jail.test.mjs` | `xel_jail`: who may send whom, staying in, which time counts, and getting out | A server and the test player |
| `tests/jobcenter.test.mjs` | `xel_jobcenter`: public jobs, applications, and a public job that gets an owner | The same |
| `tests/taxi.test.mjs` | `xel_taxi`: calls, the meter, paying or not, fares of the game's own, and the ways round them | The same |
| `tests/bag.test.mjs` | Bags: their own room, on the ground, taken from others, never one thing more or less; and the weapon wheel that follows the pockets | The same |
| `tests/dev.test.mjs` | `xel_dev`: who may open it, tests scripts offer, errors, restarting scripts, and a character put back exactly as it was | The same |
| `tests/guns.test.mjs` | Guns and rounds: loading, counting, and coming back, on the server as it is and with what build 197 brought hidden from the core | The same |
| `tests/carry.test.mjs` | `xel_carry`: who is asked before being carried and who isn't, how it ends, and that someone down is left to the game | The same |
| `tests/rope.test.mjs` | `xel_rope`: who can be tied up, who frees them, and that a rope never opens handcuffs | The same |
| `tests/ads.test.mjs` | `xel_ads`: who pays, the limits, what an ad can't look like, and who takes one down | The same |
| `tests/wallet.test.mjs` | `money.game`: the game's own money at the character's, against a game that lies | The same |
| `tests/doors.test.mjs` | `xel_doors`: a lock made in the menus, opened by a job, an item or a code, guesses, a door that locks itself, lies from a game, a restart, and a server without `empty_world` | The same |
| `tests/dice.test.mjs` | `xel_dice`: what is rolled, and who reads it | The same |
| `tests/casino.test.mjs` | `xel_casino`: millions of rounds against the stated returns, chips that never appear or vanish, shared tables, a company's account, a server killed in the middle of bets, and the ways to cheat | The same; `LUAU` for the count of the odds |
| `tests/bag_layer.test.mjs` | Taking a bag on the interaction layer: the game's targeting (a pick) and, with `Config.interaction = "menus"`, the actions menu with no prompt; from behind, hands up, nothing near | A server and the test player |
| `tests/jobmenu.test.mjs` | The job menu: who gets it, which lines, the nearest person, the lines of `xel_jobs`, `xel_bills` and `xel_taxi` and of another resource, and lies from a game. Picks of the game's targeting: too far, wrong job, false numbers, zones, objects, an action removed. An escort, by the platform (`attach_player`) and without it. Handcuffs at once, beside `/freeze` and across a rejoin | A server and the test player |
| `tests/seats.test.mjs` | `/putin`, `/takeout` and `/escort` of `xel_jobs`: who may, from where, games that don't do as asked, and a platform that attaches players | The same; `LUAU` for its last test |
| `tests/sdk.test.mjs` | The SDK's way to the core, by the platform's direct calls and by events: the same answers, refusals and errors, the mirror already changed when a call returns, a method that waits, an answer too big for a call, calls inside each other past the limit of 8, an older core, a core started late and restarted. Its helpers that need players: `XEL.ask`, `isStillAt`, `XEL.once`, `XEL.nearestPlayer`. It also times a burst of calls each way (`XEL_BURST`, 1000 unless given) | A server and the test player |
| `tests/client.test.mjs` | The client scripts of the core and of the chat, with a stand-in for the game; among others the dispatch's alerts in an officer's game (`alerts_cases.luau`: the flashing zone, the Y and N keys, the GPS route, older builds), and the geometry of zones, who goes in and out, and their marks (`zones_cases.luau`). The SDK alone, in a resource of its own: its small helpers, `XEL.prompt` and the answers to `XEL.ask` (`sdk_cases.luau`) | The `luau` program |
| `tests/cuffs.test.mjs` | `/cuff`, `/putin` and `/takeout` where the platform does them from the server (`cuff`, `seat_put`, `seat_leave`): never both ways at once, another resource's handcuffs, a two-seater, no answer, a restart. A stand-in on a server without them, the server's own `cuff` on one that has it | A server and the test player |
| `tests/sdk.test.mjs` | The SDK's way to the core, by the platform's direct calls and by events: the same answers, refusals and errors, the mirror already changed when a call returns, a method that waits, an answer too big for a call, calls inside each other past the limit of 8, an older core, a core started late and restarted. It also times a burst of calls each way (`XEL_BURST`, 1000 unless given) | A server and the test player |
| `tests/client.test.mjs` | The client scripts of the core and of the chat, with a stand-in for the game; among others the dispatch's alerts in an officer's game (`alerts_cases.luau`: the flashing zone, the Y and N keys, the GPS route, older builds), and the geometry of zones, who goes in and out, and their marks (`zones_cases.luau`) | The `luau` program |
| `tests/page.test.mjs` | The core's page in a browser without a window: keys and the mouse on the character list | Chrome or Edge |
| `tests/emotes.test.mjs` | The list of gestures: well formed, each once, words in both languages, the first names still there | Nothing |
| `tests/ci-suites.test.mjs` | Which server suites a pull request runs: the table of `tools/ci-suites.mjs` | Nothing |
| `tools/check-docs.mjs` | The documentation: nothing missing, no dead link, every example compiles. It also runs `tools/files.mjs --check`: no file under `resources/` above 1,000,000 bytes, since some hosting panels refuse a bigger upload, some without a word, and `xel_core/files.luau` up to date | `luau-compile` for the examples |
| `tools/sdk.mjs --check` | Every copy of the SDK is the core's, with the version of its resource | |
| `tools/versions.mjs --check` | `versions.json` says the version of each `resource.toml` | |

All need [Node.js](https://nodejs.org): 24, or 22.13 and later.

## Setting up

The server is a program of the platform, which is not part of this repository. Use the one you already run, of the build this
version of XEL is tested on (215).

Then the test player, in this repository. It is built with the platform's network library: put your copy of the platform's
source, of the same build, in `tests/client/platform/` (git leaves it out). You need [Rust](https://rustup.rs):

```text
cd tests/client
cargo build --release --locked
```

A player of another build than the server's may not get in: build it again when you move to a new release.

The test player links the platform's network library, which is under the GPL. So that one tool is GPL-3.0-or-later. XEL
itself neither contains nor needs it.

## Running

Say where the server program and its resources are:

| Variable | What to put in it |
|---|---|
| `SERVER_PROGRAM` | The server's program (the `.exe` on Windows) |
| `SERVER_RESOURCES` | The folder `resources` beside it |
| `TESTCLIENT` | Only if the test player is somewhere else than `tests/client/target/release/` |
| `LUAU` | The `luau` program, for `client.test.mjs` |
| `CHROME` | Chrome or Edge, for `page.test.mjs` |
| `XEL_TEST_POSTGRES` | To run the server tests on PostgreSQL: the address of a superuser, without a database, such as `postgres://me:secret@127.0.0.1:5432`. Each test server gets a database of its own, taken away at the end. Needs a platform build with `[database] url` |
| `PSQL` | Only with the above, if `psql` isn't on the path |
| `LUAU_COMPILE` | The `luau-compile` program, for `check-docs.mjs` |
| `VERBOSE` | `1`: shows everything the server writes |

The two Luau programs come from [Luau's releases](https://github.com/luau-lang/luau/releases).

```text
node tests/core.test.mjs
node tests/core.test.mjs money
node tests/attacks.test.mjs
LUAU=path/to/luau node tests/client.test.mjs
CHROME=path/to/chrome node tests/page.test.mjs
node tests/emotes.test.mjs
VERBOSE=1 node tests/evening.test.mjs
```

A word after the file runs only the tests with that word in their name. Later tests of a file build on what
earlier ones did, so a single one may not run alone: run the file to the end before you believe a failure.

Each file prints one line per test, and ends with an error code if one failed. Nothing is left behind: the server
runs in a temporary folder, on a free port, for this PC only.

## What runs when

The CI (`.github/workflows/test.yml`) has two jobs.

- **scripts**, on Linux, always: every script compiles, the generated files are up to date, the client scripts, the
  documentation, and `tests/ci-suites.test.mjs`. A minute or two.
- **plan**, on Linux, always: `node tools/ci-suites.mjs` says which server suites a change needs, and why, file by file.

No server suite runs there: the platform isn't something this repository can bring.

So the author runs the server suites of the change **locally, before merging**, with the environment of [Running the tests](#running):

```
node tools/ci-suites.mjs --run --base origin/dev-server
```

It runs the suites the plan picks, all of them even after a failure, and ends with a summary (suite, result, seconds)
and a non-zero exit if one failed. `node tools/ci-suites.mjs --base origin/dev-server` alone only lists them, and
`--run --full` runs every suite. The plan reads the files the change touches (`git diff --name-only <base>...HEAD`):

| What changed | Suites picked |
|---|---|
| Only documentation, markdown or pictures (`docs/`, `*.md`, images, `package.json`), client cases `tests/*_cases.luau`, or `tools/check-docs.mjs` | None |
| `resources/xel_<name>/` | The suites that start that resource, in the table `RESOURCES` of `tools/ci-suites.mjs`: `xel_dice` runs `dice` and `bug`, `xel_grow` runs `grow`, `lab` and `grow_use`, `xel_jobs` (handcuffs, `/putin`, the job menu) runs `core`, `attacks`, `seats`, `rope`, `jail`, `jobmenu`, `taxi` and the other suites of a job's actions |
| `tests/<name>.test.mjs` | That suite |
| `tests/cars.mjs`, `tests/farm.mjs` | The suites that use it |
| `resources/xel_core/` (the SDK too), `tests/client/` (the test player), `tests/harness.mjs`, `tests/lib/`, `.github/`, `tools/ci-suites.mjs`, or a tool that writes files the resources load (`sdk`, `files`, `defaults`, `names`, `blips`, `emotes`, `parts`, `clothes`) | Everything |
| Anything else, or a resource missing from the table | `core` and `attacks`, to be safe |

A new resource with suites of its own gets a line in `RESOURCES`, and its suites go in `FULL`: a test checks that every
server suite is in it.

**Everything** (`core`, `attacks`, `evening`, then each small resource, the list `FULL`) runs by hand before a release, with
`node tools/ci-suites.mjs --run --full`.

## Writing one

`tests/harness.mjs` has two classes. `Server` copies resources, changes settings, starts, stops or kills the
server, and runs console commands. `Player` connects, moves, types commands, answers menus and forms.

```js
import { Server, test, finish, until } from './harness.mjs';

const s = await new Server({ ours: ['xel_core'], config: 'Config.start.money.cash = 100' }).start();
await s.line(/XEL .* ready/);

await test('a new character has the starting money', async () => {
  const ann = await s.join('ann');
  await ann.hello();
  await ann.create('Ann', 'Moss');
  await until('100 in cash', () => ann.data.money.cash === 100);
});

await s.remove();
finish();
```

- Wait for what should happen with `until`, not with a fixed pause.
- Test the refusal as well as the success: what happens with a wrong amount, from too far, twice at once, when
  they leave in the middle.
- End a file with a look at `s.errors()`: a test that passes with an error in the log hasn't passed.
- A hole that is closed gets a test in `attacks.test.mjs`: one that worked before the fix.

## What isn't tested

The game itself. How the page looks over it, weapons in hand, a car that appears, getting up again: try those in
the game, and say in your pull request that you did, or that you couldn't.

## The documentation

```text
npm ci
npm run docs:dev
```

shows the site on your PC while you write. `npm run docs:build` makes it, and fails on a dead link.
`node tools/check-docs.mjs` fails when a function, an event, a reason, a command, a setting or a type of place is
missing from the pages.
