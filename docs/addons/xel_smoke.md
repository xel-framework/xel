# xel_smoke

Everything that can be smoked: cigarettes, cigarillos, cigars, a pipe, and joints and blunts rolled from weed. Made by
BlckPhantom.

A tobacconist sells packs, cigars, a pipe and its tobacco, papers, blunt wraps and lighters. A smoke is lit from the
inventory with a lighter, then burns while the player walks, drives or talks: it gives back a little health as it goes.
Weed gives armour too, colours the screen, and leaves them hungry. Tobacco builds a habit, and a smoker who goes too long
without one craves it. The police on duty nearby smell weed. Whoever smokes can pass it to the person next to them.

It works alone, or beside [`xel_grow`](xel_grow.md): the weed it rolls is the core's `weed` item, which `xel_grow`'s
drying tables make. A joint keeps the purity and the effects of the weed it was rolled from, and is as strong as that
weed.

## Places

| Type | What players do there |
|---|---|
| `tobacconist` | Buy what `Config.shop` lists, paid from `shop.account` |

```text
/place add tobacconist corner
```

More on that: [Places](../xel_core/places.md).

## Smoking

From the inventory, as any item:

| Item | What happens |
|---|---|
| A pack of cigarettes, a box of cigarillos | It opens: 20 cigarettes, or 10 cigarillos |
| A cigarette, a cigarillo, a cigar, a joint, a blunt | It is lit and burns |
| A pipe | They pick what to fill it with: pipe tobacco, or weed (by purity, when they carry several). The pipe stays |
| Rolling papers | One joint from one weed. With several stacks of weed, they pick which, by purity |
| A blunt wrap | One blunt from two weed of one stack |

Lighting up needs a `lighter` in the pockets and takes a short bar; they can stop it. Then the item is gone and it burns
for its `seconds`. One at a time: `/putout` puts it out early. Down, it goes out.

While it burns, the health of the smoke comes back a little each second. Weed also gives its armour at once, and keeps the
screen coloured for `high` seconds after it is out. When it is out, weed takes its `hunger` off the hunger need, for as
much of it as was smoked.

## The habit

Each smoke adds its `nicotine` to a habit, up to 100. The habit falls by `habit.fall` an hour, also while they are away.
From `habit.craves`, a smoker who hasn't smoked for `habit.minutes` is told now and then that they could use one, and
tires `habit.stamina` times as fast until they light up. `habit.enabled = false` turns it off.

## Passing it

The [actions menu](../xel_core/jobmenu.md#the-actions-menu) (F5), and the game's targeting where FasterMP has it, have
**Pass what you smoke** for everyone. It is done
to the nearest person within `pass` metres, who is asked first. What is left of it burns on for them, as strong as it was.
`/pass` does the same. `pass = 0` turns it off.

## Commands

### /putout

Puts out what you smoke. What you smoked of it still counts.

### /pass

Passes what you smoke to the nearest person within `pass` metres. They say yes or no.

## Configuration

`resources/xel_smoke/config.luau`. After a change: `restart xel_smoke`.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `locale` | string | `nil` | `nil`: the language of `xel_core`. Or `"en"`, `"fr"`, or one you add to `Config.text` |
| `lighter` | string | `"lighter"` | The item needed to light up (the core's). Never used up. `nil`: nothing needed |
| `weed` | string | `"weed"` | The item rolled and put in a pipe |
| `purity` | number | `60` | The purity of weed whose item has none: from a dealer, or given by staff. 0 to 100 |
| `pause` | number | `2` | Seconds between two uses of anything of this resource |
| `lightMs` | number | `2000` | The bar of lighting up, in thousandths of a second |
| `rollMs` | number | `3000` | The bar of rolling one. More at once take longer, up to 4 times as long |
| `maxRoll` | number | `10` | The most rolled at once |
| `maxArmour` | number | `50` | Smoking never takes armour above this, in the game's points |
| `reach` | number | `6` | Metres from a tobacconist. Someone who walks further away is done |
| `police.types` | list | `{ "law" }` | The job types that smell weed, when on duty. The same setting as `xel_grow`'s |
| `police.smell` | number | `20` | Metres: who of them is this close to someone who lights weed is told. Where, not who. `0`: never |
| `pass` | number | `3` | Metres: how close the one passed to has to be. `0`: nobody can pass |
| `habit.enabled` | boolean | `true` | `false`: no habit and no cravings |
| `habit.fall` | number | `4` | What the habit loses each hour |
| `habit.craves` | number | `40` | From this habit, a smoker craves |
| `habit.minutes` | number | `30` | Minutes without a smoke before they crave one |
| `habit.remind` | number | `10` | Minutes between two reminders |
| `habit.stamina` | number | `1.25` | How fast they tire while they crave: `1.25` is a quarter faster |
| `Config.smokes` | list | | What can be smoked (below) |
| `Config.traits` | table | | What `xel_grow`'s effects change in a smoke of weed (below) |
| `Config.items` | table | | The other items this resource makes: packs, papers, wraps, the pipe (below) |
| `Config.gestures` | table | | `{dictionary, clip}` for each gesture, `{sex}` for male or female. From `xel_emotes`' list |
| `Config.shop` | table | | `account`, and `items`: `{name, price}` of each line a tobacconist sells |
| `Config.text` | table | | Every text players read, by language. `smokes`: the name and the feeling of each smoke; `items`: the name and description of each item |

### Config.smokes

```lua
Config.smokes = {
	{
		name = "blunt", enabled = true, item = "blunt", weight = 6, icon = "leaf", weed = true,
		roll = { wrap = "blunt_wrap", weed = 2 },
		seconds = 90, heal = 25, armour = 20, hunger = 30, nicotine = 2, high = 180,
		filter = "MKU_drugtrip_intro", strength = 0.45, gesture = "blunt",
	},
}
```

| In a line | What it does |
|---|---|
| `name` | Its name here, and its key in `smokes` of `Config.text` |
| `enabled` | `false`: nobody can smoke it |
| `icon` | Its picture in the menus: one of the [icons](../xel_core/interface.md#icons) |
| `item` | The item smoked, used up when lit |
| `weight` | In grams. With it, this resource makes the item: give it a name in `items` of `Config.text`. Without it, the item has to exist already |
| `tool` | Smoked in this item, which stays: the pipe. Using the tool offers every smoke that names it |
| `weed` | `true`: weed. Its strength goes with the purity kept with the item, its effects count (`Config.traits`), and the police may smell it |
| `roll` | `{wrap, weed}`: using `wrap` rolls one of these from `weed` of the weed item. The purity and effects of that weed go with it |
| `seconds` | How long it burns |
| `heal` | Health over the whole smoke, a little each second, in the game's points, at 100 % purity |
| `armour` | Armour over the whole smoke, a little each second like `heal`, at 100 % purity. Put out early, it gives only what was smoked |
| `hunger` | Taken off the hunger need when it is out, for all of it smoked, at 100 % purity |
| `nicotine` | Added to the habit |
| `high` | Seconds the screen and the stamina stay changed after it is out |
| `filter` | The screen's colour while it burns and during `high`: `POSTFX_DRUG_cokeGOOD`, `MKU_drugtrip_intro` or `Drug_Mandy_Spangled`, the ones seen working. Without it, none |
| `strength` | How strong the filter is, from 0 to 1, at 100 % purity |
| `stamina` | How fast they tire meanwhile: `0.5` is half as fast. Without it, as always |
| `gesture` | A key of `Config.gestures`, played when it is lit, until they walk |
| `prop` | `{model, bone, offset?, rotation?}`: what is in the hand while it burns, as the platform's `props.attach` takes it. None by default: no model for a cigarette has been seen in the game yet |

The seven that come with it:

| Smoke | Item | Burns | Health | Armour | Munchies | Nicotine | High after |
|---|---|---|---|---|---|---|---|
| Cigarette | `cigarette` | 1 min | 4 | | | 4 | |
| Cigarillo | `cigarillo` | 90 s | 6 | | | 6 | |
| Cigar | `cigar` | 3 min | 12 | | | 10 | |
| Pipe | `pipe_tobacco`, in a `pipe` | 2 min | 8 | | | 6 | |
| Joint | `joint`, rolled from 1 weed | 1 min | 12 | 10 | 15 | | 2 min |
| Blunt | `blunt`, rolled from 2 weed | 90 s | 25 | 20 | 30 | 2 | 3 min |
| Bowl | `weed`, in a `pipe` | 45 s | 10 | 8 | 12 | | 90 s |

### Config.traits

What `xel_grow`'s effects, mixed in at its mixer, change in a smoke of weed that has them. A joint rolled from mixed weed
keeps them.

| In a line | What it does |
|---|---|
| `heal` | Times as much health |
| `hunger` | Times as much munchies |
| `strength` | Added to the filter's strength |
| `stamina` | How fast they tire while it burns and during the high |

`peckish` doubles the munchies, `drowsy` and `heavy` tire them faster, `jittery`, `sharp` and `floaty` slower, `numb`
heals more, `dreamy`, `glowing` and `floaty` colour the screen more.

### Config.items

```lua
Config.items = {
	cigarette_pack = { weight = 30, gives = { "cigarette", 20 } },
	pipe = { weight = 120, stack = false },
}
```

| In a line | What it does |
|---|---|
| `weight` | In grams |
| `stack` | `false`: one per slot |
| `gives` | `{item, count}`: used, it opens into so many of them |

## Good to know

- Health and armour need FasterMP 197 or later: the server reads them from the player's game there. On an older server,
  `heal` and `armour` do nothing; the screen, the stamina, the munchies and the habit work.
- Smoking never takes anyone below 1 health, and never takes armour above `maxArmour`.
- Weed used from the inventory is still `xel_grow`'s dose. This resource doesn't change that: weed is smoked by rolling
  it, or in a pipe. A joint's toxicity isn't counted with `xel_grow`'s doses.
- The health of a smoke and the regeneration of an `xel_grow` dose add up when both run at once.
- Rolling, or lighting weed, takes exactly the weed that was picked. If another stack was put in its slot meanwhile,
  nothing is taken.
- A joint or a blunt keeps the `purity`, `mix` and `effects` of its weed in its own data.
- The habit is kept with the character, so it lasts through leaving and restarts. What burns doesn't: leaving puts it
  out.
- Walking away, going down, handcuffs or a vehicle end a visit to a tobacconist. Nothing changes hands then.
- The gestures are the game's own, from `xel_emotes`' list; walking ends them, and the smoke burns on.
- To sell cigarettes in `xel_shops`' stores too, add their item names to a store there: they are ordinary items.

## For scripts

Nothing to call. The items are ordinary items: `player:itemCount("cigarette")`. A `purity` from 0 to 100 in a weed item's
metadata sets the strength of what is rolled from it, as `xel_grow` writes it. The habit is kept with the character as
`xel_smoke`: `{habit, at, last}`, read with `player:getMeta("xel_smoke")`; it goes down by `habit.fall` an hour from
`at` (in `os.time()`), and `last` is when they last smoked.
