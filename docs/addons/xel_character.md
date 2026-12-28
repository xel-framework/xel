# xel_character

The character screen: a face, a skin tone, hair, eyebrows, a beard, a body, tattoos, an outfit, and hats, glasses, watches, jewellery, vests, belts, backpacks, diving tanks and teeth, chosen with the mouse from pictures. The person stands beside it and changes as one chooses.

With a controller, on a platform that says its buttons to scripts: the arrows or the left stick go from one thing to the next, **A** chooses, **B** goes back to
the categories, **LB** and **RB** change category, **X** undoes, and the right stick turns the person and comes closer.

::: warning Needs a version of the platform that can make people
It uses `skin.make`, `peds.place` with `pieces` and `ped.hide`, which no released build of the platform has yet. Until then the look **Your own face** is hidden from players and the rest of XEL works as before.
:::

## How it works

- A new character whose look is **Your own face** starts on this screen. The button at the bottom ends it.
- When a new character is made, **Look** offers **Make my own** (first) or **Ready-made**. Make my own: the face, hair,
  body and clothes are chosen on this screen right after. Ready-made: one of the styles of
  [`config/models.luau`](../xel_core/configuration/looks.md), as before. With only one kind of look, there is no choice.
- **Change look**, in the list of characters (or Space), plays that character and opens this screen once they stand in the
  city, one time. Someone with a face of their own changes it; someone with a ready-made look makes a face, and gets a new
  body for it. The button shows only while `xel_character` runs.
- With [`everyone`](#settings), every new character makes their own face: Ready-made isn't offered, and a character that
  still has a ready-made look comes here the next time it plays, once.
- The player is out of sight meanwhile, and someone stands in for them: made again at each choice, in about a second. The player is made once, at the end.
- Drag to turn the person, use the wheel to zoom. **Before** shows who they were when the screen opened, **Undo** goes one step back, **Random** picks someone.
- The look stays with the character: after a death, after coming back, on every restart.
- Nobody is ever undressed: underwear, a top, trousers and shoes are always there. A dress takes the place of the top and the trousers.
- In the **Tattoos** and **Body** tabs the person wears light clothes, so that the skin shows, and turns to the side of the tattoo. Their own clothes are back in the other tabs.
- 173 hairstyles for men and 148 for women, each with its picture.
- The list on the right shows a small picture of what is chosen, and the top of the tab says which one it is, of how many: `81 / 173`.
- In the **Hair**, **Beard** and **Make-up** tabs they take off their hat, mask and glasses, and have them back in the others.
- One women's jacket can't be worn with a one-piece: the last of the two that is chosen stays.
- A garment has one picture, for its style. When it has other colours, a bar at the bottom offers them.
- Nails, and tattoos on the hands, can be chosen too. Toenails only show in open shoes.
- Some tops can only be worn one way or another: outside the trousers, tucked in, open. They are worn outside and closed where they can be.
  [Under a belt](#belts-and-what-is-worn-with-them) they are tucked in.

## The pictures

Each part has one sheet of pictures in `ui/sheets`, ten in a row, in the order of `looks.luau`. `sheets.luau` says how many there are.
The tattoos of `tattoos.luau` are for both bodies and follow those of `looks.luau`. Their pictures
are in [`xel_tattoos`](xel_tattoos.md): without it, the screen shows an icon in their place.

They are taken in front of a purple wall. With [`background = "gray"`](#settings) the page takes the colour out of the wall and leaves
the person as they are, so both come from the same files. `ui/sheets/walls` has a small picture for each sheet, white where the
wall is. Tattoos and toenails have none: there, what is purple is the wall.

The files are AVIF pictures under the name `.webp`, which keeps them within what a resource may send.

For new clothes or hairstyles, [`tools/character-photos.mjs`](../dev/character-photos.md) takes the pictures in the game and puts them on the sheets.
A piece without a picture has an icon: the tail among the men's belts, which only shows from behind.

## The body

Weight, muscle, shoulders, chest, belly, arms, forearms, bottom, thighs and calves, each in steps from least to most. Women also have the lift of the chest and the width of the hips: on the man's body these two change nothing one can see, so they are left out.

## Vests, belts, badges, diving tanks and teeth

The **Gear** tab has vests, belts with their pouches, badges, [backpacks](#backpacks) and diving tanks. The **Teeth** tab has teeth and grillz.

- **They are for looks.** A badge gives no rights, a diving tank gives no air, and a vest chosen here stops nothing: armour is what the
  [bulletproof vest](#the-bulletproof-vest) has. With [`vest = false`](#settings) the game counts most of these vests as armour (50 points), full again
  each time the clothes are put on.
- What the police wear (every badge, their vests and holsters) isn't offered: nobody can dress up as an officer.
  [`/uniform`](#uniform) has it, for the uniform of a job. With [`police = true`](#settings) anyone may choose it.
- Badges, most belts, most grillz and some diving tanks belong to [one of the street people](#clothes-of-the-street-people): they are there with
  `street = true` only, and the other players see them only with a platform that takes their owners.
- **Random** leaves both tabs as they are.
- A uniform takes the place of the vest, the belt, the badge, the backpack and the diving tank too. Teeth stay.
- A vest and a jacket aren't worn together: most jackets hide the vest, and through the others it comes out. The last of the two that is chosen stays.
- Under a vest, the game doesn't draw the diving tank.
- A diving tank and a duffel bag ([`xel_bag`](xel_bag.md)) both hang on the back: with the two, one may go through the other.
- Teeth only show when the mouth is open.

Each piece was put on someone in the game, build 198, one by one.

### Belts and what is worn with them

A belt lies on a top that is tucked in, and sinks into any other. The tops that go under one have **Tucks in** on their picture: 48 for men
and 23 for women, some only in some of their colours. With another top the belt comes off, and a line on the screen says why.

Belts with things on the hips (holsters, pouches, a climber's harness) come through a jacket and a long vest, so they come off under those
too. A bag worn in front stays.

### Badges

The game's own badge is pinned on the shirt: a jacket or a vest covers it, and it sinks into a hoodie. Over those the character wears one
of XEL's instead, an object the server hangs on the chest, seen by everyone near. Over any other top it is the game's.

- On the screen it is there while **Badge** is chosen, as the bag of a [backpack](#backpacks) is.
- It is worn as the police wear theirs: on the left breast of what is on top. Each vest has a place of its own, clear of its patch, its
  letters and its straps.
- It is the same for men and women. How far out it sits was measured on every jacket and vest of the screen and on the thick tops, and follows
  the body: weight, muscle and chest push the clothes out. The numbers are in `kit.luau`.
- For a badge of your own: change `models/xel_badge.png` (each side a power of two) or the shape in `models/xel_badge.model.json`, restart
  `xel_character`, and put the number the server then says `xel_badge` is on in [`badge`](#settings), without its `0x`.
- It needs a platform with `props.attach`. Without it, or with `badge = false`, the game's own is worn, under the clothes.

### Backpacks

Six backpacks for men and women, some in several colours. What the game has as clothes is only their straps. The bag itself is an object
the server hangs on the back, seen by everyone near: which one goes with which straps is in [`bags`](#settings).

- The straps are worn wider over a jacket, a vest or a loose top.
- The bag comes off in a vehicle, and while the character carries a bag from the inventory, which has the same place (with [`xel_bag`](xel_bag.md), which hangs it there).
  It is back right after.
- When the clothes change, the bag is gone for a moment and hung again: the game makes the person anew, and what hung on them before could fall off for good.
- On the screen the bag is there while **Backpack** is chosen. Nothing can be hung on the one who stands in for the player, so it is an object
  behind them: they stand still for it, and dragging moves the camera round them. In the other parts they stand as usual, without it.
- It needs a platform with `props.attach` and `prop.place`. Without them only the straps are worn.

## Accessories in the pockets

Hats, glasses, masks, necklaces, piercings, watches, bracelets, rings and gloves are things in the inventory, one a slot.

Putting one on or taking it off is immediate: only that piece changes. Taking off alone needs a platform with `skin.take_off`, putting on one with
`skin.outfit`. Without them, and for a piece only one of the street people has, the whole person is made again, which takes longer: at most every
eight seconds.

- What is worn is marked **Worn**. Using it takes it off, using it again puts it on, and another of the same kind takes its place.
- It is given, dropped, put in a boot and taken like anything else. Once it has left the pockets it is no longer worn, and it isn't worn by whoever
  gets it until they use it. Things put in a bag count as gone from the pockets.
- A [clothes shop](#the-clothes-shop) gives the thing with the look, on. With no room left in the pockets nothing is bought and nothing is paid.
- Characters from before get the things for what they wear, once. With full pockets nothing changes for them until there is room.
- A piece made for a man doesn't go on a woman, nor the other way round: **That doesn't go on you**.
- In uniform, a hat and gloves are put on under it, and show when the uniform is off.
- After a death they stay on, with `death.loseItems` too.
- In a fight the game knocks off hats, glasses and masks. One that fell is back in the pockets, no longer worn, and a notice says so. Not in uniform.
- **Style** says which one it is: its number among the pictures of the screen, then its colour.

Vests, belts, badges, backpacks and the clothes themselves are only chosen on the screens; the clothes can be
[folded](#folded-outfits). [`accessories = false`](#settings) keeps the rest that way too.

## The bulletproof vest

An item, `bulletproof_vest`: use it to put it on, use it again to take it off. It is the only armour there is.

- It is sold in the [gun shop](xel_shops.md), and police on duty take one at their [armoury](xel_jobs.md).
- What it still stops is written in it, and shown as **Protection**: 50 for a new one. Each hit takes from it, and at 0 it is gone. Taking it off and on
  again, a change of clothes, a uniform, a death or a restart neither mend it nor take from it.
- It is worn over the clothes, and over a uniform; the police on duty have one of their own. A jacket is off while it is on, and back after.
- Out of the pockets, given or taken, it is no longer worn, and it keeps what it has.
- A dose of [`xel_grow`](xel_grow.md) that gives armour adds to it for a while. That goes first, and isn't kept.
- What a hit took is said by the player's own game, as their health is. The server only ever takes less for an answer.
- It needs a platform with `armour.get` and `armour.set`. Without them the vest is only seen.

## The clothes shop

Someone with a face of their own who goes to a [clothes shop](xel_clothing.md) gets this screen, with the clothes and extras only. The prices are the shop's, and what is new is paid at the end. Who leaves without paying has their own clothes back.

### Folded outfits

What somebody wears can be folded into one thing, **Folded outfit**, to be given, kept in a boot or a stash, and put on again.

- **Fold my clothes** in the actions menu, or `/fold <name>` to give it a name. They are left in the simple clothes everybody starts
  with: nobody is ever without any, and those can't be folded.
- Using the thing puts it on, and what they wore takes its place in the pockets, under its own name.
- Only clothes: top, jacket, one-piece, trousers, socks, shoes, vest and belt. Hats, glasses and the like stay on, as do the badge, the
  backpack and the bulletproof vest.
- One made for a man doesn't go on a woman, nor the other way round. On duty in uniform, the change is seen when it comes off.

### The racks of the game's stores

The game's own stores sell sunglasses, hats and other accessories on a page of their own. What is paid there comes to the pockets as
the [thing](#accessories-in-the-pockets), at the game's price, and the game's own copy goes. It isn't put on by itself: using it does.
With no room in the pockets, the money goes back.

It needs [`money.game`](../xel_core/configuration/main.md) in `xel_core`, `accessories` and `racks` here, and a platform with `items.list`,
`items.remove`, `skin.states` and `shop.hide`. Without one of them, those stores don't show glasses, hats, masks and jewellery, and players
buy them at a [clothes shop](xel_clothing.md).

- The price is the game's: from $2 for some glasses to $8,400 for a necklace.
- Only what the character screen has too. Something else bought there stays the game's, and is gone at the next change of clothes.
- The gun shops never show their body armour: the [bulletproof vest](#the-bulletproof-vest) is an item.
- Indoors, one of the game's own people stands under the floor, seen by nobody: without them, the store's page shows a character made here
  without a face.

## Clothes of the street people

The usual clothes are those every game can show on anybody. About 16,700 more exist, but each belongs to one of the people of the street, and the game knows it only while that person is near. With `street = true` they are in the same tabs, after the others, and in the clothes shop at the same prices.

What to know before turning it on:

- **The other players see them only with a platform whose `skin.make` takes `donors`.** With one that doesn't, build 198 among them, they see the character without that piece, or with something else. Up to 4 people's clothes at once: those of a fifth aren't seen by others.
- Their pictures are in [`xel_streetwear`](xel_streetwear.md): without it, an icon stands in for them. More than 1,400 new choices, each with its colours.
- Somebody who has the piece has to be near, out of sight. Those who have what the page shows are brought while the player looks, up to 15 of them, and stay until the screen closes. A piece chosen before its owner is there takes a few seconds; about one with a platform whose `peds.place` takes `donors`.
- The game made them for one person: some show the body through them, or go badly together. The player judges.
- Work clothes are among them, police shirts too. [`drop`](#settings) takes a piece out.
- On coming in, the character first wears an ordinary piece in its place, and their own a few seconds later.
- **Random** never picks one.
- With `world.set_cops(false)`, the platform takes away the police a script places: clothes only the police have may then be missing.
- Turned off again, or when nobody could be brought, an ordinary piece takes its place. Nobody is ever undressed. What was bought comes back when it is turned on again, unless the character was changed in the meantime.

Swimwear and underwear are among them, as a top, as trousers or as a dress: the plain underwear every character has stays beneath, so
nobody is ever bare. The clothes of the story's characters are never among them.

## Barbers and tattoo parlours

```text
/place add barber main
/place add tattoo main
```

The same screen, with only what they change: hair, eyebrows, beard, make-up and nails at a barber's, tattoos at a parlour. One tries everything on, and pays at the end for what is new. Taking something off is free. Who leaves without paying is as they were.

Only someone with a face of their own can use them. The others are told so.

The prices are in `Config.shops`, one for each part. A part without a price isn't offered.

## Uniforms

On duty, the police and the ambulance wear a uniform instead of their clothes; glasses, masks and jewellery stay. Off duty, or in another job, they have their own clothes back. What is kept with the character never changes.

**Put the uniform on or take it off**, in the job menu, is for work in plain clothes. The choice stays until it is changed.

Only someone with a face of their own wears it. `Config.uniforms` has one for each job, and any job can be added. `Config.uniforms = {}` turns them off.

Or put one together in the game, with [`/uniform`](#uniform): the character screen opens with only clothes, for nothing, and what you
keep there is what that job wears on duty, from the grade you name up. Your own clothes don't change. A uniform made this way comes
before the one of the configuration. Men and women have one each, so do it once with a character of each.

::: warning What the others see
The uniforms are clothes that only some of the game's own people have. On platform p11.202 the others may see someone in uniform without a part of it.
:::

## Where it happens

Where the character stands: for a new one, the place of a first arrival, set with [`/setspawn`](../xel_core/commands.md#setspawn). Pick an open spot, with three metres free in front of the player for the camera.

## Commands

### /face

```text
/face [player]
```

Opens the screen for a player, or for oneself. A character with another look gets a new body.

- **Who:** `admin`.

### /fold

`/fold [name]`

For everyone. Folds what they wear into [one thing](#folded-outfits), called that.

### /uniform

```text
/uniform <job> [grade] [off]
```

Puts together what a job wears on duty, for the sex of your character: `/uniform mechanic` for all of them, `/uniform mechanic 1` from
grade 1 up. With `off` that one is forgotten: `/uniform mechanic 1 off`.

- **Who:** `admin`, with a face of their own.

## Settings

`resources/xel_character/config.luau`. After a change: `restart xel_character`.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `locale` | string | `nil` | `nil`: the language of `xel_core`. Or one of `Config.text` |
| `onCreate` | boolean | `true` | The screen opens for a new character. `false`: only staff open it |
| `everyone` | boolean | `false` | `true`: everyone makes their own face. New characters can't choose a ready-made look, and one that has one comes to this screen the next time it plays, once |
| `shops.barber.hair` | number | `40` | Hair, each new one. `0`: free. Left out: not offered |
| `shops.barber.haircolor` | number | `30` | Hair colour, each new one. `0`: free. Left out: not offered |
| `shops.barber.brows` | number | `10` | Eyebrows, each new one. `0`: free. Left out: not offered |
| `shops.barber.browscolor` | number | `10` | Eyebrow colour, each new one. `0`: free. Left out: not offered |
| `shops.barber.beard` | number | `20` | Beard, each new one. `0`: free. Left out: not offered |
| `shops.barber.beardcolor` | number | `15` | Beard colour, each new one. `0`: free. Left out: not offered |
| `shops.barber.lips` | number | `15` | Lips, each new one. `0`: free. Left out: not offered |
| `shops.barber.liner` | number | `15` | Eyeliner, each new one. `0`: free. Left out: not offered |
| `shops.barber.shadow` | number | `15` | Eyeshadow, each new one. `0`: free. Left out: not offered |
| `shops.barber.blush` | number | `15` | Blush, each new one. `0`: free. Left out: not offered |
| `shops.barber.nails` | number | `25` | Nails, each new one. `0`: free. Left out: not offered |
| `shops.barber.toenails` | number | `25` | Toenails, each new one. `0`: free. Left out: not offered |
| `shops.tattoo.tattooface` | number | `350` | Face, each new one. `0`: free. Left out: not offered |
| `shops.tattoo.tattooneck` | number | `250` | Neck, each new one. `0`: free. Left out: not offered |
| `shops.tattoo.tattooleft` | number | `300` | Left arm, each new one. `0`: free. Left out: not offered |
| `shops.tattoo.tattooright` | number | `300` | Right arm, each new one. `0`: free. Left out: not offered |
| `shops.tattoo.tattoohandl` | number | `150` | Left hand, each new one. `0`: free. Left out: not offered |
| `shops.tattoo.tattoohandr` | number | `150` | Right hand, each new one. `0`: free. Left out: not offered |
| `shops.tattoo.tattoochest` | number | `400` | Chest, each new one. `0`: free. Left out: not offered |
| `shops.tattoo.tattooback` | number | `500` | Back, each new one. `0`: free. Left out: not offered |
| `shops.tattoo.tattoolegl` | number | `300` | Left leg, each new one. `0`: free. Left out: not offered |
| `shops.tattoo.tattoolegr` | number | `300` | Right leg, each new one. `0`: free. Left out: not offered |
| `uniforms.police.m.donor` | string | `"96146f1ca3588219"` | The model whose clothes these are, for a man. Left out: every game has the pieces |
| `uniforms.police.m.pieces` | list | see the file | What a man wears on duty in the job `police`, 24 pieces at most |
| `uniforms.police.f.donor` | string | `"9b6f23983acbef8a"` | The model whose clothes these are, for a woman. Left out: every game has the pieces |
| `uniforms.police.f.pieces` | list | see the file | What a woman wears on duty in the job `police`, 24 pieces at most |
| `uniforms.ambulance.m.donor` | string | `"7462bbdceb2b8c3b"` | The model whose clothes these are, for a man. Left out: every game has the pieces |
| `uniforms.ambulance.m.pieces` | list | see the file | What a man wears on duty in the job `ambulance`, 24 pieces at most |
| `uniforms.ambulance.f.donor` | string | `"8eb4dcf5d5e5a2d4"` | The model whose clothes these are, for a woman. Left out: every game has the pieces |
| `uniforms.ambulance.f.pieces` | list | see the file | What a woman wears on duty in the job `ambulance`, 24 pieces at most |
| `accessories` | boolean | `true` | Hats, glasses, masks, jewellery, watches and gloves are [things in the pockets](#accessories-in-the-pockets). `false`: only chosen on the screens |
| `racks` | boolean | `true` | What the game's own stores sell of these comes to the pockets, where the platform can and with `money.game`. `false`: those stores [don't show them](#the-racks-of-the-games-stores) |
| `outfits` | boolean | `true` | What somebody wears can be [folded into one thing](#folded-outfits). `false`: no such item |
| `vest.points` | number | `50` | What a new [bulletproof vest](#the-bulletproof-vest) stops, in the game's points; the game holds 50 at most. `vest = false`: no such item, and the game's own armour is left alone |
| `vest.m.plain` | string | `"63eebfa8"` | The piece seen on a man who wears it |
| `vest.m.law` | string | `"7e14276e"` | The same for a man of the police, on duty |
| `vest.f.plain` | string | `"aa9decef"` | The piece seen on a woman who wears it |
| `vest.f.law` | string | `"4336720c"` | The same for a woman of the police, on duty |
| `street` | boolean | `false` | `true`: also the [clothes of the street people](#clothes-of-the-street-people). The other players see them only with a platform that takes their owners |
| `police` | boolean | `false` | `true`: anyone may choose [what the police wear](#vests-belts-badges-diving-tanks-and-teeth): badges, their vests and holsters. `false`: only `/uniform` has it. Someone who wore a police vest from the clothes of the street people loses it |
| `bags` | list | see the file | The bag that hangs from each pair of [straps](#backpacks): `straps` (their pieces, for men and women), `model` (the object), `bone`, `offset` (metres: `x` up, `y` forward, `z` to the left) and `rotation` (degrees; on builds 198 and 199 the game takes them as radians, so use numbers that are the same angle in both, such as `6.4`, `12.7`, `19.2`, `89.5` or `179`). `{}`: only the straps |
| `badge` | string or `false` | `"5a5aea37833b3d5e"` | [XEL's own badge](#badges), over what covers the game's: the number the server says `xel_badge` is on. `false`: only the game's |
| `background` | string | `"purple"` | What is behind the people in [the pictures](#the-pictures) of this screen, the clothes shop and the barber: `"purple"` or `"gray"` |
| `drop` | table | `{}` | Pieces nobody may choose, by their hash: `{ ["c83bab95"] = true }` |
| `Config.text` | table | | Every text players read, by language |

## For scripts

What someone looks like is in the metadata `look` of their character: each part, and the hash of its piece.

```lua
XEL.registerCommand("bearded", { playersOnly = true }, function(ctx)
	local look = ctx.player:getMeta("look")
	print(look and look.beard and "has a beard" or "has none")
end)
```

The pieces are in `resources/xel_character/looks.luau`, those of the street people in `street_m.luau` and `street_f.luau`. Teeth, vests, belts,
badges and diving tanks are in `gear.luau`, which `tools/gear.mjs` writes. What it doesn't know of is in `kit.luau`, by hand: the backpacks, which
tops go under a belt, and what comes through what.

An accessory is an item named `wear_` and its part (`wear_hat`, `wear_glasses`, `wear_neck`...), with the hash of its piece in the metadata `piece`.
It is worn when that piece is in `look`: change `look`, not the item. The metadata `asItems` of a character says for which parts they have been given
the things they wore.

A `bulletproof_vest` that was worn once has `{id, armour}` in its metadata: its own number, and what it still stops. The metadata `worn` of a character
names the one that is on: `worn.armour` is its `id`.

`call("xel_character", "armour", source, points)` gives armour for a while to somebody whose vest still stops something: `true`, `false` when they wear
none, `nil` where this resource doesn't look after armour.

The metadata `plainClothes` is `true` for someone who took their uniform off.

**Change look** leaves the metadata `lookAgain` on the character until this resource has opened the screen.
