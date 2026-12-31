# xel_trunk

The trunk and the glovebox of vehicles: [stashes](../xel_core/inventory.md#stashes) of `xel_core`, named after the
vehicle's plate. What is inside goes with the vehicle: into the garage and out again, to the impound, to a buyer, and through
restarts.

| | Where | Id of the stash |
|---|---|---|
| **Trunk** | Standing at the back of the vehicle, or before it when its [boot is in front](#boots-in-front), within `reach` of its middle | `trunk:<plate>` |
| **Glovebox** | Sitting in the driver's seat or the one beside it | `glovebox:<plate>` |

Items move through the core's inventory, as between the pockets and any stash: nothing is made twice, and two people can
have the same trunk open, each seeing what the other does. It closes once they are 8 metres from the
vehicle, or the vehicle is gone: when it drives off with the trunk open, nobody reaches in any more. A glovebox stays open
on the road.

While a trunk is open, whoever opened it stays where they stand. It closes by itself when they end up in a vehicle.

## Where it is offered

| `Config.interaction` of `xel_core` | What players get |
|---|---|
| `"native"` (default) | At the back of a vehicle whose boot stands open: **Open the trunk**, the game's own button, in the boot. And the two lines of the actions menu below |
| `"menus"` | The lines **The trunk here** (the vehicle whose back they stand at) and **The glovebox** in the [actions menu](../xel_core/jobmenu.md#the-actions-menu) (F5) |

[`/trunk`](#trunk) and [`/glovebox`](#glovebox) do the same, in both modes.

Players open and shut the lid as the game has it. The game's own actions at a boot (stow the long guns, put the bag down) are off while
`xel_trunk` runs, where the platform can (`interaction.block`): they know nothing of XEL's items. The button in the boot needs
`car.doors` of the platform, and shared vehicles: a parked car of the street has none until somebody has sat in it.

## Who may open them

The same rule for the trunk and the glovebox:

| Who | |
|---|---|
| The owner | Always |
| Who has a key | One lent with [`/keys`](xel_keys.md#keys), or forced with a lockpick, while `xel_keys` runs |
| The police | Jobs of a type in `police` (`law`), on duty: a search |
| Staff | With the permission `staff` (`admin.trunk`: admins and owners) |
| Anyone else | Refused: *It's locked, and you have no key.* XEL can't lock or unlock an owned vehicle yet, so it counts as locked |

**Vehicles without papers**: the street's, those staff bring with `/car`, [service vehicles](xel_jobs.md#service-vehicles).
With `street = true` (the default), they get a trunk and a glovebox of their own for as long as the vehicle exists, named after
its number in the shared world (`trunk:tmp:<number>`). Anyone may open them, unless:

- the vehicle is locked by the platform (`car_lock`, the platform after p11.201);
- it is a service vehicle of `xel_jobs`: then those `xel_keys` lets start it (who took it, and colleagues on duty), and the
  police and staff.

When the vehicle goes (taken away, deleted, its owner left), what was in it is gone with it. After a restart of the server,
whose numbers start again, they are emptied too. With `street = false`, these vehicles have no trunk and no glovebox.

## The boot

Where the platform can (`car.door`, after p11.201), the boot opens in the game while somebody stands at it with the trunk
open, and shuts when the last of them walks away, gets in, or after `bootSeconds`. Older builds leave the boot as it is.

## Boots in front

Some sports cars have their boot in front. The platform doesn't tell scripts where a boot is, so the list `front` does: the trunk of
those opens from the front alone. At the back, players read *Go round to the front of the vehicle: its boot is there.* Any other
vehicle has its boot at the back. The list was read in the game, from the vehicles themselves; add the ones you bring.

With a `config.luau` from before this list, the one that comes with XEL is used.

## Sizes

By the kind of vehicle, from the names of [`xel_core/config/vehicles.luau`](../xel_core/configuration/vehicles.md). Weights
are in grams. A vehicle that no list names is a `default` one.

| Kind | Trunk | Glovebox | Who is in it |
|---|---|---|---|
| `car` | 20 slots, 50 kg | 5 slots, 4 kg | Coupes, sedans, muscle cars, classics (the default) |
| `sports` | 10 slots, 25 kg | yes | Super and sports cars |
| `suv` | 30 slots, 100 kg | yes | SUVs, pickups, off-road, police SUVs |
| `van` | 50 slots, 250 kg | yes | Vans, buses, trucks, ambulances |
| `bike` | 4 slots, 8 kg | none | Motorbikes and quads |
| `boat` | 10 slots, 40 kg | none | Boats |
| `noboot` | none | yes | Cars whose boot never opens in the game: Emerus and Coquette 2 |
| `bicycle`, `none` | none | none | Bicycles, aircraft, tractors and other machines |

`Config.models` gives one model a size of its own. Made smaller, a trunk keeps what was beyond its new size: those things can
be taken out, and nothing put in their place. The same goes for a model that has no trunk any more (`trunk = false`).

## Commands

### /trunk

```text
/trunk
```

Opens the trunk of the vehicle whose back they stand at.

**Who may:** everyone, by the rule above

### /glovebox

```text
/glovebox
```

Opens the glovebox of the vehicle they sit in, in front.

**Who may:** everyone, by the rule above

## Configuration

`resources/xel_trunk/config.luau`. After a change: `restart xel_trunk`. What is in the trunks stays.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `locale` | string | `nil` | `nil`: the language of `xel_core`. Or one of `Config.text` |
| `commands.trunk` | string | `"trunk"` | The name of the command for the trunk |
| `commands.glovebox` | string | `"glovebox"` | The name of the command for the glovebox |
| `reach` | number | `4.5` | Metres from the middle of the vehicle to whoever opens its trunk |
| `behind` | number | `0.8` | And at least this many metres behind its middle, along its length |
| `front` | list | twelve sports cars | Vehicles with their boot in front, by name or by the model's hash in hex |
| `police` | list | `{ "law" }` | Types of jobs that open any trunk and glovebox while on duty |
| `staff` | string | `"admin.trunk"` | A permission: staff who have it open any of them. `""`: nobody |
| `street` | boolean | `true` | Vehicles without papers get a trunk and a glovebox for as long as they exist |
| `boot` | boolean | `true` | The boot opens in the game, where the platform can |
| `bootSeconds` | number | `120` | It shuts after this long at most |
| `glovebox.slots` | number | `5` | Slots of a glovebox |
| `glovebox.maxWeight` | number | `4000` | Grams in a glovebox |
| `glovebox.seats` | list | `{ -1, 0 }` | Seats it is reached from: the driver's (`-1`) and the one beside it (`0`). On platform p11.201, which doesn't say who sits where, the driver's alone |
| `default` | string | `"car"` | The kind of a vehicle that no list of `Config.classes` names |
| `Config.sizes` | table | | Each kind: `{ slots, maxWeight }`, with `glovebox = false` for a trunk alone; `{ trunk = false }` for a glovebox alone; `false` for neither |
| `Config.classes` | table | | Each kind: a list of vehicles, by name or by the model's hash in hex |
| `Config.models` | table | | One model's own size, before its kind's: `tulip = { slots = 25, maxWeight = 70000 }`, or `false` |
| `Config.text` | table | | Every text players read, by language |

## Good to know

- **The server checks everything**: where the player stands, as it last saw them and the vehicle (at its back: the side its
  nose doesn't point to; or before it, for a boot in front), which seat they sit in, and who they are. What their game says it looked at is only a hint.
- On platform p11.201 the server doesn't know which way a vehicle faces: any side within `reach` counts as its back there.
  p11.202 says it.
- The plate is the key of the stash: a vehicle deleted for good leaves its trunk behind, under its plate. A new vehicle given
  the same plate later finds it.
- A vehicle taken out from a garage that nobody has sat in yet is found by its papers within a moment: the server asks
  those who play which vehicles they have out.
- Scripts can read and fill a trunk like any stash: `XEL.call("inventory.get", "trunk:" .. plate)`, see
  [stashes by script](../xel_core/inventory.md#stashes-by-script).
