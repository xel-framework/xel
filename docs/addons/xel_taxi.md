# xel_taxi

Work for the job `taxi`: calls from players, a meter in the vehicle, and fares of the game's own when nobody calls.

## A ride with a player

1. A customer types `/taxi`. Drivers on duty read who it is, how far and in which direction.
2. The first to take the call in `/fares` has it, and sees the spot on their map. The customer reads who comes.
3. Once both sit in the same vehicle, the driver at the wheel, the meter starts by itself. It counts the way the vehicle goes.
4. When one of them gets out, the ride is over. The customer pays what the meter says, in cash or by bank. The driver gets it, less
   the part of the company.

In the [job menu](../xel_core/jobmenu.md) (F6), drivers on duty have **Calls and fares**, which is `/fares`.

Any vehicle will do that other players can see: one from a garage, not one of the game's own traffic.

## Without customers

With nobody waiting, `/fares` has **Look for a fare**. A customer waits at one of the places of your map, and wants to go to
another. Nobody is seen there: stop the vehicle on the spot and wait a few seconds, then drive to the next one and stop again. It
pays by the straight line between the two, less than a player does.

## Commands

### /taxi

```text
/taxi
```

Calls a taxi to where you stand. Typed again: cancels it, says what the meter shows, or pays a ride you still owe.

**Who may:** everyone but taxi drivers on duty

### /fares

```text
/fares
```

The calls that wait, and work when there are none. While on the way somewhere: where to, and giving it up.

**Who may:** the job `taxi`, on duty

## Configuration

`resources/xel_taxi/config.luau`. After a change: `restart xel_taxi`.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `locale` | string | `"en"` | `"en"`, `"fr"`, or one you add to `Config.text` |
| `job` | string | `"taxi"` | Who drives: a job of [`config/jobs.luau`](../xel_core/configuration/jobs.md) |
| `accounts` | list | `{ "cash", "bank" }` | What a ride can be paid from; the driver gets it on the same one. Fares of the game pay to the first |
| `share` | number | `20` | Percent of every ride and fare for the company, if the job has `society = true` |
| `maxSpeed` | number | `70` | Metres a second: 70 is 250 km/h. A jump faster than that isn't counted |
| `start` | number | `10` | What a ride costs from the first metre |
| `perKm` | number | `90` | For each kilometre |
| `most` | number | `1500` | The most a ride costs |
| `free` | number | `100` | Metres. A shorter ride costs nothing |
| `stay` | number | `8` | Seconds one of the two may be out of the vehicle before the ride is over |
| `tell` | number | `60` | Both read the meter every so many seconds. `0`: never |
| `answer` | number | `60` | Seconds to say how one pays |
| `wait` | number | `600` | Seconds a call waits for a driver |
| `come` | number | `900` | Seconds a driver has to get there. Then the others are asked |
| `pause` | number | `30` | Seconds between two calls by the same person |
| `Config.fares` | table | | Fares of the game's own (below) |
| `Config.types` | list | banks, shops, garages... | The types of place where those customers wait and go. Places with a `job` or a `gang` never are |
| `Config.text` | table | | Every text players read, by language |

### Config.fares

| Setting | Type | Default | What it does |
|---|---|---|---|
| `enabled` | boolean | `true` | `false`: drivers live from calls alone |
| `start`, `perKm` | number | `5`, `40` | What they pay. Keep it below what a ride with a player costs |
| `most` | number | `250` | The most one pays |
| `near` | number | `2000` | Metres: how far away a customer may wait |
| `away` | number | `600` | Metres: a fare is at least that long |
| `reach` | number | `12` | Metres from the spot, in the vehicle |
| `seconds` | number | `4` | How long to stand still there |
| `minutes` | number | `20` | For the whole fare |
| `perHour` | number | `15` | One driver's, in an hour. `0`: no limit |

## When something goes wrong

| | What happens |
|---|---|
| The customer cancels, leaves or goes down before getting in | The driver is told |
| The driver gives up, leaves, goes off duty or goes down before that | The call is open again, for all drivers |
| The customer gets out, or leaves the server, in the middle | They pay what the meter says. Someone who left is asked at their next `/taxi` |
| The driver gets out in the middle | The same: what the meter says |
| The driver leaves the server in the middle | Nothing to pay |
| One of them goes down in the middle | Nothing to pay |
| The customer doesn't pay | Nothing is taken. The driver is told, and no taxi comes for them until they have paid |

## Good to know

- What nobody pays is forgotten when the resource or the server restarts, and so are calls and rides under way. For a debt that
  stays there is [`xel_bills`](xel_bills.md).
- The company's part goes to its account after the driver was paid. If it can't, the console says what is owed.
- The meter follows the vehicle, not the shortest way. The customer reads it once a minute, and with `/taxi`.
- The marks need platform build 193. On an older one drivers are told, and find the spot with `/fares`.
- If planes are common on your server, `maxSpeed` keeps them from earning as taxis.
