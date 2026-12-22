# xel_catch

Tells [`xel_fishing`](../xel_fishing) which fish a player holds up after fishing with the game's own rod, so that it goes in their
pockets. It has no settings of its own: see `game` in the configuration of `xel_fishing`. Without it only the fishing spots of
`xel_fishing` give fish.

It has an `fxmanifest.lua` and no `resource.toml` because the platform lets only a resource of that kind see the fish.
