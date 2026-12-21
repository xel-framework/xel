# xel_drugs

Dirty money for anyone, without a job: buy drugs from a dealer, sell them to a buyer, or take them. Made by BlckPhantom.

A dealer sells weed, cocaine, meth, heroin and pills for cash, so many a day. A buyer pays dirty money for them, at a
price drawn for each sale; sometimes he says no, and sometimes someone sees it and the police on duty are told where. A
dose heals, gives armour and colours the screen for a while; meth and heroin are followed by a crash. Every dose leaves
toxicity behind. Too much at once is an overdose, and the player goes down.

It works alone, or as the side that takes the drugs of [`xel_grow`](xel_grow.md): the same items, and a dose as strong as
the purity they were made at.

## Places

| Type | What players do there |
|---|---|
| `drug_dealer` | Buy drugs, paid from `buyAccount` |
| `drug_buyer` | Sell drugs, paid into `sellAccount` |

```text
/place add drug_dealer corner
/place add drug_buyer alley
```

Each can be switched off with `places`. None are on the map: players find them by word of mouth. The name you give a buyer is what the police read when a
sale there is called in. More on that: [Places](../xel_core/places.md).

## Using a drug

From the inventory, as any item. The stack they use counts: heal, armour and regen go with its purity, so a dose at
60 % does 60 % of the numbers. A drug without a purity counts as `purity`. A short bar fills; they can stop it, and it stops if they go down or are handcuffed.
Then the item is gone and the effect starts. Down, they lose `loseOnDeath` percent of each drug they carry, and their
toxicity starts again from nothing.

## Configuration

`resources/xel_drugs/config.luau`. After a change: `restart xel_drugs`.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `locale` | string | `nil` | `nil`: the language of `xel_core`. Or `"en"`, `"fr"`, or one you add to `Config.text` |
| `reach` | number | `6` | Metres from a dealer or a buyer. Someone who walks further away is done. A place with a bigger `radius` goes by that |
| `buyAccount` | string | `"cash"` | What dealers are paid from: `"cash"`, `"bank"` or `"dirty"` |
| `sellAccount` | string | `"dirty"` | What buyers pay into |
| `maxPerDrug` | number | `20` | The most of one drug a character may carry when buying. `0`: only their weight limits it |
| `maxTotal` | number | `50` | The most of all the drugs together. `0`: only their weight |
| `maxPerDeal` | number | `10` | The most one purchase or one sale moves |
| `dailyStock` | number | `20` | What dealers sell one character in a day (UTC), all drugs together. `0`: no limit |
| `pause` | number | `1` | Seconds between two deals, and between two doses |
| `useSeconds` | number | `3` | How long taking a dose takes |
| `purity` | number | `60` | The purity of a drug whose item has none: from a dealer, or given by staff. 0 to 100 |
| `places.dealer`, `places.buyer` | boolean | `true`, `true` | `false`: that kind of place isn't there. Places already put down stay, and do nothing |
| `buyer.refuse` | number | `0.15` | The chance, from 0 to 1, that a buyer says no |
| `buyer.refuseMinutes` | number | `1` | After a no, no buyer deals with them for this long |
| `buyer.heat` | number | `0.10` | The chance that a sale is called in |
| `police.types` | list | `{ "law" }` | The job types told of a sale called in, when on duty. The same setting as `xel_grow`'s |
| `toxicity.decay` | number | `2` | Toxicity lost each minute, also while they are away |
| `toxicity.mixSeconds` | number | `300` | A dose of another drug this soon after the last counts `mix` times |
| `toxicity.mix` | number | `1.5` | |
| `toxicity.warn` | number | `60` | They are told once they reach it |
| `toxicity.drain` | number | `80` | From here, they lose `drainPerSecond` health a second |
| `toxicity.drainPerSecond` | number | `1` | |
| `toxicity.lethal` | number | `100` | An overdose: they go down |
| `maxArmour` | number | `50` | Drugs never take armour above this, in the game's points |
| `loseOnDeath` | number | `50` | Percent of each drug they carry that is lost when they go down, rounded down. `100`: all of it |
| `effects` | boolean | `true` | `false`: no health, armour, screen or stamina; drugs only add toxicity, and an overdose still takes them down |
| `Config.drugs` | list | | The drugs (below) |
| `Config.text` | table | | Every text players read, by language. `drugs`: the name and the feeling of each drug |

### Config.drugs

```lua
Config.drugs = {
	{
		name = "meth", enabled = true, icon = "bag", item = "meth", weight = 5,
		price = 60, sell = { 150, 240 },
		heal = 0, armour = 0, tox = 30,
		seconds = 120, regen = 0.8, crash = { 60, 0.5 },
		filter = "Drug_Mandy_Spangled", strength = 0.5, stamina = 0.3,
	},
}
```

| In a line | What it does |
|---|---|
| `name` | Its name here, and its key in `drugs` of `Config.text` |
| `enabled` | `false`: nobody can buy, sell or take it |
| `icon` | Its picture in the menus: one of the [icons](../xel_core/interface.md#icons) |
| `item` | The item it is |
| `weight` | In grams. With it, this resource makes the item: give it a name and a description in `items` of `Config.text`. Without it, the item has to exist already |
| `price` | What a dealer asks for one |
| `sell` | `{lowest, highest}`: what a buyer pays for one, drawn for each sale |
| `heal`, `armour` | Health and armour given at once, in the game's points, at 100 % purity |
| `tox` | Toxicity one dose adds |
| `seconds` | How long the effect lasts |
| `regen` | Health given back each second meanwhile, at 100 % purity |
| `crash` | `{seconds, drain}`: after the effect, how long they lose `drain` health a second. Without it, no crash |
| `filter` | The colour of the screen while it lasts: `POSTFX_DRUG_cokeGOOD`, `MKU_drugtrip_intro` or `Drug_Mandy_Spangled`, the ones seen working. Without it, none |
| `strength` | How strong the filter is, from 0 to 1 |
| `stamina` | How fast they tire while it lasts: `0.5` is half as fast. Without it, as always |

The five that come with it:

| Drug | Item | Price | Buyers pay | Heal | Armour | Toxicity | Lasts | Feeling |
|---|---|---|---|---|---|---|---|---|
| Weed | `weed` (the core's) | $20 | $35 to $55 | 10 | 10 | 5 | 2 min | Mellow |
| Cocaine | `coke` (the core's) | $80 | $120 to $180 | | | 18 | 90 s | Wired |
| Meth | `meth` | $60 | $150 to $240 | | | 30 | 2 min, then a crash of 1 min | Tweaking |
| Heroin | `heroin` | $90 | $140 to $210 | 25 | 25 | 40 | 2 min, then a crash of 1 min | Nodding |
| Pills | `ecstasy` | $15 | $25 to $45 | 15 | | 8 | 1 min | Loose |

## With xel_grow

`meth` and `ecstasy` are items of both: the same names and weights, so it doesn't matter which one makes them. `weed`
and `coke` are the core's. What `xel_grow` makes keeps its purity, and that is how strong it is here.

To have every drug come from `xel_grow`'s plants and benches, and be sold at its buyer by purity and effects, set
`places = { dealer = false, buyer = false }`. Heroin isn't made by `xel_grow`: with no dealer, only staff give it.

## Good to know

- Health and armour need FasterMP 197 or later: the server reads them from the player's game there. On an older
  server, `heal`, `armour`, `regen`, `crash` and the drain do nothing; the screen, the stamina, toxicity and overdoses
  work.
- Health is set from what the player's game last said, so it is a claim, as everything that comes from a game. Drugs
  never take anyone below 1 health: only an overdose takes them down.
- Armour only goes on armour they wear: the game caps it at what that holds.
- An overdose kills through the game, as any death: `xel_core`'s going down, the ambulance and `/revive` all work as
  usual.
- A buyer who said no keeps his price: saying no to an offer and asking again gets the same one for two minutes.
- What dealers sold someone today is kept with the character, so it lasts through leaving and restarts. Refusals and
  offers don't.
- Walking away, going down, handcuffs or a vehicle end a deal. Nothing changes hands then.
- There are no commands.

## For scripts

Nothing to call. The drugs are ordinary items: `player:itemCount("meth")`. A `purity` from 0 to 100 in an item's
metadata sets the strength of a dose, as `xel_grow` writes it. Toxicity is kept with the character as
`xel_drugs`: `{tox, at, last, lastAt}`, read with `player:getMeta("xel_drugs")`; it goes down by `toxicity.decay` a
minute from `at` (in `os.time()`).
