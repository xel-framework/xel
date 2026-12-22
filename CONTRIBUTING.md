# Contributing

Bug reports, fixes, translations and new resources are welcome. A question, or a change to talk over before you start:
ask on [Discord](https://discord.gg/hDVnQeczrK).

## Reporting a bug

Open an issue with: the version of XEL (`xel` in the server's console), the build of the platform, what you did, what
happened, and the lines of the server's console around it. Cut out players' names and keys first.

Something that lets a player get money or items, or act as someone else, doesn't go in an issue: see
[SECURITY.md](SECURITY.md).

Reports from the real game are worth a lot: XEL was written with scripted players.

## Changing something

1. Read [how the core is built](docs/dev/architecture.md).
2. Open the pull request against `dev-server`: `main` only receives releases. Make one change per pull request, and say what
   it is for. Small ones are reviewed faster.
3. Run the [tests](docs/dev/testing.md). Add one for what you fixed or added, with the refusals. A hole that lets someone
   gain something gets one in `tests/attacks.test.mjs`.
4. If you touched `xel_core/sdk/xel.luau`, run `node tools/sdk.mjs`.
5. Put new functions, reasons, commands and settings in `docs/`, and run `node tools/check-docs.mjs`.
6. Add a line to `CHANGELOG.md`.

## Rules of the code

- The server decides. Nothing from a player's game is believed.
- Check, then change, without waiting in between.
- Every text players read is in a config or a locale file, in English and French.
- Comments say why, not what.
- Plain words in texts and documentation. Don't name the game, its publisher, its places or its brands, nor
  the platform XEL runs on: say "the platform", without a link.
- Don't copy code from elsewhere unless its licence allows it under the LGPL, and say where it comes from. The platform is
  under the GPL: read it, don't copy it.

Your contributions are under the licence of the project, LGPL-3.0-or-later (GPL-3.0-or-later for `tests/client`).
