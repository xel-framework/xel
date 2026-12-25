# The game's food

The file `resources/xel_core/config/meals.luau`, `Config.meals`: the game's own food and drink, and the item each one is in the
pockets.

- **Used from the pockets**, such an item comes to the hand as the game's own thing: its keys to eat, drink or drop it, its
  bites, its wrapper. The item goes once it is in the hand, and gives its `hunger` and `thirst` with the first bite.
- **Taken from a shelf of the game's**, with [`money.game`](main.md#money), it goes to the pockets once it is paid, and comes out
  as the very same thing, brand included. Without a payment, or without room, it stays in the hand. Who bites into it at once
  eats it there and then.

It needs a platform build with `ped.hold_item`. On another, and for an item that isn't on this list, such as `bread`, people do the
[gesture](anims.md) of the item and what is taken from a shelf stays in the hand.

```lua
Config.meals = {
	{ "apple", "fruit", "4406fed0", "6b36d3c5", price = 1 },
	{ "proteinbar", "bar", "918f1678", "bf5af20f", "2beda44a", "fb46c2fd", price = 3 },
}
```

## A line

| Place | What it is |
|---|---|
| 1 | The item: a name of [`Config.items`](items.md) |
| 2 | How it is held: `fruit`, `bar`, `bag`, `sandwich`, `taco`, `can`, `water`, `large_bottle`, `bottle`, `glass`, `cup` or `generic` |
| 3 and on | The game's things that are this item, 8 hex digits each. The first is the one it comes out as when it wasn't taken from a shelf |
| `price` | The least the game asks for one of them, in dollars. A smaller payment doesn't put it in the pockets, so nobody gets a beer for the price of an apple. Without it, any payment does. If your server sells them for less, lower it |
| `unpaid` | `true`: the game shows `price` and never takes it, as at the coffee machine of the shops. XEL takes it, in cash, as soon as the thing is in the hand |

An item can have several lines, one for each way it is held: a beer is a bottle or a can. The console names a line that is wrong
when `xel_core` starts.
