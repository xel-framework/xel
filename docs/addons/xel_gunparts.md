# xel_gunparts

Suppressors, lights and sights are items that go on the gun in one's hand. The game itself draws them: each part is put on as
its own workbench would do it. What is fitted stays with that gun, so one that is given, sold, dropped or locked away takes its
parts along.

## How it works for players

1. Take the gun in the hand.
2. Use the part in the bag. It takes 2.5 seconds, on foot, and the part leaves the pockets.
3. To take one off: "Take a part off the gun" in the actions menu (F5). It comes back to the pockets.

A sight takes the place of the one that is there, which comes back too. A part that doesn't fit says so, and isn't used up.

| Item | What it is |
|---|---|
| `suppressor` | On the muzzle |
| `gunlight` | A light under the barrel or on its side |
| `reddot` | A sight with a red dot |
| `holosight` | A holographic sight |

`xel_shops` sells them where guns are, to those with a licence.

## Configuration

`resources/xel_gunparts/config.luau`. After a change: `restart xel_gunparts`.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `locale` | string | `nil` | `nil`: the language of `xel_core`. Or one of `Config.text` |
| `ms` | number | `2500` | How long it takes to put a part on or take it off, in thousandths of a second |
| `Config.parts` | table | | The parts there are, and the `weight` of each in grams. A line taken away: nobody has that one |
| `Config.guns` | table | | What fits which gun: for each gun's item, `hash`, the game's number for the gun, and for each part the game's number for it and for its place |
| `Config.text` | table | | Every text players read, by language |

To add a part to a gun, write one more pair: `reddot = { "the part", "its place" }`. Two parts with the same place take each
other's.

## For scripts

What is on a gun is in the metadata of its item: `parts`, a list of names.

```lua
player:addItem("pistol", 1, { parts = { "suppressor", "gunlight" } })
```

## Good to know

- The game knows one gun of each model. With two of the same in the pockets, the one with the most parts is the one worked on.
- It needs a platform that can write in the game's own inventory. On an older one a part says so, and isn't used up.
- The others see the parts on a platform that puts them on the copy of the gun in their games; the server tells it what is on
  each gun. On an older one they see the gun bare. See [limits](../limits.md).
