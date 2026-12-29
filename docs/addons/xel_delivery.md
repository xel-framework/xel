# xel_delivery

Work for anyone, without a job: take parcels at a depot, bring them to the banks, shops and garages that are on your
map already, and be paid by the distance.

1. At a depot, players choose how many parcels, 3 to 6, and leave a deposit for each.
2. The places are on their map and have a mark on the ground. Only they see them.
3. There, out of the car and on the mark, a bar starts by itself. When it is full the parcel is handed over: the pay and
   the deposit of that parcel are theirs.

## Places

| Type | What players do there |
|---|---|
| `delivery` | Take a round, or bring back the one they have |

```text
/place add delivery depot Parcel depot
```

A depot needs at least three places to deliver to (`fewest`). They have to be of one of the types in `Config.types`, at
least `away` metres from the depot and `apart` metres from one another. Places with a `job` or a `gang` never get parcels.
With too few, players read that there is nothing to deliver, and the console says why.

More on putting places down: [Places](../xel_core/places.md).

## Commands

### /delivery

```text
/delivery
```

What is left of one's round: each place with its distance and direction, and the time. Also to give up, from anywhere.

**Who may:** everyone

## Configuration

`resources/xel_delivery/config.luau`. After a change: `restart xel_delivery`.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `locale` | string | `"en"` | `"en"`, `"fr"`, or one you add to `Config.text` |
| `fewest`, `most` | number | `3`, `6` | Parcels in a round |
| `weight` | number | `1000` | Of one parcel, in grams. Three fit the pockets of a new character; more take a [bag](../xel_core/inventory.md#bags) |
| `deposit` | number | `25` | For each parcel. `0`: none, and then nothing keeps people from throwing parcels away but `perHour` |
| `accounts` | list | `{ "cash", "bank" }` | Where the deposit is taken, tried in this order. The pay of that round goes to the same one |
| `base` | number | `15` | What a parcel pays, however near |
| `perKm` | number | `45` | What it pays on top for each kilometre, in a straight line, from the place before |
| `maxPay` | number | `400` | The most one parcel pays |
| `maxSpeed` | number | `70` | Metres a second, in a straight line: 70 is 250 km/h. Someone who got there faster gets the deposit and no pay |
| `away` | number | `150` | Metres. Places nearer to the depot get no parcels |
| `apart` | number | `100` | Metres. No two places of a round are closer together |
| `reach` | number | `4` | Metres from the mark to hand over |
| `seconds` | number | `3` | How long handing over takes |
| `minutes` | number | `45` | For the whole round |
| `company.job` | string | `"courier"` | For someone in this job (on duty, when the job has a duty), the company gets a part on top of what they are paid. `company = nil`: no company |
| `company.percent` | number | `10` | That part, in percent of what they are paid |
| `perHour` | number | `6` | Rounds one character gets in an hour. `0`: no limit |
| `Config.types` | list | banks, shops, garages... | The types of place that get parcels |
| `Config.text` | table | | Every text players read, by language |

If planes are common on your server, raise `maxSpeed`, or pilots work for nothing.

## How a round ends

| | The parcels they still have | Their deposit |
|---|---|---|
| All handed over | | Back, one by one |
| Brought back to a depot | Go | Back |
| Given up with `/delivery` | Go | Lost |
| Out of time | Go | Lost |

Going down, logging out, leaving and restarts of the resource or of the server don't end a round: it goes on when they
are back. The time goes on meanwhile too.

## Good to know

- Nobody can hand over while they are down, in handcuffs or in a vehicle.
- The places are in any order. The pay counts from the place before, or from the depot for the first one.
- A parcel is an ordinary item: it can be given away, thrown away or taken in a search. But it belongs to one round of one
  character. For anyone else it is worth nothing, no shop buys it, and its deposit is lost unless it comes back.
- When someone gets there too fast, waiting before they hand over doesn't help: what counts is when they arrived.
- The hour of `perHour` begins with the first round. Leaving and coming back doesn't begin it again; restarting the
  resource does.
- The marks need platform build 193. On an older one players are told, and find the places with `/delivery`.

## For scripts

| Metadata | What it is |
|---|---|
| `xel_delivery` | The round, while there is one. Read it, don't change it |

```lua
XEL.registerCommand("couriers", { permission = "command.couriers" }, function(ctx)
	for _, player in XEL.getPlayers() do
		if player:getMeta("xel_delivery") then
			ctx.reply(player.fullname)
		end
	end
end)
```
