# xel_phone

A number to give to others, contacts, messages, calls, photos and a network of the players' own, kept on the server; and more
apps in the game's own phone, for whoever carries one, next to those of [`xel_banking`](xel_banking.md) and [`xel_bills`](xel_bills.md).

## What a player has

| | Belongs to | Without a SIM card | Without a phone |
|---|---|---|---|
| Number, contacts, blocked numbers, messages, calls | The SIM card | Nothing works, all of it is kept | Nothing works, messages go on arriving |
| Photos, notices, wallpaper | The character | They work | Kept |
| Account on the network, posts | The character: a new card changes nothing | They work, unless `Config.social.needSim` | Kept |

- **No phone on them, no phone in the hand**: the key does nothing until the server has said that they carry one, and says **You have no phone on you**. Dropped, given,
  stolen, thrown away or left in a trunk while it is out, it leaves the hand at once, and the server refuses all that a phone asks for. To have it put away the script takes one point of
  health and gives it back: nothing else makes the game do it. A restart of `xel_phone` changes nothing to all this. `Config.needItem = false` gives everybody the game's phone, as before.
- **The phone** is an item: `phone`, `phone_classic`, `phone_blue`, `phone_slim`, `phone_edge` or `phone_pro`. Each has its look in the
  hand, a shape and [a colour](#the-colour-of-a-phone), always the same. With several, using one in the inventory makes it the one that comes out.
- **The SIM card** is the item `simcard`. The number is written on the card: given, dropped, stolen or lost, the number goes with it, and
  so do the contacts and messages. Everyone gets one card, once, as soon as they carry a phone. Shops sell more, each with a new number. With
  several, using one makes it theirs for now. A number is never given twice.
- **Giving a number**: **Give my number**, in the list of what one can do with a player. The other says yes or no.
- **Messages** to someone away, or whose phone is off, wait on the number. Someone who is blocked isn't told.
- **There is no limit on people**: contacts, conversations, blocked numbers, and how many new people one writes to. A taxi or a shop hears
  from hundreds of strangers and loses none, and nothing anybody does pushes out what somebody else keeps. What goes, goes by its age
  (`keepDays`), or because it is beyond the last 200 messages of its own conversation (`history`).
- **Calls** go by voice, on a channel of the platform's `voice` resource, one for each call. They hold their usual key to talk. A call ends when one
  of them hangs up, goes down, is handcuffed, leaves, turns the phone off, or loses the phone or the card.
- **In the bag they carry**, a phone and a SIM card work as in the pockets: with full pockets, what one buys goes there. Those in the pockets
  come first. To choose another with several, it has to be in the pockets, as anything one uses.
- Down or in handcuffs, nobody uses a phone.
- **A lost card is replaced in a shop**, with the same number: see [Lines](#lines). Dropped and left, thrown away, stolen, or lost in the hospital
  with [`death.loseItems`](../xel_core/configuration/main.md), it is the same. The first card isn't given twice.

In the game's phone, on its own screens:

- **Messages** has every conversation with its last line, by the contact's name, and a red dot on what wasn't read. Choosing one opens it, with
  the bubbles and photos of both and one thing to choose, the bar **Write a message**: Enter or a click opens it, Enter sends, and it is ready for the next message. It lets go of the
  keyboard with Escape, with Backspace when nothing is in it, or by itself 10 seconds after the last message. A message that comes in shows at once, without a line on the
  screen for the conversation one is reading.
- **The phone's key for more**, R or X on a controller, has the rest. In a conversation it takes **a photo to send**: left and right for the others, Enter sends, going back
  leaves it. In the list it opens the page of whoever the finger is on: call, send a photo, change the name, block, and **Delete the conversation**. The same key closes that page. A small line
  says so in both.
- **New message** asks for a part of a contact's name, or a number; when it can be
  several people, they are shown, to choose. **Contacts** above the conversations is the same list as in the app: there, choosing somebody opens the
  conversation with them.
- **Contacts** is an app of its own: **New contact** at the top (the name, then the number: one that is refused stays there to be put right), a search,
  **Recent calls** with how many were missed, the player's own number, which can be given to somebody close by, **Blocked numbers**, and everybody by the alphabet.
- **A contact's page**: their photo or the first letter of their name, the name and the number; then **Call**, **Message**, **Send a photo**, **Change the name**, **Change the
  number**, **Block**, **Delete the conversation** when there is one, and **Delete the contact**. Both ask first, on a page of their own: once more, or **No, keep it**. A name or a number is written in the page itself. A number that isn't saved
  has the same page, with **Save the number**.
- **Recent calls** has each number once a page, with its last call. A missed one from a stranger is saved from there.
- **A search never ends on an empty page.** A whole number that isn't a contact can be written to, called or saved at once. For a name
  nobody has in the contacts, it says so, and to ask for the number or have it given from close by. **Whether somebody has a number is never told**: one
  nobody was given is found, written to and rung like any other, and can't be reached. Else trying them all would tell who has a phone.
- **Long lists** come 22 at a time: **More** at the end goes on, **Before** at the top goes back. **Find someone** takes a part of a name, accents or
  not, or of a number, and shows the contacts and conversations that have it.
- **A call has a page of its own**: who it is, how it stands (it rings, it comes in, how long it has lasted, why it ended), and **Answer** and **Refuse**, or
  **Hang up**. Calling opens it. For whoever is called the phone rings, and a line on the screen says who it is: the first press of the phone's key takes it
  out, with the call on the card of the home screen; the second opens that page, with the finger on who calls. Choosing them answers. Going back leaves the page and
  not the call: a row leads back to it from the list and from a contact's page. In a conversation, which a script can't leave for the player, a line says
  that the call is one step back. Whoever calls hears a tone until there is an answer.
  XEL's own page plays both sounds, with nothing on the screen: players are asked nothing as they join.
- **Enter chooses and Backspace goes back** in the lists, a contact's page and that of a call, as the arrows, the mouse and a controller do. See [The keys](#the-keys) for the rest of
  the phone.
- **Notices** are on the card at the top of the home screen, the newest first. Its button opens the list; choosing one opens it, and **Clear all**
  is the last row. It shows 11: when there are more, that row says how many, clears those shown alone, and the next ones come. With none,
  there is no card.
- **The network** is the phone's feed. Its first entry, **New post**, opens on the page to write one; a photo taken in the last five minutes goes
  with it. **Write / comments** opens the others: what was said, under the place to **Write a comment**. A like is counted at once, but the number on the screen follows only when the post has
  left the screen and come back. The first time, the player picks their name on the network.
- **Photos**: with the camera open, its shutter (the left mouse button, or the right trigger) or **Keep a photo** (Enter, or A) puts one in the
  player's own gallery. There, a photo is posted from **My photos**, or deleted from **Delete a photo**. The phone shows the last 19. With
  none, **No photos yet** stands under a picture of a camera.
  The shutter also saves the game's own photo on the player's computer, as it does without the framework (32 at most).
- **The wallpaper** chosen in the phone's settings stays with the character.

**Writing** is the same everywhere: the button, the row or the comment one chooses becomes the field. The words show in it as they are typed, with a
cursor, and the end of a long text stays in sight. The page says who or what it is for, and the keys: Enter sends and Escape gives up, or A and B
with a controller (the words themselves are typed on the keyboard). The rest of the page steps aside until then, the character doesn't move, and the phone doesn't go back. A
message, a post or a comment given up, or refused by the server, is still there the next time, as **Not sent**, until the player leaves. Only the words for a photo of the
gallery show beside the phone, in the button that posts it: the game's photo viewer has no place for them.

The phone shows up to 40 bubbles of a conversation: the last ones. The game has no call screen a script can open, and its own contacts
stop the game: that is why the pages of a call and of a contact are made of the rows of its lists. The phone in the hand has the shape and colour of the item, in their game and on them in everyone else's.

## The keys

The phone is the game's own, and what gives it a keyboard decides which keys it hears. The space bar chooses and Ctrl goes back where a launcher
maps them so, and the game shows those two beside the phone. A script can read Enter and Backspace, but can't press the game's buttons:

| | Enter, Backspace |
|---|---|
| Lists of Messages and Contacts, a contact's page, a call | They work with any mapping |
| Writing | Enter sends, Backspace erases, and gives up when nothing is left; Escape gives up |
| R in Messages | A photo to send, or the page of whoever the finger is on, with any mapping |
| Escape, anywhere else in the phone | Puts it away, and the game's pause menu stays closed. On any mapping: the game puts it away at the least wound, so one point of health is taken and given back within half a second |
| The home screen, opening an app or a conversation, leaving them | Only if the player's own key file gives them to the phone |

Where that file has a section for the keys on foot, these two lines are enough, and the game then shows Enter and Backspace beside the phone. They do
nothing without it:

```ini
Enter = GAME_MENU_ACCEPT
Backspace = GAME_MENU_CANCEL
```

## Lines

A number is a **line**, and a line has a **holder**: the character the number was first given to, kept in the database. Carrying a card and
holding its line are two things:

| | Whoever carries the card | The holder of the line |
|---|---|---|
| Reads the messages, contacts and calls | Yes | Only with the card |
| Writes, calls, answers, adds, changes, deletes, blocks | No | Only with the card |
| Has a lost card replaced | No | Yes |
| Hands the line over | No | Yes |

**My phone lines**, in the general and electronics shops, lists the lines in one's name. Choose one, then:

- **New card**: the same number, contacts, messages and calls, for `Config.sim.replace.price`. The old card is blocked for good, wherever it is: it
  loses its number, is called **Blocked SIM card**, and whoever has it is told as soon as they carry it. Nobody pays while the working
  card is in their pockets or in the bag they carry. A payment that is refused changes nothing, and without room for the card nobody pays.
- **Hand the line over** to someone here: both say yes, and one of them has the card. The line is then in the other's name, and the card
  goes to them. There is no way back but them handing it over again. Who said no isn't asked again for a minute.

A card given by hand, dropped or stolen changes no name. Whoever has it **only reads** what is on it, until the holder has it replaced: the server
refuses everything else. The phone shows none of those buttons but **Read only** in their place, which says why. Nothing is marked as read for the holder. A call to that number
doesn't ring there: the caller hears that nobody can be reached, and the holder has a missed call. Photos, notices and the network
belong to the character, so they work with anybody's card. With several cards, one's own is used first. Handed over at the
counter, the line is the new holder's, with all that is on it.

Each card has an id of its own, and the database keeps the only one that works for a number. So two cards never have the same number, even if
the server stops in the middle of a purchase: before the payment the old one works, after it the new one does. A card from before lines had a
holder belongs to the first character seen with it.

A shop offers this with a line `{ service = "xel_phone" }` in its [`Config.stock`](xel_shops.md#configstock).

## Taking a phone or a SIM card

**Take their phone or SIM card**, in the list of what one can do with a player, works on someone with their hands up, tied up, cuffed or down,
within 1.8 m, both on foot. It lasts 3 seconds and stops when they get away or are free again. Then the thief chooses one phone or one card, of the pockets or of
the bag they carry; nothing else is shown. It goes to the thief's pockets, else to their bag; without room there it stays where it was. After that, 15 seconds before the next try. These are the rules of [`xel_bag`](xel_bag.md), without pulling from
behind. `Config.theft.enabled = false` takes it all away. The search by the police isn't changed by it.

## The colour of a phone

A model of the game is only the shape of a phone. Its colour is a **tint**, a whole number from 0 to 23. Each look of `Config.looks` has both, and
an item can carry a tint of its own, which stays with it when it is given, dropped or after a restart:

```lua
XEL.registerCommand("blackphone", { playersOnly = true }, function(ctx)
	ctx.player:addItem("phone_blue", 1, { tint = 6, label = "Large Phone, black" })
end)
```

A tint that isn't a whole number from 0 to 23 is ignored: the look's own is used. Without `label` the item keeps its usual name.

The large phone (`phone_blue`) has its colour all over; the other four on the back, which is what the others see, and in a thin edge around the
glass. From 5 on the numbers are the same colours on all five phones, darker on the pro one (13 teal, 23 plum):

| Tint | Colour | Tint | Colour | Tint | Colour |
|---|---|---|---|---|---|
| 5 | Black, gold edge | 12 | Bronze | 18 | Yellow |
| 6, 8 | Black | 13 | Turquoise | 19 | Red-orange |
| 7 | Amber | 14 | Royal blue | 20 | Dusty pink |
| 9 | Silver | 15 | Navy | 21 | Lilac |
| 10 | White | 16 | Apple green | 22 | Pale pink |
| 11 | Cream | 17 | Dark green | 23 | Magenta |

From 0 to 4 each has its own:

| Look | 0 | 1 | 2 | 3 | 4 | Without a tint |
|---|---|---|---|---|---|---|
| `large`, `classic` | Blue | Light green | Orange | Pale yellow | Beige | `large` blue, `classic` black |
| `edge` | Black | Royal blue | Green | Silver | Cream | Black |
| `pro` | Blue | Light green | Copper | Olive | Taupe | Silver |
| `slim` | Black | Indigo | Khaki | Pink | Dark grey | Black |

Shops sell the large and the classic phone in twelve colours and the three others in eight: `colours` of a line of
[`Config.stock`](xel_shops.md#configstock). The plain `phone` is the classic one in black, with nothing to choose.

On the ground, a dropped phone lies there in its own colour, the same for everyone, where the platform's `prop.place` takes a `tint`. The
colour of a phone that carries no tint of its own is in `Config.tints` of `xel_ground`: change it there too when you change a look.

## /phonereports

What players reported on the network, the most reported first: remove it, remove it and suspend the account, or leave it. For the group of
`Config.social`, `mod` unless changed, and those above it, and any group with the permission `command.phonereports`.

## /phonerestore

`/phonerestore handle` gives a suspended account back. For the same people.

## Apps of other resources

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

## A notice from your script

```lua
-- who: a player's number, or a citizen ID, even of someone who is away. True, or false and why.
local ok, why = call("xel_phone", "notify", player.source, {
	title = "Garage",
	text = "Your car is ready", -- may be left out
	app = "garage", -- which app it is from: letters and digits
	action = { plate = "ABC 123" }, -- yours, up to 500 characters
})

-- They opened it.
on("xel_phone:action", function(source, app, action)
	if app == "garage" then
		print(source, action.plate)
	end
end)
```

The app `social` is the players' network's own: its notices have a small room apart (`Config.notices.network`), so that likes push out none of yours.

It answers at once, waits for nothing, and the notice is kept until they read it. Reasons: `not_ready`, `offline`, `invalid`,
`empty`, `too_long`.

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

The apps, in `resources/xel_phone/config.luau`; `restart xel_phone` after a change.

| Setting | Default | What it does |
|---|---|---|
| `locale` | `nil` | The language: that of `xel_core` |
| `apps` | the five above | The apps, in this order: `{ resource = "xel_taxi", picture = "taxi" }`. The phone takes 12 in all |
| `network` | `true` | The players' network as an app: the ten last posts, their pictures and comments on the game's own feed, to read, like, comment and post |
| `order` | `{ "messages", "contacts", "photos", "network" }` | Where the added tiles stand on the home screen, after the game's own: `messages`, `contacts`, `photos`, `network`, or the resource of an app. Those left out come next: `apps` in their order, then the tiles of other resources. On a platform that takes no place for a tile, they stand as they arrive |
| `hide` | six stock apps | Stock apps taken off the phone, by id. Its home screen shows 16 tiles: without this, yours don't all fit. An empty list keeps them all |
| `messages` | `true` | The apps Messages and Contacts, calls included, on the phone's own messages screen |
| `sounds.ring` | `0.6` | How loud the phone rings: 0 for not at all, 1 the most. The file is `ui/sounds/ring.ogg` of `xel_core`, made for XEL: put yours in its place |
| `sounds.tone` | `0.25` | The same for the tone while calling someone, `ui/sounds/tone.ogg` of `xel_core` |
| `needItem` | `true` | No phone comes out for whoever carries none. `false`: everybody has the game's phone, with the stock apps and those of `apps`; numbers, messages, photos and the network still ask for the item |
| `demo` | `false` | A feed with made-up posts, to see that screen. Not for players |
| `Config.text` | `en`, `fr` | What players read |

The words of each app are in the configuration of its own resource.

All the rest, in `resources/xel_phone/server_config.luau`, which players' games never get. A rate is `{how many, in how many seconds}` for one
person.

| Setting | What it does |
|---|---|
| `Config.phones` | The items that are a phone, and the look of each. An item can carry its own: `player:addItem("phone", 1, { look = "slim", tint = 6 })` |
| `Config.looks` | The five phones the game has, by name: `{ model = "27ff07a669b198f4", tint = 0 }` |
| `Config.sim` | `item`, `weight`, and `first`: whether everyone gets a card once. `replace`: `enabled`, `price` (50), `accounts`, `reach` in metres from the shop, `rate`. `transfer`: whether a line can be handed over, `transferReach` in metres |
| `Config.theft` | `enabled`, `phones`, `sims`, `reach` (1.8 m), `ms` (3000), `pause` in seconds between two tries (15) |
| `Config.numberFormat` | `"5##-####"`: each `#` is a digit. At least 4 |
| `Config.contacts` | `name` letters (30), `reach` in metres to give a number (4), `pause` in seconds after a no (60) |
| `Config.messages` | `length` (250 letters), `rate` for one character, whoever they write to (10 in 20 s: more than anybody types; what comes in isn't counted), `history` kept in a conversation (200), `keepDays`: how long messages, and the list of calls, are kept (60, 0: for ever), `page` |
| `Config.calls` | `enabled`, `ring` in seconds (25), `rate`, `channel`: the first voice channel used, `how`: `"phone"`, or `"talk"` for a platform that doesn't know that word, where nobody would hear anything otherwise |
| `Config.photos` | `width` in pixels (512, the most the phone shows), `bytes` of one (500,000), `perPlayer` (30, with those a message or a post still shows), `total` in MB for the server (700), `rate` |
| `Config.social` | `enabled`, `needSim`, `length` (300), `comment` (150), `bio`, `name`, `posts` kept for an account (50), `comments` under a post (200), `commentsEach`: of those, by one person who isn't its author (20), `postRate`, `commentRate`, `page`, `reserved` handles, `group` and `permission` of the staff, `hideAfter`: that many reports hide a post until the staff has looked (0: never) |
| `Config.notices` | `max` kept for a person (40), `network`: likes, comments and follows kept beside those (8), `title` and `text` letters, `toast`: the line on the screen |
| `Config.reads` | Questions of one game that have no rate of their own |
| `Config.log` | Posts, comments and reports in the server's console. Private messages never are |
| `Config.serverText` | What players read, `en` and `fr` |

### Room for messages

A message takes about 150 bytes on each side. 1,000 lines with 500 conversations of 10 messages each, 5 million rows, are about 900 MB with the platform's
own database, and 1.3 GB in PostgreSQL. A page of the list is then read in less than a millisecond in both. The platform stops its own database at
1 GB (`file_bytes` in server.toml), photos included: a server that large needs more there, a shorter `keepDays`, or PostgreSQL.

### Room for photos

Photos are in this resource's database: the platform gives scripts no files. One of 480 pixels wide is about 0.4 MB there, so a full gallery of
30 is about 12 MB, and the 700 MB of `total` hold about 1,800 photos. When they are used up, new ones are refused and everything
else goes on. The platform stops a database at 1 GB: for more, raise `file_bytes` in server.toml first, then `total`. Its
daily backups keep seven copies. A photo leaves the database once it is in no gallery, message, contact or post.

A photo has to be a PNG of the size allowed, with nothing else in the file. Who may see one: its owner, and whoever has it in a message or
a contact, or on the network.
