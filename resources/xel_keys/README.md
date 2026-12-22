# xel_keys

An owned vehicle starts only for someone who has a key: its owner, whoever was lent one with `/keys`, the police and mechanics on
duty, and whoever forced the ignition with a `lockpick`. Anyone can still get in: the platform can't lock a car.

Lent keys end when the vehicle is stored or sold, and when the server restarts.

The server decides; the driver's game keeps the engine off. A changed game can ignore that.

Settings and texts are in `config.luau`. `restart xel_keys` after a change. Needs platform build 193 or later.

Full page: `docs/addons/xel_keys.md`.
