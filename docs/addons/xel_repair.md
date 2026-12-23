# xel_repair

Broken vehicles get whole again: with a repair kit by the road, or at a workshop, where mechanics earn their living.

Needs platform build 193 or later. Someone with an older one is told to update, and loses neither the kit nor any money.

## The repair kit

Use the item `repairkit` at the wheel, standing still. A bar fills, and the vehicle is repaired: body, windows and doors. The kit
is gone only if it worked.

On foot, it repairs the nearest vehicle within 5 metres with nobody in it, theirs or somebody else's. They work on it for as long as the
bar lasts, and walking away stops it. That takes a platform that lets a player's game repair an empty vehicle (`car.take`); an older one
needs somebody at the wheel. A vehicle parked by the game itself, that nobody has driven yet, isn't one of them.

It works on any vehicle, with papers or without. `xel_shops` sells kits in its list `hardware`.

## The workshop

| Type | What players do there |
|---|---|
| `repair_shop` | Have the vehicle they drive repaired |

| Setting | What it does |
|---|---|
| `company` | The job whose mechanics work there, such as `mechanic`. Without it, everyone whose job has the type `mechanic` |
| `radius` | How close one must be, in metres. 8 unless you change it |

```text
/place add repair_shop east East workshop
```

More on putting places down: [Places](../xel_core/places.md).

With [`xel_mechanic`](xel_mechanic.md), a mechanic on duty uses the same workshop to take charge of a vehicle: repair it, paint it, fit parts.

How it goes:

1. A driver stops there and presses the key.
2. Every mechanic on duty within 20 metres is asked for a price. The first to name one has the work.
3. The driver sees the price and chooses how to pay, or says no.
4. The mechanic works for a few seconds. Both stay there, and the vehicle doesn't move.
5. The driver pays, the vehicle is repaired. The company gets its share, the mechanic the rest.

If anything goes wrong before step 5, nobody pays. If the repair itself fails, the driver gets the money back.

**No mechanic on duty:** the workshop does it by itself, for more. **On duty, but somewhere else:** they are told that someone
is waiting, and where.

To go on duty, mechanics type [`/duty`](xel_jobs.md#duty), which comes with `xel_jobs`. The company account is the one
of [`xel_society`](xel_society.md). Salaries are paid as before, on top of this.

## Configuration

`resources/xel_repair/config.luau`. After a change: `restart xel_repair`. Times called `ms` are in thousandths of a second.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `locale` | string | `nil` | `nil`: the language of `xel_core`. Or one of `Config.text` |
| `reach` | number | `10` | Metres. A driver who goes further from the workshop is done |
| `accounts` | list | `{ "cash", "bank" }` | How a driver may pay, in the order shown |
| `kit.ms` | number | `15000` | How long it takes with a kit |
| `kit.anim` | table or `false` | see below | The gesture of who stands beside the vehicle meanwhile. `false`: none |
| `kit.anim.dict`, `kit.anim.clip` | string | a crouched repair | The game's own names for it |
| `shop.type` | string | `"mechanic"` | Type of the jobs that do this work |
| `shop.distance` | number | `20` | Metres from the workshop a mechanic may be |
| `shop.min`, `shop.max` | number | `50`, `1500` | The limits of a mechanic's price |
| `shop.usual` | number | `300` | The price filled in at first |
| `shop.ms` | number | `10000` | How long the mechanic works |
| `shop.wait` | number | `45` | Seconds to answer: the mechanic, then the driver |
| `shop.pause` | number | `20` | Seconds before the same driver can call the mechanics again |
| `shop.share` | number | `50` | Percent of the price for the company. A job without a shared account gets none: all is the mechanic's |
| `shop.account` | string | `"bank"` | Where the mechanic's part goes |
| `auto.enabled` | boolean | `true` | The workshop works by itself when no mechanic is on duty |
| `auto.always` | boolean | `false` | Also when mechanics are on duty, but none is there or takes it |
| `auto.price` | number | `2000` | What that costs. Keep it above `shop.max`, or nobody needs a mechanic |
| `auto.ms` | number | `20000` | How long that takes |
| `Config.text` | table | | Every text players read, by language |

## Good to know

- **Windows that aren't there:** to the game, a window that a model doesn't have is broken, even on a brand-new convertible. So a window counts
  once it was seen whole on a vehicle of that model, by any driver, and `xel_repair` remembers it. Until then nobody pays for it.
- **The driver's game does the repair**, and says whether it worked. Someone who cheats with their game can repair without any of
  this, or say that a repair failed when it didn't, and get the kit or the money back. They can't get more than they paid.
- The platform repairs a vehicle only for the one whose game runs it, at the wheel. A mechanic can't do it from outside, so the driver
  stays in.
- The line `owed:` in the console means that money or a kit couldn't be given. It says how much, and to whom.
- Two mechanics can't be paid for one repair, and one mechanic has one repair at a time.
