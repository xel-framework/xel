# xel_vitals

Tells [`xel_core`](../xel_core) the player's own health, for the bar they can add to their HUD with `/ui`, and takes some of it when
hunger or thirst is at zero (`needs` in the configuration of `xel_core`). It has no settings of its own. Without it there is no such
bar, and hunger doesn't hurt.

It has an `fxmanifest.lua` and no `resource.toml` because the platform lets only a resource of that kind read it.
