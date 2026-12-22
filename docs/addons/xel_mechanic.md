# xel_mechanic

The work of a mechanic. On duty at a workshop, they take charge of the vehicle in the bay, repair it, and try paints and parts on it.
The client sees a total and says yes or no. The company gets its share.

Any vehicle will do: the client's own, somebody else's, a stolen one, one without papers.

Needs [`xel_repair`](xel_repair.md), whose workshops it uses, and platform build 194 or later. Companies have their account
with [`xel_society`](xel_society.md).

## How it goes

There is nothing to put down but the workshop of `xel_repair`: `/place add repair_shop east East workshop`.

1. The client stops in the bay and stays at the wheel.
2. The mechanic, on duty, presses the key of the workshop. With several vehicles there, they say which.
3. The client is asked whether the mechanic may look at it. The job sheet opens for the mechanic.
4. The mechanic ticks the repair, tries paints and parts, and says what they ask for the work. The camera shows what changes. Each choice goes on the vehicle at once.
5. The mechanic shows the quote. The client sees every line and the total, and chooses how to pay, or says no.
6. The mechanic works for a few seconds. Then the client pays, and the vehicle is repaired and keeps its parts.

If it stops before the client has paid, nobody pays and the vehicle gets its own parts back: the mechanic gives it back, one of them
walks off or leaves the server, the vehicle leaves the bay, or it is put away in a garage.

A driver who presses the key of the workshop still asks for a simple repair, as before.

**Alone:** a mechanic at the wheel works on the vehicle themselves and pays the bill like anyone. They get their own part of it back.

## The job sheet

Categories on the left, what there is in the middle, the job and its price on the right. A pink square marks what the vehicle came
with. It wears the colours of your server's theme, like the other screens.

| | Mouse | Keyboard | Controller |
|---|---|---|---|
| Change category | Click it | `Tab`, `Shift` + `Tab` | LB RB |
| Change tab | Click it | `E`, `Q` | X |
| Choose | Click | Arrows | D-pad |
| Turn around the vehicle | Drag | `A` `D` `W` `S` | A |
| Closer, further | The wheel | `+` `-` of the number pad | |
| Show the quote, or take it back | The white button | `Enter` | Y |
| Fold the sheet | The button | `Escape` | B |
| Undo all and give the vehicle back | The button, twice | `Delete`, twice | |

Letters are places on the keyboard: on a French one, `A` `D` `W` `S` are `Q` `D` `Z` `S`.

Folded, the work goes on: walk around the vehicle, get in. The key of the workshop opens the sheet again.

**The camera** turns around the vehicle and goes by itself to what is being changed: the front for the headlights, the side for the
wheels, the back for the exhaust, the inside for the seats.

**Who sees the parts:** whoever is at the wheel sees them at once, the client or the mechanic. The others see them when nobody sits in
the vehicle. So for both to see: get out, and choose. Somebody has to be at the wheel to finish.

## What there is

| Category | What is in it |
|---|---|
| Paint | 248 colours for the main, second and third paint and for the roof, 14 finishes |
| Liveries | 143 wraps, 399 designs for any car, and the stripes and designs of each model |
| Wheels | 495 rims in 16 styles, 33 sizes, 248 colours; tyres, lettering, calipers, brake discs |
| Body | The bonnets, bumpers, splitters, skirts, diffusers, exhausts, spoilers, roof parts of each model |
| Materials | Carbon, chrome, gold, anodised metal... for the bonnet, the bumpers, the mirrors, the trim, the exhaust |
| Lights | Headlights, neons, window tints, roof lights, exhaust flames |
| Interior | Four trims and the stitching in 248 colours, seats, steering wheels, gear knobs, roll cages |
| Engine | Engine, turbo or supercharger, air filter |

173 models have parts of their own, 7,107 in all. Others, and special versions such as police cars, get what fits any car.

- A vehicle only shows what it has a place for.
- A part that a vehicle doesn't take is noticed when it is tried. It is taken off the bill, and the sheet says so. Once two players' games
  have refused it for a model, it isn't offered for that model until the script restarts. What is refused for good goes in
  `Refused`, in `measured.luau`.
- The parts of motorbikes, boats and aircraft can't be read yet. They can be repaired.

**Colours:** the platform can't tell a script which colour a paint is. We know the game's name for each, and a swatch is our reading of that
name, so it can be a little off. Colours read in the game are in `measured.luau` and take its place: two today, the others once they have
been photographed.

The names of the parts come from the community hash database of NotHGM (MIT licence).

## Where the money goes

With the default settings, for $1,690 of parts and repairs and $210 of labour:

| | |
|---|---|
| The client pays | $1,900 |
| The supplier, 40 % of the parts and repairs. It leaves the server | $676 |
| The company, half of the rest | $612 |
| The mechanic | $612 |

A company without a shared account gets nothing: the mechanic has it all.

## Configuration

`resources/xel_mechanic/config.luau`. After a change: `restart xel_mechanic`. Times called `ms` are in thousandths of a second.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `locale` | string | `nil` | `nil`: the language of `xel_core`. Or one of `Config.text` |
| `jobs` | string | `"mechanic"` | Type of the jobs that do this work |
| `bay` | number | `12` | Metres around the workshop where a vehicle is in the bay |
| `distance` | number | `25` | Metres from the workshop. Further away, the mechanic or the client has left |
| `accounts` | list | `{ "cash", "bank" }` | How a client may pay, in the order shown |
| `wait` | number | `90` | Seconds to answer a quote |
| `ms` | number | `8000` | How long the work takes once the client has said yes |
| `repair.base` | number | `100` | What any repair costs |
| `repair.body` | number | `900` | Added for a body that is all gone; half of it for one at 50 % |
| `repair.window`, `repair.door` | number | `60`, `120` | Added for each broken one |
| `labour.min`, `labour.max` | number | `0`, `2000` | The limits of what a mechanic asks for the work |
| `labour.usual`, `labour.step` | number | `100`, `50` | What is filled in at first, and how it goes up and down |
| `money.supplier` | number | `40` | Percent of the parts and repairs that leaves the server |
| `money.company` | number | `50` | Percent of the rest for the company |
| `money.account` | string | `"bank"` | Where the mechanic's part goes |
| `Config.text` | table | | Every text players read, by language |

### Prices and parts

`lines.luau` has the categories and their lines. Change a `price`, or take a line out and nobody is offered it:

```lua
local example = { id = "rims", slot = "rims", price = 1500, parts = "rims", view = "wheel" }
```

| In a line | What it does |
|---|---|
| `id` | Its name in `Config.text`, under `parts` |
| `price` | What one costs |
| `slot` | The spot of the vehicle, by the game's name |
| `view` | Where the camera goes: `front`, `front34`, `bonnet`, `side`, `wheel`, `rear`, `rear34`, `roof`, `inside`, `seats` |
| `under` | Shown below that line, as a finish under its paint |
| `colours`, `made`, `wraps`, `choices`, `parts` | What there is to choose. The top of the file explains each |

`colours.luau` has the colours and materials, with their names in French. `parts.luau` is written by `tools/parts.mjs`: don't change it by hand.

## Good to know

- **The game at the wheel does the work**, and says whether it did. Someone who cheats with their game can paint a vehicle without any
  of this, or say that a repair failed and get its price back. They can't get more than they paid, and prices never come from a game.
- While the sheet is open, XEL's HUD, speedometer and prompts are away. The game's own mini-map stays: a script can't hide it.
- The client can't drive off while they read the quote: that menu holds them.
- The bonnet opens while the engine is on the screen, and shuts after, unless it was open. The game at the wheel does it.
- Windows that a model doesn't have aren't counted: see [`xel_repair`](xel_repair.md#good-to-know).
- An owned vehicle keeps its parts with its papers. One without papers keeps them until it is gone.
- A part that was put where there was none can only be taken off by a game at the wheel. If nobody is, it stays until somebody sits
  there again. It is never kept with the papers.
- The line `owed:` in the console means that money couldn't be given. It says how much, and to whom.
