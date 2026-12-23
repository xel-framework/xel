# xel_clothing

A clothes shop: about 7,400 pieces to try on, and buy. Tops, jackets, trousers, dresses, socks, shoes, gloves, hats, glasses, masks, watches and necklaces.

::: warning Needs platform build 193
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

On a released platform build, the game lets scripts dress two bodies only: its two main characters. So a character who chooses their own clothes has one of those two faces. That is the look **Your own clothes** when a character is made.

A character made on the [character screen](xel_character.md), with the look **Your own face**, can be dressed too. The shop opens that screen for them, with the clothes only and at the prices below.

The other looks are people of the street, whose clothes can't be changed. When one of them comes to the shop, it offers the new look. The face changes too, and the shop has no way back: a script's [`setModel`](../xel_core/server/player.md#setmodel) does.

## Settings

`resources/xel_clothing/config.luau`. After a change: `restart xel_clothing`.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `locale` | string | `nil` | `nil`: the language of `xel_core`. Or one of `Config.text` |
| `reach` | number | `6` | Who walks further away than this, in metres, is done |
| `accounts` | list | `{ "cash", "bank" }` | How one may pay, in the order shown |
| `prices.top` | number | `35` | Tops, each. `0`: free |
| `prices.jacket` | number | `120` | Jackets, each. `0`: free |
| `prices.whole` | number | `90` | Dresses and overalls, each. `0`: free |
| `prices.legs` | number | `60` | Trousers, shorts and skirts, each. `0`: free |
| `prices.socks` | number | `8` | Socks, a pair. `0`: free. Left out: the price of `face` |
| `prices.shoes` | number | `80` | Shoes, each. `0`: free |
| `prices.gloves` | number | `30` | Gloves, a pair. `0`: free. Left out: the price of `wrist`, where they were before 1.2 |
| `prices.hat` | number | `25` | Hats and helmets, each. `0`: free |
| `prices.eyes` | number | `40` | Glasses, each. `0`: free |
| `prices.face` | number | `20` | Masks and scarves, each. `0`: free |
| `prices.wrist` | number | `150` | Watches and bracelets, each. `0`: free |
| `prices.neck` | number | `110` | Necklaces, each. `0`: free |
| `prices.vest` | number | `140` | Vests, each, on the [character screen](xel_character.md#vests-belts-badges-diving-tanks-and-teeth) only, as the four below. `0`: free. Left out: the price of `jacket` |
| `prices.belt` | number | `45` | Belts and pouches, each. `0`: free. Left out: the price of `wrist` |
| `prices.badge` | number | `30` | Badges, each. `0`: free. Left out: the price of `wrist` |
| `prices.bag` | number | `70` | Diving tanks, each. `0`: free. Left out: the price of `jacket` |
| `prices.teeth` | number | `400` | Teeth and grillz, each. `0`: free. Left out: the price of `neck` |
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

A client script that dresses someone for a while, in a uniform of its own, asks the shop to wait: say it at least every
three seconds while they wear it, and `false` when it is over. Their own clothes are put back by the shop after that.

```lua
set_interval(1000, function()
	call("xel_clothing", "lend", in_uniform)
end)
```

The list is `resources/xel_clothing/clothes.luau`, written by `tools/clothes.mjs`. The names come from the community hash database of NotHGM, MIT licence. Underwear, armour and nails are left out.
