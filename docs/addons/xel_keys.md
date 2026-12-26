# xel_keys

Keys for owned vehicles. A key locks and opens the doors, and starts the engine: without one it stays off.

- The owner always has a key.
- **L** locks the vehicle, or opens it.
- `/keys` lends one to someone close by, and takes it back.
- A lockpick can do without, with some luck.

Cars of the street and cars that staff bring with `/car` have no owner, so they need no key.

Needs platform build 193 or later. Someone with an older one is told to update, and can drive everything meanwhile.

## Commands

### /keys

```text
/keys
```

Their vehicles that are out. Choose one to lend a key to somebody next to you, or to take one back.

**Who may:** everyone, for their own vehicles

### /lock

```text
/lock
```

Locks the vehicle, or opens it: the one they sit in, else the nearest they have a key for, within 12 metres. The same as the key **L**
and as **Lock or open the vehicle** in the actions menu.

**Who may:** everyone with a key. The jobs that start any vehicle, from beside it

## Locked doors

Locked, nobody gets in, in anyone's game, and the boot stays shut. Asked for with somebody inside, a vehicle locks once everybody is out: while
someone sits in it, anybody can still get in. A vehicle comes out of its garage
open, and is locked again by whoever wants it so. [Service vehicles](xel_jobs.md#service-vehicles) lock too, for whoever took them and
their colleagues on duty. Cars of the street and cars that staff bring with `/car` have no key, so they don't lock.

It needs a platform with `car_lock` (build 197 or later): elsewhere the key does nothing.

## Lent keys

A key is for one outing of a vehicle. It ends when:

- the vehicle is stored, fetched or impounded;
- it is sold or given to someone else;
- its owner takes it back, even while the other one is driving;
- the server, `xel_core` or `xel_keys` restarts.

## Lockpicks

Use the item `lockpick` beside a locked vehicle to open its doors, then at the wheel of a vehicle you have no key for. A bar fills. Then it gives way or it doesn't,
and the lockpick may break. If the ignition did, that person can start the vehicle until it is stored.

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
| `doors.enabled` | boolean | `true` | Doors that lock. `false`: anyone gets in |
| `doors.command` | string | `"lock"` | The name of its command |
| `doors.key` | string | `"l"` | The key for it. `""`: none |
| `doors.reach` | number | `12` | Metres from the vehicle |
| `jobs.law`, `jobs.mechanic` | boolean | `true` | Types of jobs that can start any vehicle while on duty, and open its doors from beside it. `false`: they need a key too. Add a line for another type |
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

The server event `xel_keys:doors` says who locked or opened what: `on("xel_keys:doors", function(source, car, locked) ... end)`.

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
let go. The platform has one hold for all resources, and the last to ask has it: asked for once, yours would be lost when another
resource lets go. Never call `car.engine(true)`: that starts an engine `xel_keys` keeps off.
