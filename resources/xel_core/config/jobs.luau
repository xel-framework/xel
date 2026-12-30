-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Jobs. Grades start at 0. `isBoss` opens the company menu (xel_society).
-- society: the job has a shared account. offDutyPay: paid off duty too. duty = false: no duty, always at work.
-- Another resource can add one with XEL.registerJob(name, {...}) in the same shape.

Config.jobs = {
	unemployed = {
		label = "Unemployed",
		defaultDuty = true,
		offDutyPay = true,
		grades = { { name = "unemployed", label = "Unemployed", salary = 50 } },
	},
	police = {
		label = "Police",
		type = "law",
		society = true,
		grades = {
			{ name = "cadet", label = "Cadet", salary = 400 },
			{ name = "officer", label = "Officer", salary = 550 },
			{ name = "sergeant", label = "Sergeant", salary = 700 },
			{ name = "lieutenant", label = "Lieutenant", salary = 850 },
			{ name = "chief", label = "Chief", salary = 1100, isBoss = true },
		},
	},
	ambulance = {
		label = "Ambulance",
		type = "medical",
		society = true,
		grades = {
			{ name = "trainee", label = "Trainee", salary = 400 },
			{ name = "paramedic", label = "Paramedic", salary = 600 },
			{ name = "doctor", label = "Doctor", salary = 850 },
			{ name = "chief", label = "Head doctor", salary = 1100, isBoss = true },
		},
	},
	mechanic = {
		label = "Mechanic",
		type = "mechanic",
		society = true,
		grades = {
			{ name = "apprentice", label = "Apprentice", salary = 300 },
			{ name = "mechanic", label = "Mechanic", salary = 500 },
			{ name = "owner", label = "Garage owner", salary = 750, isBoss = true },
		},
	},
	taxi = {
		label = "Taxi",
		society = true,
		grades = {
			{ name = "driver", label = "Driver", salary = 350 },
			{ name = "owner", label = "Owner", salary = 600, isBoss = true },
		},
	},
	-- Anyone takes these two at the job center (xel_jobcenter). Their work fills the company account,
	-- which waits for an owner. There is no duty to go on: what they catch or deliver pays, and the salary is that of
	-- someone without a job.
	fisher = {
		label = "Fisher",
		duty = false,
		society = true,
		grades = {
			{ name = "deckhand", label = "Deckhand", salary = 50 },
			{ name = "owner", label = "Owner", salary = 500, isBoss = true },
		},
	},
	courier = {
		label = "Courier",
		duty = false,
		society = true,
		grades = {
			{ name = "courier", label = "Courier", salary = 50 },
			{ name = "owner", label = "Owner", salary = 500, isBoss = true },
		},
	},
	cardealer = {
		label = "Car dealer",
		society = true,
		grades = {
			{ name = "seller", label = "Salesperson", salary = 350 },
			{ name = "owner", label = "Owner", salary = 650, isBoss = true },
		},
	},
}
