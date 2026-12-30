# Vehicles

XEL keeps the papers of every vehicle someone owns: whose it is, its plate, where it is. The game's own
cars, those of the street, have no papers.

[`xel_garage`](../addons/xel_garage.md) and [`xel_shops`](../addons/xel_shops.md) are built on this page. You
need it only to write something of your own.

## How it works

A vehicle is in one of three states:

| `state` | |
|---|---|
| `stored` | In a garage, under the garage's name |
| `out` | In the world |
| `impound` | In the impound, with a fee |

- One vehicle at a time for each person. When they take another one out, the one before goes back to its garage
  by itself, if it is empty.
- Whoever took a vehicle out answers for it. When they leave the server, it goes where
  [`vehicles.onLeave`](configuration/main.md#vehicles) says, once nobody is in it any more.
- After a restart of the server or of `xel_core`, nothing is out but what was left in the street.
- The game never takes a car from under somebody. One that is removed with people in it stays, for them alone, until
  they get out. That is why XEL puts them down beside it first.
- Plates are in the papers only. The game doesn't show them on the car.

## Left in the street

With [`vehicles.onLeave`](configuration/main.md#vehicles) `"street"`, the default, a vehicle stays where it is when its
driver leaves the server, with its doors locked.

- It is a car like the others for whoever passes by, can be forced as any other, and what is in its boot stays in it.
- Its owner finds it on their map, with [`xel_garage`](../addons/xel_garage.md), and drives on with it.
- It is there again after a restart of the server. The papers say where it stands, so there is never a second one.
  They are put back some 200 a second, and the server is ready meanwhile; one that is asked for, by its owner's garage or a script, comes at once.
- The platform keeps so many cars for one resource, 1024 on build 215. Past that, a vehicle waits in its garage.
- Each person leaves [one](configuration/main.md#vehicles) there. After 48 hours without anybody in it, it goes to the impound.
- Damage isn't kept: the game makes the car again when somebody comes near.
- In a place of its own such as an apartment, and on a platform without `world_car`, it goes back to its garage instead.

## Papers

What these functions return: `{id, plate, citizenid, model, label, garage, state, fee, note, odometer, street, object, position}`.

| Field | Type | Meaning |
|---|---|---|
| `id` | number | Its number, for the functions below |
| `plate` | string | Its plate |
| `citizenid` | string | Its owner |
| `model` | string | The model's hash, in hex |
| `label` | string | Its name |
| `garage` | string | The name of the garage it waits in, or last waited in |
| `state` | string | See above |
| `fee` | number | What the impound asks |
| `note` | string | Why it is in the impound |
| `odometer` | number | How far it has gone, in metres, as the server saw its drivers go |
| `street` | boolean | `true`: whoever took it out has left it in the street |
| `object` | number | While it is out: its number in the shared world |
| `position` | `{x, y, z}` | While it is out: where somebody last sat in it |

A player's own vehicles, and new ones: [`player:getVehicles`](server/player.md#getvehicles),
[`player:giveVehicle`](server/player.md#givevehicle), [`player:buyVehicle`](server/player.md#buyvehicle).

## Functions

### vehicles.get

```luau
XEL.vehicles.get(id: number): (Vehicle?, string?)
```

Waits. The papers of a vehicle.

**Parameters**

- `id`: `number`. Its number

**Returns**

- The papers, or `nil` and a reason

**Reasons:** `not_found`

**Example**

```lua
XEL.registerCommand("vehicle", {
	permission = "command.vehicle",
	args = { { name = "number", type = "int", min = 1 } },
}, function(ctx, args)
	local vehicle = XEL.vehicles.get(args.number)
	ctx.reply(vehicle and vehicle.label .. ": " .. vehicle.state or "No such vehicle.")
end)
```

### vehicles.byPlate

```luau
XEL.vehicles.byPlate(plate: string): (Vehicle?, string?)
```

Waits. The papers of a plate.

**Parameters**

- `plate`: `string`. Capitals don't matter

**Returns**

- The papers, or `nil` and a reason

**Reasons:** `not_found`

**Example**

```lua
XEL.registerCommand("whose", {
	permission = "command.whose",
	args = { { name = "plate", type = "text" } },
}, function(ctx, args)
	local vehicle = XEL.vehicles.byPlate(args.plate)
	local owner = vehicle and XEL.getCharacter(vehicle.citizenid)
	ctx.reply(owner and owner.fullname or "Nobody's.")
end)
```

### vehicles.takeOut

```luau
XEL.vehicles.takeOut(player: Player, id: number, options: TakeOutOptions?): (Vehicle?, string?)
```

Waits. Brings a stored vehicle out near a player.

It doesn't check that the vehicle is theirs: you do.

**Parameters**

- `player`: `Player`. Who gets it
- `id`: `number`. Its number
- `options`: `table?`. `at`: a point `{x, y, z}` within 150 metres of the player. Without it, the vehicle
  appears in front of them. `heading`: with `at`, the way it faces, in degrees (0 north, 90 west). Or `spots`: a list of
  `{at, heading}`, of which the first free one is used; `no_space` when none is. A spot is free with nobody standing
  there and no vehicle the core knows of left there

**Returns**

- The papers, with `object`, or `nil` and a reason

**Reasons:** `already_out`, `impounded`, `too_many_out`, `no_space`, `not_found`, `offline`

`too_many_out`: somebody sits in the vehicle this player took out before. An empty one is put away by itself.

**Example**

```lua
XEL.registerCommand("mycar", { playersOnly = true }, function(ctx)
	local mine = ctx.player:getVehicles()
	if not mine or not mine[1] then
		return ctx.reply("You have no vehicle.")
	end
	local car, reason = XEL.vehicles.takeOut(ctx.player, mine[1].id)
	ctx.reply(car and car.label .. " is here." or "No: " .. reason)
end)
```

### vehicles.store

```luau
XEL.vehicles.store(player: Player, garage: string, id: number?): (Vehicle?, string?)
```

Waits. Puts away a vehicle. It doesn't check that the vehicle is theirs.

- **At the wheel**: everyone in it is put down beside it, and it goes at once.
  [`vehicleStored`](server/events.md#vehiclestored) fires.
- **On foot**, with its number: an empty one within 30 metres goes at once.

**Parameters**

- `player`: `Player`. Who is at the wheel, or beside it
- `garage`: `string`. The name of the garage
- `id`: `number?`. Only this vehicle. Needed on foot. Give it too when you looked at the vehicle before: they may
  have changed cars since

**Returns**

- The papers, or `nil` and a reason

**Reasons:** `not_in_vehicle`, `not_owned`, `not_driver`, `occupied`, `too_far`

`not_owned`: that car has no papers, or isn't the one you gave the number of.

**Example**

```lua
XEL.registerPlaceType("carpark", { label = "Car park", prompt = "Leave your car" }, function(player, place)
	local car, reason = XEL.vehicles.store(player, place.name)
	player:notify(car and car.label .. " is being parked." or "No: " .. reason)
end)

XEL.on("vehicleStored", function(player, vehicle)
	player:notify(vehicle.label .. " is parked.")
end)
```

### vehicles.recall

```luau
XEL.vehicles.recall(id: number, garage: string?): (Vehicle?, string?)
```

Waits. Brings in one that is out, wherever it stands. Whoever is in it is put down by the game.

**Parameters**

- `id`: `number`. Its number
- `garage`: `string?`. The garage it goes to. Without it, the last one

**Returns**

- The papers, or `nil` and a reason

**Reasons:** `not_out`, `not_found`

**Example**

```lua
XEL.registerCommand("towall", { permission = "command.towall" }, function(ctx)
	for _, player in XEL.getPlayers() do
		for _, vehicle in player:getVehicles() or {} do
			if vehicle.state == "out" then
				XEL.vehicles.recall(vehicle.id)
			end
		end
	end
end)
```

### vehicles.impound

```luau
XEL.vehicles.impound(id: number, fee: number?, reason: string?): (Vehicle?, string?)
```

Waits. To the impound, whether it was out or stored.

**Parameters**

- `id`: `number`. Its number
- `fee`: `number?`. What getting it back costs. Without it, `vehicles.impoundFee`
- `reason`: `string?`. Shown to the owner

**Returns**

- The papers, or `nil` and a reason

**Reasons:** `not_found`

**Example**

```lua
XEL.on("vehicleLeft", function(player, vehicle)
	if player:isNear({ x = 0, y = 0, z = 10 }, 15) then
		XEL.vehicles.impound(vehicle.id, 200, "Parked in front of the fire station")
	end
end)
```

### vehicles.release

```luau
XEL.vehicles.release(id: number, garage: string?): (Vehicle?, string?)
```

Waits. Out of the impound, stored in a garage. It takes no money: charge first.

**Parameters**

- `id`: `number`. Its number
- `garage`: `string?`. The garage it goes to. Without it, the last one

**Returns**

- The papers, or `nil` and a reason

**Reasons:** `not_impounded`, `not_found`

**Example**

```lua
XEL.registerCommand("forgive", {
	permission = "command.forgive",
	args = { { name = "number", type = "int", min = 1 } },
}, function(ctx, args)
	local car, reason = XEL.vehicles.release(args.number)
	ctx.reply(car and "It waits at " .. car.garage or "No: " .. reason)
end)
```

### vehicles.transfer

```luau
XEL.vehicles.transfer(id: number, to: Player | string): (Vehicle?, string?)
```

Waits. Gives it to another character.

**Parameters**

- `id`: `number`. Its number
- `to`: `Player or string`. A player object, or an identifier

**Returns**

- The papers, or `nil` and a reason

**Reasons:** `not_found`

**Example**

```lua
XEL.registerCommand("givecar", {
	playersOnly = true,
	args = { { name = "player", type = "player" }, { name = "plate", type = "text" } },
}, function(ctx, args)
	local car = XEL.vehicles.byPlate(args.plate)
	if not car or car.citizenid ~= ctx.player.citizenid then
		return ctx.reply("That isn't yours.")
	end
	XEL.vehicles.transfer(car.id, args.player)
end)
```

### vehicles.delete

```luau
XEL.vehicles.delete(id: number): (true?, string?)
```

Waits. Gone for good, from the world too.

**Parameters**

- `id`: `number`. Its number

**Returns**

- `true`, or `nil` and a reason

**Reasons:** `not_found`

**Example**

```lua
XEL.registerCommand("scrapcar", {
	permission = "command.deletevehicle",
	args = { { name = "number", type = "int", min = 1 } },
}, function(ctx, args)
	ctx.reply(XEL.vehicles.delete(args.number) and "Crushed." or "No such vehicle.")
end)
```
