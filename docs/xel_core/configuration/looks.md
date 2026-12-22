# Looks

The file `resources/xel_core/config/models.luau`. `Config.models` has the looks a new character can choose
from: `m` for men, `f` for women.

```lua
Config.models = {
	m = {
		{ id = "casual", label = "Casual", model = "1daa0fb76a94fc2c" },
	},
	f = {
		{ id = "casual", label = "Casual", model = "2bca866ce8670f3e" },
	},
}
```

## Settings

| In a look | Type | What it does |
|---|---|---|
| `id` | string | A name of your own, different from the others of the list |
| `label` | string | What players read |
| `model` | string | The 64-bit hash of a person in the game, in hex |
| `made` | boolean | `true`: a person made to measure by [`xel_character`](../../addons/xel_character.md). Hidden from players whose client can't make one |

Without `xel_character`, take the two looks `face` out of the lists.

More hashes are in the platform's `resources/peds/peds.txt`.

The first look of each list without `made` is the one [`/char new`](../commands.md#char) gives. Taking a look out of the list
doesn't change the characters who have it. A character's look can't be changed later, and there are no clothes
to choose: see [limits](../../limits.md).
