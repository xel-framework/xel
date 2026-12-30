# xel_emotes

Gestures: 1,994 things the people of the game do in the street, for players. Talking with the hands, greeting, dancing,
sitting, lying down, leaning, eating, phoning, working out, playing, working, being drunk, hurt or scared.

They play on the whole body, so walking ends them. [Hands up](#hands-up) is the exception. Everyone around sees them.

**[The list of all of them](xel_emotes-list.md)**, by group, with the command of each.

::: warning They hold still up to build 194
`anim.play` of the platform kept the first frame of a gesture instead of playing it. Until your
players have a later version, a dance is a pose, and a
gesture that begins standing looks like nothing. There is nothing to change here for it.
:::

On a platform build without `anim.playing`, the end of a gesture can't be seen: it is told over at once, so nobody counts as
hands up for [`xel_bag`](xel_bag.md) there, and the stop key stops whatever plays. Nothing raises.

They were read in the game: see [all its animations](https://xel-anims.37-27-148-191.sslip.io/). Some 390 of them were played in the game: they do what they say. If
one does nothing, leave it out with `hidden` and [tell us](https://github.com/xel-framework/xel/issues).

## Commands

### /emotes

```text
/emotes
```

The menu: by group, by words, or among their last ones. It stays open, so that one can try several in a row. A group with
more than 40 gestures opens on its parts: sitting is a chair, a table, a bench, a sofa. A search takes several words, in any
order: `bench phone`.

**Who may:** everyone

### /e

```text
/e [name]
```

Plays one by its name, which the menu shows under each label and the [list](xel_emotes-list.md) gives. `/e stop` ends it. `/e` alone opens the menu.

**Who may:** everyone

**Example:** `/e dance_rock_high`

## Hands up

**G** puts the hands up, and down again (`handsKey`). It is `/e handsup`, and [`xel_bag`](xel_bag.md) sees it.

One **walks with the hands up**, runs and turns, until **G** again or `stopKey`. Getting into a vehicle, being handcuffed or going down
brings them down too. The arms alone hold the gesture where `anim.play` of the platform takes `upper = "arms"`; where it only takes
`true`, the back stays stiff; with build 198 it takes the whole body, and walking ends it.

Other gestures of the arms can be walked with too: put their names in `walking`. What moves the legs, such as a dance or a seat, looks
wrong there.

## Good to know

- Nothing plays in a vehicle, in handcuffs or on the ground.
- Sitting on a chair or a bench, and leaning: stand where the character should be, with the seat or the wall behind. The game
  doesn't look for one.
- What belongs in the hand (a broom, a cigarette) isn't shown.
- Some poses exist for one sex only. Everyone can play them.
- What is done one time, such as a wave or a handshake, ends by itself. The rest goes on until one moves.
- A handshake, a hug or a toast takes two people, each with their half: one does `/e handshake_a`, the other
  `/e handshake_b`, facing each other. Nothing places them or starts both together.
- `chair`, `chair_2`, `chair_3`: the same thing, done another way.

## Settings

`resources/xel_emotes/config.luau`. After a change: `restart xel_emotes`.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `locale` | string | `nil` | `nil`: the language of `xel_core`. Or one of `Config.text` |
| `menuKey` | string | `""` | A key that opens the menu, such as `"f7"` (F5 and F6 are the core's [menus](../xel_core/jobmenu.md)). Empty: only the command |
| `stopKey` | string | `"x"` | Ends the gesture |
| `handsKey` | string | `"g"` | Puts the hands up, and down again. Empty: only `/e handsup`. Without effect when `handsup` is in `hidden` |
| `walking` | list | `{ "handsup" }` | Names of what one can walk with ([Hands up](#hands-up)). `{}`: walking ends every gesture |
| `recent` | number | `6` | How many of their last ones are at the top of the menu. `0`: none |
| `hidden` | list | `{}` | Groups, parts or names left out, such as `{ "hurt", "smoke/smoke", "lie_passedout" }` |
| `Config.text` | table | | Every text players read, by language |

## Changing the list

`resources/xel_emotes/emotes.luau`. A row is a name, a group and its part, the place in the game's library, the words of its label,
`"m"` or `"f"` when the game has it for one sex only, and the seconds it may take when it is done one time:

```lua
Emotes = {
	{ "sit_smoke", "ground/ground", "sit@ground@smoke", "smoke" },
	{ "drink_can", "smoke/drink", "ambient@iteminteraction@drink@can@righthand@{sex}@storyped@high:chug_a", "drink can" },
	{ "my_wave", "talk/happy", "some@dictionary:some_clip", "happy wave", "f", 4 },
}
```

| Place | What it means |
|---|---|
| `sit@ground@smoke` | The pose `ambient@scenarios@sit@ground@smoke@{sex}_a@average@base`, clip `base` |
| `dictionary:clip` | Any other clip. `{sex}` becomes `male` or `female`, `{s}` `m` or `f` |
| `~sit@ground:clip` | `~` is short for `ambient@scenarios@` |

The words are in `EmoteWords`, at the end of the same file, in each language. A group without a part works too.

`node tools/emotes-pick.mjs path/to/animations.txt.gz` adds gestures from such a list by rules, and keeps what is there. It leaves out
walking, fighting, weapons, what happens inside a vehicle or in the water, animals, clips for a part of the body, and
everything sexual.

What people do while eating, drinking or lying on the ground is in the core: see
[gestures](../xel_core/configuration/anims.md).
