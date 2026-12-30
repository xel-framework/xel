-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- One accessory on or off a body that stays (fit.luau), with a small stand-in of the game.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 print("ok    fit: " .. name) else failed += 1 print("FAIL  fit: " .. name .. "\n      " .. tostring(why)) end
end
local worn, asked, wants, busy, asks = {}, {}, {}, 0, 0
local slot_of = {}
skin = {
	outfit = function(look)
		assert(#look.items > 0, "no items")
		asks += 1
		if busy > 0 then busy -= 1 return false, "too fast: wait a moment between two looks" end
		wants = {}
		for _, item in look.items do
			wants[item] = true
			for other in worn do if slot_of[other] == slot_of[item] and other ~= item then worn[other] = nil end end
			worn[item] = true
		end
		return true
	end,
	outfit_done = function() return 1, 1 end,
	pieces = function()
		local list = {}
		for piece in worn do table.insert(list, { piece = piece .. ":0badcafe", clothes = true }) end
		return list, 0
	end,
	take_off = function(piece)
		if not worn[piece] then return false, "not worn" end
		if wants[piece] then return false, "a look asked for with skin.outfit has it: ask for one without it first" end
		worn[piece] = nil
		return true
	end,
}
local take_off = skin.take_off
local waited = 0
XEL = { wait = function(ms) waited += ms end }
LOAD()
local function pieces(part) local list = {} for _, o in Looks.m.parts[part] do table.insert(list, Pieces.hash(o)) end return list end
local hats, glasses = pieces("hat"), pieces("glasses")
local yes = function() return true end
local function start(extra)
	table.clear(worn) table.clear(wants) busy, asks, waited = 0, 0, 0
	Fit.forget()
	local look = Pieces.first("m")
	for part, piece in extra or {} do look[part] = piece end
	for part, piece in look do worn[piece] = true slot_of[piece] = part end
	for _, list in { hats, glasses } do for _, h in list do slot_of[h] = list == hats and "hat" or "glasses" end end
	return look
end
local function with(look, part, piece) local out = table.clone(look) out[part] = piece return out end

case("on, another in its place, and off again", function()
	local bare = start()
	local one = with(bare, "hat", hats[1])
	assert(Fit.change("m", bare, one, yes) and worn[hats[1]])
	local two = with(one, "hat", hats[2])
	assert(Fit.change("m", one, two, yes) and worn[hats[2]] and not worn[hats[1]])
	assert(Fit.change("m", two, bare, yes) and not worn[hats[2]], "still on")
	assert(worn[bare.shoes] and worn[bare.top], "undressed")
end)

case("one that came with the body comes off, and what was put on stays asked for", function()
	local look = start({ hat = hats[1] })
	local both = with(look, "glasses", glasses[1])
	assert(Fit.change("m", look, both, yes) and wants[glasses[1]] and not wants[hats[1]])
	assert(Fit.change("m", both, with(both, "hat", nil), yes) and not worn[hats[1]] and worn[glasses[1]] and wants[glasses[1]])
end)

case("one of another kind doesn't take its place by itself", function()
	local look = start({ hat = hats[1] })
	slot_of[hats[2]] = "helmet"
	assert(Fit.change("m", look, with(look, "hat", hats[2]), yes) and worn[hats[2]] and not worn[hats[1]], "both are on")
end)

case("busy for a moment: asked again; for long: no", function()
	local bare = start()
	busy = 2
	assert(Fit.change("m", bare, with(bare, "hat", hats[1]), yes) and asks == 3 and waited >= 600)
	bare = start()
	busy = 99
	assert(not Fit.change("m", bare, with(bare, "hat", hats[1]), yes) and asks < 12, `{asks} times`)
end)

case("one that never comes: a new body", function()
	local bare = start()
	local outfit = skin.outfit
	skin.outfit = function() return true end
	local done = Fit.change("m", bare, with(bare, "hat", hats[1]), yes)
	skin.outfit = outfit
	assert(not done, "said to be on")
	waited, asks = 0, 0
	skin.outfit = function() asks += 1 return false, hats[1] .. " is not clothing" end
	done = Fit.change("m", bare, with(bare, "hat", hats[1]), yes)
	skin.outfit = outfit
	assert(not done and asks == 1 and waited == 0, "asked again for nothing")
end)

case("anything but an accessory is for a new body, and so is what stopped being wanted", function()
	local bare = start()
	assert(not Fit.change("m", bare, with(bare, "top", "02544937"), yes) and asks == 0)
	assert(not Fit.change("m", bare, with(bare, "hat", hats[1]), function() return false end) and asks == 0)
end)

case("a platform that takes nothing off: on that way, off with a new body", function()
	skin.take_off = nil
	LOAD()
	local bare = start()
	local hat = with(bare, "hat", hats[1])
	assert(Fit.change("m", bare, hat, yes) and worn[hats[1]])
	assert(not Fit.change("m", hat, bare, yes))
	-- In the place of the one before: that way. Next to it: with a new body.
	assert(Fit.change("m", hat, with(hat, "hat", hats[2]), yes) and not worn[hats[1]])
	slot_of[hats[3]] = "helmet"
	assert(not Fit.change("m", with(hat, "hat", hats[2]), with(hat, "hat", hats[3]), yes), "two on the head")
	skin.take_off = take_off
end)

case("what a blow took off is told once, and only what was seen on them", function()
	local look = start({ hat = hats[1], glasses = glasses[1] })
	local had, missed = {}, {}
	worn[glasses[1]] = nil -- never came
	for _ = 1, 3 do assert(Fit.lost(look, had, missed) == nil) end
	worn[hats[1]] = nil
	assert(Fit.lost(look, had, missed) == nil, "at once")
	assert(Fit.lost(look, had, missed) == "hat")
	assert(Fit.lost(look, had, missed) == nil, "twice")
	look = start({ hat = hats[1] })
	had, missed = {}, {}
	Fit.lost(look, had, missed)
	table.clear(worn) -- a body that can't be read
	for _ = 1, 3 do assert(Fit.lost(look, had, missed) == nil) end
end)

print(`{passed} passed, {failed} failed`)
