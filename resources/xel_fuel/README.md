# xel_fuel

Each vehicle has a tank, a stolen one too: the game's own. The game burns the fuel, its gauge shows it, its pumps fill it, and XEL
keeps the level. With an empty tank the engine stays off.

- The place `fuel`: fill the tank at the wheel, buy a jerrycan on foot. Its setting `price` is what a litre costs there.
- The item `jerrycan`: 15 litres for an empty tank by the road.
- `/fuel`: what is left.

```text
/place add fuel harbour Harbour petrol
```

Settings and texts are in `config.luau`. `restart xel_fuel` after a change. Needs platform build 193 or later.

Full page: `docs/addons/xel_fuel.md`.
