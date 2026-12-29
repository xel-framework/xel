# xel_phone

More apps in the phone the game gives every player, next to those of [`xel_banking`](xel_banking.md) and
[`xel_bills`](xel_bills.md). Any script can add its own.

| App | From | What it does |
|---|---|---|
| **Emergency** | [`xel_jobs`](xel_jobs.md) | Calls for help in two presses: someone hurt, a road accident, a theft, someone armed, or their own words. The first goes to the ambulance, the last two to the police, an accident and their own words to both |
| **Taxi** | [`xel_taxi`](xel_taxi.md) | Calls a taxi, says where the ride stands, cancels it, or pays. What `/taxi` does |
| **Vehicles** | [`xel_garage`](xel_garage.md) | Their vehicles and where each one waits. Choose one: the route to its garage, or to the impound. One that is out has no route: it may have been stolen |
| **Ads** | [`xel_ads`](xel_ads.md) | The last ads, who to write to, and a form to place one at the same price as `/ad`. Whoever wrote it, or the staff, can take one down |
| **Property** | [`xel_housing`](xel_housing.md) | What is theirs or they have a key of, the money in the till of a shop, and what is for sale. Choose one: the way there. |

Each is one of the phone's own screens with other words in it: no page over the game. The rules are those of the commands,
which still work. An app whose resource isn't on the server doesn't show.

A server with `empty_world = true` keeps the game's phone away from players. Let it out in server.toml:

```toml
[empty_world_parts]
block_phone = false
```

A tile comes the next time the phone is opened. Where a game's phone can't be changed, nothing shows.

## An app of your own

In your script's server side, answer the callback `phone`:

```lua
XEL.registerCallback("phone", function(player, go)
	if go == "bread" and XEL.cooldown(player.source, "bread", 5) then
		player:notify("The baker is on the way.")
	end
	return {
		name = "Bakery", -- under the tile
		head = "Bakery", -- the two lines at the top
		under = "Open until 8 pm",
		first = { text = "Order bread", go = "bread" }, -- the first row
		list = "What there is", -- the second row, which opens the list
		rows = { "Baguette, $2", { text = "Croissant, $3", go = "croissant" } },
	}
end)
```

Then name your resource in `Config.apps` of `xel_phone`, with a picture of `icons.luau`.

- `go` is `nil` when the app is looked at, and the row's own `go` when it is chosen. It comes from the player's game:
  check it as anything else they send
- a row without `go` is only read. A long one goes on in the next rows
- the answer is what the app shows next. With `deep = true` it is a page of its own, with a row to go back
- `route = { x = 1, y = 2, z = 3 }` in the answer puts the way there on their map
- answer within a second: for a form or a question, start it in `XEL.thread` and answer at once

## Settings

In `resources/xel_phone/config.luau`; `restart xel_phone` after a change.

| Setting | Default | What it does |
|---|---|---|
| `locale` | `nil` | The language: that of `xel_core` |
| `apps` | the five above | The apps, in this order: `{ resource = "xel_taxi", picture = "taxi" }`. The phone takes 12 in all |
| `Config.text` | `en`, `fr` | What players read |

The words of each app are in the configuration of its own resource.
