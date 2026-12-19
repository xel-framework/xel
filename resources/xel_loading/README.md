# xel_loading

A loading screen while players join. As it comes: XEL's logo, until the game is ready. With your own clip and song:
both in a loop, the waves of the song around the logo, with pause, mute and volume, until the player presses Enter.
Needs `xel_core`, and FasterMP build 195 with its browser pages.

Put your clip and song in `media/` and list them in `resource.toml`: the documentation says how to make them fit the
6 MiB a resource may send. Settings are in `config.luau`.
[Documentation](../../docs/addons/xel_loading.md)
