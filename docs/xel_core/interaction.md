# Interaction

An action of a job (handcuff, treat, give a bill) is declared once, with `XEL.registerAction`. Two front ends show
it, and both hand the choice back to the same function on the server:

- **Native**: the game's own targeting. The player holds the target key (Left Alt; LB + Y on a controller), looks at
  someone or something, and picks the action in the game's own short list.
- **The button on a player**, native too: the game's own "F  Interact" and [its list](#the-menu-on-a-person).
- **Menus**: the [job menu](jobmenu.md) on F6, and the [actions menu](jobmenu.md#the-actions-menu) on F5 for the
  actions of everyone, done to the nearest player.

Which one players get is `interaction` in [`config/config.luau`](configuration/main.md#interaction).

## The two modes

| `Config.interaction` | What players get |
|---|---|
| `"native"` (default) | On builds of the platform that have it (after build 198): the game's button on players and its targeting on things, and no job or actions menu. On an older build: targeting where it is there (after build 196), and the menus |
| `"menus"` | The job and actions menus, places and commands. Nothing is put on the game's targeting |

Actions with `target = "self"` (taxi calls, a dealer's sale) have nothing to look at: without the menus they are reached by their commands
or their places.

Whether a player's game has targeting is found out in their game, when it starts: nothing to set.

### What each mode shows

| Target | Native (game's targeting) | Job and actions menus |
|---|---|---|
| `"player"` | On every other player: done to the one looked at | Done to the nearest player within `reach`, or with `nearest = false` to whomever `fn` picks |
| `"self"` | Not shown: nothing to look at | A line, done to nobody |
| `"zone"` | On the zone: a sphere | A line while the player stands in the zone, or within `reach` of it |
| `"car"` | On that shared car, or on every car | Not shown |
| `"npc"` | On that person of the server | Not shown |
| `"model"` | On every object of that model, such as cash machines | Not shown |

In both modes an action shows only to those of its jobs, on duty, from its grade (an action with `everyone = true`: to every
character, whatever their job or duty), and only to those who are not down
or in handcuffs.

## The menu on a person

With `Config.interaction = "native"`, a build of the platform after build 198 puts the game's own button on the player in front of you ("F  Interact"). It
opens the game's list:

- what anyone can do to them (`everyone = true`), whatever your job;
- under it, for those on duty whose job has actions on players, one row ("Police actions") that opens the job's own list.
  Back returns to the first one.

A job adds to the list and takes nothing away. What can't be done now is left out: "Handcuff" isn't there on someone in
handcuffs (`when`, below). The menus on F5 and F6 aren't there then, and the game's targeting has things only, no longer players.

**Someone who lies there** already has two prompts of the game on them: hold the button to pick them up, tap it to search
them (a gesture that gives nothing). The first stays the game's. The second says and does what XEL allows:

| What you can do to them | The second prompt |
|---|---|
| Nothing | Not there |
| One thing | Its name; it is done at once |
| Several | "Interact", which opens the list. With nothing for everyone in it, it is your job's list at once |

The second prompt needs a platform with `interaction.body_search`; elsewhere XEL's own button is on them as on anyone.

### Aiming to act

On a platform whose `target.with_aim` takes kinds, the mouse's right button does what the targeting key does while the player's
hands are empty, on the people the server puts in the world (`npc.create`) and that have an action (`target = "npc"`): aim at
one and the list is there; let go and it is gone. Players are not part of it, as they have the button above, and the
passers-by have [the game's own buttons](#the-passers-by). Cars, objects and zones keep the key. With a weapon in hand the button aims, as ever.
[`aimToAct = false`](configuration/main.md#interaction) leaves the key alone.

### The passers-by

Aim at one of the game's own people with empty hands, and the game's own buttons are there: greet or taunt, then calm down or provoke
when they are angry, and give or refuse when they beg. What is given leaves the character's cash, as anything the game spends.

| Aimed at | What shows |
|---|---|
| A passer-by | The game's buttons |
| A player | Nothing more than the button above |
| One of the server's people | XEL's list, if they have an action |
| Anyone, with a weapon in hand, down or in handcuffs | Nothing |

It needs two things, and without either of them nothing shows:

- a platform that says whom the player aims at (`peds.focus`);
- `block_lockon = false` under `[empty_world_parts]` in `server.toml`, then a restart of the server.

Robbing someone at gunpoint and selling a car to a fence stay off: they pay the game's own money.
[`passersBy = false`](configuration/main.md#interaction) leaves all of it out.

The menu needs a build of the platform with the button and the list (after build 198); elsewhere the
targeting keeps the players. Where the platform has a button of its own on players, turn that one off, or there are two.

## What the server checks

The player's game only says which action was picked, and on what. Nothing of it is believed. Before the action's
function runs, the server checks again:

- the character, its job, its grade and that they are on duty, as the job menu does (an action of `everyone`: only that
  there is a character);
- that they are not down or in handcuffs;
- that what was picked is of the action's kind, and:
  - **player**: another player, in the same zone, within `reach` (plus 1 m: positions come a moment late) of where
    the server sees them. A player's number from far away is refused with "Too far away";
  - **car**: the server's last place for a shared car (someone in it, or where it was left), within `reach` plus 4 m;
    for the game's own traffic, only where the game says it is;
  - **npc**: the place the server gives that person;
  - **model**: the model is the action's; the server doesn't know where objects stand, so only the place the player's
    game gives is checked against where the player stands;
  - **zone**: the player stands within the zone's radius plus `reach`;
- at most four picks a second.

Then the function checks the rest, as its command does: items, the state of the one it is done to, and anything else.

## registerAction

```luau
XEL.registerAction(name: string, def: ActionDef, fn: (player, target?) -> ())
```

Declares an action of a job, shown by both front ends.

**Parameters**

- `name`: `string`. Up to 40 letters, digits, `-` or `_`. Yours only: another resource may use the same name.
  Registered again, it replaces the one before
- `def`: `table`. See below
- `fn`: `function`. `fn(player, target)` when the player picks the action. You can wait inside. `target`:
  - `"player"`: that player, still connected;
  - `"self"`: nil;
  - the others: `{kind, car?, npc?, model?, x, y, z}`, with the place the server knows, or for a model the one the
    player's game gave (checked against where the player stands).

| In `def` | Type | Meaning |
|---|---|---|
| `label` | string | The line. Needed. Up to 60 letters |
| `jobs` | table | Job names that have it |
| `types` | table | Job types that have it, as `{"law"}`. `jobs`, `types` or `everyone` is needed |
| `everyone` | boolean | `true`: every character has it, whatever the job, grade or duty, such as taking a bag from someone. Its line is in the [actions menu](jobmenu.md#the-actions-menu) (F5), not the job menu |
| `grade` | number | The lowest grade that sees it. 0 unless given |
| `target` | string | `"player"`, `"npc"`, `"car"`, `"model"`, `"zone"` or `"self"`. `"self"` unless given |
| `reach` | number | Metres, 1 to 15. 3 unless given. The game's targeting goes to 10 at most |
| `nearest` | boolean | With `"player"`: `false` leaves the choice to `fn` in the job menu, which gets no `target` and picks someone itself (the nearest one in handcuffs, say). The game's targeting still gives the one looked at. `true` unless given |
| `when` | string or table | With `"player"`: what they must be for the line to show in the [menu on a person](#the-menu-on-a-person). `"cuffed"` (or tied with a rope), `"free"` (not in handcuffs), `"down"`, `"up"`, `"tied"` (cuffed or down), `"riding"` (in a vehicle), `"afoot"`, `"bag"` (carries a bag), `"carried"` or `"led"` (by the one who asks), `"loose"` (neither), or a list of them that must all be so. Shown always unless given. It only hides the line: `fn` still checks |
| `zone` | table | With `"zone"`: `{x, y, z, radius}`, the radius up to 50 m |
| `model` | string | With `"model"`: the object's model, 1 to 16 hex digits |
| `npc` | number | With `"npc"`: the person's id, from the platform's `npc.create` |
| `car` | number | With `"car"`: a shared car's id. None: every car |
| `description` | string | A line under it, in the job menu |
| `icon` | string | One of the [icons](interface.md#icons), in the job menu. The game's list shows none |
| `order` | number | Smaller first. 100 unless given |

A text may be a function that returns it, called once the server's language is known.

**Example**

```lua
local function hand_ticket(player, target)
	if player.job.name ~= "parking" or not player.job.onDuty or not player:isNear(target, 3) then
		return player:notify("You can't do that now.", "error")
	end
	-- ...
end

XEL.registerAction("ticket", { label = "Parking ticket", jobs = { "parking" }, target = "player", reach = 3 }, hand_ticket)

-- An object: every cash machine, for the police.
XEL.registerAction("atm_check", { label = "Check the machine", types = { "law" }, target = "model", model = "12a9c71ef5a236f6", reach = 2 }, function(player, machine)
	print(player.fullname .. " checks the machine at " .. machine.x .. ", " .. machine.y)
end)
```

[`XEL.registerJobAction`](jobmenu.md#registerjobaction) stays: it is `registerAction` with `target = true` for
`"player"` and nothing for `"self"`.

## removeAction

```luau
XEL.removeAction(name: string)
```

Takes an action of your resource away from both front ends, such as one on a thing that is no longer there. Players'
games are told within a moment.

## Limits

- **The game's targeting has not been tried in the game yet.** It comes with a build of the platform after build 196,
  which isn't out. XEL's side is tested with a stand-in for it and with picks sent as a newer game would send them.
  On build 196 the job menu works as before.
- The game's list shows at most 12 actions on one thing, and no icons.
- Cars, people of the server and objects are reached through the game's targeting only: the job menu has no way to
  choose one yet.
- An action can't yet be hidden by the state of the one looked at (shown only on someone who is down, say). The
  function refuses it on the server.
- A resource's actions stay until it starts again, or until it calls `XEL.removeAction`; picking one of a stopped
  resource does nothing.

## The game's and the platform's own interactions with players

Besides XEL's actions, two prompts of others can show on another player. Neither is XEL's, and on build 196 XEL can't
take either away:

- **The platform's "Interact"** (kiss, hold hands), on a player faced up close on level ground. It is the platform's own,
  in every free roam server, and nothing turns it off for a whole server, on build 196 or on the platform's main branch:
  `interaction.block` leaves the platform's own interaction on people alone by design. Each player can stop others asking
  them (the platform's **Settings > General > Let players ask me for gestures**), and that's all.
- **The game's lock-on interactions** with people (talk, greet, threaten, rob). The platform after build 196 switches their
  controls off on an empty world with the part `block_lockon`, on unless `[empty_world_parts]` says `block_lockon = false`.
  Switch it off only for [the passers-by](#the-passers-by): xel_core then keeps them from players. Build 196 doesn't have it.
