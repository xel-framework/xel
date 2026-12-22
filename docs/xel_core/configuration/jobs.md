# Jobs

The file `resources/xel_core/config/jobs.luau`. `Config.jobs` is the list of jobs, by name. A script can add
one with [`XEL.registerJob`](../server/functions.md#registerjob), in the same shape.

```lua
Config.jobs.fisher = {
	label = "Fisher",
	society = true,
	grades = {
		{ name = "deckhand", label = "Deckhand", salary = 250 },
		{ name = "captain", label = "Captain", salary = 500, isBoss = true },
	},
}
```

Put lines like these at the end of the file, or write the same thing inside the list.

The name (`fisher`) is what commands and scripts use: letters, digits, `-` and `_`. Don't change it once
people have the job.

## Settings

| In a job | Type | What it does |
|---|---|---|
| `label` | string | What players read |
| `type` | string | `"law"`: the police commands of [`xel_jobs`](../../addons/xel_jobs.md). `"medical"`: the ambulance ones. Two police forces can both have `"law"`. Any other text is for your own scripts |
| `society` | boolean | `true`: the job has a company account |
| `defaultDuty` | boolean | `true`: on duty as soon as they get the job |
| `duty` | boolean | `false`: the job has no duty. Its people are always on duty, salary and work included; [`/place`](../places.md#the-menu) doesn't ask for a duty point for it, and `/duty` says it has none. For work where going on duty makes no sense |
| `offDutyPay` | boolean | `true`: paid off duty too |
| `grades` | list | The grades, lowest first. They count from 0: the first line is grade 0 |

| In a grade | Type | What it does |
|---|---|---|
| `name` | string | For scripts |
| `label` | string | What players read |
| `salary` | number | Paid every [`paycheck.minutes`](main.md#paycheck) |
| `isBoss` | boolean | `true`: opens the company menu of [`xel_society`](../../addons/xel_society.md) |

## The default jobs

| Job | Type | Grades, from 0, with their salary |
|---|---|---|
| `unemployed` | | Unemployed 50 |
| `police` | `law` | Cadet 400, Officer 550, Sergeant 700, Lieutenant 850, Chief 1,100 (boss) |
| `ambulance` | `medical` | Trainee 400, Paramedic 600, Doctor 850, Head doctor 1,100 (boss) |
| `mechanic` | `mechanic` | Apprentice 300, Mechanic 500, Garage owner 750 (boss) |
| `taxi` | | Driver 350, Owner 600 (boss) |
| `fisher` | | Deckhand 50, Owner 500 (boss). No duty: always at work |
| `courier` | | Courier 50, Owner 500 (boss). No duty: always at work |
| `cardealer` | | Salesperson 350, Owner 650 (boss) |

The work is in the addons: [`xel_jobs`](../../addons/xel_jobs.md) for the police and the ambulance,
[`xel_repair`](../../addons/xel_repair.md), [`xel_taxi`](../../addons/xel_taxi.md), [`xel_fishing`](../../addons/xel_fishing.md) and
[`xel_delivery`](../../addons/xel_delivery.md). `cardealer` receives a part of each vehicle sale, and [sells vehicles](../../addons/xel_shops.md#sales-by-a-car-dealer) at the dealership. Players take a public job or apply at the
[job center](../../addons/xel_jobcenter.md).

## Removing a job

The starting job ([`start.job`](main.md#start)) must stay in the file. People whose job you take out play with the
starting job. Theirs is remembered: put the job back and they have it again.
