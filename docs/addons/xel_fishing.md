# xel_fishing

Honest money for anyone, without a job: catch fish at one place, sell them at another.

At a fishing spot, with a fishing rod in their pockets, players press the key and wait for a bite. What they catch goes in
their pockets: a fish, an old boot, or nothing. A fish market buys the fish. [`xel_shops`](xel_shops.md) sells
the rod.

The game has fishing of its own, and that counts too: use the rod from your pockets, cast it from a pier, a beach or a boat,
and reel the fish in. Once you hold it up it is in your pockets, as the kind it is (yellowtail snapper, eel, tarpon...), ready
for the market.

## Places

| Type | What players do there |
|---|---|
| `fishing` | Fish. One key press is one try |
| `fish_market` | Sell all their fish, or all of one kind, for cash |

```text
/place add fishing pier Old pier
/place add fish_market harbour
```

Put several spots down if you like. More on that: [Places](../xel_core/places.md).

## Configuration

`resources/xel_fishing/config.luau`. After a change: `restart xel_fishing`.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `locale` | string | `"en"` | `"en"`, `"fr"`, or one you add to `Config.text` |
| `rod` | string | `"fishingrod"` | The item one needs. It isn't used up |
| `reach` | number | `6` | Metres. Someone who walks further away is done. A place with a bigger `radius` goes by that |
| `minSeconds`, `maxSeconds` | number | `10`, `22` | How long a try takes: drawn between the two each time |
| `pause` | number | `2` | Seconds between two tries |
| `company.job` | string | `"fisher"` | For someone in this job (on duty, when the job has a duty), the company gets a part on top of what they are paid. `company = nil`: no company |
| `company.percent` | number | `10` | That part, in percent of what they are paid |
| `perHour` | number | `60` | Tries one character gets in an hour, whatever comes of them, with the catches of the game's own fishing. `0`: no limit |
| `game.pause` | number | `8` | The game's own fishing: seconds between two catches. `game = nil`: only the spots give fish |
| `market.drop` | number | `1` | Percent each fish sold takes off the price of its kind |
| `market.lowest` | number | `60` | The lowest a price goes, in percent |
| `market.back` | number | `2` | How many sold fish are forgotten each minute, so that the price comes back |
| `Config.catches` | list | | What may bite (below) |
| `Config.text` | table | | Every text players read, by language |

### Config.catches

```lua
Config.catches = {
	{ chance = 20 },
	{ name = "fish", chance = 24, price = 12 },
	{ name = "grouper", chance = 6, price = 42, weight = 3500 },
	{ name = "oldboot", chance = 6, weight = 900 },
	{ name = "fish_eel", price = 26, weight = 900, models = { "a6da38950fe0cd06" } },
}
```

| In a line | What it does |
|---|---|
| `name` | The item. Without one, it got away |
| `chance` | How often at a fishing spot, against the sum of all the chances. `20` of `100` is one in five. Without one it is caught only in the game's own fishing |
| `models` | The animals of the game it stands for, in the game's own fishing: see `crf_` in [the list](../xel_core/configuration/peds.md) |
| `price` | What a market pays for one. Without it, nobody buys it |
| `weight` | In grams. With it, this resource makes the item: give it a name and a description in `items` of `Config.text`. Without it, the item has to exist already |

The kinds that come with it: `sardine`, `snapper`, `grouper` and `tarpon`, and as junk `seaweed` and `oldboot`. `fish` is
the core's. The game's own fishing brings 43 more, from `fish_herring` at $6 to `fish_bluefin` at $240.

## Good to know

- Walking away, going down, handcuffs or getting into a car ends the try. Nothing is caught then, and it doesn't count for
  `perHour`.
- The hour begins with the first try. Leaving and coming back doesn't begin it again; restarting the resource does.
- Prices are the same at every market and for everyone: what one person sells lowers them for the next. They are full
  again after a restart.
- When a catch doesn't fit, it is let go. If not even the lightest one would fit, players are told before they wait.
- The game's own fishing needs the resource `xel_catch`, which sees what a player holds up. The game offers only to let the
  fish go: it is in their pockets already, and letting it go is how they cast again. The weight the game shows can't be read,
  so each kind has the one of its line. What isn't in the list (jellyfish, a manta) brings nothing.
- Nobody can check from the server that a fish was really there. So the rod has to be in their pockets and in their hand, there
  is a pause between two catches, and they count for `perHour`.
- For a person at the market, `/place set <number> ped <name>`.
- There are no commands.

## For scripts

Nothing to call. The fish are ordinary items: `player:itemCount("tarpon")`, `player:itemCount("fish_eel")`.
