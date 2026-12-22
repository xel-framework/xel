# Speedometer

What players see in a vehicle: how fast it goes, and what they should know about it. It is part of XEL's HUD, beside the
mini-map, and there is nothing to install.

![The speedometer beside the mini-map](../images/speedometer.jpg)

## What it shows

| | When |
|---|---|
| Speed | Always. The band around it fills up to the speed set in `speedometer.full` |
| Fuel | With [`xel_fuel`](../addons/xel_fuel.md): the band at its foot. Red, with a blinking pump, at 15% and under |
| Way gone | For an [owned vehicle](vehicles.md). The server counts it, and keeps it with the papers |
| Body | Under 70%, or while the key `keys.hud` is held |
| Headlights, full beams, indicators | While they are on, for the driver: the game of a passenger can't read them |
| Engine, in red | While [`xel_keys`](../addons/xel_keys.md) keeps it off because the driver has no key |
| Key, in red | While the game's own lock keeps the vehicle from starting |

It depends on the vehicle:

| Vehicle | What changes |
|---|---|
| Cars, motorbikes | All of the above |
| Boats | Knots. No lights |
| Aircraft | Knots, and the altitude. No lights |
| Bicycles, wheelchairs, kayaks | The speed only |

XEL knows boats, aircraft and bicycles by their model. A model it doesn't know is shown as a car.

![A car with its lights and an indicator on, a motorbike, a helicopter, a boat](../images/speedometer-kinds.jpg)

It comes and goes with the rest of the HUD: it is not there in the inventory, the character list, a loading screen or the
game's map, and it moves with [`/hudzone`](commands.md#hudzone). With `hud = "off"` there is none.

The other look, the side of the screen, km/h or mph: see [the settings](configuration/main.md#speedometer).

## What it can't show

The platform tells a script neither the revs of an engine, nor the gear, nor whether the engine runs. So the band is the
speed's, without a red zone, and nothing is guessed. The speed is measured from the way the player goes, over a quarter of a
second.

## From your own script

On platform build 193 or later, a script can put what it knows on someone's speedometer: a fuel script of your own, a
seatbelt. Say it when it changes.

```lua
call("xel_core", "vehicleHud", source, { fuel = 62 })
```

| Field | Type | What shows |
|---|---|---|
| `fuel` | number | The fuel band, 0 to 100. `xel_fuel` says it too: don't use both |
| `engine` | boolean | `false`: the engine's light |
| `belt` | boolean | `false`: the seatbelt's light |
| `rpm` | number | The band becomes the engine's, 0 to 1, with a red zone from 0.85 |
| `gear` | number | The gear, in a disc. 0 is N, below 0 is R |
| `odometer` | number | The way gone, in kilometres. XEL says it for owned vehicles |

`false` takes a number away again, and `true` puts a light out. What you say stays until you say something else, so take it
back when they get out. The call answers `false` for someone who plays no character.

A client script does the same for its own player, without `source`: `call("xel_core", "vehicleHud", { rpm = 0.6 })`.
