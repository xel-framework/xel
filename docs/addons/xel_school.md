# xel_school

A driving school. A player passes the theory test once, then a driving test for each licence: car, motorbike, truck.

- The theory test, on a tablet: 10 questions at random, 8 right answers needed, 30 seconds for each. Escape gives it up, and it has to be paid again. At the end it shows what to look
  at again. A game without the page gets the questions as menus.
- A question of your own goes in `questions.luau`, with one of the signs of `ui/pictures.js` as its `picture`.
- The driving test: a vehicle of the school, check points to follow, a speed limit. Driving too fast or a knock is a fault.
  Three faults, 15 seconds out of the vehicle or 10 minutes and it is over.
- A check point counts for who drove there: the server measures the way.
- A failed test ends at once: the driver is put out of the vehicle, and it goes. They start again from the desk, a few
  minutes later (`test.pause`), and pay again: each test is paid.

Where the vehicle goes and how fast is what the server sees. Only knocks are told by the driver's game.

Needs platform build 193 or later for knocks and for the marks of the way.

## Opening a school

With a staff member standing at each spot:

1. `/place add driving_school school`: the desk.
2. `/place add driving_start start`: where the vehicles wait, facing the way you face. Without one, they come in front of the player.
3. `/place add driving_check check1`, then `/place set <number> step 1`, and so on along the roads. The last part of the way, back to
   the start, is added by itself.

A check point can say more with `/place set`:

| Setting | What it does |
|---|---|
| `step` | Its turn on the way |
| `limit` | The speed limit from here on, in km/h |
| `only` | For one licence: `driver`, `bike` or `truck` |
| `school` | For one school: the name of its place. For servers with several |

## Commands

### /stoptest

```text
/stoptest
```

Stops your own driving test. It counts as a failed one.

**Who may:** everyone

## For scripts

A licence is kept with the character: `player:getMeta("licences").driver`, `.bike` and `.truck` are `true`. Police officers give and
take the same ones with [`/licence`](xel_jobs.md#licence), and the [ID card](xel_id.md) shows them.

## Configuration

`resources/xel_school/config.luau`, and the questions in `questions.luau`. After a change: `restart xel_school`.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `locale` | string | `nil` | `nil`: the language of `xel_core`. Or one of `Config.text` |
| `accounts` | list | `{ "cash", "bank" }` | How one may pay, in the order shown |
| `reach` | number | `12` | Metres from a check point for it to count |
| `theory.price` | number | `100` | What the theory test costs |
| `theory.questions` | number | `10` | How many questions are asked |
| `theory.right` | number | `8` | How many answers must be right |
| `theory.seconds` | number | `30` | For one answer. None is a wrong one |
| `theory.pause` | number | `120` | Seconds before another try |
| `test.faults` | number | `3` | This many and the test is over |
| `test.margin` | number | `8` | Km/h over the limit before it is a fault |
| `test.grace` | number | `3` | Seconds over the limit before it is one |
| `test.again` | number | `8` | Seconds before the same kind of fault counts again |
| `test.dent` | number | `0.02` | How much of the body lost in a second is a knock |
| `test.away` | number | `15` | Seconds out of the vehicle before the test is over |
| `test.minutes` | number | `10` | For the whole way |
| `test.pause` | number | `300` | Seconds before another try |
| `test.leave` | number | `3` | Seconds after a failed test, to read why, before the driver is put out and the vehicle goes |
| `test.out` | number | `10` | Seconds at most to get out: then the vehicle goes all the same |
| `Config.licences` | list | car, motorbike, truck | The licences: `id`, `price`, `limit` (km/h), `model` (the vehicle), `icon` |
