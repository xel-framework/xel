# Security

## Reporting a problem

Please don't open a public issue. Use **Report a vulnerability** under the **Security** tab of this repository:
only the maintainers see it. If that button isn't there, open an issue that says only "security report, please
contact me", and wait.

Say which version of XEL and which build of the platform, what a player has to do, and what they gain. Steps that can be
repeated help most.

## What counts

- Money, items or vehicles that appear, or are there twice.
- Acting as someone else: playing, reading or changing another person's character.
- Using a staff command, a boss's menu or a place without the right to.
- A player who can stop the server's scripts, or keep others from playing.
- Reading what a player's game shouldn't receive, such as other players' keys.

Not a vulnerability, though worth an ordinary issue: cheats inside the player's own game (seeing through walls,
moving fast). Scripts can't prevent them. Problems of the platform itself
belong to its own project.

## What is done about them

Every hole found so far has a test in [`tests/attacks.test.mjs`](tests/attacks.test.mjs) that does what an attacker would,
and it runs whenever the core changes and before a release.

## Which versions

The latest one. Fixes are not brought back to older versions.

## For server owners

- Give staff groups sparingly. `admin` can create money.
- Keep the server's key (the `.key` file beside `server.toml`), `admins.txt` and the database private: players' keys are in the database.
- Run only resources you trust. A resource on your server can do what XEL can do, on every player's account.
