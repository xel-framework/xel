# xel_ads

Small ads in everyone's chat, for a price, and a line of their own for companies.

## Commands

### /ad

```text
/ad <text>
```

Puts an ad in everyone's chat, with your character's name and your player number, so that people can write to you with
[`/w`](xel_chat.md#w). It costs $50, from the bank, or in cash if the bank is empty.

**Who may:** everyone who is up and has their hands free

**Example:** `/ad Red bicycle for sale`

### /advert

```text
/advert <text>
```

The same in the name of your company, in its colour. The company pays, not you.

**Who may:** those on duty in a job of `companies`, from the grade it gives

**Example:** `/advert Repairs all day, at the east workshop`

### /ads

```text
/ads
```

The last ads, newest first. Choose one to see how to reach who wrote it, if they are here. You can take your own down there.

**Who may:** everyone. Taking down someone else's: mod

## Configuration

`resources/xel_ads/config.luau`. After a change: `restart xel_ads`. The list is empty then.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `locale` | string | `nil` | `nil`: the language of `xel_core`. Or one of `Config.text` |
| `price` | number | `50` | What an ad of a player costs. `0`: free |
| `accounts` | list | `{ "bank", "cash" }` | Where it is taken, tried in this order |
| `length` | number | `150` | Characters in an ad |
| `gap` | number | `20` | Seconds between two ads, whoever they are from |
| `most` | number | `3` | Ads of one person, all their characters together, or of one company, in `minutes` |
| `minutes` | number | `60` | The time `most` is about |
| `keep` | number | `20` | How many `/ads` shows, 60 at most |
| `color` | list | `{ 214, 158, 46 }` | Behind the word "Ad": red, green and blue, from 0 to 255 |
| `companies` | table | Five jobs | Who may speak for their company (below) |
| `onDuty` | boolean | `true` | `/advert` only on duty |
| `group` | string | `"mod"` | The lowest [staff group](../xel_core/configuration/groups.md) that may take any ad down. `nil`: only those with the permission |
| `permission` | string | `"command.ads.remove"` | What a group needs for it, whatever its place |
| `log` | boolean | `true` | Writes each ad in the server's console |
| `Config.text` | table | | Every text players read, by language |

### companies

By the name of the job, as in [`config/jobs.luau`](../xel_core/configuration/jobs.md):

```lua
Config.companies.bakery = { grade = 1, price = 10, color = { 230, 180, 120 } }
```

| | |
|---|---|
| `grade` | The lowest grade that may, from 0 |
| `price` | What the company's account pays each time. `0`: free |
| `color` | The colour of its name in the chat |

With the default setup, mechanics, taxis and car dealers pay $20, and the police and the ambulance nothing.

## Good to know

- An ad always starts with the word "Ad" and the name of who it is from, so it can't pass for a line of the staff or of the
  server. Square brackets become round ones, and invisible letters, line breaks and piled-up accents are taken out.
- XEL has no phone, so people are reached by their player number. It changes each time they join: `/ads` shows the one they
  have now.
- Taking an ad down removes it from the list. Those who have read it in their chat still see it there. It isn't paid back.
- The limits hold for the person, not the character, and leaving doesn't lift them. A restart of `xel_ads` does.
