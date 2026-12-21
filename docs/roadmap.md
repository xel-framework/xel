# Roadmap

What is planned, in the order it is expected. Dates are not promised: a version ships when it works in the game.

## 1.1: out

Fixes come as 1.1.x. See the [changelog](https://github.com/xel-framework/xel/blob/dev-server/CHANGELOG.md).

- Drugs grown and cooked as real objects in the world (`xel_grow`), and hold-ups of stores, pawn shops, jewellers and banks (`xel_robbery`).
- Bags with room of their own (`xel_bag`), and the weapon wheel filled from the pockets.
- F5 opens the actions menu for everyone, F6 the job menu.
- Staff `/noclip` back, and a dev mode (`/dev`) for whoever makes the server.
- Scripts reach `xel_core` by FasterMP's direct calls instead of events: the `XEL` object stays the same, and calls
  are many times faster (1000 character reads: about 40 ms instead of several seconds).

## 2.0: exports, without the SDK copy

Today each resource carries a copy of the SDK (`sdk/xel.luau`) to use `XEL`. In 2.0, a resource talks to `xel_core`
through its exports, as on FiveM, and needs no copy:

- `exports.xel_core:addMoney(...)` in a FiveM-style script, `call("xel_core", "addMoney", ...)` in a FasterMP resource:
  money, items, jobs, gangs, metadata, vehicles, notices, usable items, actions and commands, all reached this way.
- The events a resource listens to (a player loaded, money or job changed) become a documented, stable list.
- Menus, forms and waiting stay in a small local kit, since a function can't be passed through a call.
- The 1.x SDK stays as a compatibility layer for scripts written for it, marked as old.

This changes every resource, so it comes as its own major version.
