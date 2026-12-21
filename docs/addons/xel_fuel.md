# xel_fuel

Fuel for vehicles. Each has a tank of its own that driving empties. An owned one keeps its level in the garage and through restarts.

- Running low: the driver is warned.
- Empty: the engine stays off until somebody fills the tank.
- A car that is nobody's, stolen or brought with `/car`, has something in its tank too (`street`), forgotten when it goes. Anyone can fill it.
- Bicycles need no fuel.

Needs FasterMP build 193 or later. With an older one, a vehicle goes on with an empty tank, and its driver is told to update.

The [speedometer](../xel_core/speedometer.md) shows what is left, to everyone in the vehicle. `/fuel` says it in litres.

## Commands

### /fuel

```text
/fuel
```

How many litres are in the tank of the vehicle you sit in.

**Who may:** everyone

## Pumps

| Type | What players do there |
|---|---|
| `fuel` | At the wheel: fill the tank, or take some litres. On foot: buy a full jerrycan |

| Setting | What it does |
|---|---|
| `price` | What a litre costs there. It may have cents: the total is rounded up. Without it, `pump.price` |
| `radius` | How close one must be, in metres. 6 unless you change it |

```text
/place add fuel harbour Harbour petrol
/place set 12 price 4
```

More on putting places down: [Places](../xel_core/places.md).

The vehicle stands still while the tank fills. The money is taken at the end: whoever drives off before pays nothing and gets
nothing. It goes to nobody.

### The game's own pumps

With `gamePumps = true`, every pump of the game's petrol stations is a pump here, at `pump.price`, with no place to put
down. The prompt shows when a player is at one. It needs a FasterMP game with `pump.near` (after p11.202): on older
games nothing shows.

The server can't check that a pump is really where a player's game says it is. It sells only what any pump does, to
someone within `gamePumpReach` of that spot. A player with a changed game could fill up anywhere they stand: leave
`gamePumps` off if that matters to you, and put `fuel` places down instead.

## The jerrycan

The item `jerrycan` holds 15 litres, for an empty tank by the road. Use it at the wheel, or on foot next to the vehicle. It is
used up. Anyone can fill any vehicle. The tank must have room for all of it.

Pumps sell it. So can a shop: add `{ name = "jerrycan", price = 60, max = 2 }` to a list of [`xel_shops`](xel_shops.md).

## Configuration

`resources/xel_fuel/config.luau`. After a change: `restart xel_fuel`. Times called `ms` are in thousandths of a second.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `locale` | string | `nil` | `nil`: the language of `xel_core`. Or one of `Config.text` |
| `command` | string | `"fuel"` | The name of the command |
| `accounts` | list | `{ "cash", "bank" }` | How one may pay, in the order shown |
| `tank` | number | `60` | Litres in a full tank, the same for every vehicle |
| `perKm` | number | `1.5` | Litres for each kilometre: a tank lasts 40 |
| `fresh` | number | `100` | Percent in the tank of a vehicle that was never driven with `xel_fuel` |
| `street.low`, `street.high` | numbers | `20`, `90` | Percent in the tank of a car that is nobody's: at random between the two. `street = nil`: those cars need no fuel |
| `low` | number | `15` | Percent: the driver is warned |
| `fastest` | number | `150` | Metres a second. Whoever is further away than that after a second was moved by a script, and uses nothing |
| `pump.price` | number | `3` | What a litre costs |
| `pump.ms` | number | `150` | How long a litre takes |
| `pump.reach` | number | `10` | Metres. Someone who goes further from the pump is done |
| `gamePumps` | boolean | `false` | The game's own pumps sell fuel here. Needs FasterMP after p11.202 |
| `gamePumpReach` | number | `6` | Metres a player may stand from the pump their game found |
| `jerrycan.litres` | number | `15` | What it holds |
| `jerrycan.price` | number | `60` | What pumps ask for a full one. `nil`: they don't sell any |
| `jerrycan.weight` | number | `12000` | In grams |
| `jerrycan.ms` | number | `6000` | How long emptying it takes |
| `jerrycan.reach` | number | `5` | Metres from the vehicle, for someone on foot |
| `Config.without` | table | bicycles, a wheelchair | Models that need no fuel, by their hash as in [`config/vehicles.luau`](../xel_core/configuration/vehicles.md) |
| `Config.text` | table | | Every text players read, by language |

## Good to know

- **The server measures the way**, once a second and in a straight line, from where it sees the driver. The driver's game isn't asked
  about fuel. Standing still with the engine on uses nothing.
- **A changed game can drive with an empty tank.** Only the driver's own game can keep the engine off. The server still counts, and
  the tank stays empty.
- An aircraft with an empty tank loses its engine in the air. Add its model to `Config.without` if you don't want that.
- It works together with [`xel_keys`](xel_keys.md): each keeps the engine off for its own reason, and the engine can be started only
  when both agree.
- The levels are in a database of their own, `data/db/xel_fuel.db`. They are written every 30 seconds, when the driver gets out and
  after each filling. A server that is killed loses half a minute of driving, never a tank that was paid for.
