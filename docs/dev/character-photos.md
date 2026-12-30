# The pictures of the character screen

`tools/character-photos.mjs` takes the pictures of [`xel_character`](../addons/xel_character.md#the-pictures) in the game: somebody
wearing each piece in turn before a purple wall, cut out, and put on the sheet. For new clothes or hairstyles in `looks.luau`, or to
take a part again. The pictures of hair, faces, eyebrows, beards, make-up, clothes, vests, belts, badges, backpacks and accessories were taken this way.

It doesn't do tattoos, toenails, the shapes of the body, teeth and grillz: those keep the pictures they have. Teeth only show when somebody
crouches in fear, and the moment with the mouth open was picked by hand.

## What it needs

- Windows, and [Node.js](https://nodejs.org) 24 or later.
- A test server on the same PC, with XEL, and nobody else on it. The weather and the time change while pictures are taken.
- The game in a window or borderless, on a screen with HDR on. On a screen without it the colours haven't been tried.
- FFmpeg with `gfxcapture` (Windows' own way to record one window) and `libaom-av1`: 9.1 has both. `FFMPEG` names it if it isn't on
  the path.
- The `luau` program, as for the [tests](testing.md#running). `LUAU` names it.
- About 1 GB of free memory while hair is taken with the game in 4K: it looks back at the last two seconds.

It only sees the game's own window, not the rest of the screen, and nothing leaves the PC.

XEL's own displays are hidden meanwhile. The game's map stays on the screen, as there is no documented way to hide it: the pictures are
of the middle of the window, so it isn't in them.

## Taking them

Pick a folder outside of the repository for what it makes: a few megabytes a picture.

```
node tools/character-photos.mjs install D:/photos --server D:/test-server/resources --game game.exe
```

`--game` is the name of the game's program, as the Task Manager shows it. This puts two small resources on the test server:
`xel_photos` stands people before the wall, and `xel_photos_files` hands it the orders. Restart the server, or type in its window:

```
refresh
start xel_photos_files
start xel_photos
```

Be in the city with a character, out in the open, then leave the game alone. No menu or console may be over it.

```
node tools/character-photos.mjs take D:/photos m:hair:170-173 f:top:118
node tools/character-photos.mjs cut D:/photos
```

| What | Which pictures |
|---|---|
| `all` | Every one |
| `hat` | Every hat, for men and women |
| `f:hat` | Those for women |
| `f:hat:3,10-14` | These, by their place in `looks.luau` |

In a long run one takes two to three seconds, in a short one of different things six to eight. Those that are there already are left
out, so the same line goes on where it stopped; `--again` takes them anew. Ctrl+C stops after the one it is at. At the end, or four minutes after the last order, the player has the game back, and the
weather and the time are as they were.

`cut` puts an overview of each part in the folder `look`. **Look at them all**: a menu, a blink or the wrong hand only shows there.

## When one is wrong

| What one sees | What to do |
|---|---|
| Closed eyes, hair in the face, a curled hand, something in front | `take` it with `--again`: people move, so it comes out different each time |
| Long hair blown to a side | The wind. The first moment somebody is there is the one that is used, but long hair often moves by then. `take` it with `--again`, a few times if need be: this isn't solved |
| A ring, a watch or a bracelet that isn't there | It is worn on the other hand: `--view wristL`, `wristR`, `ringL` or `ringR`. `front` and `wristS` show it from other sides |
| Something else covers it | `--with legs=66c4f754` has them wear another piece with it, `--without hair` none |
| A dark patch beside the shoes | `cut` it with `--floor`: the colours of shadow it takes for the floor's, of `dark`, `blue` and `deep`. `gaps` also empties large gaps, `lit` takes none |

Some pieces are only in the game while somebody who wears them is there: the tool brings that person first, out of sight. A backpack is
the object from `bags` in the settings of `xel_character`, put behind whoever wears its straps.

When it has to stay so for the next time, put the piece in the tables at the top of `tools/character-photos/people.luau`.

## Putting them on the sheets

```
node tools/character-photos.mjs sheets D:/photos
node tests/page.test.mjs
node tools/character-photos.mjs remove D:/photos
```

`sheets` writes the sheets, the walls and the number of pictures in `sheets.luau`. A part of which only some were taken has the
others packed a second time, which costs them a little: when many change, take the whole part.

A resource may send 6 MiB, and `xel_character` is close to it. When the test says that it is too big, `--quality 45` packs more tightly
(43 is what the sheets have; a higher number is smaller and less sharp).

`remove` takes the two resources off the test server.

## How it works

| File in `tools/character-photos/` | |
|---|---|
| `people.luau` | Who stands there for each picture and what they wear, from `looks.luau`, `gear.luau`, `kit.luau` and `pieces.luau` |
| `views.mjs` | Where the camera is for each part |
| `game.mjs` | The orders to the server, and the picture of the window |
| `find.mjs` | Where the hand or the face is, and the moment with the eyes open |
| `cut.mjs` | The person without the wall and the floor, on the backdrop |
| `tiles.mjs`, `sheets.mjs` | The files |
| `server/` | The two resources |

The wall is an object 80 metres above the player, so that no light or person of the city gets into the picture. Clothes are cut out by
comparing each point with the same place when nobody stood there; hair by how much purple shows between the strands. The hair sheet
there is tells where a face goes, so that a new hairstyle sits as the others do.
