# Blips

The marks of the game's map. These are the game's own pictures, photographed on its map one by one: click one to copy its
name, and give it to a kind of place in a script, or to a single place.

```lua
XEL.registerPlaceType("tattoos", {
	label = "Tattoo shop",
	prompt = "Get a tattoo",
	icon = "blip_store_tattoo",
}, function(player, place)
	player:notify(place.label)
end)
```

```text
/place set 12 icon blip_store_gun
```

::: warning Not on build 192
Scripts choose blips since build 193 of the platform. Before that, places are plain points.
:::

## Blips made in game

Staff put marks on the map from `/admin`, under **Blips**: choose a family, then an icon by its picture, then a colour
it can take, then the name on the map and who sees it, everyone or one job. The blip goes where you stand.

- They show on the **whole map**, wherever the player is. They do nothing else: no key, no mark on the ground.
- 400 marks are on a player's map at once, on a platform that has `map.blips`; 100 on one that doesn't. Blips come first,
  nearest first, then the places near the player, as many as [`blips.max`](configuration/main.md#blips).
- 100 of them have their colour for sure, those with one before the white ones. Over 100 with a colour, the farthest are white
  with their own icon, until the platform colours those of `map.blips` too.
- Each one can be changed from its line: name and who sees it, icon, colour, moved where you stand, or removed.
- Who may: those who may use [`/place`](commands.md#place). They are places of the type `blip`, so `/place set` works on
  them too.

Scripts make the same kind of place with [`mapOnly = true`](places.md#registerplacetype).

## Which one to take

- **On a pin**: `blip_store_gun`, `blip_garage`, `blip_activity_golf`. These are for places.
- **Without a pin**: `blip_ambient_store_gun`, `blip_car`, the emojis. They are smaller. Before the platform had
  [colours](#colours) they came out black.
- **Unnamed**: only the game's code for it is known. Give the code in place of a name, `0x` included.

Many come as a pair: `blip_store_gun` is the pin, `blip_ambient_store_gun` the same drawing without it.

## All of them

<Blips />

*On GitHub this list is empty: [see it on the site](https://xel-framework.github.io/xel/xel_core/blips).*

## Colours

The colour fills the pin. Without a pin, the drawing itself takes it. Give it to a kind of place, or to one place:

```lua
XEL.registerPlaceType("pawnshop", {
	label = "Pawn shop",
	prompt = "Sell something",
	icon = "blip_store_pawn",
	colour = "green",
}, function(player, place)
	player:notify(place.label)
end)
```

```text
/place set 12 colour red
```

| | Colours |
|---|---|
| On a pin | `white`, `black`, `blue`, `green`, `pink`, `purple`, `red`, `teal`, `yellow` |
| Without a pin | `white`, `grey`, `blue`, `green`, `pink`, `purple`, `red`, `teal`, `yellow` |

White is what you get without a colour, and what shows the emojis as they are. These are the game's own colours: no other can be
made. XEL tells the two kinds apart by the name, so an unnamed blip without a pin stays black.

::: warning After build 194
Colours came to the platform on 17 December 2026, after build 194. Before that, pins are white and the others black, and nothing breaks.
:::

## Two icons at one shop

Where the game's own icons show, a shop of the city has the game's icon and yours. With `empty_world = true` in `server.toml`,
as in XEL's [ready-to-play pack](../getting-started/ready-server.md), the game's are hidden already.

Without an empty world, set this in `xel_core/config/config.luau`, then `restart xel_core`:

```lua
Config.blips.game = false
```

It takes a platform that has `map.hide_game_icons`; on an older one nothing changes. All the game's icons go, its gangs and strangers
with its shops: the platform can't take off one alone. [`xel_landmarks`](../addons/xel_landmarks.md) brings the shops back, those that have a
place of yours left out.

## In the list of the map

The 12 marks nearest to a player, places or blips, also have a row in the list beside the game's map, under *Personal*: they pick one there and the
map goes to it. The game keeps its other categories for its own places. `blips.listed = false` in the
[configuration](configuration/main.md) takes them out. In that list a coloured place can show another icon, its colour's.

## Zooming out

On the big map, some blips are still pictures when you zoom out, and others shrink to a small square until you zoom in.
It isn't the picture that decides. Each mark has a **style** too:

| Style | Zoomed out | The game uses it for |
|---|---|---|
| `blip_style_store_priority` | Picture | Barbers, clothes, tattoos, electronics |
| `blip_style_mission` | Picture, pink | Missions |
| `blip_style_center` | Picture, on black | |
| `blip_style_store` | Small square | Bars, petrol stations |
| `blip_style_store_robbable` | Small square | Food, convenience stores |
| `blip_style_activity` | Small square | Races |

The platform puts every blip of a script on `blip_style_store`. So **all of your places are small squares zoomed out**, whatever
their picture, and a script can't choose another style today.

## Where the names come from

The game keeps a code for each blip, not its name. We found the names by trying words until their code was the right one, so a
name here is the game's own. If you find another, [tell us](https://github.com/xel-framework/xel/issues).
