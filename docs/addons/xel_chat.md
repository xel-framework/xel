# xel_chat

The chat, made for roleplay: what people say is heard by those around them, under their character's name. It takes
the place of FasterMP's own `chat`.

Press `T` to speak, `/` for a command, and type: there is nothing to click. Both keys are FasterMP's own, and each player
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

Out of character, to everyone. The staff's group is shown before their name.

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

Who is here, with their numbers. In the server's console, this word is FasterMP's own.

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

## Configuration

`resources/xel_chat/config.luau`. After a change: `restart xel_chat`.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `locale` | string | `nil` | `nil`: the language of `xel_core`. Or one of `Config.text` |
| `plain` | string | `"near"` | What a line without a command is: `"near"`, speech to those around, or `"ooc"`, to everyone |
| `range` | number | `20` | Metres speech, `/me` and `/do` carry |
| `length` | number | `200` | Characters in one line |
| `pause` | number | `0.6` | Seconds between two lines of the same player |
| `fadeSeconds` | number | `8` | How long a line stays while the chat is closed |
| `tags` | boolean | `true` | The staff group before the name, out of character only |
| `joinLeave` | boolean | `false` | Says when a character arrives or leaves |
| `log` | boolean | `true` | Writes what is said in the server's console |
| `Config.text` | table | | Every text players read, by language |

Its colours follow the [theme](../xel_core/configuration/main.md#theme) of `xel_core`.

## For scripts

Lines travel as FasterMP's own event, so whatever wrote in its chat writes in this one:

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
| `tag` | `{text = "Admin", color = {r, g, b}}`, before the name |

FiveM scripts that use `chat:addMessage` work too. A command made with
[`registerCommand`](../xel_core/server/functions.md#registercommand) is offered only to those it allows.

## Good to know

- Don't run it beside FasterMP's `chat`: both would open. The [installer](../getting-started/installation.md) switches
  FasterMP's off.
- FasterMP leaves it to the chat to keep players in story mode apart from those in free roam. This one does it as well,
  except for someone in handcuffs, down or in a fight: they stay with the others until it is over.
- FasterMP's chat also has `/zone` and `/tag`, for admins. This one doesn't.
- Where the page can't open (no WebView2, some Linux setups), the chat is drawn as plain text.
