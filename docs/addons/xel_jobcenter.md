# xel_jobcenter

Where people look for work: they take a public job, or apply to a company that someone runs.

## Places

| Type | What players do there |
|---|---|
| `jobcenter` | Take a public job, apply to a company, or leave their job |

```text
/place add jobcenter main Job center
```

## Public jobs and companies

- A **public job** is taken at once, at its lowest grade. It has a company account, which its work fills, and no boss.
- A **company** is a job with a boss. One applies with a few words, and the boss answers from a menu.

**A public job can become someone's.** Give a person its highest grade, as staff: `/setjob 12 fisher 1`. From then on one applies,
those who worked there stay, and the money the job has made until then is the company's. When the boss leaves, it is public again.

A job that isn't public and has no boss is shown, and can't be joined: the staff chooses its first boss.

## For who looks for work

Press `E` at the job center and choose a job: what it is, what it pays, and the one thing to do about it. An application can be
taken back. Who is accepted is told, also when they come back later, and starts at the job center.

**Leave my job** is in the same menu.

## For the boss

### /applications

```text
/applications
```

Reads the applications, hires or refuses. Also: says whether the company hires, and what people read about it. The same menu is at
the job center.

**Who may:** the boss of a company

Someone hired this way has the lowest grade. Grades, dismissals and the account are in [`/company`](xel_society.md).

## What fills a company's account

| Job | What |
|---|---|
| `fisher` | 10 % on top of what its people get at the fish market ([`xel_fishing`](xel_fishing.md)) |
| `courier` | 10 % on top of each parcel ([`xel_delivery`](xel_delivery.md)) |
| `taxi` | Its part of each ride ([`xel_taxi`](xel_taxi.md)) |
| `mechanic` | Its part of each repair ([`xel_repair`](xel_repair.md)) |
| Any with bills | What customers pay ([`xel_bills`](xel_bills.md)) |

Anyone can fish or deliver without the job. With it the company gets its part. These two have no duty to go on
([`duty = false`](../xel_core/configuration/jobs.md)): what they catch or deliver pays, and the paycheck is small.

## Configuration

`resources/xel_jobcenter/config.luau`. After a change: `restart xel_jobcenter`.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `locale` | string | `nil` | `nil`: the language of `xel_core`. Or one of `Config.text` |
| `jobless` | table | `unemployed`, 0 | What someone who resigns becomes |
| `reach` | number | `4` | Metres: someone who walks further away is done |
| `pause` | number | `300` | Seconds between two jobs taken here by the same character. Resigning is free |
| `command` | string | `"applications"` | Opens them for a boss from anywhere. `nil`: only at the job center |
| `length` | number | `300` | Characters in an application, or in what a company says of itself |
| `applications` | number | `3` | Companies one person can wait for at once |
| `perCompany` | number | `30` | Applications one company can have at once |
| `days` | number | `14` | Days before an application, or an offer nobody took, is forgotten |
| `Config.jobs` | list | seven | The jobs shown, in order (below) |
| `Config.text` | table | | Every text players read, by language |

### Config.jobs

```lua
Config.jobs = {
	{ name = "fisher", open = true, about = { en = "Catch fish and sell them at the market" } },
}
```

| Setting | Type | What it does |
|---|---|---|
| `name` | string | A job of [`jobs.luau`](../xel_core/configuration/jobs.md) |
| `open` | boolean | `true`: public, as long as nobody is its boss |
| `grade` | number | The grade one starts at. `0` unless given, never one with `isBoss` |
| `about` | string or table | What people read under it, or one text by language. The boss can write their own |

## Limits

- Applications and what companies say of themselves are in this resource's `store.json`, not in the database.
- There is no price for a company: the staff gives it. Its account is not emptied then. Do it first if you don't want the new
  boss to have what is in it.
