# xel_fuel

Fuel for vehicles. The tank is the game's own: the game burns the fuel, its gauge shows it, its pumps fill it. XEL keeps the level: an
owned vehicle has the same one in the garage and through restarts.

- Running low: the driver is warned.
- Empty: the engine stays off until somebody fills the tank.
- A car that is nobody's, stolen or brought with `/car`, has something in its tank too (`street`), forgotten when it goes. Anyone can fill it.
- Bicycles need no fuel.

Needs platform build 193 or later. With an older one, a vehicle goes on with an empty tank, and its driver is told to update.
Where the platform or a player's game says no gauge, the server counts the way driven instead.

The [speedometer](../xel_core/speedometer.md) shows what is left, to everyone in the vehicle. `/fuel` says it in litres.

## Commands

### /fuel

```text
/fuel
```

How many litres are in the tank of the vehicle you sit in.

**Who may:** everyone

## The game's own pumps

At the game's petrol stations, players fill up as in the game itself: beside a pump, they hold the key the game shows. The game asks
its own price, the money is the character's, and the level is kept.

Where the platform allows it (after build 198), the choice "Refuel" is handled by `xel_fuel`: same row, same price
(`pump.game` for an empty tank), but the server takes the money and fills the tank. The game's own way closes the game with some cars, and
doesn't fill others.

It takes two things:

- `block_shops = false` under `[empty_world_parts]` in `server.toml`: the game's shops and pumps are open.
- [`money.game`](../xel_core/configuration/main.md#money) in `xel_core`, on by default: the game spends the character's cash.

With both, no pump of XEL's is needed where the game has one. A gauge that rises without a payment is put back.

The game's menu at a pump also has Repair. It is left out, where the platform allows it: repairs are a mechanic's.

## Pumps of your own

For a harbour, an airfield, or a server that keeps the game's shops closed: a [place](../xel_core/places.md) of XEL's.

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
| `native` | boolean | `true` | The game's own gauge is the tank. `false`: the server counts the way driven, and the game's pumps fill nothing |
| `tank` | number | `60` | Litres in a full tank, the same for every vehicle |
| `perKm` | number | `1.5` | Litres for each kilometre, where the game's gauge isn't used: a tank lasts 40 |
| `fresh` | number | `100` | Percent in the tank of a vehicle that was never driven with `xel_fuel` |
| `street.low`, `street.high` | numbers | `20`, `90` | Percent in the tank of a car that is nobody's, where its gauge can't be read: at random between the two. `street = nil`: those cars are left alone |
| `low` | number | `15` | Percent: the driver is warned |
| `fastest` | number | `150` | Metres a second. Whoever is further away than that after a second was moved by a script, and uses nothing |
| `pump.price` | number | `3` | What a litre costs |
| `pump.ms` | number | `150` | How long a litre takes |
| `pump.reach` | number | `10` | Metres. Someone who goes further from the pump is done |
| `pump.game` | number | `50` | What the game's own pumps ask for an empty tank: the price of "Refuel" there. On older builds it bounds what a payment there can fill |
| `jerrycan.litres` | number | `15` | What it holds |
| `jerrycan.price` | number | `60` | What pumps ask for a full one. `nil`: they don't sell any |
| `jerrycan.weight` | number | `3000` | In grams. It is used from the pockets, which take 5 kg |
| `jerrycan.ms` | number | `6000` | How long emptying it takes |
| `jerrycan.reach` | number | `5` | Metres from the vehicle, for someone on foot |
| `Config.without` | table | bicycles, a wheelchair | Models that need no fuel, by their hash as in [`config/vehicles.luau`](../xel_core/configuration/vehicles.md) |
| `Config.text` | table | | Every text players read, by language |

## Good to know

- **Only the driver's own game reads the gauge.** What it loses is lost. What it gains by itself is put back after a few seconds, and a
  payment at a pump fills no more than four times what it buys at `pump.game`. A changed game can still say that nothing burns, or
  drive with an empty tank.
- **With `native = false` the server measures the way**, once a second and in a straight line, from where it sees the driver. The
  driver's game isn't asked about fuel. Standing still with the engine on uses nothing.
- An aircraft with an empty tank loses its engine in the air. Add its model to `Config.without` if you don't want that.
- It works together with [`xel_keys`](xel_keys.md): each keeps the engine off for its own reason, and the engine can be started only
  when both agree.
- The levels are in a database of their own, `data/db/xel_fuel.db`. They are written every 30 seconds, when the driver gets out and
  after each filling. A server that is killed loses half a minute of driving, never a tank that was paid for.
