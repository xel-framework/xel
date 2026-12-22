# xel_chat

The chat, made for roleplay: what people say is heard by those around them, under their character's name. It takes
the place of the platform's own `chat`.

Press `T` to speak, `/` for a command, and type: there is nothing to click. Both keys are the platform's own, and each player
can change them in its settings.

| While typing | |
|---|---|
| `Enter`, `Escape` | Sends, or gives up |
| `Tab` | Completes the command that is lit |
| `Up`, `Down` | In a half-typed command: choose in the list. Else: what you sent before |
| `Left`, `Right`, `Home`, `End`, `Delete` | Move and correct in the line |
| `Ctrl+V` | Pastes. A second press may be needed: the page gets the keyboard at the first one |
| `Page up`, `Page down`, the wheel | Older and newer lines |

People are offered only the commands they may use.

## Commands

### /me

```text
/me <text>
```

What your character does. Heard within `range`.

**Who may:** everyone

**Example:** `/me looks at the sea`

### /do

```text
/do <text>
```

What can be seen or heard around your character.

**Who may:** everyone

**Example:** `/do The door is locked`

### /ooc

```text
/ooc <text>
```

Out of character, to everyone. The staff have their [tag](#tags) before their name.

**Who may:** everyone

**Example:** `/ooc back in five minutes`

### /w

```text
/w <player> <text>
```

To one player, wherever they are.

**Who may:** everyone

**Example:** `/w 12 come over`

### /r

```text
/r <text>
```

Answers the last one who whispered to you.

**Who may:** everyone

**Example:** `/r on my way`

### /players

```text
/players
```

Who is here, with their numbers. In the server's console, this word is the platform's own.

**Who may:** everyone

### /say

```text
/say <text>
```

An announcement in everyone's chat. Also from the server's console, without the slash.

**Who may:** mod, and the console

**Example:** `/say Restart in ten minutes`

### /help

```text
/help [command]
```

The commands you may use, or how to use one.

**Who may:** everyone

**Example:** `/help givecash`

### /clear

```text
/clear
```

Empties your own chat.

**Who may:** everyone

### /tag

```text
/tag
```

Hides your [tag](#tags) in the chat, or shows it again. It stays so for that character, also after a restart.

**Who may:** the staff whose group has a tag

### /twt

```text
/twt <text>
```

A short public post, as on a phone's social app: everyone reads it, wherever they are, as `@Firstname_Lastname` with
the tag **Twt**. Not while down or in handcuffs, once every 15 seconds; with `twt.phone`, only with a phone in the pockets.

**Who may:** everyone

**Example:** `/twt Nice sunset on the beach`

## Tags

The staff have a tag before their name: **Owner**, **Admin**, **Mod**, **Helper**, each in the colour of its group. They show
out of character and in whispers, not in what is said in character, and each one of the staff can hide theirs with
`/tag`. The colours and where they show are settings below; the words are in `Config.text`, `tags`, in English and French.
A tag of another resource, such as a job's, isn't one of these and always shows.

## Spam

Every line a player writes is looked at: speech, `/me`, `/do`, `/ooc`, whispers and `/twt`. The staff, from the group
`spam.staff` up, are never held.

- **Too fast**: never two lines within 2 seconds (`pause`, for everyone, the staff too). More than 6 lines in 20
  seconds, and they can't write for a minute. They are told how long is left.
- **The same line again** as their last one, within 30 seconds, is refused. Capitals don't make it new.
- **A web address** (`http`, `www.`, `discord.gg`) is refused.
- **Shouting**: a line of 10 letters or more, nearly all in capitals, is written in small letters. `OK` or `LSPD` stay.
- **A flood**: a letter or sign more than 5 times in a row is cut to 5: `noooooooooo!!!!!!!` becomes `nooooo!!!!!`. Digits
  stay, so `1000000` is not touched.

Each one can be changed or switched off in [`spam`](#configuration), or all of it with `spam = false`.

## Your screen

Each player chooses in [`/ui`](../xel_core/interface.md), the tab **Chat**: the size of the text (70 to 150 %), the height of the
chat (how many lines show at once), how long a line stays while the chat is closed, and whether they see the staff's tags.
Only their own screen changes, and it is kept for them. The owner chooses which of these players get, with `screen`
below, or none at all.

## Configuration

`resources/xel_chat/config.luau`. After a change: `restart xel_chat`.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `locale` | string | `nil` | `nil`: the language of `xel_core`. Or one of `Config.text` |
| `plain` | string | `"near"` | What a line without a command is: `"near"`, speech to those around, or `"ooc"`, to everyone |
| `range` | number | `20` | Metres speech, `/me` and `/do` carry |
| `length` | number | `200` | Characters in one line |
| `pause` | number | `2` | Seconds between two lines of the same player, the staff too |
| `spam` | table | | Against [spam](#spam). `false`: none of it, only `pause` and `length` |
| `spam.lines` | number | `6` | At most this many lines in `spam.within` seconds... |
| `spam.within` | number | `20` | |
| `spam.mute` | number | `60` | ...or they can't write for this many seconds |
| `spam.again` | number | `30` | The same line as their last one, within this many seconds, is refused. `false`: allowed |
| `spam.caps` | number | `0.7` | A line of 10 letters or more, with more than this share of capitals, is written in small letters. `false`: as typed |
| `spam.flood` | number | `5` | A letter or sign more than this many times in a row is cut. Digits stay. `false`: as typed |
| `spam.links` | boolean | `true` | A line with a web address is refused. `false`: allowed |
| `spam.staff` | string | `"helper"` | From this group of `xel_core/config/permissions.luau` up, never held. `false`: everyone is |
| `fadeSeconds` | number | `8` | How long a line stays while the chat is closed, unless a player chose otherwise in `/ui` |
| `tags` | table | | The colour of the staff's [tag](#tags), by group of `xel_core/config/permissions.luau`; a group left out has none. `false`: no tags. `true`, as before: the group's name in rose, out of character only |
| `tags.owner` | string | `"#e2563f"` | The owner's tag |
| `tags.admin` | string | `"#e2563f"` | An admin's tag |
| `tags.mod` | string | `"#4f8ad0"` | A moderator's tag |
| `tags.helper` | string | `"#5fae4c"` | A helper's tag |
| `tagsIn.ooc` | boolean | `true` | Tags out of character (`/ooc`) |
| `tagsIn.whisper` | boolean | `true` | Tags in whispers |
| `tagsIn.near` | boolean | `false` | Tags in speech, which is in character |
| `tagsIn.me` | boolean | `false` | Tags in `/me` |
| `tagsIn.do` | boolean | `false` | Tags in `/do` |
| `tagCommand` | boolean | `true` | `/tag`, for the staff to hide their own tag. `false`: no `/tag` |
| `screen` | table | | What players may set in `/ui`, tab Chat. `false` for one: not offered, and as the server has it. `screen = false`: no tab at all |
| `screen.size` | boolean | `true` | The size of the text |
| `screen.height` | boolean | `true` | The height of the chat |
| `screen.fade` | boolean | `true` | How long lines stay while it is closed |
| `screen.tags` | boolean | `true` | Whether they see the staff's tags (only with tags) |
| `twt.enabled` | boolean | `true` | [`/twt`](#twt). `false`: no `/twt` |
| `twt.colour` | string | `"#1da1f2"` | The colour of its tag |
| `twt.pause` | number | `15` | Seconds between two posts of the same player |
| `twt.phone` | boolean | `false` | `true`: only who carries a phone (an item whose name begins with `phone`) |
| `joinLeave` | boolean | `false` | Says when a character arrives or leaves |
| `log` | boolean | `true` | Writes what is said in the server's console |
| `Config.text` | table | | Every text players read, by language |

Its colours follow the [theme](../xel_core/configuration/main.md#theme) of `xel_core`.

## For scripts

Lines travel as the platform's own event, so whatever wrote in its chat writes in this one:

```lua
net.emit(player.source, "chat:add", { kind = "system", text = "The shop closes in five minutes." })
```

| Field | |
|---|---|
| `kind` | `near`, `me`, `do`, `say` (out of character), `whisper`, `system`, or `server` (an announcement) |
| `text` | What is said |
| `author` | Who says it |
| `to` | For a whisper you sent: to whom |
| `color` | `{r, g, b}`, for the name, or for the text when there is no name |
| `tag` | `{text = "Admin", color = {r, g, b}, staff = true?}`, before the name. Without `staff`, a player who hides the staff's tags still sees it |

Scripts that use `chat:addMessage` work too. A command made with
[`registerCommand`](../xel_core/server/functions.md#registercommand) is offered only to those it allows.

## Good to know

- Don't run it beside the platform's `chat`: both would open. The [installer](../getting-started/installation.md) switches
  the platform's off.
- The platform leaves it to the chat to keep players in story mode apart from those in free roam. This one does it as well,
  except for someone in handcuffs, down or in a fight: they stay with the others until it is over.
- The platform's chat also has `/zone`, for admins. This one doesn't. Its `/tag` changes a tag's words and colour; here they
  are settings, and `/tag` hides or shows it.
- Where the page can't open (no WebView2, some Linux setups), the chat is drawn as plain text.
