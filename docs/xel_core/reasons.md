# Reasons

When a call is refused, it returns `nil` and one of these words. Nothing was changed, except perhaps with
`timeout`. Use them to choose what to say to the player; they are not meant to be shown as they are.

```lua
local WORDS = {
	not_enough_money = "You can't afford that.",
	too_heavy = "That is too heavy.",
	no_room = "Your pockets are full.",
}

XEL.registerCommand("buyrope", { playersOnly = true }, function(ctx)
	local ok, reason = ctx.player:buy({ { name = "rope", count = 1, price = 35 } }, "cash", "Rope")
	if not ok then
		ctx.player:notify(WORDS[reason] or "That didn't work.", "error")
	end
end)
```

## Any call

| Reason | Meaning |
|---|---|
| `timeout` | No answer within 10 seconds. The core may be stopped, or slow. **It may have done it all the same**: look before you repeat or undo anything |
| `not_ready` | The core is starting, or couldn't open its database |
| `database` | The database can't be read or written at the moment. The console says why |
| `failed` | An error inside the core. The console has the details: please report it |
| `unknown_method` | `XEL.call` with a name the core doesn't have. Often an SDK newer than the core |

## People

| Reason | Meaning |
|---|---|
| `not_found` | No such character. Also used for a vehicle or a place that doesn't exist |
| `not_allowed` | Only another resource may ask for it |
| `offline` | They are not connected, or have no character chosen, and the call needs them here. Also for the pockets of someone who is away |
| `is_down` | They are down. `player:heal` doesn't bring people back; `player:revive` does |
| `same_person` | A transfer to oneself, or one's own pockets opened as a stash |

## Money

| Reason | Meaning |
|---|---|
| `invalid_amount` | Not a whole number, below 1 (0 for `setMoney`), or above `money.max`. Also a wrong number of items, or an empty cart |
| `unknown_account` | Not `cash`, `bank` or `dirty`. Also `player:moveMoney` with the same account twice |
| `not_enough_money` | The account doesn't hold that much |
| `account_full` | The account would go above `money.max` |
| `unknown_society` | The name of a shared account has something else than letters, digits, `-` and `_`, or is too long |

## Job, gang, staff group

| Reason | Meaning |
|---|---|
| `unknown_job` | No job of that name |
| `no_duty` | `setDuty(false)` in a job with [`duty = false`](./configuration/jobs.md#settings): always on duty |
| `unknown_gang` | No gang of that name |
| `unknown_grade` | The job or gang has no such grade |
| `unknown_group` | No staff group of that name |

## Items

| Reason | Meaning |
|---|---|
| `one_bag` | They already carry a [bag](inventory.md#bags) |
| `handguns_full`, `long_guns_full`, `thrown_full` | As many guns, or grenades and the like, in their pockets as [`weapons.most`](./configuration/main.md) lets them have. A bag, a trunk or a stash takes more |
| `bag_in_bag` | A bag doesn't go into a bag |
| `bag_not_empty` | A bag with things in it isn't destroyed |
| `unknown_item` | No item of that name |
| `not_enough_items` | They don't have that many, or that slot doesn't hold them |
| `too_heavy` | It would go over the weight limit |
| `no_room` | No free slot |
| `too_many_drops` | They have as many piles on the ground as one character may |
| `place_here` | Nothing can be dropped on a place that people use |
| `too_far` | Someone's pockets, from more than 8 metres |
| `invalid_metadata` | The data of an item, or a value of `setMeta`, is too big, too deep, or holds something that can't be saved |

## Vehicles

| Reason | Meaning |
|---|---|
| `unknown_model` | Neither a name of `config/vehicles.luau` nor a hash in hex (1 to 16 digits) |
| `invalid_plate` | A plate is 2 to 8 letters, digits or spaces |
| `plate_taken` | Another vehicle has that plate |
| `already_out` | It is out already |
| `impounded` | It is in the impound: release it first |
| `not_impounded` | It isn't in the impound |
| `not_out` | It isn't out |
| `invalid_radius` | A place's radius is a number from 0.5 to 50 |
| `unknown_ped` | Neither `none`, nor a name of [`config/peds.luau`](./configuration/peds.md), nor a hash in hex |
| `too_many_out` | Somebody sits in the vehicle this player took out before. One at a time for each person |
| `no_space` | The game's server refused to make the car: too far from the player, no position known yet, or too many objects for one player |
| `not_in_vehicle` | The player isn't in a vehicle |
| `not_owned` | That vehicle has no papers, or isn't the one that was asked for |
| `not_driver` | They are a passenger |
| `occupied` | Somebody sits in that vehicle |
| `no_car` | `/dv` found no car to take away |
| `too_far` | The vehicle stands more than 30 metres away |

## Places

| Reason | Meaning |
|---|---|
| `invalid_place` | A place without type, name or valid `x`, `y`, `z`. Also a wrong position for `teleport` and `revive` |
| `name_taken` | That type already has a place of that name |
| `in_config` | That place comes from `config/places.luau`: change it there |
| `unknown_pose` | [`XEL.placePose`](places.md#placepose) takes `"hands_up"`, `"cower"`, `"stand"` or nil |

## Zones

| Reason | Meaning |
|---|---|
| `invalid_zone` | Not a shape: fewer than 3 corners or more than 64, a corner or a height missing, a top under the bottom, no radius |
| `crossing_sides` | Its sides cross, touch or turn back on themselves: the corners aren't in order, or it has no width |
| `zone_unfinished` | `/zone`: more corners are needed |
| `invalid_zone_name` | `/zone`: a name is 1 to 40 plain letters, digits, `_` or `-` |
| `zone_name_taken` | `/zone`: another zone has that name |
| `too_many_zones` | `/zone`: there are 500 already |

## Weapons

These are told to the player by the core itself, when they use a weapon item.

| Reason | Meaning |
|---|---|
| `weapon_later` | A gun that this version of the platform can't put in a hand: see [guns](configuration/guns.md) |
| `other_gun` | The gun those rounds are for isn't in the hand |
| `gun_full` | The gun takes no more rounds |
| `unknown_weapon` | The item names a weapon that isn't in `config/weapons.luau` |
| `weapons_off` | The platform's `weapons` resource isn't running |
| `not_in_car` | Weapons are taken in hand on foot |

## Callbacks

[`XEL.callback`](client/functions.md#callback), in the player's game, has its own short list:
`unknown callback`, `not loaded`, `failed` and `timeout` (15 seconds).

## When registering

`XEL.registerItem` and the others don't return anything. If something is wrong, the console of the server
has a line that starts with `error:`, such as
`error: registry.item my item: an item needs a plain name and a label`.
