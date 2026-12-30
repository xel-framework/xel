# xel_carry

Carry someone who is awake over the shoulder: a friend who drank too much, a hostage, someone tied up.

Someone who is **down** isn't picked up with this: the game has its own way for that, with its own key and gestures
([`death.carry`](../xel_core/configuration/main.md#death)).

They hang over the carrier's shoulder, as the game itself carries somebody (`shoulder`). Where the platform can't do that, how they hang and the pose they are in are settings: `hold` and `pose`.

## Who is asked

| Who | Asked? | Can they get down by themselves? |
|---|---|---|
| Anyone with free hands | Yes. The question closes by itself after 15 seconds, and no answer is a no | Yes |
| Hands up (`/e handsup`, [`xel_emotes`](xel_emotes.md)) | No (`askHandsUp`) | Yes |
| [Tied up](xel_rope.md) or in [handcuffs](xel_jobs.md#handcuffs) | No | No, until their hands are free |

It takes 1.5 seconds, next to each other and on foot. The one who carries walks as usual. The one carried can't walk, fight or
get into a vehicle, and plays no gesture.

## How it ends

- **X** (`key`): who carries puts them down, and the one carried gets down.
- `/carry` again, or the same line in the menu.
- By itself: a vehicle, going down, handcuffs on who carries, or one of them gone.

## Commands

### /carry

```text
/carry [player]
```

Carries someone close by, or puts down whoever is carried. Without a name: the one who is there, or a list when there are several.

The same is on the [interaction layer](../xel_core/interaction.md): the game's own targeting on whoever they look at, and the line
**Carry** (again to put them down) in the [actions menu](../xel_core/jobmenu.md#the-actions-menu) (F5).

**Who may:** everyone whose own hands are free

**Example:** `/carry 12`

## Configuration

`resources/xel_carry/config.luau`. After a change: `restart xel_carry`. `ms` is in thousandths of a second.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `locale` | string | `nil` | `nil`: the language of `xel_core`. Or one of `Config.text` |
| `reach` | number | `2.5` | Metres between the two |
| `ms` | number | `1500` | How long it takes to pick someone up |
| `key` | string | `"x"` | Puts them down, or gets down. Empty: only `/carry` |
| `askHandsUp` | boolean | `false` | `true`: someone with their hands up is asked too |
| `askSeconds` | number | `15` | How long the question stays |
| `pause` | number | `10` | Seconds between two questions by the same player |
| `askedPause` | number | `20` | Seconds before someone can be asked again, by anyone |
| `shoulder` | boolean | `true` | Carry as the game itself carries somebody, where the platform can: `hold` and `pose` are then of no use |
| `hold.bone` | string | `nil` | What they hang on, as `attach_player` of the platform names it. `nil`: the platform's own |
| `hold.offset` | table | | Where from there. `nil`: the platform's own, at the hip |
| `hold.offset.x` | number | `0.2` | Metres to the right |
| `hold.offset.y` | number | `-0.05` | Metres forward |
| `hold.offset.z` | number | `1.3` | Metres up |
| `hold.rotation` | table | `nil` | How they are turned, in degrees, written the same way. `nil`: the platform's own |
| `pose.dict` | string | lying | The game's library of what the one carried plays. `{sex}` is `male` or `female`. `pose = false`: as they stand |
| `pose.clip` | string | `"base"` | The clip in it |
| `Config.text` | table | | Every text players read, by language |

## For other resources

| | |
|---|---|
| `call("xel_carry", "busy", source)` | On the server: `true` for someone who carries or is carried |
| `call("xel_carry", "carried")` | In the player's game: `true` while somebody carries them |
