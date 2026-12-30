# xel_garage

Garages and the impound. A dealership from `xel_shops` stores what it sells in a garage.

At the wheel of your own vehicle, the key of a garage asks to put it away: get out, and it goes. On foot
it opens the list: store the one parked there, take
one out, or see where the others are.

## Places

Stand there and type `/place add garage central`, or list them in `xel_core/config/places.luau`.
Settings are given with the number it answers: `/place set <number> job police`.

| Type | What it does |
|---|---|
| `garage` | Store your vehicle, take your vehicles out |
| `impound` | Pay the fee of an impounded vehicle and get it back at once. Also fetches one that is out and lost, for `towFee` |
| `vehiclespawn` | Optional, shows nothing to players: where the vehicles of the place **with the same name** appear, and which way they face. An impound can have several: `city`, `city-2`, `city-3`... Without one, they appear in front of the player |

Settings of a place:

| Setting | Meaning |
|---|---|
| `job` | Only for people with this job |
| `grade` | With `job`: from this grade up |
| `heading` | Of a `vehiclespawn`: the way vehicles face, in degrees (0 north, 90 west) |

A vehicle is stored under the **name** of the garage. If you remove or rename a garage, what was in
it can be taken out at any other one; so can a vehicle left in the garage of a job its owner has lost.
The old `dealerdelivery` places are garages now (the database moved them, schema 6). In
`config/places.luau`, write `garage` for them.

A paid vehicle comes out at the impound at once: at the spot the player picks when there are several
(or **Leave it at** the garage), else the nearest free one. If it can't (another one is in use, no room),
it waits at the nearest garage without a `job`.

## Settings (`config.luau`)

| Setting | Meaning |
|---|---|
| `locale` | `"en"` or `"fr"`, or a table you add to `Config.text` |
| `reach` | Metres someone may be from the place |
| `anyGarage` | `true`: every garage gives every stored vehicle. `false`: only the one it was put away in |
| `accounts` | What the impound takes: `"cash"`, `"bank"` |
| `towFee` | Price for fetching a vehicle that is out; `nil` turns it off |
| `pause` | Seconds between two vehicles for one player |
| `spotRoom` | Metres: someone this close to an impound's spot makes it taken |

Each person has one vehicle out at a time: taking another out sends the empty one home.

No commands.
