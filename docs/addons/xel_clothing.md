# xel_clothing

A clothes shop: about 4,000 pieces to try on, and buy. Tops, jackets, trousers, dresses, shoes, hats, glasses, masks, watches and necklaces.

::: warning Needs FasterMP build 193
Before that, the shop says so and nothing else happens.
:::

## Opening a shop

Stand where the counter should be:

```text
/place add clothing main
```

[`/place`](../xel_core/places.md) has the settings of every place, such as who stands there and for which job it is.

## How it works

- Whatever one chooses is worn at once. Everyone around sees it.
- One pays at the end, for what is new. Taking something off is free.
- Who leaves without paying has their own clothes back.
- The clothes stay with the character: after a death, after coming back, on every restart.

## Who can change clothes

Every look can be dressed, with a version of FasterMP that takes a body's own clothes off (`skin.outfit` with `replace`). What one wears from the shop is then the whole outfit: the look's own clothes come off.

Someone who comes in their look's own clothes starts from plain ones (`basic`), free, so the first piece they change doesn't leave them bare.

## The character creator

While `xel_clothing` runs, the creator of `xel_core` has a **Clothes** row: their look's own clothes, or chosen piece by piece, free, from the parts of `creator`. What they choose is kept as if bought here.

## Settings

`resources/xel_clothing/config.luau`. After a change: `restart xel_clothing`.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `locale` | string | `nil` | `nil`: the language of `xel_core`. Or one of `Config.text` |
| `reach` | number | `6` | Who walks further away than this, in metres, is done |
| `accounts` | list | `{ "cash", "bank" }` | How one may pay, in the order shown |
| `creator` | list | `{ "top", "jacket", "legs", "shoes", "hat", "eyes" }` | The parts the character creator offers, in this order |
| `basic` | list | `{ "top", "legs", "shoes" }` | Parts that can't be left out in the creator, and are worn plain by someone who starts from their look's own clothes |
| `prices.top` | number | `35` | Tops, each. `0`: free |
| `prices.jacket` | number | `120` | Jackets, each. `0`: free |
| `prices.whole` | number | `90` | Dresses and overalls, each. `0`: free |
| `prices.legs` | number | `60` | Trousers, shorts and skirts, each. `0`: free |
| `prices.shoes` | number | `80` | Shoes, each. `0`: free |
| `prices.hat` | number | `25` | Hats and helmets, each. `0`: free |
| `prices.eyes` | number | `40` | Glasses, each. `0`: free |
| `prices.face` | number | `20` | Masks and scarves, each. `0`: free |
| `prices.wrist` | number | `150` | Watches and bracelets, each. `0`: free |
| `prices.neck` | number | `110` | Necklaces, each. `0`: free |
| `bodies.m` | string | `"fbf1dae41545b75d"` | The man who can be dressed. Leave it |
| `bodies.f` | string | `"6b13b6b43f959856"` | The woman who can be dressed. Leave it |
| `Config.text` | table | | Every text players read, by language: the names of the clothes are there too |

## For scripts

What someone wears is in the metadata `clothes` of their character: where it is worn, and the hash of the piece.

```lua
XEL.registerCommand("hatless", { playersOnly = true }, function(ctx)
	local clothes = ctx.player:getMeta("clothes")
	if clothes and clothes.hat then
		print("wears the hat " .. clothes.hat)
	end
end)
```

The list is `resources/xel_clothing/clothes.luau`, written by `tools/clothes.mjs`. The names come from the community hash database of NotHGM, MIT licence. Underwear, armour and nails are left out.
