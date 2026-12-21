# xel_keys

Keys for owned vehicles. Anyone can still get in, because FasterMP has no way to lock a car. But without a key the engine
stays off.

- The owner always has a key.
- `/keys` lends one to someone close by, and takes it back.
- A lockpick can do without, with some luck.

Cars of the street and cars that staff bring with `/car` have no owner, so they need no key.

Needs FasterMP build 193 or later. Someone with an older one is told to update, and can drive everything meanwhile.

## Commands

### /keys

```text
/keys
```

Their vehicles that are out. Choose one to lend a key to somebody next to you, or to take one back.

**Who may:** everyone, for their own vehicles

## Lent keys

A key is for one outing of a vehicle. It ends when:

- the vehicle is stored, fetched or impounded;
- it is sold or given to someone else;
- its owner takes it back, even while the other one is driving;
- the server, `xel_core` or `xel_keys` restarts.

## Lockpicks

Use the item `lockpick` at the wheel of a vehicle you have no key for. A bar fills. Then the ignition gives way or it doesn't,
and the lockpick may break. If it worked, that person can start the vehicle until it is stored.

Each try may reach the police on duty: what vehicle, its plate, how far and in which direction. The owner isn't told that somebody
forced it.

No shop sells lockpicks until you add them to a list of [`xel_shops`](xel_shops.md):
`{ name = "lockpick", price = 120, max = 3 }`.

## Configuration

`resources/xel_keys/config.luau`. After a change: `restart xel_keys`.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `locale` | string | `nil` | `nil`: the language of `xel_core`. Or one of `Config.text` |
| `command` | string | `"keys"` | The name of the command |
| `reach` | number | `5` | Metres between two people when a key is lent |
| `jobs.law`, `jobs.mechanic` | boolean | `true` | Types of jobs that can start any vehicle while on duty. `false`: they need a key too. Add a line for another type |
| `lockpick.ms` | number | `12000` | How long a try takes, in thousandths of a second |
| `lockpick.chance` | number | `35` | Percent: the ignition gives way |
| `lockpick.breaks` | number | `40` | Percent: the lockpick is gone, whether it worked or not |
| `lockpick.alarm` | number | `50` | Percent: the police hear of it |
| `lockpick.pause` | number | `5` | Seconds between two tries |
| `lockpick.tells` | string | `"law"` | Type of the jobs told, on duty. `""`: nobody |
| `Config.text` | table | | Every text players read, by language |

## Good to know

- **A changed game can ignore this.** The server decides who has a key, but only the driver's own game can keep the engine off.
  Someone who cheats with their game can drive off all the same. What the server sees can't be hidden: `vehicleEntered` still tells
  your scripts who sits at the wheel.
- The server looks twice a second, and learns which owned vehicle it is within another second. So an engine may run for a moment
  before it stops.
- A [service vehicle](xel_jobs.md#service-vehicles) of `xel_jobs` starts for whoever took it and their colleagues on duty.
- After a restart of `xel_keys` alone, a vehicle whose owner isn't connected is free until somebody gets in again.

## For scripts

Each time a try rings, the server event `xel_keys:alarm` says who and which vehicle. Use it for a dispatch of your own, and set
`lockpick.tells` to `""`:

```lua
on("xel_keys:alarm", function(source, vehicle)
	print(`player {source} is forcing {vehicle.label}, plate {vehicle.plate}`)
end)
```

Whether somebody has a key for a vehicle, as the engine sees it but without the jobs' rule: the owner, a key lent or
forced, a service vehicle of their own or of their job on duty. `nil` for a vehicle `xel_keys` knows nothing of (no papers,
no service vehicle). [`xel_trunk`](xel_trunk.md) uses it.

```lua
local has = call("xel_keys", "hasKey", source, car) -- car: the vehicle's number in the shared world
```

To keep an engine off in a script of yours as well, call `car.engine(false)` on every frame while you need it, and `car.engine()` to
let go. FasterMP has one hold for all resources, and the last to ask has it: asked for once, yours would be lost when another
resource lets go. Never call `car.engine(true)`: that starts an engine `xel_keys` keeps off.
