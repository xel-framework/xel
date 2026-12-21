# xel_robbery

Robberies for XEL servers. The game's own shop robberies are XEL's: the police on duty get the alarm and a mark on
their map, and the cash the game gives the robber becomes marked bills that a fence buys. Needs `xel_core`, and
`ambient = true` with `block_shops = false` in `server.toml`.

XEL's own scripted hold-ups (stores, pawn shops, jewellers and banks with registers, cases, safes and vaults) are off by
default: `holdups = true` in `config.luau`.

Settings, the kinds of robbery and every text are in `config.luau`.
[Documentation](../../docs/addons/xel_robbery.md)
