# Changelog

## 1.2.1

- New look for the items of `xel_wheel`: cells as large as the wheel's, over the game and nothing else. The pockets, the weapons and what is worn stand
  in a column on the left, the bag has the rest, and a boot or a storage is beside it. More than two weapons or things worn scroll, with their number in sight.
  While dragging, a dashed frame shows where the thing would land, and a long list scrolls near its edge
  ([The items](docs/addons/xel_wheel.md#the-items)).
- Fixed: on that page, the weapons and clothes of somebody who is searched didn't show. They are under the pockets now, and can be taken.
- Fixed: Escape opened the game's pause menu over what was open. It closes what is open, or goes one step back, and the pause menu stays away until the
  key is up: in the menus in the game's own list too, on the screen of the creator, of the clothes shops and of the tattoo parlours, which had no key to leave,
  in the theory test (it gives it up) and with a piece of furniture in one's hands. It puts the phone away. `xel_core` does it for every resource, others' included
  ([Escape](docs/xel_core/client/functions.md#escape)).
- Fixed: with `money.game`, whoever was killed by one of the game's people, or arrested by its police, lost all their cash and $15,000 from the
  bank: the game's own bill, which XEL took for a purchase. Dying costs `death.fee` and nothing else now, and nothing with `death.enabled = false`. What is bought just
  before or after is paid as always ([What the game takes by itself](docs/xel_core/configuration/main.md#what-the-game-takes-by-itself)).
- Fixed: a computer that stood still for half a second while the server started could leave it without `xel_core`, and nobody got in until a
  restart. The core starts all the same now, and `xel_loading` starts it again when it was stopped half way: three times at most, with a line in
  the console ([When the core fails to start](docs/addons/xel_loading.md#when-the-core-fails-to-start)).
- New: items can have a picture of your own. Put a PNG or WebP in `resources/xel_images/images`, write `image = "file.png"` on the item, restart: it shows
  in the inventory, on the wheel and in XEL's menus, and an update leaves it alone. `Config.itemImages` does it for guns and the items of other
  resources ([Your own picture](docs/xel_core/configuration/items.md#your-own-picture)).
- Fixed: with a keyboard, **F** on XEL's button at an open boot opened the trunk and got into the vehicle too, at the back as in front, and the inventory
  stayed open behind the wheel. It only opens the trunk now, and one stays where one stands while it is open. The same goes for every button of XEL near a
  vehicle: a place, a delivery, a door. At a vehicle's door without such a button, the key gets in as before.
- A trunk closes, and gives the mouse back, when whoever has it open gets into a vehicle anyway.
- Fixed: `xel_grow` no longer offers to sell to somebody sitting in a vehicle, and the sale stops if they get into one.
- In the phone, a contact has a real page (photo or first letter, name, number, **Call**, **Message**, **Send a photo**, **Change the name**, **Change the number**, **Block**,
  **Delete the conversation**, **Delete the contact**), and so does a call, for whoever calls and whoever is called: who, how it stands, how long, **Answer**, **Refuse**,
  **Hang up**. An unknown number has the same page, with **Save the number**.
- A conversation of the phone has one bar to write in, and no other button: Enter opens it, Enter sends, and it is ready for the next message. R, or X on a controller, has
  the rest: a photo to send there, and in the list the page of whoever the finger is on.
- Enter chooses and Backspace goes back in the phone's messages, contacts and calls. For the home screen and the other apps, see
  [The keys](docs/addons/xel_phone.md#the-keys).
- Fixed: anybody could take the game's phone out without carrying one. It stays away now, and says why; one that is dropped, given, stolen or left in a trunk while it is out
  leaves the hand at once. `needItem = false` in `xel_phone/config.luau` gives everybody a phone again
  ([What a player has](docs/addons/xel_phone.md#what-a-player-has)).
- Fixed: after a restart of `xel_phone`, **Network** and **Photos** could be missing from the phone. Their tiles come back at once now, before the posts
  and photos are read, and what the server couldn't answer is asked for again.
- Fixed: after a player came back to the game from another window, the list of characters could show and take no key until Tab was pressed. It gets the
  keyboard by itself now, and the arrows, Tab and Enter work meanwhile. The same goes for the other screens of `xel_core` and for Enter on the loading
  screen. The list also takes the mouse and keyboard as soon as the loading screen is gone, not up to 0.7 seconds later.
- New: `xel_housing`. Houses, buildings with flats, hangars, shops and private areas that players buy and sell, with keys for others, a storage,
  a wardrobe, a weapon locker, a garage and an inside of their own, among six furnished ones if need be. A real "for sale" sign stands in front of what nobody owns: it is bought there. The owner of a shop has a part of each sale. Staff make them in the game with `/property`.
- Properties can be furnished: their owner, and those they allow, take out the game's own things, buy furniture, put it down, turn, move, put away and
  sell it, in the ready-made insides and in the rooms of the map. Everybody who comes in sees the same (`/decorate`).
- `xel_shops`, `xel_clothing` and `xel_character` tell the other scripts of each sale (`xel:sale`), and `xel_doors` opens to the keys of a property.
- `xel_phone` keeps a real phone on the server: a number on a SIM card (a new item, one for each character, sold where phones are), contacts,
  messages that wait for who is away, voice calls, a gallery of players' own photos, a network with posts, likes, comments and reports, and
  notices any script can send with `call("xel_phone", "notify", ...)`. The look of the phone in the hand, shape and colour, goes with the item. The
  phone's own screens show the messages, contacts and calls, the notices, the network (to read, post and comment), one's photos and the
  wallpaper. **Give my number** is in the list of what one can do with a player. `/phonereports` is for the staff.
- A lost SIM card can be replaced in a shop, with the same number, contacts, messages and calls: **My phone lines**, for the character the number was
  first given to. The old card is blocked for good. A line can also be handed over for good, when both say yes ([Lines](docs/addons/xel_phone.md#lines)).
- Phones and SIM cards can be taken from someone with their hands up, tied up, cuffed or down, out of their pockets or their bag, and nothing else. On by default:
  `Config.theft` of `xel_phone`.
- A phone and a SIM card work in the bag one carries as in the pockets.
- What others do in the phone pushes out nothing one keeps. There is no limit on contacts, conversations or blocked numbers: messages and calls go by their
  age alone (`keepDays`), long lists are read page by page, and people are found by a part of their name or number. Likes, comments and follows
  have a room of their own, and one person can't fill the comments of a post ([Settings](docs/addons/xel_phone.md#settings)).
- Somebody else's SIM card, stolen or found, can only be read: no writing, calling, answering or changing anything, and nothing is marked as read
  for its holder ([Lines](docs/addons/xel_phone.md#lines)).
- The phone rings through XEL's own page: players are asked nothing as they join. Any script can use it: `call("xel_core", "sound", ...)`
  ([A sound that goes on](docs/xel_core/client/functions.md#a-sound-that-goes-on)).
- What one writes in the phone shows in the page itself as it is typed, where it will be, with a cursor and the keys that send it or give it up, for the
  keyboard or a controller. Messages, contacts, searches, posts and comments all work the same way, and what isn't sent is kept
  ([Writing](docs/addons/xel_phone.md)).
- A photo taken as soon as the phone's camera opens, with the mouse or the trigger, is kept in the gallery like the others.
- Contacts are an app of their own on the phone: everybody by the alphabet, a new one at the top, the recent and missed calls, one's own number, and a page for
  each contact to write, call, rename, change the number, block or delete. A search never ends on an empty page: a number that isn't saved can be written
  to, called or saved at once. Whether somebody has a number is no longer told ([In the game's phone](docs/addons/xel_phone.md)).
- A phone on the ground lies flat, in its own colour (`Config.tints` of `xel_ground`).
- The phone's added apps keep their places on the home screen: `Config.order` of `xel_phone`.
- A line of `Config.stock` in `xel_shops` can be a `service` of another resource instead of a thing.
- Phones have colours: an item's `tint`, 0 to 23 ([The colour of a phone](docs/addons/xel_phone.md#the-colour-of-a-phone)). Shops sell the large
  and the classic one in twelve, the three others in eight, and `colours` on a line of `Config.stock` offers others. `phone_blue` is now called **Large Phone**, as its shape has no colour of
  its own; the ones players already have keep working, and are blue.
- On a controller, B closes a menu without making the character crouch, and up no longer takes the game's phone out behind it.
- A teleport asked for while another is under way waits for it, instead of being refused and leaving the player where they were.
- What `xel_grow` needs is no longer sold by two people who had everything. There is a garden shop (pots, water, fertiliser), a seed dealer, a
  hardware shop (drying table, bench, stove, mixer) and a chemist; the seed dealer and the chemist are not on the map. Herbs and spices are in the
  stores of `xel_shops`, and the tables, benches, stoves and mixers also in its hardware shops. Who sells what, for how much and with whom standing there is one table, `Config.sellers`: add, take out or merge sellers there.
  `/place`, "The city's shops", puts a whole set down at once, three seed dealers in it to choose from.
  **After an update nothing changes by itself:** `grow_supplier` and `lab_supplier` places stay where they are and sell all they did. Put the new
  ones down, then remove the old when you like. With a `config.luau` of your own from before, your two lists and their prices stay as well, and the
  new sellers come once you take `Config.sellers` and its texts over from the `.new` file. A server without any of the two old ones isn't offered
  them by the menu of `/place` any more.
- A type of place can be `retired`: `/place` offers it only while the server has some.
- `brought` in `xel_shops`: other resources can put things on the shelves of a shop while they run.
- Drugs can be sold to the people of the street: aim at a passer-by with empty hands and a product in the pockets or the bag, and **Sell** is beside the
  game's own buttons. They take one to three, once each, for dirty money; some want none, and some of those call the police. `Config.street` in `xel_grow`.
  Only where the platform has a button for the person aimed at. With a `config.luau` of your own from before, it is off until you take `Config.street` and
  its texts over from the `.new` file.
- `xel_wheel`, new: the weapons on a wheel that looks like the game's own, on its key, with the game behind it out of focus, two things at hand
  (something to eat, something to drink) and a card with the gun's figures. The other half is a grid with the pockets, the bag and categories. Boots, storages and
  every other container open in it too, with the bag beside them. The wheel can be used with a controller.
  The weapons and grenades one carries are in the grid as well, under the pockets, with their rounds or how many there are: they can be taken in
  the hand, put in the bag, a boot or a locker, given and dropped there. In a narrow window the grid is made smaller, so that none of it is cut off.
- The trunk of a vehicle opens with the game's own button, in its open boot, and no longer by aiming at the vehicle. The game's own actions there
  (stow the long guns, put the bag down) are off: they know nothing of XEL's items.
  Look at the lid and the button is the game's, to shut it; look into the boot and it opens the trunk.
- The trunk of a vehicle that has its boot in front opens from there, not from the back: `Config.front` of `xel_trunk`
  ([Boots in front](docs/addons/xel_trunk.md#boots-in-front)).
- Emerus and Coquette 2, whose boot never opens, have a glovebox and no trunk. What is in the trunk of one already can be taken out.
- On the wheel, the eight places are as easy to reach one as the other. A move used to add up with all those before it, so a short one ended on the
  place it came from or beside it. Now the way the mouse goes is what counts, at any speed, and the choice doesn't flicker between two places. The
  same for the stick of a controller.
- A short press of the wheel's key puts the weapon away or takes the last one, every time. The game did the same by itself with that key, and undid it;
  and a press while the one before was still under way was lost.
- The inventory key (**I**, `keys.inventory`) opens and closes the items of `xel_wheel` while it runs, and every container opens there. The older page of
  `xel_core` stays for the controller and for a server without `xel_wheel`. **Take a part off** and **Fold my clothes** are in the new one too.
- The page of the wheel is loaded beforehand: it no longer comes seconds late the first time. The bare hand has a picture painted like the others.
- Behind the wheel, the game is blurred by its own effect where the platform has it: it moves as smoothly as without the wheel. Before, and on
  other builds still, it is a few pictures a second.
- Drawing or putting away a weapon no longer shows a line of the platform in English, on builds that can keep it quiet.
- Throwables: more of them picked up while they are put away are no longer lost now and then, and the last one leaves the pockets once
  thrown. It stayed there, to be thrown again and again. Putting the rest away, dropping or giving it right after a throw no longer brings the thrown one back.
- With a controller, A on an amount of the inventory goes on to the button, and X opens the platform's board to write it. A opened that board each time.
- With a controller, the inventory offers all that can be done with an item: to take it from a bag or a boot, give, drop and destroy it were missing.
- Weapon lockers: `player:openStash(id, { only = "weapons" })` takes weapons, their rounds and their parts, and nothing else. Items of yours go
  in with `arms = true`.
- Rounds of the game's own no longer stay in a gun: walking over somebody the game killed, or over rounds on the ground, gave free ones. Only what
  comes from the server counts, a payment at a counter of the game's gun shops included, and a gun that never had rounds of XEL's is empty.
  `weapons.groundRounds = true` gives the game's rounds back ([Rounds of the game's own](docs/xel_core/configuration/guns.md#rounds-of-the-games-own)).
- Fixed: with the seller of a gun shop attacked or dead, the game gave free rounds off its shelf, again and again. That button is gone. Where the
  platform can't hide it, the rounds go as before, and the player now reads why. The same goes for the outfits a clothes shop then gave away.
- New pictures for the items, in one style, in XEL's own inventory too.
- For an inventory of your own look: `view.bag`, `other.only`, `inventoryNotice`, `call("xel_core", "glass", ...)`, and `{ pad = true }`
  for one that knows a controller.
- Pockets are small: 6 places and 5 kg (`inventory.slots`, `inventory.maxWeight`). What one wears, the bag and the weapons have places of their
  own (`inventory.apart`). The duffel bag has 24 places and 30 kg: what doesn't fit the pockets goes into it by itself, and what is
  sold, handed over or worked with comes out of the pockets, then out of it.
- For scripts: `player:itemCount` and `hasItem` count the bag too, but not the weapons and clothes in it; `addItem`, `removeItem`, `giveItem`,
  `canCarry`, `buy` and `exchange` go on in the bag. New: `player:getItems`, every stack of both. A stash without a size still has 30 slots and 30 kg.
  `XEL.call("item.transfer", ...)` takes `exact`, one certain thing and no other, and `inventory.setMetadata` writes on one in the bag
  ([Stashes by script](docs/xel_core/inventory.md#stashes-by-script)).
- Lighter, so that the pockets take them: a parcel (1 kg), a jerrycan, the drying table and the lab's bench, stove and mixer (3 kg at most).
  The miner's job sells a bag as well.
- At most 10 grenades and the like on oneself (`weapons.most.thrown`), as weapons weigh nothing there. What a script gives back after a failure
  (`XEL.call("item.giveBack", ...)`) goes in even where there is no room any more.
- Food and drink of the game's own that were paid for are never lost when the pockets fill up meanwhile.
- The counters of the game's gun shops no longer offer a gun that couldn't be kept: one more handgun or long gun than one may carry
  (`weapons.most`), or one there is no room for, as they did for a missing licence. At the counter the player reads why, once a visit. It follows
  what they carry while they stand there, also with a page of the shop open: the game refuses the purchase then. A gun they have from elsewhere than
  the counter is no longer sold to them a second time when they couldn't keep two. Rounds, parts and vests stay on sale. It
  needs a platform with `shop.hide`; a gun paid for all the same is taken off as before, with a line in the staff's log and no money back by
  itself ([The game's gun shops](docs/xel_core/configuration/main.md#the-games-gun-shops)).
- A throwable has its rounds before it comes, also after a bat, and while the wheel is being filled. A short press of the wheel's key puts it away.
  On the wheel its number is that of the pockets. A gun taken right after it, or right after another was put away, comes and stays.
- XEL knows again a platform that puts a weapon in the wheel without the hand and can empty the hand. It did not, so what 1.2.0 does
  with the rounds of throwables did not start in the game.

## 1.2.0 - 2026-12-30

- A grenade or another thing to throw comes into the hand each time. The game refuses one it has no round for, so its rounds go in first.
  With more of them in the pockets than the game lets them carry, the rest stays there: it left the pockets as if thrown.
  Should the game ever show more than the pockets hold, it is brought back to their number.
- The view no longer moves with the mouse while the inventory is open and one walks, and the pointer no longer stays in the middle in some games.
- `/dev anim <dictionary> <clip>`, new in `xel_dev`, plays any animation of the game on oneself. The docs link to
  a [site with all of them](https://xel-anims.37-27-148-191.sslip.io/) and a search.
- A player whose game was too busy to start XEL is told after 30 seconds to join again, rather than after 90 to tell the staff (`xel_loading`).
- 12 more gestures in `xel_emotes`: `slap_a` and `slap_b`, `shove`, `shove_bouncer`, `bartender_glass_2`, `bartender_bored`, `money_count_floor`,
  `phone_pacing`, `smoke_pacing_stressed`, `golf_ready`, `surrender` and `revive`.
- 17 gestures of `xel_emotes` never started, as the game doesn't load theirs: the police stances, most of the drunk ones and `hurt_badly`. They have
  others now, under the same names.
- XEL runs on more than one platform, and says so: the console tells at the start, and once a player is in, what theirs does without, and what
  players get instead. `/xel` says it again. It goes by what is there, never by the name or the number of a platform.
- The game's button stands on the mark of a place, and no longer follows the player around it.
- Any garage gives any of one's vehicles (`anyGarage` of `xel_garage`, on by default now). `false` keeps each in the garage it was put away in.
- Food and drink fill the bars a little with each bite or sip, and with the rest once finished.
- Clothes folded under a name (`/fold beach`) carry it in the pockets.
- A fine somebody won't pay goes to their bills (`xel_bills`).
- A part comes off a gun from the inventory: "Take a part off", on the gun in the hand.
- The impound no longer brings a vehicle out at a spot across the map that only has the same number.
- `/goto` does the same as `/tpto`.
- The dealership shows the vehicle of the row one is on, from the first list on, before anything is picked, and each is there in about 0.1 second.
- "The city's shops" puts stores, barbers, tattoo parlours and gun shops inside, at the counter, and no longer at the door. For those already put
  down: **Remove those put down from here**, then **Put down the missing**.
- The row lit in the game's own lists no longer blinks when one goes down them with W and S.
- `player:menu` takes `moved`: called with the row the player stops on, before they choose.
- Hands up are the game's own arrest pose, on the arms alone: the back and the head follow the walk. Where the platform can't keep to the
  arms, it takes the upper body or, as before, the whole of it.
- The game gives no wanted star any more, for a crime or for the tracker of a stolen car, and its map no longer turns red.
  `dispatch.crimes.stars = true` in `xel_jobs` leaves the game's stars alone.
- The list beside the game's map has the nearest place of each kind first, then the nearest of the rest: no more five clothes shops and no bank.
  And it follows the player: it stayed the one of where they came in as long as the marks on the map were the same.
- A bat thrown or dropped lies there for everyone as soon as it is still, and anybody can pick it up. Before, the others saw it 10 minutes later.
  It is laid 2 m from where it fell: the platform doesn't show a thing closer than that to another of the same model.
- Aim at a passer-by with empty hands to greet or taunt them, with the game's own buttons, where the platform says whom one aims at. Never on a
  player. It needs `block_lockon = false` under `[empty_world_parts]` in `server.toml`; `passersBy = false` leaves it out.
- Aim to act: with empty hands, the mouse's right button on one of the server's people (`target = "npc"`) shows what can be done with them, where
  the platform can. Players keep the game's button. `aimToAct = false` leaves Left Alt alone.
- A small shirt in the head of the inventory opens a line with a place for each thing one wears. Drag a thing there to put it on, drag it back to take it off.
- The zone of a police alert is a disc on the map that flashes red and blue, the game's own, on a platform that has areas. Any resource can draw its own with `areas`.
- New: `xel_gunparts`. Suppressors, lights and sights are items that go on the gun in one's hand, drawn by the game itself, and stay with
  that gun wherever it goes. Sold where guns are. Needs a platform that can write in the game's own inventory. The others see them where
  the platform puts them on their copy of the gun.
- New: `xel_phone`, four apps in the game's own phone: emergency calls, a taxi, one's vehicles with the route to their garage, and small ads.
  A script adds its own by answering one callback.
- 533 more tattoos, for men and women, on the character screen and at the tattoo parlours, and a part of their own for those on the **face**:
  `shops.tattoo.tattooface` is its price. Their pictures are in a new resource, `xel_tattoos`: without it, the screen shows an icon for them.
- Pictures for the clothes of the street people (`street = true` in `xel_character`), in a new resource, `xel_streetwear`.
- Crimes the game's own people see: when one of them calls and nobody stops them, the police on duty get an alert about where it was. Only on a
  platform with the `crime` event, with `dispatch.crimes.on = true` in `xel_jobs`, and `wanted = true`, `max_wanted = 1` and `cops = false` in
  `server.toml`.
- The character screen, and the clothes shops that use it, can be used with a controller. It looks the same.
- Up to 400 more marks on a player's map, where the platform's `map.blips` has `tint`: the staff's blips, the places and the city's shops of `xel_landmarks`
  no longer stop at 100 each. `blips.max` is 400 now. For scripts: `call("xel_core", "moreBlips", ...)`.
- A vehicle stays in the street when its driver leaves the server, with its doors locked, through restarts too: `vehicles.onLeave = "street"`, the new
  default, where the platform can keep a car. One for each person, and after 48 hours without anybody in it, the impound (`vehicles.street`).
  `"garage"` keeps it as it was. After a restart they are put back a few at a time, and one the platform has no room for (1024 on build 215)
  is in its garage.
- One's own vehicles that are out are marked on one's map (`onMap` in `xel_garage`).
- Clothes can be folded into one thing, with a name: **Fold my clothes** in the actions menu, or `/fold <name>`. Using it puts it on, and what was worn
  takes its place. `outfits = false` in `xel_character` leaves it out.
- A hat, glasses or a mask that a blow knocks off is back in the pockets: it was still said to be worn, and nobody saw it.
- A bulletproof vest is an item, and the only armour there is: sold in the gun shop, handed out at the police armoury. What it still stops is written in
  it, goes down with each hit and is never mended; at 0 it is gone. Vests chosen among the clothes, and a change of clothes, no longer give armour.
  A gun shop or an armoury list of your own: add `bulletproof_vest`. `vest = false` in `xel_character` keeps it as it was. For scripts:
  `call("xel_character", "armour", source, points)`, and `inventory.setMetadata` takes what the thing must still have.
- Hats, glasses, masks, jewellery, watches and gloves are things in the inventory: use one to put it on or take it off, give it, drop it, take it from
  somebody. What leaves the pockets is no longer worn. Characters from before get the things for what they wear. `accessories = false` in
  `xel_character` keeps it as it was. For scripts: `wear` in an item, and `worn` in what `player:getInventory` says.
- The page "Transactions" of the game's own cash machines shows the character's last movements, in words, with their date, where the platform
  lets a script change it (`atm.movements`). It showed the save's. The machine and its screen stay the game's.
- No robbery without a bag: whoever has none is told to buy one, nothing begins, and the game no longer hangs one on their back. What is taken goes
  into the bag first, then the pockets, and a fence buys from both. `Config.bag = false` in `xel_robbery` keeps it as it was.
- The notes of a till and the jewels of a jeweller can be taken again: the game's "pick up", which the core switches off for weapons on the
  ground, took that away too.
- What the game gives in a robbed shop is paid in dirty money by default (`native.money` in `xel_robbery` was off). The notes of a bank stay marked
  bills, an item a fence buys. A configuration of your own keeps what it says.
- For scripts: `player:stow` and `player:getBag`, and `bag = true` in `player:exchange`.
- Owned vehicles lock for real: **L**, `/lock` or the actions menu, for whoever has a key, within 12 metres. Locked, nobody gets in and the boot
  stays shut; asked for from inside, it locks once everybody is out. A lockpick opens the doors first, then the ignition. `doors.enabled = false` in `xel_keys` keeps it as it was.
- Money, job and needs come and go with the game's own HUD: one press of the game's key shows it all. `hudWithGame = false` keeps them on XEL's key.
- The clothes page no longer shows two **Leave** buttons while nothing is changed.
- The police armoury asks for a sort first (equipment, weapons, rounds): the game's own list takes 12 lines and it had 15. Your own list: add
  `group` to its items.
- "The city's shops" no longer puts down a barber in a farm yard and a tattooist by a river, 20 and 30 metres up in the air: the game's map has an icon
  there and no shop. Six gas stations and a store were 1 to 2 metres under
  the ground: they are on it. For those already put down: **Remove those put down from here**, then **Put down the missing**.
- The bank's list of movements says what the game's own shops, pumps and cash machines took in the language of the server. It showed `the game: shop`.
- A notice no longer jumps from side to side as menus open and close: it goes beside the menu once, and stays there until it is gone.
- The theory test and one's own papers can be used with a controller. The buttons of the casino's tables show the controller's button to whoever
  holds one, no longer the keyboard's key.
- Food and drink are the game's own, where the platform can put them in the hand: using a protein bar takes it out, and the game's keys
  eat it, bite by bite. What is paid at a shelf of the game's goes to the pockets and comes out as the same thing, with `money.game`.
  `config/meals.luau` says which is which, and the least each costs: a payment for an apple doesn't pay for a beer. The coffee machine of the
  shops, whose price the game shows and never takes, is paid too. New items: `apple`, `donut`, `empanada`, `proteinbar`, `chocolate`, `chips`, `hotdog`, `soda`,
  `energydrink`, `beer`; some are in the general store.
- A menu of the game's with one line that is only there to read, as a garage with none of your vehicles, is a notice now. It showed an empty list.
- A crew of `xel_farm` is told how to join without the name of a key: it said E, and the game's own button is another one.
- The glass cases of the game's gun shops, with a gun in a finish of its own, are hidden by default (`gun_finishes` in `hidePrompts`): people
  paid up to $5,930 and got the plain gun. A configuration with its own list adds the name to it.
- One step back from the menu of an action, as "Give or remove a licence" on a person, is the list it was chosen in, on its row. It closed everything.
- The city's clothes shops have a place for `/place`, "The city's shops", in the middle of the clothes and as wide as the shop: "Try clothes on" is in
  front of the player wherever they stand. They were at the door, and nothing showed inside. The console says at the start when the game's own buttons
  on the clothes are hidden and no clothes shop has a place. Shops put down before: **Remove those put down from here**, then **Put down the missing**.
- More short menus are the game's own list: what to pay a bill with, the parcels of a round, a farm's desk and its sales, plants and lab stations
  when there is something to do, their supplier and buyer, the job centre, the price of a repair, the vehicles that wait elsewhere.
- Behind somebody with a bag, the button on them is there again: "Pull the bag off" took its place, and nothing else could be done to them.
  Taking the bag is in their list, with the rest.
- `interaction` is one choice now. `"native"`: the game's button on players and places, its list and its targeting, and no menu on F5 and F6.
  `"menus"`: XEL's own menus for everything. On players the button opens one list: give money, carry, and what
  your job adds ([the menu on a person](docs/xel_core/interaction.md#the-menu-on-a-person)). Turn off the platform's own button on players in `server.toml`: `gestures = false`.
- Refuelling at the game's own pumps no longer closes the game with some cars, and fills every car: `xel_fuel` does it behind the game's
  own menu, at the game's price.
- One weapon is out at a time (`weapons.wheel = false`, the default): using another puts the first back in the pockets, and clicking the one
  that is out always puts it away. Before, each one used stayed out, and a click on one of them took it in the hand again.
- `hidePrompts` takes buttons of the game away, where the platform can hide them. By default the racks of tactical, assault, hunting and sniper rifles of
  the gun shops, the garments of the game's clothes shops, and the weapon lockers, which know nothing of the pockets, with the inventory key shown in front of them.
- A drink after a meal of the game's quenches the thirst again. Each bite counted against the ten portions in ten minutes, so a burger and a hot
  dog left nothing for the soda.
- With `money.game`, the game's gun shops ask the prices of `xel_shops`, where the platform can set them. They asked the game's own.
- `/putin` seats the person next to the driver in a two-seater, no more on the boot, where the platform can tell the seats of a vehicle.
- `xel_character`: the game's gun shops no longer sell their body armour. A character made here paid $250 and got nothing: neither the vest nor its
  armour. A vest that stops bullets is an item now, see above.
- A click in the inventory is no blow any more. Right beside someone, it took hold of them and hit them. `/freeze`, handcuffs and being down keep that blow away too.
- The key of the inventory closes it after a click in it, too. It opened again at once.
- A choice in the game's own list is always the row in sight, where the platform can say which one the game has lit.
- A resource restarted while people play works for them at once. When its client files hadn't changed, the server no longer knew what their game
  can do: the character screen said that the game was too old, and the marks of a delivery, a test or a taxi call were missing.
  `XEL.onStart` is new for client scripts.
- `xel_character`: without `xel_bag`, a duffel bag in the pockets no longer takes the backpack off the back.
- `xel_character`: the game's stores no longer sell glasses and other accessories. What was bought there wasn't in the character's look,
  and the page showed them without a face at times.
- The counters of the bank, the garage, the impound, the job vehicles, the parcels and the fish market, a short armoury and a taxi driver's calls
  open in the game's own list.
- `xel_shops`: what a shop sells is in the game's own list. One of a thing is paid with a key, in cash or by the bank; "Take several" asks how
  many. With more than 12 things, a shop asks which sort first: `group` on its lines, as the general store now has.
- `xel_banking`: the city's own cash machines work. Where the game's screen moves the character's money, it is used as it is, and `atmLimit`
  doesn't apply; where it can't, the same machine opens XEL's menu (`gameAtms`). One prompt, never both.
- `xel_robbery`: any gun of the server holds a place up. Only the ES9 pistol and the Laird 350 did; with another, the clerk was afraid but nothing
  taken was paid. `guns = false` keeps to the list of `weapons`.
- In French, the duffel bag, the ammunition and three jobs had kept their English names.
- **Renamed**: `/kill` of `xel_core` is [`/suicide`](docs/xel_core/commands.md#suicide) and `/announce` of `xel_ads` is
  [`/advert`](docs/addons/xel_ads.md#advert). The platform has commands of the old names, and its own win.
- When the server's database can't be opened or read, a player who joins is told so at the door. They came into an empty town before, with
  no character.
- The [plate](docs/xel_core/configuration/main.md#vehicles) XEL gives a vehicle is the one on the vehicle itself, in every player's game,
  with a platform that draws it.
- The speed on XEL's dials is the game's own, where the platform reads it, instead of one worked out from the way made.
- Eating or drinking on a chair or a bench of the town no longer makes someone stand up: the gesture is left out there.
- The inventory closes when a progress bar starts, as when a repair kit or a seed is used from it. The bar was drawn over it.
- `/putin` passes over a seat where a player already sits. It waited 2 to 3 seconds on each before. With a player in each seat of
  `Config.seatOrder`, it says at once that no seat is free; for a van or a bus, add its other seats to that list.
- `xel_loading`: the volume, the mute and the "keep watching" a player chose are really kept for their next visit. They never were. When the
  game stands still while the screen goes up, the screen is put up again instead of being left out for that visit.
- `xel_repair`: a repair kit also works on foot, beside a vehicle with nobody in it ([the repair kit](docs/addons/xel_repair.md#the-repair-kit)),
  where the platform allows it.
- `xel_grow`: a plant or a station stands on the ground on a slope too, where the platform reads its height.
- Health for the HUD, and hunger that hurts, no longer need `xel_vitals` where the platform reads the health itself (`health.get`). Keep it
  for an older platform.
- `xel_character`: the camera of the editor and of the clothes shops is never behind a shelf or a wall any more. It takes the nearest free
  side of the character, or comes closer where there is none.
- XEL asks in the game's own way, on a platform that lets scripts do it (after build 198). A place's prompt is the game's button in the
  world, on the person or the spot it is about, with the game's key (F; the key in `keys.interact` still works). In a vehicle it is in the
  corner of the screen with another key, so that getting out stays free. Short choices are the game's own list: petrol, how to pay for it,
  whom to carry, a bag on the ground, your keys and whom to lend one to, whom to tie, a fee or a lesson or a car to pay, the ID card. For scripts: [`game = true`](docs/xel_core/interface.md#in-the-games-own-list)
  in a menu. [`interaction = "menus"`](docs/xel_core/configuration/main.md#interaction) keeps XEL's page for all of it.
- In the game's own shops, the clerk is the game's: XEL no longer stands a second one at the same counter, on a platform that says who is
  there (after build 198). The game's robberies need theirs. For scripts: `counter = true` in a
  [place type](docs/xel_core/places.md#registerplacetype).
- For scripts: [`XEL.changeGameMenu`](docs/xel_core/client/functions.md#changegamemenu) takes a row out of a menu the game itself opens, gives it
  other words, or adds one, on a platform that can. A petrol station's, for now: `xel_fuel` takes Repair out of it.
- `xel_carry`: the game itself carries the player over the shoulder, on a platform that can (`Config.shoulder`).
- For scripts, in the SDK: [`XEL.texts`](docs/xel_core/shared/functions.md#texts) (the texts of a config in the server's language),
  [`player:isStillAt`](docs/xel_core/server/player.md#isstillat) and `player:isStillHere` for after a menu,
  [`XEL.ask`](docs/xel_core/server/functions.md#ask) and `player:ask` (a question to a player's game, which answers with
  `XEL.registerCallback`), [`XEL.once`](docs/xel_core/server/functions.md#once),
  [`XEL.nearest`](docs/xel_core/shared/functions.md#nearest) and `XEL.nearestPlayer`,
  [`XEL.direction`](docs/xel_core/shared/functions.md#direction), [`XEL.cleanText`](docs/xel_core/shared/functions.md#cleantext)
  and, in the player's game, [`XEL.prompt`](docs/xel_core/client/functions.md#prompt). `node tools/sdk.mjs <folder>` brings the
  copies in your own resources up to date.
- `xel_repair`: when a driver leaves in the middle of a repair, the money or the kit comes back at once, not after six seconds.
- `xel_character`: clothes of the street people are seen by the other players too, with a platform whose `skin.make` takes `donors`
  ([`street`](docs/addons/xel_character.md#clothes-of-the-street-people)). Nothing changes with build 198.
- `xel_character`: the character stays in sight while the screen opens, where the spot was empty for up to four seconds. With a platform whose
  `peds.place` takes `donors`, a piece of the street people is on about a second after it is chosen, even the first one.
- With the same platform, a character in [clothes of the street people](docs/addons/xel_character.md#clothes-of-the-street-people) has them on
  at once on the characters' screen and as they appear in the world. They had other clothes on until then, for up to 15 seconds.
- The characters' screen at the place where someone was last: the camera is never behind a wall or a window any more. It turns around the
  character to the nearest free side, or comes closer where there is none
  ([`characters.scene.lastPlace`](docs/xel_core/configuration/main.md#characters)).
  It is looked at again once the place is loaded: just after joining, the walls come later than the character.
- `/freeze` holds a driver too: their engine is off until they are let go. They could still drive away.
- Moved by the staff out of a wrecked vehicle, or one of the street: they get out first, then go. Nothing happened before.
- From the characters' screen to the town, and back: the move is asked for once the platform is free to do it. Asked too soon it was
  refused, and tried again a second and a half later.
- In a wrecked vehicle, a player no longer counts as on foot (drops, gestures, handcuffs), with a platform that has `seat.current`.
- A vehicle that has just come out keeps its paint and parts: what the game had not read yet could be saved in their place.
- `xel_jobs`: a [service vehicle](docs/addons/xel_jobs.md#service-vehicles) no longer comes out inside another. It takes the next free
  `vehiclespawn` (`-2`, `-3`...), or says there is no room. Garages see the vehicles of other resources too.
- [`stockOff`](docs/xel_core/configuration/main.md#stockoff) stops the platform's `bug` beside `xel_bug`: its `/bug` and `/bugs` came first.
- `xel_jobs`: where the platform has it, the server itself puts handcuffs on people and takes them off, seats them with `/putin` and gets them
  out with `/takeout`, instead of XEL's script in their game ([Gestures](docs/addons/xel_jobs.md#gestures)). Other resources can then
  ask the platform who is in handcuffs.
- `blips.game = false` takes the game's own icons off the map, on a server without `empty_world`, so that no shop is there twice
  ([Two icons at one shop](docs/xel_core/blips.md#two-icons-at-one-shop)). On (`true`) by default: nothing changes. It needs a platform that has `map.hide_game_icons`.
- `/zone`: the zone being drawn or shown is **red walls** one can see through, as high as the zone is, instead of marks on the ground
  ([Zones](docs/xel_core/zones.md#drawing-one)). Only who draws or looks at it sees them.
- `xel_bag`: the bag is worn the game's way ([on the back](docs/addons/xel_bag.md#on-the-back)). It hangs on the back, comes and goes when
  the hand reaches it, and lies in front of whoever puts it down. With a platform that has `props.carry`, the game carries it: its strap is over
  the shoulder and the game's own wheel puts it down. If you changed `back` in its `config.luau`, look at the new values.
- `xel_robbery`: what is taken in one of the game's own **jewellers** comes into the pockets as jewels, for a fence to buy
  ([`native.things`](docs/addons/xel_robbery.md#jewels), on). It needs platform build 198, and doesn't depend on `native.money`.
- `xel_robbery`: one of the game's own robberies begun more than 8 metres from the clerk was refused ("Too far away"), while it went on
  in the game. It now counts from as far as the game begins it (`native.reach`, 15 metres).
- `money.game`: something bought in one of the game's own shops with exactly all of one's cash was free: the money came back. Fixed with
  a platform later than build 198. On build 198 it stays, because a new body is told there as the same payment.
- `/licence`: staff may give and take any licence, their own too, without being police ([/licence](docs/addons/xel_jobs.md#licence)).
- `xel_emotes`: **G** puts the hands up, and down again ([`handsKey`](docs/addons/xel_emotes.md#hands-up)). With a platform that can play a
  gesture on the upper body alone, the player walks with the hands up ([`walking`](docs/addons/xel_emotes.md#hands-up)); build 198 can't.
- New: [`xel_carry`](docs/addons/xel_carry.md): `/carry`, the actions menu or the game's targeting carries someone who is **awake** over the shoulder.
  They are asked first, unless their hands are up, tied up or in handcuffs. **X** puts them down.
- `money.game` (`true`): with platform build 198 and later, the game's own shops and pumps use the character's cash. A gun bought at
  a counter of the city's gun shops becomes the item in the pockets, for whoever has the licence and room for it; else it is taken off,
  and **the money doesn't come back by itself**, as only the player's game says the gun is gone. The staff's log has each such payment of $100 or more,
  the player is told to ask, and `/addmoney` gives it back ([`weapons.counter`](docs/xel_core/configuration/main.md#weapons)). Rounds bought there stay in the gun. With a
  platform that has `shop.hide`, those counters only show what `xel_shops` sells and the player has the licence for
  ([The game's gun shops](docs/xel_core/configuration/main.md#the-games-gun-shops)).
  The server keeps the balance; what the game gives by itself is never added
  ([`money`](docs/xel_core/configuration/main.md#money)). It needs the platform's `wallet` resource, which a server with `empty_world` has to add; the console says so when it is missing.
- `xel_banking`: an app in the game's own phone, with the balance, the identifier others send money to and the last movements
  ([`phoneApp`](docs/addons/xel_banking.md#an-app-in-the-games-phone)). To read only.
  With `empty_world` on, it needs `block_phone = false` in `server.toml`.
  The phone's own Contacts app is taken off (`phoneHide`): opened on a server, it crashes the player's game.
- `xel_bills`: an app in the game's own phone. Bills are paid from it, and those who write bills write and cancel them there
  ([`phoneApp`](docs/addons/xel_bills.md#the-app-in-the-games-phone)). With `empty_world` on, it needs `block_phone = false` in `server.toml`.
- `xel_character`: vests, belts and pouches, badges, diving tanks, teeth and grillz on the character screen and in the clothes shop
  ([`gear`](docs/addons/xel_character.md#vests-belts-badges-diving-tanks-and-teeth)). They are only for looks: these vests stop no bullet and a badge
  gives no rights. What the police wear is for `/uniform` only, unless `police = true`; that now goes for the police vests among the clothes
  of the street people too. A uniform takes the place of vest, belt, badge and diving tank.
- `xel_character`: six [backpacks](docs/addons/xel_character.md#backpacks), which everyone sees on the back ([`bags`](docs/addons/xel_character.md#settings)), more vests, and
  pictures for vests, belts, badges, backpacks, teeth and grillz in the place of icons.
- `xel_character`: a [badge](docs/addons/xel_character.md#badges) is in sight over a jacket, a vest and a hoodie, where the game's own is under them: one of XEL's is pinned
  on top, seen by everyone near ([`badge`](docs/addons/xel_character.md#settings)). On the screen a woman's backpack is behind her, where it was a hand to the side.
- `xel_character`: a top is tucked in under a [belt](docs/addons/xel_character.md#belts-and-what-is-worn-with-them), and those that can be have **Tucks in** on their picture. A belt comes
  off with any other top, and one with holsters or pouches under a jacket or a long vest. A vest and a jacket aren't worn together any more: the last one chosen stays.
- `xel_character`: 198 more hairstyles, from the game's own barber shops: 114 for men and 84 for women, on the character screen and at
  the barber's.
- `xel_character`: new pictures for the hair, faces, eyebrows, beards, make-up, clothes and accessories, 2,283 of them: sharper, in the
  game's own colours, and one for every hairstyle. The wall behind the people is purple or gray
  ([`background`](docs/addons/xel_character.md#the-pictures)).
- `xel_character`: the list on the right shows a small picture of each piece that is chosen, and the top of a tab says which one it is, of how
  many. The pictures show more, and the list fades at its ends.
- `xel_robbery`: with `native.money` on, what is taken in the game's own robberies is paid straight to the dirty money account (`native.pay = "dirty"`).
  `"item"` pays it in marked bills, as before. In the game's banks it is marked bills (`native.payBank`), as the game itself calls them.
- `xel_jobs`: someone in handcuffs (or tied up) has the game's own stance, hands behind the back, once the platform has it (`ped.cuff`,
  after build 198). Until then, and with `cuffs.game = false`, the pose of `Config.gestures` as before.
- `xel_jobs`: with `cuffs.freeze`, someone handcuffed at the wheel no longer drives: the game takes them out of the
  car, and the engine is off until then.
- Fixed, `xel_robbery`: the alert stayed on the police's map for five minutes, robbers gone or not. It now ends a minute after they
  leave ([`alertAfter`](docs/addons/xel_robbery.md#configuration)), and an officer who is there ends it for everybody with
  [`/code4`](docs/addons/xel_jobs.md#code4).
- Fixed, `xel_robbery`: the text of a robbery could stay on the screen after it, far from the shop, when the word that ended it was lost.
- `xel_landmarks`: a shop put down with `/place` is no longer on the map twice: the blip of the city's own one is left out while its shows.
- `blips.max` may go past 100, for a server with the city's shops all over the map: up to `map_marks_per_resource` in `server.toml`
  ([`blips`](docs/xel_core/configuration/main.md#blips)). Until now only the nearest ones showed, and the other side of the map was empty.
- Fixed, `xel_character`: a man without a beard had one in the other players' games. He says so now, and they see his own face.
- `xel_chat`: Tab after a command that doesn't exist no longer stops on a script error.
- The game's own food and drink fill hunger and thirst (`needs.game`), once the platform tells of it (after build 198).
- The console says when a newer XEL is out, and which resources an update left behind (`/xel` too). The platform must allow it: two lines
  in `server.toml`, which the console gives. Nothing about the server is sent. `updates = false` turns it off
  ([`updates`](docs/xel_core/configuration/main.md#updates)).
- XEL's name at the top of the console when the core starts, in colours (`banner`), and in the log of each player's game.
- `xel_chat`: the staff have a tag before their name, by group (Owner, Admin, Mod, Helper), each in its colour, out of
  character and in whispers (`tags`, `tagsIn`), in English and French; `/tag` hides or shows one's own. Each player sets
  the chat in `/ui`, tab **Chat**: the size of the text, its height, how long lines stay, and whether staff tags show.
  `tags = true` works as before. `/twt` posts to everyone, as `@Firstname_Lastname` with the tag Twt, as on a phone's app
  (`twt`: on or off, its colour, a pause, a phone needed or not). Each of these can be switched off in `config.luau`:
  `tags`, `tagCommand`, `screen` (by field, or the whole tab), `twt.enabled`.
- xel_chat holds spam, in every line players write: more than 6 lines in 20 seconds and they can't write for a minute;
  the same line twice and web addresses are refused; shouting is written in small letters and letter floods are cut.
  The staff are never held. Each rule is in `spam` in `config.luau`, and `spam = false` turns it all off.
- xel_chat waits 2 seconds between two lines of the same player, not 0.6 (`pause`), the staff too.
- New `weapons.loose` (`false`): with `true`, a thing the game holds like a weapon that the server has no item for, such as a bottle,
  stays in the hand to swing or throw, instead of being taken off at once. Bullets and explosions of anything without an item then never
  hurt anyone. Its number is said once in the console.
- `/place`: the parking spots of a garage are put down one after another, with the menu open, until **That's all**; the menu of a
  garage says how many it has and adds more. A spot always goes to its garage: when its number was taken by another garage or
  dealership, it used to get a number of its own, and the garage never found it.
- `xel_garage`: a garage with spots of its own no longer sends a vehicle to one of the same number elsewhere in the city.
- `/place`, **The city's shops**: puts down all the stores, banks, clothes shops, barbers, tattoo parlours, gun shops, jewellers, pawn
  shops, electronics shops, petrol stations or repair garages at once, where the city has them (292 in all; ten banks, ten jewellers and five pawn shops for now). What is there already
  stays, and those put down this way can be taken away again. From the console: `place city store`. Nothing is put down by itself.
- `xel_shops`: three more kinds of shop, `electronics`, `pawn` and `jewellery`, and three things to buy as a present: earrings,
  a gold chain and a diamond ring. A server that changed its `config.luau` keeps its own lists.
- `xel_character`: about 16,700 more clothes, swimwear and underwear among them, which only the game's street people have, on the character screen and in the
  clothes shop. Off unless `Config.street = true`. The other players only see them where the platform can show them
  ([Clothes of the street people](docs/addons/xel_character.md#clothes-of-the-street-people)).
- `xel_character`: the street people who have the clothes on the page are brought while the player looks, not once a piece is
  chosen, and stay until the screen closes. The game is only waited for when a piece is chosen sooner than that.
- `xel_clothing`, `xel_character`: six women's clothes that the game takes and doesn't draw are no longer for sale: four leggings, a
  jumpsuit and a boiler suit left their owner in underwear. So is a pair of trousers that showed a hole at the hips. Who wears
  one has plain trousers instead at the next change of clothes.
- `xel_robbery` hears the game's own shop robberies from the platform's server itself, where it has `shop_robbery`: a start goes the way of the robber's game's signal (every check, the police
  dispatch). With `native.money` on, each bundle of notes taken pays marked bills (`native.bundle`, `native.register`), up to
  `native.max` and `native.perHour`; off, as it comes, nothing. Once the server tells, the players' own cash claims are no
  longer paid, so nothing is paid twice. `new Server({ ambient: true })` starts a test server with the game's people on.
- `xel_landmarks`: the shops, petrol stations and banks on the map stand where the game itself has them, and all of them do: 57
  petrol stations instead of 15, 72 stores instead of 27, 24 gun shops instead of 6. Four more kinds wait in the menu: liquor stores,
  jewellers, restaurants and bars. A server that changed its configuration keeps its own.
- `xel_shops`: a showroom. Who picks a vehicle at a dealership sees it before they pay, alone, with a camera that goes round
  it, and can go on to the next one. It needs a place: stand where the vehicle should be shown and type
  `/place add showroom dealer`. New settings: `dealership.showroom`, `showroomReach`, `showroomTime`.
- **Zones.** Staff draw areas in the game by walking round them: `/zone`, or `/admin`, **Map**, **Zones**. Any shape, a
  rectangle or a sphere, seen on the ground as it is drawn, with its height and a name; shown, moved, drawn again, renamed
  or removed later. Scripts use them by name and are told who goes in and out (`XEL.zones.named`), or make their own from
  coordinates (`XEL.zones.poly`, `box`, `sphere`). See [Zones](docs/xel_core/zones.md). The database goes to schema 7 by
  itself. On a server that kept the platform's own `chat`, `/zone` stays that chat's: use `/admin`.
- `xel_shops`: a bought vehicle stands outside at once at more dealerships. With no spot of its own free, it takes a free one
  of a garage within 80 metres (`dealership.spotReach`). When it goes to the garage all the same, the buyer is told why, and
  the log says which dealership has no spot. A garage with the same number as the dealership, somewhere else in the city, no
  longer counts as its spot: that alone sent every purchase to the garage on some servers.
- `xel_garage`: a garage can have several places where vehicles appear (`north`, `north-2`, `north-3`...): the free one nearest the
  player is used. Before, only the first was, taken or not. When all are taken the vehicle comes out in front of the player
  (`whenFull = "front"`), or they are told to wait (`"refuse"`).
- Fishers and couriers have no duty to go on any more (`duty = false` in `xel_core/config/jobs.luau`): they are always at work, with
  no duty point and no `/duty`. Their work pays them; the salary of a deckhand and of a courier is now 50, that of someone without
  a job, so that waiting pays nothing more. The job center no longer tells them to type `/duty`.
- `xel_shops`: dealerships sell 187 vehicles instead of 48: every car, motorcycle, bicycle and van the core knows by name, with
  supercars as a category of their own (`super`). Boats, aircraft, buses, trucks and the vehicles of police and rescue stay
  out. A server that changed its `vehicles.luau` keeps its own list.
- `xel_clothing`: about 7,400 pieces in the shop instead of 4,000, and socks and gloves have a place and a price of their own
  (`prices.socks`, `prices.gloves`). A configuration without them keeps working: socks cost what `face` does, gloves what
  `wrist` does.

- `xel_character`: the police and the ambulance wear a uniform on duty, and have their own clothes back after. A line in the job
  menu takes it off or puts it on. `uniforms` in its configuration has one for each job.
- `xel_character`: barbers and tattoo parlours, with `/place add barber <name>` and `/place add tattoo <name>`. They open the
  character screen with only what they change, and one pays for what is new (`shops` in its configuration). While hair, a beard or
  make-up is chosen, the hat, mask and glasses are off.
- `xel_character`: 3,300 more clothes to choose from, and socks. All but two have their picture.
- `xel_trunk`: a trunk goes with its vehicle. When it is driven away while someone has it open, it closes; before, they could go on
  taking and putting things from where it had stood. A glovebox no longer closes on the road. For scripts: `object` in the options
  of `player:openStash`.
- `xel_school`: a check point of the driving test only counts for who drove there. A changed game could put its car at each one and
  have the licence in seconds.
- `xel_robbery`: a changed game can no longer send the police from one empty field to the next. Away from every shop of the city,
  a character begins one robbery an hour (`native.elsewhere`). At the city's 450 or so shops and banks nothing changes.
- `xel_character`: `/uniform <job> [grade]` puts together what a job wears on duty, on the character screen. Any job can have one, and
  another from a higher grade. It is kept through restarts; `/uniform <job> [grade] off` forgets it.
- Fixed: with two items of the same weapon in the pockets, both were marked as out when one was taken out. Only the
  one used is now (else the first).
- Another resource can draw the inventory: `call("xel_core", "inventoryScreen", "my_inventory")` in the player's game.
  What is in it, and every rule about it, stays XEL's. When that resource stops, XEL's own inventory is back by itself.
- New resource, `xel_decor`, for platform build 197 and later: map icons from the owner's own PNG pictures, and objects around a place
  from map files. Both are chosen in `/place`: **Map icon**, then **Your own pictures**, and the new line **Decor**
  (`/place set <number> decor stall`). A paw and a music note, a shop counter, a market stall, an office desk and a workshop
  come with it. `node tools/model.mjs <name>` gives the number of an object of the game, as a map file wants it.
- New resource, `xel_doors`: `/door` in front of a door of the city locks it, for everyone, and a menu says who opens it: jobs and gangs from a
  grade, an item as its key, a code. Two leaves can be one lock, and a door can lock itself after a while. `/doors` lists them.
  It needs `empty_world = true` in `server.toml` ([`xel_doors`](docs/addons/xel_doors.md)).
- For scripts: `call("xel_core", "placeOffers", ...)` on the server and `iconMarks` in the game let another resource bring
  icons and decors of its own.
- Docs: the pictures taken in the game are gone from the README and the pages.
- `xel_fuel`: the tank is the game's own. The game burns the fuel and its pumps fill it, for the character's money, with
  `block_shops = false`; the level is kept with the vehicle ([`native`](docs/addons/xel_fuel.md#the-games-own-pumps)). `native = false` counts the
  way driven, as before.
- The speedometer reads the game's own gauge in the player's game, with or without `xel_fuel`. `vehicleHud` takes `fuel = "game"` to go back to it.
- Food and drink taken from the shelves of the game's stores count for hunger and thirst, on the released platform build too: what costs $12 or
  less there counts when it is paid ([`needs.game.bought`](docs/xel_core/configuration/main.md#needs)).
- Someone who is down can be picked up and carried, with the game's own key and gestures (platform build 198 and later;
  [`death.carry`](docs/xel_core/configuration/main.md#death)). The platform keeps them down now, so they lie there as a body for everyone.
- Fixed: someone who left while down and came back was down only once their own game said so. The server decides.
- `tools/character-photos.mjs`: takes the pictures of the character screen in the game, for new clothes and hairstyles
  ([how](docs/dev/character-photos.md)).
- A bat or a crowbar thrown with the game's own throw leaves the pockets with `weapons.wheel = false` too, the default: one could throw it again and
  again. The game's own key picks it up again.
- Fixed: who sat in a vehicle beside something on the ground was offered to pick it up, and the key did nothing.

## 1.1.2 - 2026-12-22

Texts only: XEL works as in 1.1.1.

- The documentation speaks of "the platform" for the multiplayer server XEL runs on, and no longer says where to get it: it is a separate
  project. Messages to players say "the multiplayer client". The names the platform itself gives to its events and page helpers stay.
- Docs: the two pages about moving scripts from another framework are gone. The table of `xel_core`'s functions for other resources is in
  [Writing a script](docs/getting-started/scripting.md#without-the-sdk).
- Tests: the suites read `SERVER_PROGRAM` and `SERVER_RESOURCES`. The test player is built with your own copy of the platform's source, and no
  server suite runs on GitHub any more ([testing](docs/dev/testing.md)).

## 1.1.1 - 2026-12-22

- `xel_fishing`: the game's own fishing counts. Cast the rod anywhere there is water: the fish you hold up goes in your
  pockets as what it is, and a fish market buys it. 43 more kinds, each with its price. New resource `xel_catch`: **copy it
  too**. `game = nil` in the configuration turns it off.
- Fixed: on a server whose disk is slow for a moment, the platform gives up a read that waited 5 seconds, and the core took
  that for an answer: someone coming in just then stayed at the door. The read is asked again, three times.
- `xel_jobs`, `/search`: someone who is neither in handcuffs, tied up nor on the ground is asked first, and may refuse. Before,
  the police emptied anyone's pockets without a word. `search.consent = false` brings that back.
- `xel_jobs`: the police armoury hands each character at most three times what one may carry of each thing in 12 hours
  (`limit` in a list of `armouries`). It was free and endless: take, put away, take again. The ambulance has no limit
  unless you give it one.
- Fixed: someone in handcuffs (or tied up) could leave with `/logout`, or vanish by having their game say it was in story
  mode; the same in a fight or on the ground for story mode. Both now wait until it is over.
- Nobody stays in handcuffs for ever any more: with no police on duty within 60 m for 10 minutes they come off
  (`cuffs.alone` in `xel_jobs`), and `/uncuff` works for staff, from Moderator (`command.uncuff`), from anywhere.
- Fixed: the menus of a garage and of service vehicles, opened before going down or into handcuffs, still brought a vehicle out.
- For scripts: `call("xel_core", "held", source)` says why someone may not leave at will: `"down"`, `"cuffed"`, `"fight"` or nil.
- Fixed, `xel_grow`: "Sell everything" priced each stack as if it were sold alone, so 60 buds in 20 stacks brought 39 % more
  than in one. And another stack put in the slot while the bar ran, at a drying table or a mixer, gave its batch the purity
  and the effects of the first. Things that couldn't be saved as they were put down no longer count against their owner,
  and the last save before a stop holds more than 64 of them.
- `player:exchange` takes `metadata` beside a `slot` in `take`: exactly that stack, or `not_enough_items`.
- Fixed, `xel_robbery`: a changed game could be paid up to $2,000 in marked bills, again and again, for robberies of shops
  that don't exist. Paying the cash of the game's own robberies (`native.money`) is now **off by default**: on platform
  p11.202 it paid honest players nothing yet anyway. When it is on, `native.perHour` (4,000) bounds what one character is
  paid in an hour, kept through restarts. The police are still told of the game's robberies as before. **If you changed
  `xel_robbery/config.luau`, set `native.money = false` in your copy.**
- Fixed, updating with `tools/install.mjs`: a server set up by hand or from the ready-to-play pack kept its old files, all of
  them taken for the owner's ("63 files added, 0 updated"), and ended with two versions mixed. The installer now knows
  what each file was in every release (`tools/releases.json`), so only what you really changed stays yours. **If you updated
  to 1.1.0 that way, run the installer of this version: it puts everything right.** It also warns when code, not settings,
  differs, and lists `.new` files again until they are dealt with.
- The ready-to-play pack: unzipped over a server that has XEL already, it no longer replaces the database (the packs up to
  1.1.0 did, with an empty one: don't unzip those over a server) nor `server.toml`; `preparer.cmd` puts the city in
  place on a new server only, and there is a `preparer.sh` for Linux. The game's shops are open in it (`block_shops =
  false`), without which no robbery could happen.
- Docs: how to make a release; limits, installation and roadmap brought up to date with build 197.

## 1.1.0 - 2026-12-21
- Fixed: a vehicle bought at a dealership without a `vehiclespawn` place was made in front of the buyer, often indoors,
  where it could land on its roof. It now waits in the garage. Put a `vehiclespawn` place with the dealership's name
  down to keep the hand-over.
- A dealership can have two spawn spots: `/place add vehiclespawn dealer` gives one to the nearest dealership. A
  bought vehicle uses the first free one. `vehiclespawn` places made with `/place add` keep the way you face.
  `XEL.vehicles.takeOut` takes a list of `spots`.
- CI: the Windows `server` job may run 90 minutes (it was 45): the full list grew by about 18 minutes (`farm` alone about 9).


- Police alerts like a dispatch. `xel_jobs` raises alerts for the jobs on duty, for any resource
  (`call("xel_jobs", "alert", {...})`), and the robberies' alarm now goes through it. Each officer on duty sees a zone on
  the map and the minimap, its icon and a ring of points around it, that flashes for the first minute, and is asked
  *Alarm: hold-up at Grove St. shop. Respond? [Y] yes / [N] no* (English and French). Y sets their GPS route there
  (`map.waypoint`) and tells the others on duty who responds; N or no answer in 20 s puts it away. One question at a
  time each, the others wait their turn; the keys do nothing while typing or in a menu. All of it works on platform
  p11.202: the flashing is XEL's own (marks put on and off). The platform draws no filled circle yet, so the ring stands in;
  `dispatch.alerts.buildFlash` is for a platform build whose map marks blink by themselves. Without `xel_jobs`, or with
  `dispatch = false` in `xel_robbery`, the robbery's mark as before. Not tried in the game yet.

- Fixed: on the list of characters, the game's own camera could stay behind the player's default character, waiting
  out of the picture, instead of showing the character pointed at; seen on platform builds 201 and 202 when the scene was
  far from where the player joined. The move there was refused at first (right after joining the game takes none),
  and XEL took a move that ended high above the place as there; and the still camera XEL set could be taken back by
  the game as the move ended, while the platform still said it was held. Now a move counts only once they stand at the
  place (not above it), refused moves are asked again less and less often, the scene's camera is checked where the
  player sees through it and set again when it is elsewhere (another resource's camera, the creator's, is left
  alone), and the server's log says "scene ready ... the camera on them" only once it is. The player's own character
  is also hidden on their own screen while the characters are shown as people, where the platform has `ped.hide`, and
  seen again as they press Play. After Play they go where the character was saved, as before: what looked like
  landing "beside" was the move from where they waited, a few metres away. The lines the game sends to the server's
  log at the same moment go as one line, so none is dropped. The test in `tests/client_cases.luau` covers a refused
  move, one given up in the sky and a camera taken back. Not tried in the game yet.

- Guns: the game's 55, by their maker's name, are items (`config/guns.luau`), in the gun shop by sort and in the police armoury. Platform p11.201 can put
  two of them in a hand; the others wait for its next version and show by themselves then.
  There, every way a gun is handed over, the wheel too, sends the list of those guns that its game asks for.
- Rounds are items, twelve kinds. Used, they go into the gun in the hand. What is left in it is kept with the character.
- Throwables (molotov, sticky bomb, frag and flash grenades) are one throw for each item. Used, one comes to the hand and
  the item stays: the game holds as many as the pockets do, kept so when more are picked up or some given away, and each
  one thrown leaves the pockets. Before, using one took the item at once, the game gave as many as it liked, and one put
  away without being thrown was lost.
- More pictures in the inventory: the duffel bag has its own (no longer the evidence bag's), and so do revolvers,
  submachine guns, shotguns, sniper rifles, launchers, the stun gun, shotgun shells, rockets, the gold bar (no longer
  ore), jewels, the casino chip, chemicals, seeds, plant pots and fertiliser. `icons.js` picks them by the item's name.
- CI: a pull request runs only the server suites of the resources it touches (`tools/ci-suites.mjs`, tested by
  `tests/ci-suites.test.mjs`), none for documentation or pictures alone, everything when the core, the SDK, the test
  player or the workflow change. Every suite runs on `main`, on tags and releases, and by hand (*Run workflow*).
- `xel_robbery`: robberies are the game's own. A robbery in one of the game's shops is one of XEL's, at the nearest
  place or, with none near (`native.anywhere`), at that shop as a `store`: the police on duty get the alarm and a mark,
  the shop a cooldown kept through restarts. The cash the game gives the robber there is paid in **marked bills**, a new
  item (`markedbills`, one for each dollar, bought by a fence for dirty money), checked on the server (a robbery under
  way there with them in it, near, up to `native.max`, at most `native.reports` claims in 10 s), and the game's own cash
  is taken back. The money needs the platform after p11.202 (`money_changed`, `wallet.add`); on p11.202 the police are told
  and nothing is paid. `nativeRobbery`'s `"loot"` pays marked bills too (`native.pay = "dirty"` for dirty money).
  XEL's own scripted hold-ups (the prompt, aiming at XEL's clerk, spots) are off by default: `holdups = true` brings
  them back. A robbery of the game's that XEL refuses (too few police, the cooldown, a gun not theirs...) goes on in the
  game: the robber is told once why, and that nothing taken there will be worth anything; it stays refused while it
  lasts, the police aren't told, and its cash is never paid and is taken back. Server needs `ambient = true` and
  `block_shops = false`. English and French. With thanks to
  GuttaPaidInFull, whose #45 showed the way. Not tried in the game yet.

- Characters: **Change look** in the list of characters (or Space) plays one and opens `xel_character`'s screen once
  they stand in the city, one time: a face of their own changed, or made in place of a ready-made look. A new character
  chooses **Make my own** or **Ready-made**. `xel_character`'s `everyone = true` has every new character make their own
  face, and sends those with a ready-made look to the screen once.
- `/ui` takes tabs of other resources: `call("xel_core", "screenOptions", owner, title, fields)`, with numbers and
  switches, and `screenChosen` when the player changes them. What they chose is kept with the rest of their screen.
- CI: a pull request runs only the fast `scripts` job and the `plan`, which lists the server suites of what it touches
  (`tools/ci-suites.mjs`, tested by `tests/ci-suites.test.mjs`); the author runs them locally before merging with
  `node tools/ci-suites.mjs --run --base origin/dev-server` (`--run --full` for all). The Windows `server` job runs every
  suite on `main`, on tags and releases, and by hand (*Run workflow*), and the full list now includes `farm`, `grow`,
  `lab`, `grow_use`, `casino`, `mechanic`, `school`, `dealer` and `fleet`.
  [What runs when](docs/dev/testing.md#what-runs-when).
- `xel_grow`: players can take what they make. Weed, coke, meth and pills are used from the inventory: a short bar, then
  health and armour at once, health back for a while, the screen's colour, stamina and walking pace; meth ends with a
  crash. Each dose leaves toxicity that goes down with time; another product soon after counts more, and too much is an
  overdose (they go down as from any death). A dose goes with the stack's purity (stronger, longer, less toxic when
  pure) and with its mixed effects: glowing or dreamy give their own colour, sharp tires less, heavy walks slower, and so
  on (`Config.felt`). New settings `Config.use`, `Config.doses`, `Config.felt`, gestures `smoke` and `swallow`; English
  and French. Use & effects from #46 by BlackPhantomm. Not tried in the game yet.

- `xel_landmarks`: no pink icons at the edge of the small map by default. Before, the nearest of each kind stayed there however
  far away, and every petrol station and car customs shop stayed pinned. Now `always` is `0` and no kind sets its own: icons
  show only when close, and on the big map as before. A player can still pick **Always** for a kind in `/ui`, and a server can
  set `always` again. The test `tests/landmarks_cases.luau` covers both.

- Fixed: no **Hold up** prompt and nothing on aiming at a store's clerk, on platform p11.202 (build 197). There the
  game can say whom a player aims at (`peds.aimed`), so `xel_robbery` hid its own prompt near any place with a person and
  left it to aiming; but the clerk behind a shop's counter is often the game's own, not the one XEL put there, and
  aiming at it said nothing. XEL's prompt now shows near a place with a weapon in hand on every build and in both modes.
  Threatening the game's own clerk in one of the game's shops holds up the nearest place too, on a platform build that shares
  those robberies (the robbery event, heard in the robber's game, then every check on the server). A `robbery` place put
  down with `/place add` reaches players' games within 5 seconds (15 before). Not tried in the game yet.

- Fixed: a weapon picked up in the world could be kept and used, seen in the game: the gun of a police officer a player
  fought went into the weapon wheel, not the pockets, and fired. XEL took off only weapons it had given, and only those of
  its own list. Now any weapon in the hand that no item in the pockets backs is taken off at once, out of the wheel too
  where the game lets it, again each time it is picked, and the player reads "Only weapons in your pockets can be used
  here" (English and French). With the wheel on or off. XEL's own stay: what is in the pockets, a thrown one, the spare it
  hands over to empty a hand. New settings: `weapons.strip` (on), `weapons.keep` for something of the game's that should
  stay, and `weapons.gameActions`, the game's own pickup and hand-over switched off at the source on a platform build after
  build 196 (`interaction.block`). [The docs](docs/xel_core/interaction.md#the-games-and-the-platforms-own-interactions-with-players)
  say which prompts on other players are the platform's or the game's, and what turns them off.

- Handcuffs hold fully, and have gestures. In the game a cuffed player could still punch and grab. Now `xel_jobs` keeps
  more of the game's controls from them: its light and heavy punches and block, its actions on the person they look at,
  picking up, the use button, the next weapon, cover and sprint, under 16 blocks on build 196. After p11.201 it also
  switches off the game's own interactions (`interaction.block`): restrain, lift, rob, loot and others. The server stops
  relying on their game: the core cancels every hit by someone with the `cuffed` mark (handcuffs or a rope), except a
  car's, and empties their hand when the mark comes. With `cuffs.anims`, a cuffed player on foot takes a pose. It stays
  while they are led, and stops in a car, on the ground and when freed. The officer plays a short gesture to cuff,
  uncuff, put in or take out. The clips are in the new `Config.gestures`. They come from the public list of the game's
  clips and have not been seen with handcuffs in the game: the default pose is hands up, as no hands-behind-the-back pose
  is known. New settings `cuffs.freeze` and `cuffs.anims` (both `true`). Not tried in the game yet.
- `/noclip` for staff (admin) is back: fly through everything, again to stop. Turned off in the air, they fall (a long
  fall kills; `/revive` yourself). Its speeds are a setting (`noclip`). If the game stops moving them while it is on
  (Space or Ctrl held 6 s for nothing), it goes off by itself, tells them and writes a line in the staff log, instead of
  leaving them held in the air. Each on and off is in the staff log. English and French. The platform's noclip reads the
  letters W A S D, so on an AZERTY keyboard forward is the key marked W (in the limits).
- `xel_robbery`: every hold-up that doesn't begin says why. A knife or a bat ("That won't scare anyone"), a gun whose
  item isn't in the pockets ("That gun isn't yours"), a place that can't be held up, a player in a car or cuffed, the
  database not ready, someone from afar joining a robbery under way: before, all of these said nothing, or only "You
  need a gun in your hand". The police refusal says how many are on duty and needed, the cooldown how many minutes are
  left, the gun refusals which guns do it. On build 196 and older, where aiming at the clerk can't be heard, the
  prompt **Hold up** shows for any weapon in hand and within `start` metres (8), not only for a pistol or rifle at 3
  metres. A player's game that missed the settings (the resource restarted while they played) asks for them again, so
  the prompt no longer stays away until they reconnect. A "Why nothing happens" list in the
  [documentation](docs/addons/xel_robbery.md#why-nothing-happens). English and French.
- Every source file under `resources/`, `tools/` and `tests/` now carries a one-line header with XEL's origin and licence
  (LGPL-3.0-or-later), the generators write it into the files they make, and a new `NOTICE` explains in plain words what
  the licence asks when XEL is shared or sold. `node tools/check-docs.mjs` fails on a source file without the header. The README and the docs home page say that XEL is free and where to
  get it.
- Hunger and thirst can kill by default: `needs.least` is now `0` (it was 30), so at zero they lose health until they go
  down, like any other death. Set `least = 30` to keep the old limit. A config that already has `least` keeps its value.
- The duffel bag holds more than the pockets: 40 slots and 50 kg (it was 20 and 25 kg, less than the pockets' 30 and
  30 kg). A bag already holding things keeps them; the new room shows once it is opened. A server that set its own `holds`
  on the item keeps its own numbers.
- The SDK asks the core straight through the platform's calls between resources (`provide`/`call`, build 196 and later)
  instead of an event and a reply event. A call the core can answer at once (most of them, for a connected player)
  returns on the same line, without sleeping; one that waits for the database or a player's game answers by event as
  before. `XEL.*` is unchanged for scripts: same answers, same reasons, same errors. The events stay for an older
  platform build or core, for more than 8 calls inside each other, and for an answer too big for a call, which the core sends
  again by event rather than run the method twice. The player object already has the new values when a call returns, and
  `xel:playerUpdated` now carries a number so that an older value coming by event never replaces a newer one. Copies of
  the SDK from before keep working with this core, and this SDK with an older core. Run `node tools/sdk.mjs` on your own
  resources to take it.
- `xel_banking`: `gameAtms` (off by default) opens the cash machine menu at the game's own cash machines, with no place
  to put down. The player's game finds the one they stand at (the platform's `atm.near`, build 197 and later) and the
  server checks they stand near it; it still only moves their own money, up to `atmLimit`. Switch the game's own
  machines off with `block_atms`. Part 5 of the [native bridge](docs/dev/native-bridge.md).
- `xel_loading`: with no clip and no song, the screen goes by itself once the game is ready, so it no longer shows
  "Ready" and "Enter" for that moment. With a clip or a song they stay, as Enter is how the player goes in.
- Docs: a [roadmap](docs/roadmap.md): 1.1 soon, then 2.0 with exports and no SDK copy in each resource.
- **F5 opens the actions menu, F6 the job menu.** The actions menu, titled "Actions", has what anyone can do whatever their
  job (`XEL.registerAction` with `everyone = true`: take the bag of `xel_bag`, the plant or station here of `xel_grow`);
  the job menu has only the lines of one's job, on duty, as before. Nobody gets a job menu titled "Unemployed" any more.
  New setting `keys.actions` (`"f5"`), and `keys.jobmenu` is `"f6"`; `""` turns either off, `pad.actions` is there for a
  controller. An older `config.luau` that still says `jobmenu = "f5"` gets one menu with both on F5, as before: set
  `jobmenu = "f6"` to split them. With `Config.interaction = "menus"` each line goes to its menu the same way. English and
  French.
- Five phone items besides `phone`: `phone_pro`, `phone_classic`, `phone_edge`, `phone_slim` and `phone_blue`, in English
  and French, for sale next to the phone and shown on the ground as their own model. They are phones like the plain one;
  a phone resource can make the one carried the phone that comes out of the pocket, and the one others see in the hand,
  on a platform build with `phone.model`.
- Fixed: with `weapons.wheel`, the bat still didn't come back after a pistol was given over it (seen in the game after the
  fix below). Taken back, the spare weapon XEL uses to empty the hand left the wheel but stayed in the hand until it was put
  away, and that only happened after XEL had stopped waiting for bare hands. XEL now puts the spare away itself at once,
  then the bat comes back.
- Fixed: with `weapons.wheel`, a bat in the hand didn't come back after a pistol was given (`giveitem`), and the player was
  told "That isn't in your pockets any more." The spare weapon XEL hands over for a moment to empty the hand was still in it,
  as their game is slow to take it away: XEL now waits for bare hands before the bat comes back (still never over another
  weapon), and a spare it gave itself is no stray weapon, so it is put away again without that warning.
- `xel_grow`: the camping stove, seen in the game. Its prompt said "Use the bench": it says "Use the stove" now (each lab
  station has its own `prompt` text). The game's prompt on its small model showed only with the camera close, and its key
  did nothing: the stove has XEL's prompt and key instead (`gamePrompt = false`, for any station). English and French.
- Garages open at once. The list of a person's vehicles is read from the database once, then kept in memory and changed with
  each vehicle: a read waits for every save asked before it, so on a busy server, or one far from its database, each
  menu of `xel_garage` (and anything that asks `player:getVehicles`) used to wait for all of them.
- Fixed: with `weapons.wheel`, a bat (or another `melee` weapon) in the hand could still fall to the ground when another weapon
  came, such as one given with `giveitem`, and using it again then gave a second one while the first lay there. XEL now goes by
  its own mark, not only by what the player's game says is in the hand: a melee weapon it gave is put back in the pockets
  before anything else comes, comes back after only to bare hands, and used again while marked as out it is put away, never
  given twice. The fishing rod is `melee` too: it fell at the player's feet when they joined, as the wheel was filled.
- `xel_grow`: the models of a plant, seen in the game. The dead plant (`veg_debris_cannabis_01`) showed nothing: a cut
  branch now. The ripe plant was the smallest of the three and the first stage the tallest: the order is turned round, so
  it grows from a small plant to one in flower. The empty pot is a terracotta one, no longer a cooking pot.
- What lies on the ground is picked up with the game's own prompt on its object, as the game's own things are: with a
  platform build after p11.201, `xel_ground` makes each pile a real object (`prop.place`) in its own world, with the words of
  the key on it, and XEL's prompt is left out there (back with `interaction = "menus"`, or on an older platform build, where
  `xel_ground` keeps its map files). The key now takes **all** of a pile at once, into the bag the player carries as far
  as it goes, the rest into the pockets; if it doesn't all fit, nothing is taken and the pile opens as before. A bag lying
  there still asks whether to open it or take it. `Look through 3 things` is now `Pick up 3 things`.
- New resource `xel_robbery`: hold-ups of stores, pawn shops, jewellers and banks. A gun of one's own pointed at the clerk
  holds the place up (XEL's prompt where the game can't say it, or with `interaction = "menus"`); registers, cases, safes and
  a vault with a door timer are worked one at a time; the police on duty get the alarm and a mark on their map; the loot
  is dirty money and things a fence buys. Police on duty needed, a crew for banks, a cooldown per place kept through
  restarts; leaving the zone ends it. The `general` shops of `xel_shops` can be held up as they are. A hook,
  `nativeRobbery`, for a resource that passes on the game's own robberies. English and French.
- Places: `XEL.placePose` has the person of a place raise their hands, cower or stand again, and the `placeAimed` event
  says that a player points a gun at them (both need a platform build after build 196: `peds.act`, `peds.aimed`). A place type
  can be `quiet`: someone stands there, without a key.
- `xel_grow` makes coke, meth and pills. A chemistry bench or a camping stove cooks a recipe out of what a chemist
  (`lab_supplier`) sells, in steps that come due on the server's clock: the batch shows a sign, and the right line keeps it
  pure; a wrong one or a step let go costs purity. A mixer stirs an additive into any product (weed too): each additive
  turns some effects into others, then adds its own. Effects and purity are kept with the item (`mix`, `effects`,
  `purity`): identical products stack, and the buyer pays for both. Recipes, effects, additives and prices are all in the
  config. The inventory shows a product's effects.
- New resource `xel_grow`: cannabis grown as real objects in the world. A seed and a pot from the pockets put a plant in
  front of the player; it needs water and feed, grows on the server's clock (also with nobody near, and through restarts),
  shows its stage with another model of the game, and is harvested ripe for buds with a purity. A drying table, put down the
  same way, turns buds into weed of that purity; a buyer (`grow_buyer`) pays by purity, a supplier (`grow_supplier`) sells
  what it takes. Others may harvest a ripe plant (`steal`); the police seize plants and tables from their job menu or the
  object's own menu, and keep what was ripe as evidence. Limits per player, per area and for the server. The game's own
  prompt is on each object where the platform has it and `interaction` is `"native"`; else XEL's prompt. The job menu (F5)
  has **The plant or station here** for everyone. Each harvest or
  batch is marked before items move, with a receipt in the same step: a server killed in between neither gives twice nor
  loses. The models of the stages are in the config.
- `call("xel_core", "interaction")` says `"native"` or `"menus"`, for a resource that puts the game's own prompt on its
  objects. Items with a `purity` show it in the inventory.
- Taking a bag (`xel_bag`) is an action on the interaction layer too, **Take the bag**, for every character: on the game's own
  targeting, and as a line of the job menu (F5), which takes from the nearest one in reach who has a bag and can't stop it
  (hands up, tied, cuffed, down, or looking away). With `Config.interaction = "menus"` in `xel_core` the prompt of `xel_bag` is
  gone and the job menu is the way. For that, `XEL.registerAction` takes `everyone = true`: the action is every character's,
  whatever their job, grade or duty (the job menu opens for everyone while one exists), and `XEL.shared.config.interaction`
  says whether the owner chose `"native"` or `"menus"`.
- `xel_emotes` no longer raises an error twice a second on a platform build without `anim.playing`: it checks the function is there, as it
  does for `anim.play`. There the end of a gesture can't be seen, so it is told over at once, and the stop key still stops.
- Fixed: after `/takeout` (or the job menu's "Take out of the vehicle"), the person could stand more than 3 m from the
  officer, on the far side of the vehicle, so "Remove handcuffs" said "Nobody is close enough." and they stayed cuffed.
  Their game now sets them down a step from the officer, facing them, once they are out.
- The `search` icon, a magnifier, exists: the line "Open it" of a bag on the ground and "Look into" of `xel_dev` named it and had
  none. `node tools/check-docs.mjs` now fails when an `icon = "..."` in a script names a picture that doesn't exist.
- Fixed: `/putin` (and the job menu's line) could put someone on the roof of a two-seat car. It tried a back seat first,
  as `Config.seatOrder` says, and their game seated them in one the car has no room for. Only seats the vehicle has are
  tried now, and in one of fewer than three passenger seats the seat next to the driver comes first. The server's
  console says which seat was used, of how many.
- Fixed: the weapons of one character were still on the next one after a switch, a rejoin or a new look. The game hands a new body
  what the one before carried, a moment after it is made: what the character coming in doesn't have is now taken off as it comes in.
- `xel_core` stops the platform's `save`, `car`, `peds`, and `chat` beside `xel_chat`, when it starts and whenever one starts
  later, and says so in the console (`stockOff`, on by default). On a hosting panel, where `preparer.cmd` never ran, `save`
  sent new players straight into the world without making a character. It doesn't change their files, so it happens at
  every start; `autostart = false` or the panel's list of resources turns them off for good. With `stockOff = false`, a
  warning for each at every start instead.
- Nobody stays on the loading screen for good. If the game still isn't ready after `giveUp` seconds (90, in
  `xel_loading`'s config), the screen goes by itself, the mouse is the player's again, and they read that the server's XEL
  interface didn't start and to tell the staff (English and French). Their F9 console and the server's console say who
  and the likely cause: `xel_core` not running in their game, no answer from the server, its page never loaded, or no
  list of characters. A screen whose page showed but never answered no longer stays over the game after 20 seconds.
- `xel_core`'s page that doesn't answer in 20 seconds is said in the player's F9 console ("XEL's page did not load: check
  that resources/xel_core/ui/ ...") and once in the server's console with their name. The player reads it in the server's
  language. Once loaded, the page measures its own files against this version's sizes (`files.luau`, made by
  `node tools/files.mjs`), and the server's console names each that reached a game missing or short.
- No file of XEL is above 1,000,000 bytes any more, for hosting panels that refuse a bigger upload, some without a word:
  the map icons' picture (`blips.webp`, was 1,166,504 bytes) and the rims of `xel_mechanic` (1,003,402) are re-encoded at
  the same size in pixels. `node tools/check-docs.mjs` fails on a file above it.
- `xel_dev`'s live panel hides while a menu, a form or a page of XEL is open, and is back when it closes: both were drawn
  on the left of the screen and neither could be read. For it, a client script can now ask `call("xel_core", "menuOpen")`
  whether one is open.
- A dev mode, `/dev` or in `/admin`, for who makes the server (the permission `dev`: the owner): tests that scripts offer
  (`XEL.registerTest`), errors the moment they happen, scripts restarted from the game, gestures and clips by name, a live panel, and a
  character remembered before a test and put back after. With the new resources `xel_dev`, `xel_dev_list` and `xel_dev_tests`.
- Bags: an item with `holds`, such as the new `duffelbag`, has room of its own beside the pockets. It can be set down, looked into and
  taken, with everything in it, and still lies there after a restart. With the new resource `xel_bag` players take one from somebody with
  their hands up, tied up, cuffed or down, or pull it off from behind. It isn't seen on the back yet: platform p11.201 can't hang it there.
- Fixed: with `weapons.wheel`, a baseball bat given to a player fell to the ground, where anyone could take it, instead of
  going into the weapon wheel, and the player read "That isn't in your pockets any more." about a weapon they never had.
  In this game a weapon held in the hands (`melee` in `config/weapons.luau`: bat, golf club, sledgehammer, machete,
  crowbar) falls as soon as another comes to the hand, and XEL emptied the hand by handing over a spare one. Now a melee
  weapon isn't put in the wheel: it comes to the hand when its item is used, and back to the pockets when used again or
  before another weapon comes, and the hand is never emptied with a spare one over it. With a platform build after p11.201
  (`select_weapon`, and a player's game whose `weapon_ways` has `give` and `select`), weapons go into the wheel without
  coming to the hand, and the hand is emptied by choosing bare hands.
- `weapons.wheel` (off by default): what is in the pockets is in the game's weapon wheel, also after joining, and nothing else is.
- A weapon that was dropped, stolen or put away somewhere, and that the platform couldn't take out of the weapon wheel, such as a knife, leaves
  the hand as soon as it is picked there. Before, it could be held, though a hit with it did nothing.
- Actions of jobs are declared once with `XEL.registerAction` and shown by two front ends: the game's own targeting
  (hold Left Alt, look at someone or something, pick in the game's list) and the job menu (F5). `Config.interaction`
  chooses: `"native"` (default) uses the game's targeting where the platform has it, with the job menu as a shortcut, and the
  job menu alone on build 196; `"menus"` keeps the job menu, places and commands only. An action is done to a player, a
  car, a person of the server, every object of a model, a zone, or nobody. The server checks every pick again: job,
  grade, duty, and that what was picked is there and in reach. `XEL.removeAction` takes one away. The police, ambulance,
  taxi, bills and car dealer lines use it. `XEL.registerJobAction` works as before. The game's targeting has not been
  tried in the game yet: the build of the platform that has it is not out.
- The police can lead someone in handcuffs: **Escort** and **Stop escorting** in the job menu, or `/escort [player]`. They
  follow at the officer's side. The server decides who may lead whom and lets go by itself when they part (`escort.far`,
  10 m), either is down or in a vehicle, someone leaves, or the handcuffs come off; `/putin` lets go first. After build 196
  the platform's `attach_player` does it for every game; on build 196 the led person's game moves them a step from the officer
  ten times a second, so others see them slide rather than walk. Not watched in the game yet.
- **Put into the vehicle** from the job menu takes the nearest person on foot in handcuffs or down (the ambulance: anyone on
  foot), and **Take out of the vehicle** the nearest one in a vehicle. Before, both took whoever stood nearest, such as a
  colleague or a free bystander, and were refused.
- `/putin`: from platform build 196 the server finds a vehicle by where its game says it is, also one nobody has sat in since
  a restart of `xel_jobs` or the server; before, a car parked before a restart was "no vehicle here". Next to several, the one
  the officer last sat in. When it doesn't work the officer reads what is missing: no vehicle, the person too far from them
  or from the vehicle, no free seat. The person's game tries `Config.seatOrder`, then any free passenger seat.
- The police's job menu has **Fine** and no longer **Give a bill** too. `xel_bills` takes `menu = false` on a job of its
  `Config.jobs` to leave the line out of that job's menu; `/bill` still works for it. The other jobs keep the line.
- Fixed: hunger or thirst at zero never hurt anyone, and made an error each minute in their game. It does now, with `xel_vitals`, and more
  gently: `needs.hurt` is 5 percent each minute instead of 10, never below `needs.least` (30), and they are reminded every `needs.remind` minutes
  (10) instead of 3. **As it was meant before: `hurt = 10`, `least = 0`, `remind = 3`.**
- Fix: the dispatch's question (*Alarm: ... Respond? [Y] yes / [N] no*) no longer stays on screen for its 20 s once the
  officer answers, it is taken back, it times out or they go off duty. New for any resource: a notice sent with a `tag`
  can be closed early, `call("xel_core", "closeNotice", tag)` on the player's own game.
- Fix: a bat (or another melee weapon) thrown with the game's own throw could be had twice: the thrown one lay on the
  ground while its item still said **Out**; put away and used again, a second one came. With `weapons.wheel`, a melee
  weapon that leaves the hand without XEL (thrown, or dropped by the game) now leaves the pockets, and its item waits where
  it went: the thrower who picks the game's one up gets the item back with it, marked as in the hand, wherever it went and
  also when picked up at once; another player within 50 m of where it left the hand gets it (the item moves). Nobody within
  `weapons.thrownMinutes` (10): it lies there as an XEL pile. Aiming stays the game's with a melee weapon in the hand
  (keeping it from the game didn't stop the throw on p11.202, and took away melee lock-on).
- New `weapons.worldPickup` (`"xel"`): what a weapon of the game picked up in the world becomes. `"xel"` keeps today's rule
  (taken off, but for a weapon a player threw); `"melee"` makes a melee one an item of the pockets, with a serial; `"all"`
  guns too. `weapons.worldPickupMax` (5) a character in 10 minutes; each one goes in the staff log.

- New resource `xel_trunk`: the trunk and the glovebox of vehicles, as stashes of the core named after the plate
  (`trunk:<plate>`, `glovebox:<plate>`), so what is inside goes with the vehicle through garages, the impound, sales and
  restarts. The trunk from the back of the vehicle (**Open the trunk** on the game's targeting, **The trunk here** in the
  actions menu, `/trunk`), the glovebox from the front seats (**The glovebox**, `/glovebox`). Sizes by kind of vehicle (car,
  sports, SUV, van, bike, boat; none for bicycles and aircraft) and per model, in grams. Opened by the owner, who has a key
  (`xel_keys`), the police on duty and staff; others read *It's locked, and you have no key.* Vehicles without papers get one
  for as long as they exist, shut by the platform's lock. The boot opens in the game where the platform has `car.door`. English
  and French. `xel_keys` provides `hasKey` for it. Not tried in the game yet.

## 1.0.1 - 2026-12-20

- `xel_shops`: car dealers sell. A car dealer on duty, at the dealership or with **Sell a vehicle** in his job menu
  (F5), picks a vehicle and sells it to himself at the list price, or to the nearest person with a bill at a price he
  sets: a margin of the menu, another margin, or a price, from the list price (`minMargin`) to twice it (`maxMargin`).
  The buyer sees the price and pays in cash or by bank, or refuses; once paid the vehicle is theirs, in the dealership's
  garage and handed over there. The company gets the margin and its `share` of the list price, the seller
  `sellerShare` (20%) of that. Refused, unanswered or unpaid, nothing is made. Settings: `dealership.sale`.
- `/car`: staff have as many vehicles as they ask for, beside their own one: the one before stays, and a vehicle of theirs
  that somebody sits in no longer stops it ("You already have a vehicle out"). The game's server allows 16 things for one
  player. A player still takes out one vehicle of theirs at a time.
- `xel_bills`: a car dealer's bill goes up to $1,000,000 (`Config.jobs.cardealer.max`), not $20,000: the price of a car
  fits. **A server that kept its own `config.luau` of `xel_bills` must raise it there.**
- Handcuffs and ropes hold someone still, the way `/freeze` does: no walking, running, jumping, getting into a vehicle or
  fighting; they can look around. It follows the saved `cuffed` mark, so it is back after a rejoin and ends with `/uncuff`.
  It and `/freeze` don't free each other. `/putin` and `/takeout` work as before.
- Handcuffs go on and come off at once, without a bar: `cuffs.ms` is now `0`. More than `0` shows the bar as before.

- A job menu on **F5** (`keys.jobmenu`, `pad.jobmenu` for a controller): the actions of one's job without commands or player
  numbers, for whoever is on duty in a job that has some. An action done to someone is done to the nearest player; with nobody
  close enough, nothing happens. The police can handcuff, search, fine, give licences and put people in or out of a vehicle;
  the ambulance can revive, treat and do the same with vehicles; taxis have their calls; every job of `xel_bills` gives
  bills. The menu runs the same checks as the commands. Other resources add their own lines with `XEL.registerJobAction`.

- `/tpcoords`: staff go to coordinates. With X and Y alone the game finds the ground there; with Z too, they go to that height.
  It takes what `/coords` says as it is. Also in `/admin`, **Me**.
- Players choose which blips they see: the new **Map** tab of `/ui`, or `/blips`. Every kind of place on this server has a switch, and the
  map follows while they choose. It is kept for them. Other resources can put their own blips there (`blipKinds`).
- With the new resource `xel_landmarks`, the game's shops, petrol stations and the like are on the map, without its missions and
  houses. Petrol stations, car customs, stores, gun shops and car dealers show from the start, seven more kinds wait in the menu.
- `xel_farm`: starting a round together says what to do. Those near the one who starts (`crewCall`, 30 metres) who may do the
  job are told to press the key at the job's place and choose **Join** with the name, and for how long. That line comes first
  in the place's menu, with who is in and the time left, also in a menu that was open already, which before never showed
  it. The one who started sees how many joined and the time left; `/work` tells the others what they wait for. Someone who
  comes in a vehicle is told to get out, not that they can't.
- `xel_farm`: the work vehicle comes out only at a free spot of its job, never where someone stands or a vehicle is
  (`spotRoom`); before, it came out on top of them and could be lost. When every spot is taken, nothing starts and nothing
  is taken: they are told, and try again. A crew stays together for it.
- `xel_farm`: each step says whether it is done **on foot only**, **in a vehicle only**, or **both** (**On foot, in a
  vehicle** in its menu), checked by the server. Going somewhere stays both and the other kinds on foot: jobs saved or
  exported before don't change.
- `xel_farm`: no second mark on the ground at a point put down beside a place of the map (the job's start, another job's,
  a bank) rather than on it, nor at two points a hand apart. `XEL.getPlaces` gives `marked` for each place.

## 1.0.0 - 2026-12-20

For platform build 196 (p11.201): the character creator makes the player piece by piece (`skin.make`), places have a row in the list beside the map (`listed`), and gestures move.

- Every player can arrange their own screen, with `/ui` or the gear of their pockets: move and size the pockets, the trunk, the chosen item,
  the status bars, the money, the speedometer, the prompt and the messages, and choose how they look. Bars or rings, colours,
  when they show, km/h or mph. It is kept for them. `ui.customize = false` switches it off.
- What is dropped lies on the ground as a real object: the thing itself, or a small box. With the new resource `xel_ground`.
- Players can walk, run and jump while their inventory is open (`inventory.walk`).
- The view stays still while the inventory is open: the mouse doesn't turn it any more (`inventory.stillView`).
- A health bar of XEL's own, for who wants one in `/ui`, with the new resource `xel_vitals`.
- Things can be dropped on the ground, for anyone to pick up: **Drop** in the inventory, or a drag out of the window
  (`inventory.drop`). They lie there for 15 minutes.
- Nothing twice: whatever goes from one inventory to another is counted before and after, and undone if it doesn't add up. A
  weapon, or anything else with a slot of its own, has a number; a copy of it is taken away.
- A stash, or someone's pockets, closes when you walk away, go down or are cuffed. Until now it stayed open and went on
  showing what changed in it.
- What a script keeps on an item, the name of a stash and the citizen ID of someone searched are no longer sent to
  players' games, and a game that asks for too much at once is ignored.
- The inventory stands on the right of the screen, smaller, with a stash or a trunk over the pockets. `inventory.layout` has
  two others: `"belt"`, along the bottom, and `"sides"`, the one before.
- A weapon in hand is put away by using it again. Things beyond the size of a stash that was made smaller can be reached.
  Who stands near to be given something is always up to date.
- Fixed: the weight of a stack was shown times the number of items in it.
- Fixed: something put in an inventory that couldn't be read from the database was lost. It is refused now.
- Hunger or thirst at zero hurts: `needs.hurt` percent of their health each minute (10 by default) until they collapse. `needs.deadly` is now `true` by default; `false` keeps the warnings only. **A server that wants the old way sets `deadly = false`.**
- `xel_farm`: **Ground markers** in a job's menu of `/farm`, and **Ground marker** in a step's: a column, an arrow, a pink
  column or none, a colour and a size, saved with the job. What is left as usual follows the core's `markers` (a small
  blue column): the large column of before is gone. The names over the points are drawn by XEL's page in the hand of its
  prompt; the platform's labels only without it.
- `xel_farm`: one mark a point: none of the job's on top of the mark of its start or of a place of the map, and points
  at the same spot share one. A job's points other than its start show only to the people of a round; staff's view of
  them ends when `/farm` is closed.
- `xel_farm`: the work vehicle shows on the map of its crew (`blip_car`, its name), and goes from it with the vehicle. In
  a job for one job only, leaving that job or going off duty ends one's round: the vehicle goes and its deposit comes
  back, as with `/work`.
- Client: `call("xel_core", "worldLabels", name, list)` puts texts over points of the world, drawn by XEL's page and
  placed from `camera.get` each frame ([names over the world](docs/xel_core/client/functions.md#names-over-the-world)).
  `XEL.shared.config.markers` gives the server's marks of places to other resources.

- Character list: Enter plays the character that shows, the one under the mouse or in focus, in one press (it played
  the one chosen before when the mouse pointed at another). `tests/page.test.mjs` tries the page in a browser.

- `xel_school`: a driving test failed (too many faults, too slow, away too long) ends at once: after `test.leave` seconds
  the driver is put out of the vehicle the game's way and the vehicle is removed, even with them still at the wheel. They
  start again from the desk and pay again. A passed test does the same after 8 seconds.

- `xel_garage`: a vehicle paid for at the impound comes out at once at one of the impound's `vehiclespawn` spots (named
  like it, then `-2`, `-3`...). With several the player picks one, or leaves it in the garage; else the nearest free one
  (`spotRoom`). In `/place`, an impound is followed by where its vehicles appear.

- No more delivery points: a vehicle bought at a dealership is stored in a garage, the one the dealership's `garage`
  setting picks (a choice of the garages there are, in `/place`) or else the nearest one without a job, and the buyer is
  told which. The database makes the old `dealerdelivery` places garages (schema 6), none removed: one that had a
  garage's name gets the next free name, and its stored vehicles and nearby spawn spot follow it. **One in `config/places.luau` must be written `garage`.** A place setting
  whose help ends with a type in brackets, `"...: <garage>"`, is a choice of the places of that type.

- `/place`: whether someone stands at a place (as usual, nobody, someone) and their model, in the form of **Put one here**
  and **Change its settings**; an empty model is one of the new [`people`](docs/xel_core/configuration/main.md#people) of the
  config, the same at that place for everyone (`/place set <n> ped random`). **Where they stand**: on the point, or where
  the staff stand, facing their way, up to 30 metres off (setting `pedAt`); they move and turn with the place.
- `/place`: **Duplicate here** in each place's menu puts a copy where the staff stand and face, with its label and every
  setting; the short name is the next free number. The menu stays open, to walk to the next fuel pump and choose it again.
- A form taller than the screen (the `/place` form of a casino table) scrolls between its title and its buttons, which stay
  in sight: mouse wheel, arrows and controller go field by field. `?demo=longform` shows one.
- Jobs: `duty = false` in a job of `config/jobs.luau` (or `XEL.registerJob`) gives it no duty: its people are always on
  duty, for salaries and every resource; `/duty` says the job has none, `player:setDuty(false)` answers `no_duty`, and `/place`
  asks no duty point for it. A place type says it is a job's duty point with `duty = true`. Jobs keep their duty by default.
- The map shows every place up to `blips.max`, now 70 (it was 12, and never more than 20): the platform takes 100 marks from all
  resources. The 12 nearest keep their row in the list beside the map; the other resources of XEL keep room for 30. A build
  that takes 20 gets the 20 nearest.
- The HUD (hunger and thirst too) leaves from the frame the game's map or pause menu opens, and a change of the needs
  meanwhile no longer brings it back over them.
- A character comes into the game with empty hands: a weapon taken out before (a fishing rod too) is no longer put back in
  the hand after a rejoin or a change of character. Its item stays in the pockets.
- The job `dealer` is now `cardealer`. The database moves its people, company account, journal and places by itself
  (schema 5); `xel_bills` and `xel_jobcenter` move theirs. In `/place`, the car dealer's checklist has its showroom. **A server that changed `dealer` in its configs must rename it there too.**
- `xel_jobs`: service vehicles. At a `fleet` place, someone on duty takes one of their job's cars (`Config.fleet`, by grade); it
  comes out where the place's vehicles appear, belongs to nobody, and starts for them and colleagues on duty (`xel_keys`). It
  goes back at the place, off duty, when they leave, or after `fleet.alone` seconds with nobody in it.
- `/place` alone: a menu by what players know. Each job of the server with its checklist (duty, armoury, company office,
  its own garages: `Police  2/3`, MISSING where one is), each service (banks, garages and vehicles, shops...), and
  **What's missing** everywhere. **Put one here** fills in the job by itself, and leads through pairs: a garage then where its
  vehicles appear, a jail then its exit, a driving school then its start and each
  point of the way. Each place can have its own map icon (a name or a 0x code from the blips page, typed in) and colour, or none, and
  its own ground marker (kind, colour, size), or none. **Name on the map** is the first field, and a line of each place's menu. Who sees a place's icon: everyone, its job only (the usual with a `job`), or staff only. A type says where it goes with `group`, `need`, `jobs` and `next`.
  The usual ground marker is smaller (`markers.scale` 0.3).
- `xel_casino`: a casino as an activity. A cage for chips, European roulette at a shared table, blackjack for five, slot machines
  and a free wheel of fortune once a day, on screens of their own for mouse, keyboard and controller. Every draw is the server's,
  every game shows what the house keeps, bets survive a crash, and a daily limit of loss. An events company can own it: its account
  wins and loses, never below zero, and croupiers on duty run tables for a part.
- `xel_farm`: staff make jobs in the game with `/farm`, from steps (go, do, find, turn, load, unload, deliver, sell), for
  crews, with levels, a vehicle and its deposit, clothes; five templates: post, pizzas, a mine, the water company, baggage.
  `player:exchange` gives and takes items, money, data and a company's part in one step. A client script can show XEL's
  prompt and a task on the HUD (`prompt`, `task`), and ask for `vehicleModels` and a `gesture`.
- A speedometer in the HUD, beside the mini-map: speed, fuel with `xel_fuel`, lights, damage, and the way an owned vehicle has gone. Two
  looks and two places (`speedometer` in the configuration). `call("xel_core", "vehicleHud", source, values)` puts something of your own on it.
- `call("xel_core", "clearScreen", name, true)` from a client script: the HUD, the speedometer and the prompts go while a screen of your
  own is open. The character screen and the job sheet of mechanics use it.
- `xel_repair`: a new vehicle whose model has no glass somewhere isn't broken any more.
- The papers of a vehicle have an `odometer`, in metres.
- `Core.blips` has the shape
  `{families, list, byName}`: `/place` checks a typed icon with `Core.blips.byName`, and `blip_` may be left out
  of a typed name. A place's **Map icon** can now also be picked from the pictures, with the same picker as the staff's
  blips. On the map the staff's blips come first, then the nearest places up to `blips.max` (70), 100 in all at most;
  the 12 nearest of all keep their row in the list beside the map. Places made in `/place` go in the staff log.
- `xel_loading`: a loading screen while joining. XEL's logo, written as with a pen, or yours, until the game is ready;
  or a clip and a song of yours in a loop, with pause, mute and volume, until the player presses Enter. `show` chooses
  the logo, the clip or both; with a song, its waves move around the logo. `xel_core` leaves it the mouse while it
  shows, and says when the game is ready (`call("xel_core", "loadingScreen", up)`). The street isn't heard under the
  song: the camera waits high above it. On Enter the clip dissolves into the world seen from above, the music drifts
  off, and the camera comes down to the character in one shot. A clip of good quality goes in parts, a resource each,
  cut by `tools/loading-clip.mjs` and played without a seam. The documentation has a whole example of one of your own.
- `xel_emotes`: 1,982 gestures instead of 337: talking with the hands, greetings and other things two people do, sports,
  eating and drinking, machines, jobs, cars, drunk, hurt, scared, held up. The names you know haven't changed. Big groups
  open on their parts, a search takes several words, and a wave is done once instead of again and again. The names come
  from a public list: some 390 were tried in the game. They move on platform build 196.
- `xel_character`: the character screen. 213 faces, skin tones, hair, eyebrows, beards and their colours, make-up, body, tattoos and an
  outfit, chosen with the mouse from pictures. `/face` opens it again for staff.
- 558 styles of clothes with their colours, from the clothes shop, and a tab for hats, glasses, watches, jewellery and nails.
- Tattoos by part of the body, each with its picture. They turn to the side it is on, in light clothes, and dress again afterwards.
- The body has twelve measures for women and ten for men, each in steps from least to most.
- The clothes shop dresses people with a face of their own: on the character screen, at the shop's prices.
- A new look, "Your own face", first in the list. Players whose client can't make one don't see it.
- **Menus don't stop the player any more.** They walk, drive, look around, talk and write in the chat meanwhile; only the
  menu's own keys are kept from the game. `hold = true` in `player:menu` keeps them there with the mouse, as before. A menu
  of a place closes when they walk away from it (`near`, `reach`). Needs platform build 193.
- **One step back in menus:** Backspace, or B on a controller, goes to the menu before, on the row they came from. Escape
  closes everything. Scripts whose menus are in loops have it without a change; `back` is for the others.
  See [menus in menus](docs/xel_core/interface.md#menus-in-menus).
- Going back works in the garage's impound, the staff of a company and the jobs of `/admin` too.
- So do `/ads`, `/bills`, `/bugs`, `/id`, `/reports`, `/keys`, the pumps and the driving school. A form of the pump that is
  cancelled goes back to its menu.
- In a menu, which row one is on stands beside the title: the line at the bottom has room for three keys.
- An arrow held down in a menu goes on by itself.
- Fixed: the page could believe it had the keyboard and ignore the keys.
- Fixed: without the page, a script whose menu closed because the player went down waited for 15 minutes.
- Prompts and the death screen show the controller's button (`pad.*`) while a controller is in use, and the key
  again once the keyboard is used.
- The character list is a scene: someone choosing stands where the character in front was last, or at
  `characters.scene` (a rooftop; `/startspot` sets it in game) for a new player, under a still camera, behind a loading screen while they are moved. The character pointed at stands there
  as a person of its own (`peds.place`), so going through the list changes no model; Play changes it once.
- Playing the character in front is immediate. One who is somewhere else is reached through the clouds, with the
  game's own camera, instead of a black screen with a spinner. `characters.skyCamera = false`: a black screen.
- A character keeps the same clothes and face: the key of the look (`skin.preset`) is saved with them
  (`xel_characters.preset`) and given back on each spawn, in the list and with `/ped`.
- A new character picks a style and a person of that style, and spawns as that very person.
- `/logout` is never possible in a car or within `characters.fightSeconds` of a hit. A server can make it take
  `characters.logoutSeconds` standing still (a step stops it, `characters.logoutBar` shows it), and wait
  `characters.switchSeconds` before playing again.
- `player:progress` takes `stop`, a function: the bar goes at once when it gives true.
- Joining in a car: out of it first (`seat.leave`), as moves with the game's own car are cancelled.
- Joining is quicker and quiet: that move is one cut.
- `/wp`: staff go to the waypoint on their map. `/repair`: the vehicle they drive, as new.
- Blips in `/admin`: staff put marks on the map with the game's own icons, chosen by their pictures, in the game's
  colours, for everyone or one job. They show on the whole map and do nothing else. Scripts make the same with
  `mapOnly = true` in a place type, and a menu row can show a map icon (`blip`).
- The map takes 100 marks on platform build 195 (20 before): blips first, then the nearest places.
- `/admin` in parts: Me, Players, Vehicles, Map, World, Server and Other tools, each line with an icon and the parts
  with a word on what is in them. New in it: finding a player, the nearest first, money, pockets (take an item, empty
  them) and work of one player in parts of their own, a kick, vehicles chosen from a list or found by a word, spawn
  points, the time, weather, traffic and wanted levels for everyone, the staff log, and the staff commands of other
  resources.
- `/freeze` keeps someone where they stand, `/dm` sends them a word from the staff. Moderators have both.
- Answers to staff commands, and the staff log, are in the server's language.
- Fixed: announcements had "announce" for a title.
- The arrows choose a character as they go, and a click on the list counts as soon as it is pressed.
- Fixed: the people who stand at shops were missing after the character list.
- Fixed: a menu opened from the pockets was under them.
- With `characters.isolate`, a new player starts in a world of their own (`set_join_zone`), and joins the others only
  once their spawn is done: nobody sees them stand where the game put them, move or change their look.
- Fixed: after `restart xel_core` with only a setting of the server changed, players already there were left without their character, or with an old list, until they joined again.
- Documentation: 1,539 [blips](docs/xel_core/blips.md) of the game, each with its picture, 497 with their name, to search and copy, and why some shrink to a square when you zoom out.
- Fixed: a progress bar that began right after a choice in a menu left the mouse with the menu, and the player could not move until another one opened.
- Fixed: the person of a place could appear in the same spot as a player who stood right on it. They wait until the player steps aside.

New, on every version:

- `xel_mechanic`: the work of a mechanic. They take charge of the vehicle in the workshop, see its state, repair it, try paints and parts on
  it under a camera that turns around it, and show the client a quote. 248 colours, 495 rims, and 7,107 parts for 173 models. An owned vehicle keeps the result. Needs build 194.
- `call("xel_core", "holdLooks", object, on)`: while a script tries colours and parts on an owned vehicle, XEL doesn't keep them.
- `xel_id`: the ID card. Use the `idcard` item or type `/id` to look at yours or show it to someone close.
- `xel_radio`: the radio, in writing. `/radio 98.5` with the `radio` item, then `/rt` to speak. Frequencies 1 to 3.9 are kept for
  the police and the ambulance on duty.
- `xel_report`: `/report` asks the staff for help. `/reports` shows them who waits: go there, bring them, answer, close.
- `xel_bug`, for test servers: `/bug` reports a bug with what is needed to mend it, and the errors of every script, also in the
  players' games, are gathered in one list. `/bugs` shows it, `node tools/bugs.mjs` reads it.
- `xel_keys`: an owned vehicle starts only for its owner and for those who were lent a key (`/keys`). Lockpicks have a use.
- `xel_repair`: repair kits have a use, and mechanics have work: drivers stop at a workshop, a mechanic names a price, the company
  gets its share.
- `xel_fuel`: owned vehicles use fuel for the way they go, stop when the tank is empty, and are filled at pumps or from a jerrycan.

On every version of the platform:

- `xel_fishing`: a first honest job. Fishing spots and fish markets, both put down with `/place`. Prices go down a little
  when a lot is sold, and come back.
- `xel_delivery`: rounds of 3 to 6 parcels from a depot to the places that are on the map already, for anyone. Paid by the
  distance, against a deposit. `/delivery` says what is left.
- `xel_rope`: the `rope` item ties up someone who is down or agrees. `/untie` frees them, quicker with a knife, and `/struggle`
  is for the one who is tied. `cuffed` is then `"rope"` instead of `true`: the police free them with `/uncuff`.
- `xel_ads`: `/ad` puts a small ad in everyone's chat, for a price. `/announce` does it in the name of a company, which pays.
  `/ads` shows the last ones, and the staff can take one down there.
- `xel_dice`: `/roll 2d6` and `/coin`, drawn by the server and read by those nearby.
- `xel_jobs`: `/putin` and `/takeout`, for the police and the ambulance, put someone into a vehicle and take them out. Needs
  platform build 194 in the game of the person who is moved.
- `xel_bills`: `/bill` gives someone near you a bill for your company. They pay now or later, or refuse; `/bills` lists the unpaid
  ones, to pay or to cancel. A fine paid on the spot stays `/fine`.
- `xel_jobcenter`: a job center. Public jobs are taken at once, companies are applied to, and their boss answers with `/applications`.
  Two new public jobs, `fisher` and `courier`: their work fills the company account, and they can be given an owner later.
- `xel_jail`: `/jail` sends someone in handcuffs to a place of the type `jail` for some minutes. Only the time they play counts, and
  the server brings back whoever walks away. `/unjail` for the police and the staff, `/jailtime` for the prisoner.
- `xel_taxi`: `/taxi` calls a driver, `/fares` shows drivers who waits. The meter counts the way the server sees the vehicle go, and
  the customer pays at the end. With no customer around, drivers take fares between the places of the map, for less.

- The 12 nearest places have a row in the list beside the game's map (`blips.listed`).
- Places have a [colour](docs/xel_core/blips.md#colours) on the map: `colour` in `registerPlaceType`, or `/place set <number> colour green`.
  Banks are green and garages teal. Blips without a pin are no longer black. After build 194 of the platform.
- A speedometer in the HUD, beside the mini-map: speed, fuel with `xel_fuel`, lights, damage, and the way an owned vehicle has gone. Two
  looks and two places (`speedometer` in the configuration). `call("xel_core", "vehicleHud", source, values)` puts something of your own on it.
- The papers of a vehicle have an `odometer`, in metres.

New scripts for everyday roleplay, each in a folder of its own, to take or leave:

- `xel_id`: the ID card, drawn as a card with the character's face, and a paper for each licence. New characters are born with one.
- `xel_school`: a driving school. The theory test on a tablet, with 40 questions, then a driving test for cars, motorbikes and trucks.
- `xel_fuel`: tanks that driving empties, pumps and jerrycans, for any vehicle, stolen ones too.
- `xel_keys`: only those with a key start a vehicle, and keys can be lent.
- `xel_repair`: a repair kit for the road, and a workshop that pays the mechanics.
- `xel_radio`: a radio with frequencies, in the chat.
- `xel_delivery` and `xel_fishing`: two ways to earn a living that anyone can start.
- `xel_report`: players ask the staff for help, and the staff answer.
- `xel_bug`: for test servers, `/bug` keeps what is needed to fix a problem. `tools/bugs.mjs` reads them.
- `xel_ads` and `xel_dice`: adverts, dice and coins.

And in what was there:

- The creator: tattoos, each part of the body, every colour of a garment, and the clothes shop for characters made with it.
- The character list shows a character from the creator as they are.
- `/licence` knows `bike` and `truck`.

## 0.4.1

- An owned vehicle keeps its colour and its parts each time it comes out (platform build 193).
- Ready for PostgreSQL, for the version of the platform that will have it. Nothing changes on SQLite.

## 0.4.0

For platform build 193. On build 192 XEL works as before, without what is new there.

New with build 193:

- A weapon leaves the hand when its item leaves the pockets, and when the player changes character.
- Handcuffs keep the player from aiming and fighting, not only from using things. They can still walk, and chat.
- Places have a mark on the ground, and shops and dealerships someone who stands there. `/place` has a setting for who.
- `xel_clothing`: a clothes shop. About 4,000 pieces, tried on at once and paid at the end, for the new look "Your own clothes".
- `/dv` with a radius also takes the game's own traffic and parked cars away.
- Any resource can ask the core about a player with `call("xel_core", "getPlayer", source)`, without the SDK.

On every version of the platform:

- With the game's own map or menu open, the prompt of a place is gone and its key does nothing.
- The key of a place no longer sends the player running to the nearest wall: it is also the game's own for taking cover (needs build 193).
- `player:setModel(model)` gives a character another body.

## 0.3.1

Played through in the game with real key presses: characters, gestures, places, garage, chat, going down and the hospital.

- Menus and the inventory take the keyboard even when the browser hasn't got it, as forms already did.
- The key that opens the chat no longer lands in the line.
- The names of gestures are readable in the menu; "Hospital" has its name in French.

## 0.3.0

- **Gestures:** `xel_emotes`, 337 of them in a menu (`/emotes`), by name (`/e dance_rock_high`) or by a word. Eating and
  drinking have theirs, with the burger or the bottle in the hand.
- **Going down:** people stay on the ground, with XEL's own screen, until someone revives them or they choose the hospital. The
  game used to bring them back by itself after nine seconds. They can still write in the chat.
- **Garages:** a car goes at once, with whoever sits in it put down beside it.
- **Chat:** Ctrl+A, shift and arrows to choose a part of the line, Ctrl+C and Ctrl+X.
- **Names:** the 1,950 people and animals of the game with their hash, and `/ped` to look like one.
- Menus opened again after a choice keep their place (`at`).

## 0.2.0

What the first evening in the game asked for.

- **Menus for the staff:** `/admin`, and `/place` alone to put down, change, move and remove places without typing.
- **Vehicles:** `/car` brings any vehicle of the game; `/dv 10` clears all around you; storing or removing one puts the people
  in it down instead of waiting for them; a vehicle bought at a dealership is handed over on the spot.
- **Characters:** the look you choose is shown on your character at once; no two have the same name; Enter confirms the form;
  typing works on every opening.
- **Inventory:** what comes in and goes out shows at the bottom of the screen; weapons you had taken out are there again after
  coming back, and marked in your pockets.
- **HUD:** bosses see the company's money; your gang is under your job.
- **Chat:** held arrow keys go on by themselves, and Ctrl+V pastes.
- **Map:** the game's own icons, by name, for when the platform lets scripts choose them.
- `/kill`, `/openinv me`, and a call to 911 also reaches its caller when they are on duty.

## 0.1.0

The first version. For build 192 of the platform. Tested on a real server with scripted players, and played in the game
for the first time on 15 December 2026: see the status in the README for what is still to be tried.

- **Chat:** `xel_chat`, speech by distance under the character's name, typed without a click.
- **Core:** characters (several per player, with a look chosen from a list), cash, bank and dirty money with a list
  of movements, jobs, gangs, salaries, staff groups with permissions, items with slots, weight and metadata,
  stashes, weapons as items, vehicles with papers, hunger and thirst, going down and the hospital, places put down in
  game, the interface with a text version for games that can't show it, 31 commands, saving that survives a killed
  server.
- **SDK:** one file per resource, calls that wait for their answer, menus, forms and progress bars without HTML.
- **Resources:** `xel_chat`, `xel_banking`, `xel_garage`, `xel_shops`, `xel_society`, `xel_jobs`, and `xel_template` to start
  from.
- **Languages:** English and French.
- **Tools:** an installer that keeps your settings, tests on a real server, this documentation.
