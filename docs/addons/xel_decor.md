# xel_decor

Two things for [`/place`](../xel_core/places.md#the-menu), both from files of your own:

- **Your own pictures as map icons.** A PNG in `icons/` can be the icon of any place, or of any
  [blip staff put on the map](../xel_core/blips.md#blips-made-in-game).
- **Objects around a place.** A map file in `maps/` can stand around any place: a shop counter, a market stall, an office. It
  moves and turns with the place, and goes with it.

It needs platform p11.202 (build 197) or newer.

## In the game

| What | How |
|---|---|
| One of your pictures on the map | `/place`, a place, **Map icon**, **Pick it from the pictures**, **Your own pictures**. Or `/place set 4 icon paw` |
| Objects around a place | `/place`, a place, **Decor**. Or `/place set 4 decor stall`. **Put one here** asks for it too |
| None again | **Decor**, then **None**. Or `/place set 4 decor` |

These come with it:

| Pictures | Decors |
|---|---|
| `paw`, `music` | `counter` (shop counter), `stall` (market stall), `desk` (office desk), `workshop` |

A decor is laid out from where you stand as you make the place: its front is ahead of you, its shelves are behind you.
The office desk has been seen in the game. **The shop counter, the market stall and the workshop not yet**: their objects
exist, but one may face the wrong way or stand too close to another. To correct one, change its map file as
[below](#objects-around-a-place).

## Your own pictures

1. Put the PNG in `resources/xel_decor/icons/`.
2. In `resource.toml`, add it to `files`: `"icons/anchor.png",`.
3. In `config.luau`, add a line to `icons`:

   ```lua
   Config.icons.anchor = { file = "icons/anchor.png", colour = "teal", label = { en = "Harbour", fr = "Port" } }
   ```

   or the same inside the table: `anchor = { ... },`.
4. In the server's window: `refresh`, then `restart xel_decor`.

**The game takes only the shape of a picture.** What isn't transparent is drawn in one colour; the picture's own colours are
lost. A picture without transparency shows as a plain square.

| | |
|---|---|
| Size | 256 pixels a side and 300 KiB at most. The game draws it in 64 × 64: keep it simple |
| Name | 1 to 32 small letters, digits, `_` and `-`. Not `none`, not `default`, nothing that starts with `blip_` or `0x` |
| How many | 8 from one resource and 10 from all of them, in use at once. The others in the list take no room |
| Colour | That of the place, or else that of the picture. Blue is a square on the big map, and white and red only show there once zoomed in |

If a player's game can't draw a picture (an older platform build, no room left, `xel_decor` stopped), they see the game's own icon
for that type of place. Players who chose plain points instead of icons see points.

## Objects around a place

A map file is the platform's: its page says what is
in one. Every object needs all six of its fields:

```json
{
  "version": 1,
  "objects": [
    {"model": "0xb8c7e92190547bc2", "pos": [90000, 90000.5, 100], "rotation": [0, 0, 0], "solid": true, "frozen": true, "distance": 100}
  ]
}
```

`model` is the number of an object of the game. From its name, with Node.js, in the folder of XEL:

```text
node tools/model.mjs prop_am_gazebo_01a
0xb8c7e92190547bc2  prop_am_gazebo_01a
```

To add one:

1. Put the file in `resources/xel_decor/maps/`, with a name that ends in `.map.json`.
2. In `resource.toml`, add it to `maps`: `"maps/kiosk.map.json",`.
3. In `config.luau`, add a line to `decors`:

   ```lua
   Config.decors.kiosk = { map = "maps/kiosk.map.json", label = { en = "Kiosk", fr = "Kiosque" } }
   ```
4. In the server's window: `refresh`, then `restart xel_decor`.

**The place is a point in the file.** The objects stand around the place as they stand in the file around that point:

- Files like those that come with it have the point at `90000, 90000`, with the floor at `100` (`bench` in the config). `x` is
  to the right, `y` is ahead. It is far out at sea, because the game also shows a map file where the file says.
- For a map file made in the city, stand on the point you want, type [`/coords`](../xel_core/commands.md#coords), and write it:
  `at = { x = 12.5, y = -40.2, z = 31.1, heading = 90 }`. The objects then stand there **and** around your places.

What a file hides (`hide`) is hidden where the file says only, not around places. Two objects of the same model less than 2 metres
apart: the game may show only one, and the server's window says so as it starts.

## Configuration

`resources/xel_decor/config.luau`. After a change: `restart xel_decor`.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `locale` | string | `nil` | `nil`: the language of `xel_core`. Or one of the languages of the labels |
| `icons` | table | 2 pictures | name = `{ file, colour, label }`. `label` is a text, or one for each language |
| `decors` | table | 4 decors | name = `{ map, at, label }`. `at` is the place's point in the file: `bench` when left out |
| `bench` | point | `90000, 90000, 100.95` | The point of the files that have no `at` |
| `most` | number | `400` | Objects at once, for every place together. The platform stops at 512. The oldest places come first, and a place that has no room gets none of its objects: the server's window says which |

## When it doesn't work

| What you see | Why |
|---|---|
| The server's window says `xel_decor not started` | A file in `files` or `maps` isn't there, or a map file has a mistake. The line names the file. The rest of XEL runs on, and after a `restart` what stood there before stays until the file is right |
| No **Your own pictures** and no **Decor** in `/place` | `xel_decor` isn't running. A list of pictures or decors that is empty isn't offered either |
| No mark on the map at all, for one player | They switched that kind of blip off in [their own Map tab](../xel_core/commands.md#blips), or the place is another job's: **Who sees its map icon** |
| The game's icon instead of the picture | See [above](#your-own-pictures). The reason is in the player's own console |
| A square instead of the picture | The PNG has no transparent background |
