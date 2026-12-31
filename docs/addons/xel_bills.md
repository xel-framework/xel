# xel_bills

Bills between people: a mechanic, a doctor or a car dealer writes one, the customer pays now or later, and the money goes
to the company.

A car dealer selling a vehicle uses the dealership's own bill instead: see
[`xel_shops`](xel_shops.md#sales-by-a-car-dealer).

1. On duty and next to the customer, `/bill` opens a form: who, how much, what for.
2. The customer sees it at once and pays, keeps it for later, or refuses. No answer within a minute is a no.
3. A bill kept for later stays in `/bills` until it is paid or cancelled, also through restarts.

In the [job menu](../xel_core/jobmenu.md) (F6), every job of `Config.jobs` has **Give a bill**: the same form, for the
nearest person, without the "who". Not the police by default (`menu = false`): they have **Fine** there, and `/bill` still
works for them.

A fine that is paid on the spot is still [`/fine`](xel_jobs.md#fine). A bill by the police is for someone who has to pay and
can't, or won't, right now: they can't refuse it.

## Commands

### /bill

```text
/bill
```

Opens the form. The people within `reach` are in its list.

**Who may:** jobs in `Config.jobs`, on duty, from their `grade`

### /bills

```text
/bills
```

Your unpaid bills, to pay in cash or by bank, from anywhere. Those who wrote bills see the unpaid ones there too, and can
cancel them. The boss sees and cancels those of the whole company.

**Who may:** everyone

## The app in the game's phone

With `phoneApp = true`, as it comes, the game's own phone has one more app (with [`xel_phone`](xel_phone.md), for whoever carries a phone), **Bills**:

- at the top, what they have to pay in all, and how many bills
- **My bills**: each unpaid one. Choose it to see who wrote it and what for, then pay in cash or by bank
- for those who wrote bills, what is owed to them at the top of that list: choose one to cancel it. The boss has the whole
  company's
- **Write a bill**, for a job of `Config.jobs` on duty: the same form as `/bill`

The same rules apply as for `/bill` and `/bills`, which still work.

It isn't a page of ours but one of the phone's own screens with other words in it, so it uses the platform's `phone.app_add`.
Where a game's phone can't be changed, nothing shows. The tile comes the next time the phone is opened. Its icon is
`phone_icon.luau`, a PNG as text: put your own there.

A server with `empty_world = true` keeps the game's phone away from players. Let it out in server.toml:

```toml
[empty_world_parts]
block_phone = false     # the game's own phone (arrow up)
```

## Configuration

`resources/xel_bills/config.luau`. After a change: `restart xel_bills`.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `locale` | string | `"en"` | `"en"`, `"fr"`, or one you add to `Config.text` |
| `reach` | number | `4` | Metres between the two people |
| `min` | number | `1` | The smallest bill |
| `length` | number | `40` | Characters of what it is for |
| `accounts` | list | `{ "cash", "bank" }` | What a bill can be paid from |
| `shareAccount` | string | `"bank"` | Where the writer's share goes |
| `wait` | number | `60` | Seconds someone has to answer |
| `pause` | number | `15` | Seconds between two bills by the same person |
| `refusedPause` | number | `300` | Seconds before the same person can bill someone who said no |
| `open` | number | `3` | Unpaid bills one person can have from one company |
| `written` | number | `20` | Unpaid bills one person can have written |
| `keepDays` | number | `60` | An unpaid bill is forgotten after that many days, at a start of the resource. `0`: never |
| `phoneApp` | boolean | `true` | An app in the game's phone |
| `Config.jobs` | table | ambulance, mechanic, taxi, cardealer, police | Who writes bills (below) |
| `Config.text` | table | | Every text players read, by language |

### Config.jobs

```lua
Config.jobs.mechanic = { max = 10000, share = 20 }
```

| In a job | What it does |
|---|---|
| `max` | The largest bill |
| `grade` | The lowest grade that may write one. `0` if you leave it out |
| `share` | Percent of it for who wrote it, the rest stays with the company. `0` if you leave it out |
| `refuse` | `false`: nobody can refuse it. It counts before they see it, so leaving the server doesn't help |
| `menu` | `false`: no **Give a bill** in that job's [job menu](../xel_core/jobmenu.md); `/bill` still works. `false` for the police by default |

The name is the job's in [`config/jobs.luau`](../xel_core/configuration/jobs.md), and the job needs `society = true`.

## Good to know

- Nobody is made to pay: an unpaid bill is a debt and nothing more. What follows is up to your players.
- The share is paid when the bill is, also to someone who is away by then.
- Someone who has left the company can't see or cancel its bills any more. Its boss can.
- If the server is killed while someone pays, the bill shows "Being paid" after the start, until the journal of the core
  has been looked at: some 15 seconds. Nobody pays twice.
- A paid or cancelled bill is deleted. The payment is in the transactions of the person and of the company, with the bill's
  number. A cancelled one is a line in the console.

## For scripts

The bills are in the resource's own database and have no functions for other scripts. To ask for money on the spot, use
[`player:confirm`](../xel_core/interface.md#confirm) and
[`XEL.society.deposit`](../xel_core/server/functions.md#societydeposit).
