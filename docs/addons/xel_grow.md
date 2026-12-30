# xel_grow

Cannabis that players grow themselves. They plant a seed in a pot where they stand, water it and feed it, and watch it
grow through its stages. Then they harvest it, dry the buds on a table of their own, and sell the weed. Plants and tables
are real objects in the world, everyone sees them, and they are saved. A plant grows on the server's clock, also while
nobody is near it.

Coke, meth and pills are made, not grown: cooked on a bench or a stove out of what the chemist sells, in steps the
player has to get right. Then a mixer stirs everyday things into any product, weed too: each brings an effect, and
turns some effects already there into others. Effects and purity make the price.

Players can take what they made, from the inventory: weed, coke, meth and pills each act for a while, and a dose goes
with the purity and the effects of the stack they use. Every dose leaves toxicity, and too much is an overdose.

Other players can harvest someone else's ripe plant. The police seize plants and stations.

## Setting it up

1. Start `xel_grow` after `xel_core`.
2. Put the [sellers](#sellers) down: `/place`, **The city's shops**, **Garden, hardware, seeds, chemist**, then **Put down the missing**. They
   stand at real nurseries and tool shops, the dealers and chemists out of the way. Keep the seed dealers you want, move any of them as you like.
3. Put a buyer somewhere quieter: `/place add grow_buyer docks`. It has no icon on the map: players learn where it is.
4. Herbs and spices are in the stores, with [`xel_shops`](xel_shops.md). Without it: `/place add grow_grocer market`.

## What players do

| Step | How |
|---|---|
| Buy | Pots, water jugs and fertiliser at the garden shop, a drying table at the hardware shop, seeds from a dealer |
| Plant | Use a seed from the pockets, with a pot in them. It goes in front of them. A short bar, then it is there |
| Look after it | At the plant, the key. Its menu says how far it has grown, its water, its feed and its health. **Water it** uses a jug, **Feed it** fertiliser |
| Harvest | Ripe, it says **Harvest the plant**. Buds come out, with a purity |
| Dry | Use the drying table from the pockets: it goes down in front of them. At it, **Lay out** buds; some minutes later, **Take** the weed. The weed has the purity of the buds |
| Sell | At the buyer: each stack, or everything. The price goes with the purity, and with the effects |
| Sell in the street | Aim at a passer-by with empty hands: **Sell**. See [below](#selling-to-passers-by) |

`/grow` lists their plants and tables, with how each is doing and how far it is.

### How a plant grows

| | |
|---|---|
| Water | Goes down by the hour. Without it, the plant doesn't grow, and loses health. With it, it heals |
| Feed | Goes down by the hour too. With it, the plant grows faster and the harvest is better |
| Health | At 0, the plant dies. Anyone may clear a dead plant |
| Ripe | It waits for the harvest some hours, then withers |
| Stages | Its model changes as it grows: a pot of earth, a small plant, a larger one, a ripe one. Each is a model of the game, in the config |

How much it gives and how pure it is depend on how it was looked after: water all along, feed most of the time, and
health. A plant that went thirsty for a while gives fewer buds, and weaker ones.

The purity shows in the inventory, with the item.

## Cooking

A **chemistry bench** (coke, pills) or a **camping stove** (meth), bought at the hardware shop, is put down like the drying
table. At it, **Start a batch** and pick a recipe: its ingredients go in, and the batch cooks for some minutes, at 100 %
purity.

While it cooks, steps come due, one after the other. The prompt says **Tend the batch**, and the menu says what the batch
looks like now: "It is bubbling hard, and smells burnt." Five lines: **Stir it**, **Turn the heat up**, **Let it cool**,
**Filter it**, **Press it**. The right one keeps the purity; a wrong one costs some; a step left alone past its time costs
more. Nobody tells them which sign asks for what: they learn. Then **Take** the batch.

| Recipe | Where | Takes | Gives |
|---|---|---|---|
| Coke | Bench | 2 coca paste, 1 solvent | 10 coke, in 3 steps |
| Pills | Bench | 1 base powder, 2 binder | 12 pills, in 2 steps |
| Meth | Stove | 2 base powder, 1 catalyst, 1 solvent | 8 meth, in 4 steps |

## Mixing

A **mixer** takes a stack of a product and as many of one additive. Some minutes later the product comes back with other
effects, at the same purity:

1. First, the additive **turns** effects that are there into others: honey turns jittery into dreamy, ginger turns dreamy
   into glowing.
2. Then it **adds** its own, if the product has fewer than six.

So the order matters, and mixing again changes what is there. Each product starts with an effect of its own (weed mellow,
coke sharp, meth jittery, pills giggly). Each effect adds to the price, or takes from it: glowing a lot, bitter
takes some. Two stacks with the same effects and purity are one stack. The effects show in the inventory, with the item.

The additives: orange, coffee and cola (xel_core's own), and mint, chili, honey, ginger, charcoal, sugar cubes,
vanilla and sea salt from the stores. What each one does is in `Config.additives`: change it, and the players' recipes
change with it.

### The prompt

With [`interaction`](../xel_core/configuration/main.md#interaction) at `"native"` and a platform build that has prompts on
objects (after build 196), the game's own prompt is on the plant: "Water the plant", "Harvest the plant". With
`"menus"`, or on an older platform build, XEL's prompt shows near it instead, with the same words and the key of places. The
[actions menu](../xel_core/jobmenu.md#the-actions-menu) (F5) has **The plant or station here** for everyone, too. Each way opens the same menu, and the server decides
everything again.

The camping stove always has XEL's prompt ("Use the stove"), not the game's. Seen in the game: its model is so small
that the game's prompt showed only with the camera close, and its key did nothing. A station with `gamePrompt = false`
gets the same.

## Selling to passers-by

With a product in the pockets or the bag, and empty hands, a player who aims at one of the game's own people has **Sell** beside the
game's own buttons, on F. After a short bar the passer-by answers:

- They take one to three of a product the player carries, from the pockets first and from the bag when those have none, for `price` times what the buyer pays, in dirty money. Each
  one sold also brings the buyer's price down, as a sale there does.
- Or they want none. Some of those call the police: with `xel_jobs` started, those on duty get an alert for about that
  place, with its disc on the map.

Somebody sitting in a vehicle, a car, a bike or a boat, is no customer: **Sell** isn't shown for them, and one who gets in
during the bar stops the sale. Nothing is taken, and they can be asked again later. Somebody standing against a car is one.

Each passer-by is asked once. The game gives its people no name, so this goes by their looks and where they were: one
who went away and came back may be asked again. What really bounds the sales is counted by the server: `perHour` people
asked for each character, refusals too, and `area.most` sales around one place, whoever sells. The police on duty can't
sell. Nobody is asked indoors, so shop clerks are left alone. On a beggar who asks for money, the game's own
"Give" has the key and **Sell** isn't there. Animals are left alone, and so is someone lying on the ground
where the platform tells.

It needs a platform with `peds.focus` and `ui.aim_prompt`; elsewhere nothing shows and the rest is the same. For the
game's own buttons beside it, `block_lockon = false` under `[empty_world_parts]` in `server.toml`. With a `config.luau` from
before it, there is no `Config.street` and nothing is sold in the street: take it over from `config.luau.new`, with its texts.

## Taking the products

*The use and the effects come from [#46](https://github.com/xel-framework/xel/pull/46) by BlackPhantomm (`xel_drugs`),
put on these products.*

Weed, coke, meth and pills are used from the inventory, as any item. A short bar fills, with a gesture for some (weed
and meth are smoked, pills swallowed); they can stop it, and it stops if they go down, are handcuffed or get in a car.
Then the item is gone and the dose acts:

| | What it does |
|---|---|
| At once | Health and armour (`heal`, `armour`). Armour only goes on armour they wear, and never above `use.maxArmour`. With [`xel_character`](xel_character.md#the-bulletproof-vest): on their bulletproof vest, for a while |
| While it lasts | Health back each second (`regen`), the screen's colour (`filter`), how fast they tire (`stamina`), their walking pace |
| After | Meth has a crash: it takes health back for a minute |
| Toxicity | Each dose leaves some. It goes down with time. Another product soon after counts half as much again. They are told when it gets high; higher, it takes health; at `lethal`, an overdose: they go down as from any death, and the core's going down, the ambulance and `/revive` work as usual. Down, it starts again from nothing |

They read how it feels, its effects and its purity: "Wired. Dreamy, Giggly. (90% pure)".

**Purity** makes a dose stronger: heal, armour and the health back go with it, so 60 % does 60 %. The time and the
screen's colour go from half of the numbers at 0 % to all of them at 100 % (`use.lowest`). Less pure also leaves more
toxicity: up to half as much again at 0 % (`use.dirty`). A product without a purity, from elsewhere or given by staff,
counts as `use.purity` (60).

**Effects** from the mixer change a dose, on top of the product's own (`Config.felt`):

| Effect | What it adds |
|---|---|
| Glowing | A strong colour (`Drug_Mandy_Spangled`), a quarter longer |
| Dreamy | A strong haze (`MKU_drugtrip_intro`), a quarter longer |
| Floaty | A haze, a slower walk |
| Giggly | A light haze |
| Sharp, Icy, Jittery | They tire less. Sharp walks a little quicker; jittery leaves more toxicity |
| Bright | A little quicker walk |
| Heavy, Drowsy | A slower walk. Heavy tires them sooner; drowsy lasts a little longer |
| Mellow, Warm | More health at once |
| Numb | More armour |
| Chatty, Peckish | A little longer, a little shorter |
| Clear | Less toxicity |
| Bitter | More toxicity |

The strongest colour of the product and its effects is the one that shows. So mixing coke into glowing gives it the
glowing colour instead of its own.

What each product does at 100 % purity, with its own effect:

| Product | Heal | Armour | Toxicity | Lasts | Colour | Stamina | Feels |
|---|---|---|---|---|---|---|---|
| Weed | 15 | 10 | 5 | 2 min | light haze | | Relaxed |
| Coke | | | 18 | 90 s | `POSTFX_DRUG_cokeGOOD` | 0.4 | Wired |
| Meth | | | 33 | 2 min, then a crash of 1 min | `Drug_Mandy_Spangled` | 0.24 | Tweaking |
| Pills | 15 | | 8 | 1 min | light haze | | Loose |

Health, armour and the health back need a platform build that reads them from the player's game (197 and later). Without it,
they do nothing; the screen, the stamina, the pace, toxicity and overdoses work. The screen's colours are the three
the platform takes; the pace needs `ped.set`. Each part is left out on a platform that doesn't have it.
**Not tried in the game yet**: the gestures, the colours at these strengths, the pace and the stamina.

## The police

Jobs of the types in `police.types` (the police), on duty, seize a plant or a table:

- in their job menu (F6), **Seize a plant or a table**: the nearest one, in reach;
- or in the menu of the object itself, **Seize it**.

With `police.keep`, what was ripe or ready goes into their pockets, as evidence. The owner is told.

## Thieves

With `steal` on (the default), anyone may harvest a ripe plant or take what a table has dried. The owner is told
that somebody did, not who. Only the owner waters, lays out, packs a table up, or pulls a living plant out.

## What the server checks

- Where they stand, at the key and after each bar: in reach, in the same zone, on foot, not down, not in handcuffs.
- Limits: plants and tables each, plants in an area, room between two objects, and a most for the whole server.
- One action at a time for each player, one player at a time on each object, and `pause` seconds between two.
- Items and money move in one step ([`player:exchange`](../xel_core/server/player.md#exchange)). A harvest, a batch laid
  out or taken, a table put down or packed up is marked on the object first, and the exchange carries a receipt into
  the character's data. If the server stops in between, the receipt says at the next start whether it happened: the
  object follows it. Nothing is given twice, and nothing is lost.

- A sale in the street: the player's own place, the product, how many, the price and the answer are the server's. It
  can't see the passer-by, who is each game's own, so a changed game can make one up: the two limits above hold anyway.

## Places

| Type | What players do there |
|---|---|
| `grow_garden` | The garden shop: pots, water and fertiliser |
| `grow_seeds` | The seed dealer. No icon on the map |
| `grow_hardware` | The hardware shop: drying tables, benches, stoves and mixers |
| `grow_chemist` | The chemist: ingredients. No icon on the map |
| `grow_grocer` | Herbs and spices, for a server without `xel_shops` |
| `grow_buyer` | Sell weed, coke, meth and pills. No icon on the map |
| `grow_supplier` | Seeds, pots, water, fertiliser and drying tables, all in one place |
| `lab_supplier` | Ingredients, additives, benches, stoves and mixers, all in one place. No icon on the map |

### Sellers

Each type above, except the buyer, is a line of `Config.sellers`, under its own name:

```lua
Config.sellers.grow_seeds = {
	label = "seeds", -- a key of Config.text, or the name itself: "Green Corner"
	prompt = "seedsPrompt", -- the same, for the key. Without it: "Buy supplies"
	account = "cash", -- "cash" (without it), "bank" or "dirty"
	blip = false, -- not on the map. icon = "blip_store_flower": its icon there
	ped = "a_m_x_aa_hiphop_casual_mixed_mid_00", -- who stands there: config/peds.luau of xel_core, or "random"
	retired = false, -- true: the menu of /place offers no new one
	items = {
		{ name = "weed_seed", price = 40 },
	},
}
```

- **Another seller:** add a line under a name of your own, and it is a type of place. `items` takes any item of the server.
- **Fewer:** move the items to one seller, and take the other out. After taking one out, restart the server (or `xel_core`): its
  places are off the map, and come back if the seller does.
- **In the stores:** `stores = "general"` also puts what a seller has on that shelf of [`xel_shops`](xel_shops.md#things-of-other-resources), at the same
  price, while both run. An item the shelf has already keeps its price there. The grocer has it: take it out to keep herbs and spices off the shelves.
  The hardware shop has `stores = "hardware"`: tables, benches, stoves and mixers are also in the shops with that `stock`. `sort` is what these things
  come under on a shelf with more than 12.
- An item that no running resource has isn't shown. A price or an account that makes no sense is said in the console when `xel_grow` starts.

**Only one or two sellers:** `grow_supplier` and `lab_supplier` have everything between them. The menu of `/place` doesn't offer them on a new server
(`retired`). Take that line out of both in `Config.sellers`, or type `/place add grow_supplier <name>`.

**Coming from an older version:** `grow_supplier` and `lab_supplier` were the only two, and sold everything. Those you put down are still there
and still do. For the split, put the new ones down and remove the old. If you had changed `config.luau`, the installer left yours in place: its
`Config.supplier` and `Config.chemist` go on working, with your prices. Take `Config.sellers` and the new texts over from `config.luau.new` to
have the others; while `Config.supplier` or `Config.chemist` is there, it counts before the table's line of that type.

## Commands

### /grow

```text
/grow
```

Their plants and drying tables: how each is doing, and how far it is.

**Who may:** everyone. Staff with `command.grow` also see **Remove it (staff)** in the menu of any plant or table.

## Configuration

`resources/xel_grow/config.luau`. After a change: `restart xel_grow`. Plants and tables already there stay, and follow
the new numbers from then on.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `locale` | string | `nil` | `"en"`, `"fr"`, or one you add to `Config.text`. `nil`: xel_core's |
| `reach` | number | `2` | Metres from a plant or a table to use it |
| `pause` | number | `1` | Seconds between two actions of the same player |
| `tick` | number | `15` | Seconds between two looks at every plant: its stage, its prompt |
| `ahead` | number | `0.7` | Metres in front of the player where something is put down |
| `down` | number | `0.92` | Metres from where the server measures a player (the waist) to the ground. Used where the player's game can't say how high the ground is, or says something further than 0.8 m from this |
| `perPlayer.plants`, `perPlayer.stations` | number | `6`, `4` | Plants and stations one character may own |
| `area.radius`, `area.most` | number | `25`, `15` | No more than `most` plants within `radius` metres of a new one, whoever owns them |
| `spacing` | number | `2` | Metres between two objects. The platform mixes up two objects of one model nearer than 2 m |
| `most` | number | `400` | Plants and tables on the whole server. The platform keeps 512 objects a resource |
| `steal` | boolean | `true` | Anyone may harvest a ripe plant or empty a ready table. `false`: the owner only |
| `police.types`, `police.grade` | table, number | `{"law"}`, `0` | Who seizes: jobs of these types, from this grade, on duty |
| `police.ms` | number | `5000` | How long a seizure takes |
| `police.keep` | boolean | `true` | What was ripe or ready goes to the officer as evidence |
| `account` | string | `"dirty"` | Where the money of a sale goes: `"cash"`, `"bank"` or `"dirty"` |
| `market.drop`, `market.lowest`, `market.back` | number | `1`, `50`, `3` | Each one sold takes `drop` percent off the price, for everyone, down to `lowest` percent; `back` of them are forgotten each minute |
| `Config.plants` | table | `weed` | What grows. See below |
| `Config.care`: `water`, `feed` | table | | The item, how much of the need it fills, and the bar's length |
| `Config.stations` | table | `rack` | The drying table. See below |
| `Config.ms` | table | | The length of each bar: `plant`, `harvest`, `pull`, `place`, `load`, `collect` |
| `Config.gestures` | table | | The game's gestures meanwhile, `{dictionary, clip}`: `plant`, `water`, `harvest`, `station`; `smoke` and `swallow` for doses |
| `Config.sellers` | table | 7 sellers | Who sells what, and for how much. See [Sellers](#sellers) |
| `Config.buyer`: `prices`, `floor` | table | `{weed = 30}`, `30` | What the buyer pays for one at 100 % purity. At 0 % it pays `floor` percent of it |
| `Config.street`: `on` | boolean | `true` | Selling to passers-by |
| `Config.street`: `price`, `most` | number | `1.2`, `3` | Times what the buyer pays, and how many one of them takes at most |
| `Config.street`: `refuse`, `call` | number | `30`, `40` | Percent who want none, and percent of those who call the police |
| `Config.street`: `ms`, `reach` | number | `2500`, `3` | The bar's length, and how close, in metres |
| `Config.street`: `perHour` | number | `30` | Passers-by one character may ask in an hour, through restarts too |
| `Config.street`: `area` | table | 40 m, 6, 10 min | No more than `most` sales within `radius` metres in `minutes` |
| `Config.street`: `alert` | table | | The alert: `radius` and `seconds` of the disc, `icon`, `colour`, and the types of `jobs` told |
| `Config.recipes` | table | | What benches and stoves cook. See below |
| `Config.steps` | list | | The lines of a step, in the order of the menu: `stir`, `heat`, `cool`, `filter`, `press` |
| `Config.lab` | table | | `window` minutes a step stays open, purity lost to a `wrong` line or a `missed` step, the `lowest` it falls to, `ms` of a step's bar |
| `Config.effects` | table | | Every effect, and what it adds to the price: `0.25` is a quarter more, below 0 less |
| `Config.products` | table | | The products, and the `effects` each starts with |
| `Config.additives` | table | | What a mixer takes: what each `adds`, and what it `turns` into what |
| `Config.mix` | table | | `most` effects on a product, `per` additives for each one mixed, the `floor` of the price, times the product's own |
| `Config.use` | table | | Taking the products: the settings below |
| `use.seconds` | number | `3` | The bar of a dose |
| `use.pause` | number | `1` | Seconds between two doses |
| `use.purity` | number | `60` | The purity of a product whose item has none. 0 to 100 |
| `use.lowest` | number | `0.5` | The share of a dose's time and colour at 0 % purity; all of it at 100 % |
| `use.dirty` | number | `0.5` | At 0 % purity, a dose leaves 1 + `dirty` times its toxicity; at 100 %, its own |
| `use.maxArmour` | number | `50` | Doses never take armour above this, in the game's points |
| `use.body` | boolean | `true` | `false`: no health, armour, screen, stamina or pace. Doses only leave toxicity, and an overdose still takes them down |
| `use.toxicity.decay` | number | `2` | Toxicity lost each minute, also while they are away |
| `use.toxicity.mixSeconds`, `use.toxicity.mix` | number | `300`, `1.5` | Another product this soon after the last counts `mix` times |
| `use.toxicity.warn` | number | `60` | They are told once they reach it |
| `use.toxicity.drain`, `use.toxicity.drainPerSecond` | number | `80`, `1` | From `drain`, they lose `drainPerSecond` health a second |
| `use.toxicity.lethal` | number | `100` | An overdose: they go down |
| `Config.doses` | table | | What a dose of each product does. See below |
| `Config.felt` | table | | What each effect adds to a dose: `filter`, `strength`, `stamina`, `pace`, `longer`, `heal`, `armour`, `tox` |
| `Config.items` | table | | The items this resource makes, with their weight in grams |
| `Config.text` | table | | Every text, by language |

### A plant

`Config.plants.weed`:

| Setting | Default | What it does |
|---|---|---|
| `seed`, `pot`, `gives` | `"weed_seed"`, `"grow_pot"`, `"weed_bud"` | The item one plants, the one also used up (`nil`: none), and what the harvest is |
| `minutes` | `90` | From seed to harvest, with water all along |
| `water`, `feed` | `50`, `25` | How much each goes down in an hour, out of 100 |
| `dry`, `heal` | `30`, `10` | Health lost an hour without water, and won back with it |
| `boost` | `1.25` | How much faster it grows with feed |
| `ripeHours` | `24` | Hours it waits, ripe, before it withers |
| `yield`, `purity` | `{4, 10}`, `{30, 95}` | From the worst care to the best |
| `stages` | | `{at, model}`: from which share of its growth it shows which model |
| `dead` | | The model of a dead plant |

### A station

Each of `Config.stations` has its `item` (what one puts down), its `model`, its name in `Config.text` (`label`), and a
`kind`. `gamePrompt = false` gives it XEL's prompt instead of the game's, for a model too small for the game's (the
stove has it).

| `kind` | What it does | Its settings |
|---|---|---|
| `"dry"` (the rack) | One `takes` gives `per` of `gives`, at the same purity | `takes`, `gives`, `per`, `most` at once, `minutes` |
| `"lab"` (the bench, the stove) | Cooks one of its `recipes` | `recipes`: names of `Config.recipes`; `prompt`: the key of `Config.text` for its prompt while nothing cooks (`"promptLab"`, `"promptStove"`) |
| `"mix"` (the mixer) | Stirs an additive into a product | `most` at once, `minutes` |

### A recipe

`Config.recipes.coke`: what it `takes` (`{item, count}`), what it `gives` and its `count`, `minutes`, and its `steps`:
`{at, needs}`, the share of the time when it comes due and the line of `Config.steps` it needs.

### A dose

`Config.doses.meth`. Take a product out, and it can't be taken. The numbers are at 100 % purity.

| Setting | Default | What it does |
|---|---|---|
| `heal`, `armour` | | Health and armour at once, in the game's points |
| `tox` | `30` | Toxicity one dose leaves |
| `seconds`, `regen` | `120`, `0.8` | How long it acts, and the health back each second meanwhile |
| `crash` | `{60, 0.5}` | After it, how many seconds they lose how much health a second. Without it, none |
| `filter`, `strength` | `"Drug_Mandy_Spangled"`, `0.5` | The screen's colour meanwhile, 0 to 1: `POSTFX_DRUG_cokeGOOD`, `MKU_drugtrip_intro` or `Drug_Mandy_Spangled`. Without it, none |
| `stamina` | `0.3` | How fast they tire meanwhile: `0.5` is half as fast. Without it, as always |
| `gesture` | `"smoke"` | A key of `Config.gestures`, played during the bar. Without it, none |

How each one feels is `feelings` in `Config.text`.

### The models

The models are numbers of the game: 16 hex digits. **None of those in the config has been seen in the game yet.** They
are the game's own names, turned into numbers: a pot of earth, three cannabis plants from small to ripe, a dead one, and
a wooden workbench for the table, a metal workbench for the bench, a camping stove and a mixer. Before you open, put one of each down on a test server and look. A model the game
doesn't have shows nothing: change it in the config.

## Good to know

- The objects need a platform build with server props (`prop.place`, after build 196). Before, plants and tables work all the
  same, with XEL's prompt, but nobody sees them: players are told so when they put one down.
- A plant counts the time while the server is on. While it is off, nothing grows, nothing dries out.
- XEL's `weed` and `coke` items are what the table and the bench make. Weed or coke from elsewhere, without a purity,
  sells as 0 %, with the effect its kind starts with.

## For scripts

| | What it does |
|---|---|
| `call("xel_grow", "things")` | Every plant and station now: `{id, kind, type, owner, x, y, z, zone, growth, water, feed, health, dead, ripe, batch, ready, model, words, prop, prompt, pending, claim}` |
| `call("xel_grow", "mixPreview", product, effects, additive)` | What `additive` makes of `product` with `effects` (keys joined by `+`, or nil for its own): the new effects, and what they multiply its price by. Nothing is taken |
| `call("xel_grow", "shopLines", shelf)` | What sellers with `stores = shelf` put on that shelf of `xel_shops`: `{{name, price, group, groupLabel}}` |
| `call("xel_grow", "dosePreview", product, effects, purity)` | What a dose of `product` does with `effects` (as above) at `purity` (nil: `use.purity`): `{name, heal, armour, regen, tox, seconds, crash, filter, strength, stamina, pace, gesture}`. Nothing is taken |

| Metadata | What it is |
|---|---|
| `xel_grow` | `{ops = {...}}`: receipts of the last exchanges. Read it, don't change it |
| `xel_grow_use` | `{tox, at, last, lastAt}`: toxicity at `at` (in `os.time()`), going down by `use.toxicity.decay` a minute since, and the last product taken |
| `purity` on items | A number, 0 to 100. Shown in the inventory |
| `mix`, `effects` on items | The effects of a product: keys joined by `+`, and their names. `effects` is shown in the inventory |
