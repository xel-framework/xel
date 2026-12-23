# xel_repair

- The item `repairkit` repairs the vehicle one drives, or an empty one they stand beside. It is used up only if it worked.
- The place `repair_shop`: a driver asks, a mechanic on duty names a price, the driver pays, the company gets its share. With no
  mechanic on duty, the workshop does it by itself, for more.

```text
/place add repair_shop east East workshop
```

The setting `company` of a place names the job whose mechanics work there.

Settings and texts are in `config.luau`. `restart xel_repair` after a change. Needs platform build 193 or later.

Full page: `docs/addons/xel_repair.md`.
