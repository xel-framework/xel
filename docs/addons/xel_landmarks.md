# xel_landmarks

The game's own shops, petrol stations and the like on the map, for a server that [hides the game's
icons](#hide-the-games-own-icons-first): these come back without its missions, houses and impounds. They only show where something is. What players can use is
what stands there by [`/place`](../xel_core/commands.md#place). Where such a place of the same sort shows on the map, within 30 metres, this one leaves its blip out.

Every player chooses for themself which kinds they see, with [`/blips`](../xel_core/commands.md#blips). The settings say how it is
until they do: petrol stations, car customs, stores, gun shops and car dealers show, and banks, clothes shops, hospitals,
police stations, barbers, tattoo shops, pawn shops, liquor stores, jewellers, restaurants and bars wait in the menu.

| In the menu | What a player sees |
|---|---|
| Off | Nothing of that kind |
| On | They show when they come close. Nothing stays at the edge of the small map (the default) |
| Always | All of them stay at the edge of the small map, however far away: the player's own choice |

What stays at the edge is pink, because the game keeps no other colour there. By default nothing is: no kind is pinned, so no pink icon sits at the edge of the small map, and the big map shows them as before.

## Hide the game's own icons first

The platform hides the game's icons all of them or none. While they still show, the game's shops are on the map
already, and `xel_landmarks` would put them there twice.

**Only the icons**, where the platform has it (`map.hide_game_icons`): set
[`blips.game = false`](../xel_core/configuration/main.md#blips) in `xel_core/config/config.luau`. The rest of the game stays as it is.

**With an empty world**, on any platform build. In `server.toml`, set the line that is there:

```toml
empty_world = true
```

An empty world also switches off other things of the game, such as its shops, its cash machines, its phone and its weapon wheel. Those
you want to keep go at the end of the file:

```toml
[empty_world_parts]
block_phone = false
block_weapon_wheel = false
```

Then type `restart now` in the server's window. The platform's own guide
lists every part, and what else comes with an empty world. XEL's [ready-to-play pack](../getting-started/ready-server.md) has `empty_world` on already.

## Configuration

`resources/xel_landmarks/config.luau`. After a change: `restart xel_landmarks`.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `locale` | string | `nil` | `nil`: the language of `xel_core`. Or one of `Config.text` |
| `always` | number or `"all"` | `0` | How many of a kind stay at the edge of the small map: the nearest ones. `0`: none, icons show only when close. A kind may have an `always` of its own (none does by default) |
| `kinds` | table | 16 kinds | Each has `on` (whether it shows until a player chooses), `icon` ([all of them](../xel_core/blips.md)), `colour` and `at`, where they are |

## How many at once

About 170 show by default. The platform takes 100 marks from one resource; where it has `map.blips`, `xel_core` draws the others that
can keep their look. On one without it a player sees the 100 nearest, which change as they
move. For all of them there, in `server.toml` (a game takes 500 in all, so
leave some to the places of `/place`):

```toml
map_marks_per_resource = 200
```

## Where the positions come from

From the game's own icons, to the metre. The game has none for car dealers, hospitals and police stations: these three kinds come
from a map its community fills in (CC BY 4.0), by way of
[Kerosene](https://github.com/ACDevkit/Kerosene/blob/main/data/locations.txt), whose file names its authors. They were put there by
hand, so a few are some metres off. To correct one, stand there, type
[`/coords`](../xel_core/commands.md#coords), and change it in the configuration.
