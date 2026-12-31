# Inventory

What a character carries, and what is in shared containers.

## How it works

- Pockets are small: **6 places** and **5 kg**. Both are [settings](configuration/main.md#inventory).
- What a character has on them has places of its own and weighs nothing: things to wear and the bag, and the weapons
  (`inventory.apart`).
- What doesn't fit the pockets goes into the [bag](#bags) they carry, by itself. What is sold, handed over or used for work comes
  out of the pockets first, then out of the bag.
- The same items share a slot, unless the item has `stack = false`: a phone or a weapon takes one slot each.
- A stack can carry **metadata**, a small table of its own: a serial number, a note. Two stacks with
  different metadata stay apart.
- Adding and taking is all or nothing. If five don't fit, none is added.
- Everything is decided on the server. The player's game only asks.

A player opens it with the inventory key. There they can use an item, move it, split a stack, give it to
someone within 5 metres, drop it [on the ground](#on-the-ground), or destroy it. A weapon in their hand is put away by
using it again. It doesn't open while they are down or in handcuffs, and closes when that happens to them.

With mouse and keyboard, on foot, they **go on walking** while it is open: W, A, S, D, running and jumping are still
the game's, and the pointer does everything else. So the letters of the card (use, give, drop) aren't there then. Typing an
amount takes the keyboard until it is done. In a vehicle, with a controller, or with `inventory.walk = false`, the
player stands still and the inventory has its keys.

The gear of the pockets lets each player [move and size](interface.md#each-players-own-screen) the pockets, the container and the card of
the chosen item.

Which items exist, and what using one does, is in [items](configuration/items.md).

[`xel_wheel`](../addons/xel_wheel.md) shows all of this another way: the weapons on a wheel, as in the game, and everything they carry in a grid.
While it runs, the inventory key and every container open there; the page described here is what players with a controller get.

## What they wear

A small shirt in the head of the pockets opens one line of places: the hat, the glasses, the mask, the piercing, the necklace, the
watch, the bracelet, the ring, the gloves and the bulletproof vest, and one for their clothes. What isn't worn shows faintly. Dragging a
thing there puts it on, dragging it back to the pockets takes it off. Their clothes come off as one
[folded outfit](../addons/xel_character.md#folded-outfits). It is closed at first and stays as they left it, and it is always with the
pockets, whether a bag, a boot or a stash is open or not. Without the mouse, page up (or the left shoulder button) from the first row
opens it and page down closes it.

The places are those of the items with a [`wear`](configuration/items.md): no such item, no shirt.

## On the ground

**Drop**, or a drag out of the window, puts things on the ground where the player stands. Whoever stands next to them gets the prompt to pick them up.

With the resource `xel_ground` they lie there as real objects: a bottle of water is a bottle, and what has no object of its
own, or a pile of different things, is a small box. Which object an item is stands in its `config.lua`. With a platform build
after p11.201 the object carries **the game's own prompt**, as the game's own things do ("Pick up: Weed ×3"), in every
world (zone), and XEL's prompt is left out there; with [`interaction = "menus"`](configuration/main.md) it is XEL's prompt
again. On an older platform build, `xel_ground` needs six links in the `resources` folder, which the installer makes; its README
says how to make them by hand.

- Anyone can, with the key. **All of it** is taken at once: into the [bag](#bags) they carry as far as it goes, the rest
  into their pockets, each thing whole. If it doesn't all fit, nothing is taken: the pile opens beside them, and they take
  what they want. Two people can look through the same one.
- A bag lying there is not taken that way: the key asks whether to open it or take it, below.
- What is dropped within a metre and a half of a pile goes onto it.
- It is **not saved**: after 15 minutes, or when `xel_core` or the server restarts, it is gone.
- Not from a vehicle, not in handcuffs, and not on a place that people use: it would take the place's prompt away.
- A character has 8 piles around at most. Both numbers are [settings](configuration/main.md#inventory), and so is whether
  there is any dropping at all.

## Bags

An item with [`holds`](configuration/items.md) is a bag: `duffelbag` is one. It has room of its own (the duffel bag: 24 places and 30 kg), and opens beside the pockets
of who carries it.

- What is in it goes where the bag goes: onto the ground, into a trunk, to somebody else.
- One for each person, and none inside another.
- On the ground, anyone can look into it or take it as it is. Unlike other things it is saved: it still lies there after a restart, for
  three days.
- What they buy, find or are given goes there once the pockets are full, and it counts as theirs: a shop buys it, a job works
  with it, a door opens for the card in it.
- Not so for weapons, things to wear and other bags: those never go into it by themselves, and in it nobody counts them as on
  them. A weapon in it can't be used.
- To eat, drink or use a thing, or to load rounds, it has to be in the pockets.
- It can't be destroyed with things in it.

With [`xel_bag`](../addons/xel_bag.md), it is seen on the back of who carries it, and players can take one off somebody.

## Nothing twice

- All of it is decided on the server, one change after the other. Two players who reach for the same thing at the same
  moment: one has it.
- Whatever goes from one inventory to another is counted before and after. If there were suddenly more or less, or if
  something broke half way, both are put back as they were, and the console says so (`a move between … was undone`).
- Something with a slot of its own, such as a weapon, has a number that nobody else's has. It is kept with it and never
  sent to a game. When the same number turns up a second time, that copy is taken away, and the console names both places.
- What is saved is always the state of one past moment. A server that is killed loses what lay on the ground, and the
  last instant, but never has a thing in two places.

## In a script

| | |
|---|---|
| Counting, with the bag | [`player:itemCount`](server/player.md#itemcount), [`player:hasItem`](server/player.md#hasitem), [`player:getItems`](server/player.md#getitems) |
| The pockets, the bag | [`player:getInventory`](server/player.md#getinventory), [`player:getBag`](server/player.md#getbag) |
| Giving and taking | [`player:addItem`](server/player.md#additem), [`player:removeItem`](server/player.md#removeitem), [`player:canCarry`](server/player.md#cancarry) |
| Selling | [`player:buy`](server/player.md#buy) |
| New items | [`XEL.registerItem`](server/functions.md#registeritem), [`XEL.registerUsableItem`](server/functions.md#registerusableitem) |
| Containers | [`player:openStash`](server/player.md#openstash) |

These metadata keys are shown to the player, with the item: `name`, `dob`, `citizenid`, `serial`,
`plate`, `purity` (a number, in percent) and `effects` (words). The others never leave the server: a mark you put on an item is yours alone to read.

## Stashes

A stash is a shared container: an evidence locker, a trunk, a wardrobe. It exists as soon as you name it,
and what is inside is saved.

```lua
XEL.registerPlaceType("evidence", { label = "Evidence room", prompt = "Open the locker" }, function(player, place)
	if player:hasJob("police") and player.job.onDuty then
		player:openStash("evidence:" .. place.name, { label = "Evidence", slots = 50, maxWeight = 100000 })
	end
end)
```

- Two players can have the same one open. Each sees what the other does.
- Once someone is more than 8 metres from where they opened it, it closes. So do someone's pockets, 8 metres from that
  person. Staff who look into pockets with `/openinv` may do so from anywhere, but have to go there to move something.
- Made smaller, a stash keeps what was beyond its new size: those things can be taken out, and nothing put in their place.
- One that doesn't say its size has 30 slots and 30 kg.
- With `only = "weapons"` it is a weapon locker: weapons, their rounds and their parts, and nothing else.
- Whoever carries a bag has it beside the stash too, and can move things straight between the two.
- Give ids a prefix of your own (`"evidence:"`), so that two scripts don't share one by accident.
- The id `"player:<citizen id>"` is someone's pockets: that is how a search works.
- [`xel_trunk`](../addons/xel_trunk.md) makes the trunks and gloveboxes of vehicles: `"trunk:<plate>"`, `"glovebox:<plate>"`.

### Stashes by script

There is no function of its own for these yet. Use [`XEL.call`](server/functions.md#call). They wait, and work
on pockets too (`"player:<citizen id>"`): adding, and removing without a slot, then go on in the bag. The others are about the pockets alone,
unless they say otherwise.

| Call | Returns |
|---|---|
| `XEL.call("inventory.get", id)` | As `player:getInventory()` |
| `XEL.call("inventory.add", id, name, count, metadata)` | As `player:addItem`. `count` is needed |
| `XEL.call("inventory.remove", id, name, count, slot)` | As `player:removeItem`. `count` is needed |
| `XEL.call("inventory.setMetadata", id, slot, metadata, was, inBag)` | With `inBag = true`, the slot is one of the bag that person carries, as `player:getItems` says it. `true`, or `nil` and `not_enough_items` (an empty slot; with `was`, also a thing whose metadata is no longer that) or `invalid_metadata` |
| `XEL.call("item.giveBack", citizenid, name, count?, metadata?)` | `true`. For what your script took from them a moment ago: it goes in even without the room |
| `XEL.call("item.transfer", from, to, name, count, exact)` | As `player:giveItem`, between two citizen ids. `exact`, `{slot, metadata?, inBag?}` as `player:getItems` says them, is that very thing and no other: `not_enough_items` when it isn't there any more. It goes into the pockets, else into the bag they carry; without room in either, `no_room` or `too_heavy`, and it stays where it was |
| `XEL.call("inventory.clear", id)` | `true`. Everything in it is gone |
| `XEL.call("inventory.closeStash", id, source?)` | `true`. Nobody has it open any more, or that player doesn't |

```lua
XEL.registerCommand("restock", { permission = "command.restock" }, function(ctx)
	XEL.call("inventory.add", "evidence:north", "evidencebag", 3)
	local locker = XEL.call("inventory.get", "evidence:north")
	ctx.reply(locker and locker.weight .. " g in the locker" or "No answer")
end)
```

## Weapons

A weapon is an item. Using it puts it in the player's hand, through the platform's `weapons` resource, which
must be running.

On platform build 193 or later, a weapon also leaves the hand when its item leaves the pockets, and when the player changes character.

A character comes into the game with empty hands, after a rejoin too: the weapon items stay in the pockets, and using one
takes it out again.

The game hands out weapons by itself too. So the server looks at each hit:
one made with a weapon that isn't in the attacker's pockets is cancelled
([`weapons.enforce`](configuration/main.md#weapons)). A grenade, a molotov or another throwable is one throw for each
item: in the hand there are as many as in the pockets (as far as the game lets them carry; the rest stays in the pockets), and each one thrown leaves them. It still counts for two minutes
after. [Guns and rounds](configuration/guns.md) has the guns and what they take. More in [limits](../limits.md).
