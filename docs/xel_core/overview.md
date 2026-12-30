# xel_core

The framework itself. Every other resource of XEL, and every script you add, works through it.

## What it looks after

| | |
|---|---|
| People | Choosing, making and deleting characters. Where they stood, what they had, when they come back |
| Money | Cash, bank and dirty money, shared accounts of companies, salaries. Each movement is written down |
| Jobs, gangs, staff groups | With their grades, and what staff may do |
| [Inventory](inventory.md) | Pockets with slots and weight, stashes, giving, weapons as items |
| [Vehicles](vehicles.md) | Who owns what, plates, where it is, the impound |
| [Places](places.md) | Points on the map where a key does something |
| [Zones](zones.md) | Areas staff draw by walking, and scripts told who goes in and out |
| Body | Hunger, thirst, going down, the hospital |
| [Speedometer](speedometer.md) | What players see in a vehicle |
| [Interface](interface.md) | Everything players see, and menus for scripts |
| [Database](database.md) | Saving, so that nothing is lost or doubled even if the server is killed |

## How a script talks to it

A script never touches the core's files. It carries a copy of the SDK, `xel.luau`, which gives it the global
`XEL`:

```lua
XEL.registerUsableItem("orange", function(player)
	player:notify("Sweet.")
end)
```

- [Server functions](server/functions.md), the [player object](server/player.md) and
  [server events](server/events.md)
- [Client functions](client/functions.md) and [client events](client/events.md)
- [Shared functions](shared/functions.md) and [shared data](shared/data.md)
- [Reasons](reasons.md): why a call was refused

## Changing it

Change the files in `config/` and `locales/`, not those in `server/`, `client/` and `ui/`: an update would put
them back, or leave you behind. If something can't be done from a script, open an issue: that is a gap in the
SDK.

## Starting order

There is none to look after. The other resources may start before or after the core, and the core may be
restarted while they run: they find each other again.
