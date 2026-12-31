# Backups and updates

## Backups

The platform makes a copy of each resource's database once a day and keeps seven. They are in `data/backups/`. For one
right now, in the server's console:

```text
db backup xel_core
```

`db list` shows the databases and the age of the last copy.

To go back to a copy, with the name of a file in `data/backups/xel_core.db/`:

```text
stop xel_core
db restore xel_core manual-1797354241529434500.db
start xel_core
```

Wait for the line `db xel_core.db restored` before you start it again. What was there before is kept as
a `before-` copy.

Keep these somewhere else too, at least once in a while: `data/`, `resources/`, `server.toml`, `admins.txt`, and
the server's `.key` file with its `.cert` (players' games know your server by them; don't share the key).

## Updating XEL

1. Make a backup, as above, and stop the server.
2. Download the new version of this repository and unzip it.
3. Type the same line as for the installation:

```text
node tools/install.mjs C:\my-server
```

Files you never touched are replaced, however you installed XEL: with the installer, by hand, or from the
[ready-to-play pack](ready-server.md). Files you changed (your settings) stay as they are, and the new version is
put beside them with `.new` at the end of its name. The installer lists them: compare the two, take over what is
new, then delete the `.new` file. Don't skip this: a setting that is missing from
your file isn't filled in by itself, and can cause errors. The list comes back at each run until the `.new` files are gone.

If it says **WARNING: these are not settings but code**, a file of XEL's own was changed on your server. XEL may not work
with code of two versions: put your change into the new file, or replace the file by its `.new`.

**From 1.1.0:** its installer took every file of a server set up by hand or from the pack for one of yours, and left the
old ones in place ("0 updated"). If that happened to you, run the installer of this version: it puts everything right. Your
characters and settings are not touched.

4. If you have scripts of your own, or someone else's, bring their copy of the SDK up to date:

```text
node tools/sdk.mjs C:\my-server\resources
```

5. Start the server. The database is brought up to date by itself. An older XEL doesn't open the database of a
   newer one: to go back, restore the backup as well.

What changed is in `CHANGELOG.md`, in the repository. The console can say when a new version is out:
[`updates`](../xel_core/configuration/main.md#updates).

**Don't unzip a newer pack over a running server.** The pack is for a first install: it would put its own settings over
yours, and the packs up to 1.1.0 also their empty database over your characters.

**By hand:** keep `xel_images/images` (your pictures of items), put your own `config` files aside, copy the new `xel_...` folders over the old ones, then copy your
changes into the new config files.

## Updating the platform

Type `restart` in the server's console. It tells the players, waits 30 seconds, and takes the latest release
if there is one. The platform changes fast: read what is new before you do it on a busy evening, and make a backup.

## Restarting a resource

`restart xel_core` while people play is fine: they go on as the character they were, after a moment without the
interface. Vehicles that were out go back to their garage.

## When something doesn't work

Read the server's console first: it names the resource, the file and the line.

| What you see | What to do |
|---|---|
| `xel_core not started: config/config.luau: ...:7: Expected ','` | You changed a setting, and a comma or a quote is missing at line 7 or the one above |
| `nobody can play` | The database can't be opened or read. The line above says why: often a full disk, or a file copied from a newer version. Who joins is told that the server can't read its save |
| `CAN'T SAVE` | The disk refuses. Nothing is lost while the server runs: make room, and wait for `saving works again` |
| Players see "This server is for free roam" | They are in story mode. They have to switch to free roam |
| The interface doesn't open | After 20 seconds the player is told to type `/char`. Their PC lacks WebView2, or it was blocked |
| Weapon items say that weapons are switched off | The platform's `weapons` resource isn't running: `start weapons` |
| "There is no garage to deliver to yet" at a dealership | Put down a `garage` without a `job` |
| `/place` says that no resource uses a type | The resource it belongs to isn't running: `resources` shows it |
| A command answers "You are not allowed" | [Staff groups](../xel_core/configuration/groups.md) |
| A place is on the map, but the key says "Too far away" | The player's position reaches the server a moment late. Give the place a larger `radius` |
