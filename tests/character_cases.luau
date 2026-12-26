-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- What xel_character sends its page: everything there is to choose, in messages the platform takes.
LOAD()
local passed, failed = 0, 0
local function test(name, fn)
	local ok, why = pcall(fn)
	if ok then
		passed += 1
	else
		failed += 1
	end
	HOST.print((ok and "ok    " or "FAIL  ") .. "character: " .. name .. (ok and "" or "\n      " .. tostring(why)))
end

local function names(sex)
	local out = { "face" }
	for part in Looks[sex].parts do
		table.insert(out, part)
	end
	return out
end

test("no message to the page is too long for the platform", function()
	for _, sex in { "m", "f" } do
		for _, parts in Pieces.stock(sex, names(sex)) do
			local size = 0
			for part, text in parts do
				size += #part + #text + 8
			end
			assert(size < 32 * 1024 - 512, `{sex}: {size} bytes`)
		end
	end
end)

test("every choice gets there, in its place", function()
	for _, sex in { "m", "f" } do
		local got = {}
		for _, parts in Pieces.stock(sex, names(sex)) do
			for part, text in parts do
				got[part] = got[part] or {} -- a part may come in several messages
				for _, choice in text:split("|") do
					table.insert(got[part], choice)
				end
			end
		end
		for part, list in Looks[sex].parts do
			got[part] = got[part] or {} -- a part that only street people have sends nothing without the setting `street`
			assert(#got[part] == #list, part)
			for i, option in list do
				assert(got[part][i]:sub(1, 8) == Pieces.hash(option), part .. i)
			end
		end
		assert(#got.face == #Looks[sex].faces, "faces")
	end
end)

test("what the server leaves out is not offered, and the others keep their place", function()
	local second = Pieces.hash(Looks.f.parts.top[2])
	local text = Pieces.stock("f", { "top" }, { [second] = true })[1].top:split("|")
	assert(text[2] == "" and text[3]:sub(1, 8) == Pieces.hash(Looks.f.parts.top[3]), text[2])
end)

test("a piece that can only be worn one way goes with it, and nobody is bare", function()
	for _, sex in { "m", "f" } do
		for part, list in Looks[sex].parts do
			for _, option in list do
				local hash = Pieces.hash(option)
				local sent = Pieces.list(sex, Pieces.checked(sex, { [part] = hash }))
				local state = Looks[sex].states[hash] or part == "bag" and Pieces.straps(sex, hash) and "9e0d4d5c" or nil
				assert(part == "beardcolor" or table.find(sent, state and `{hash}:{state}` or hash), part .. " " .. hash)
				for _, under in Looks[sex].under do
					assert(table.find(sent, under), "no underwear with " .. hash)
				end
			end
		end
	end
end)

test("a man without a beard says so, for the other games", function()
	local bare = Pieces.checked("m", {})
	bare.beard = nil
	assert(table.find(Pieces.list("m", bare), "88a9469c"), "nothing says he is shaven")
	bare.beard = Pieces.hash(Looks.m.parts.beard[1])
	assert(not table.find(Pieces.list("m", bare), "88a9469c"), "shaven and bearded")
	assert(not table.find(Pieces.list("f", Pieces.checked("f", {})), "88a9469c"), "a woman")
end)

test("a jacket that takes the place of a one-piece is worn without it, and the last choice stays", function()
	local jacket, dress = "2a91a8d5", Pieces.hash(Looks.f.parts.dress[1])
	local both = { jacket = jacket, dress = dress }
	assert(Pieces.checked("f", both, nil, "jacket").dress == nil, "the one-piece stayed")
	assert(Pieces.checked("f", both, nil, "dress").jacket == nil, "the jacket stayed")
	local kept = Pieces.checked("f", both)
	local sent = Pieces.list("f", kept)
	local legs = Looks.f.states[kept.legs]
	assert(kept.jacket and not kept.dress and table.find(sent, legs and `{kept.legs}:{legs}` or kept.legs), "nothing on the legs")
	local other = Pieces.checked("f", { jacket = Pieces.hash(Looks.f.parts.jacket[1]), dress = dress })
	assert(other.jacket and other.dress, "another jacket goes with it")
end)

test("a picture is only asked for where the sheet has one", function()
	for _, sex in { "m", "f" } do
		for part, sheet in Sheets[sex] do
			local choices = part == "face" and #Looks[sex].faces or Looks[sex].parts[part] and #Looks[sex].parts[part]
			assert(choices, part .. " has pictures and no choice")
			local pictures = sheet.count or sheet.more and sheet.more.from or choices
			for _, at in sheet.gaps or {} do
				assert(at >= 0 and at < pictures, `{sex} {part}: a gap at {at}, past the pictures`)
			end
			assert(pictures <= sheet.cols * sheet.rows, `{sex} {part}: {pictures} pictures on a sheet of {sheet.cols * sheet.rows}`)
			assert(pictures <= choices, `{sex} {part}: more pictures than choices`)
		end
	end
end)

test("socks are clothes: bought in the shop, taken off for the light clothes", function()
	assert(table.find(Pieces.garments, "socks"), "not sold")
	for _, sex in { "m", "f" } do
		local hash = Pieces.hash(Looks[sex].parts.socks[1])
		assert(Pieces.checked(sex, { socks = hash }).socks == hash, "not kept")
		assert(Pieces.light(sex, { socks = hash }).socks == nil, "still worn")
	end
end)

test("the fullest look there can be is still one the platform takes", function()
	for _, sex in { "m", "f" } do
		local look = Pieces.first(sex)
		for part, list in Looks[sex].parts do
			look[part] = part ~= "dress" and Pieces.hash(list[#list]) or nil
		end
		local n = #Pieces.list(sex, Pieces.checked(sex, look))
		assert(n > 50 and n <= 64, `{sex}: {n} pieces, 64 at most`)
	end
end)

test("vests, belts, badges, bags and grillz: sold, off for the light clothes, and all but the grillz off at work", function()
	for _, sex in { "m", "f" } do
		local look, had = Pieces.first(sex), {}
		for _, part in { "vest", "belt", "badge", "bag", "grillz" } do
			local list = Looks[sex].parts[part]
			if list then
				had[part] = Pieces.hash(list[1])
				look[part] = had[part]
				assert(table.find(Pieces.garments, part) and Pieces.optional(part), part .. " isn't sold, or can't be taken off")
			end
		end
		assert(had.vest and had.belt and had.bag and had.grillz, "a slot is empty")
		look = Pieces.checked(sex, look)
		local light, work = Pieces.light(sex, look), Pieces.uniform(look, { "24323a74" })
		for part, hash in had do
			assert(look[part] == hash and table.concat(Pieces.list(sex, look), " "):find(hash, 1, true), part .. " isn't worn")
			assert(light[part] == (part == "grillz" and hash or nil), part .. " in light clothes")
			assert(work[part] == (part == "grillz" and hash or nil), part .. " at work")
		end
	end
end)

test("a belt goes with a top that is tucked in, and comes off with any other", function()
	for _, sex in { "m", "f" } do
		local one, belt, tucked = Looks[sex], Pieces.hash(Looks[sex].parts.belt[1]), 0
		for state, tops in Kit[sex].tucked do
			for top in tops:gmatch("%x+") do
				local look = Pieces.checked(sex, { top = top, belt = belt })
				assert(look.top == top and look.belt == belt, `{sex} {top}: not both`)
				assert(table.find(Pieces.list(sex, look), `{top}:{state}`), `{sex} {top}: not tucked in`)
				look.belt = nil
				assert(one.states[top] == state or not table.find(Pieces.list(sex, look), `{top}:{state}`), `{sex} {top}: tucked in without a belt`)
				tucked += 1
			end
		end
		local others = 0
		for _, option in one.parts.top do
			local look = Pieces.checked(sex, { top = Pieces.hash(option), belt = belt })
			others += look.belt and 0 or 1
		end
		assert(tucked + others == #one.parts.top, `{sex}: {tucked} and {others} of {#one.parts.top}`)
		for hash in Kit[sex].loose:gmatch("%x+") do
			local look = Pieces.checked(sex, { top = hash, belt = belt })
			assert(look.top == hash and not look.belt, `{hash} with a belt`)
		end
		local dress = one.parts.dress and Pieces.hash(one.parts.dress[1])
		assert(not dress or not Pieces.checked(sex, { dress = dress, belt = belt }).belt, "a belt on a one-piece")
	end
end)

test("a belt with things on the hips comes off under a jacket and a long vest, one with a bag in front stays", function()
	for _, row in { { "m", "03b49e0f", "82e277db", "63eebfa8", "cca1dbf9" }, { "f", "bad36614", "a73a2055", "aa9decef", "6cd6bc55" } } do
		local sex, hips, front, short, long = table.unpack(row)
		local top = Kit[sex].tucked[sex == "m" and "8b3a54bc" or "cf0f312f"]:sub(1, 8)
		local function worn(belt, jacket, vest)
			return Pieces.checked(sex, { top = top, belt = belt, jacket = jacket, vest = vest }).belt
		end
		local jacket = Pieces.hash(Looks[sex].parts.jacket[1])
		assert(worn(hips) == hips and worn(hips, nil, short) == hips, `{sex}: refused with nothing over it`)
		assert(worn(hips, jacket) == nil and worn(hips, nil, long) == nil, `{sex}: it comes through`)
		assert(worn(front, jacket) == front and worn(front, nil, long) == front, `{sex}: refused for nothing`)
		for hash in (Kit[sex].hips .. " " .. Kit[sex].long .. " " .. Kit[sex].bulky):gmatch("%x+") do
			local known = false
			for _, part in { "belt", "vest", "top" } do
				for _, option in Looks[sex].parts[part] do known = known or option:find(hash, 1, true) ~= nil end
			end
			assert(known, `{sex}: {hash} is in no list`)
		end
	end
end)

test("what the game's own badge is under", function()
	for _, sex in { "m", "f" } do
		local badge, jacket, vest = Kit[sex].parts.badge[1], Pieces.hash(Looks[sex].parts.jacket[1]), Pieces.hash(Looks[sex].parts.vest[1])
		local thick, first = Kit[sex].thick:sub(1, 8), Pieces.first(sex).top
		assert(Pieces.pinned(sex, { top = first, badge = badge }) == nil and Pieces.pinned(sex, { top = thick, jacket = jacket }) == nil, "a shirt, and nobody's badge")
		assert(Pieces.pinned(sex, { top = first, badge = badge, jacket = jacket }) == "jacket" and Pieces.pinned(sex, { top = thick, badge = badge, vest = vest }) == "vest", "over it")
		assert(Pieces.pinned(sex, { top = thick, badge = badge }) == "top" and Pieces.pinned(sex, { top = thick, badge = badge, dress = "x" }) == nil, "a thick top")
		for hash in Kit[sex].thick:gmatch("%x+") do
			local known, last = false, nil
			for _, option in Looks[sex].parts.top do
				if option:sub(1, 8) == hash then known, last = true, option:sub(-8) end
			end
			assert(known and Pieces.pinned(sex, { top = last, badge = badge }) == "top", `{sex} {hash}: no such top, or not all its colours`)
		end
		local places = { jacket = Kit[sex].pin.jacket, vest = Kit[sex].pin.vest, top = Kit[sex].pin.top }
		for hash, at in Kit[sex].pin.vests do places[hash] = at end
		for on, at in places do
			assert(at.offset.y > 0.1 and at.offset.y < 0.26 and at.offset.z > 0, on)
		end
		-- A big body pushes it out, less on a jacket; a chest of its own takes most of that away.
		local parts, push = Looks[sex].parts, Kit[sex].push
		local function by(with) with.top, with.badge = first, badge return Pieces.push(sex, with) end
		local heavy, plain = Pieces.hash(parts.weight[#parts.weight]), Pieces.first(sex).weight
		assert(by({ vest = vest, weight = plain }) == 0 and by({ weight = heavy }) == 0, "somebody of middling build, and the game's own")
		assert(by({ vest = vest, weight = heavy }) > by({ jacket = jacket, weight = heavy }) and by({ jacket = jacket, weight = heavy }) > 0, "a heavy one")
		assert(by({ vest = vest, weight = heavy, chest = Pieces.hash(parts.chest[1]) }) < by({ vest = vest, weight = heavy }) / 2, "a chest of its own")
		for _, option in Looks[sex].parts.vest do
			for hash in option:gmatch("%x+") do
				local on = Pieces.spot(sex, { vest = hash, badge = badge, top = first })
				assert(on == hash and Pieces.spots[sex][hash] == Pieces.spots[sex][option:sub(1, 8)], `{sex} vest {hash}: no place of its own, or not the one of its style`)
			end
		end
		assert(Pieces.spot(sex, { vest = "00000001", badge = badge }) == "vest" and Pieces.spot(sex, { jacket = jacket, badge = badge }) == "jacket" and Pieces.spot(sex, { vest = vest }) == nil, "one we don't know, a jacket, and no badge")
		for _, part in { "weight", "muscle", "chest" } do
			for hash, metres in push[part] do
				local known = false
				for _, option in parts[part] do known = known or (type(option) == "table" and option[1] or option):find(hash, 1, true) ~= nil end
				assert(known and math.abs(metres) < 0.06, `{sex} {part} {hash}`)
			end
		end
	end
end)

test("the page marks the tops that go under a belt, and knows which of their colours don't", function()
	for _, sex in { "m", "f" } do
		local marked, colours = 0, 0
		for _, message in Pieces.stock(sex, { "top", "legs" }) do
			assert(not (message.legs or ""):find("tuck", 1, true), "trousers")
			for text in (message.top or ""):gmatch("[^|]+") do
				local ids, mark = text:match("^([%x ]+);;;(.*)$")
				if mark then
					marked += 1
					assert(mark:match("^tuck[%x ]*$"), mark)
				end
				for hash in (ids or text:match("^[%x ]+")):gmatch("%x+") do
					colours += 1
					local said = mark ~= nil and not mark:find(hash, 1, true)
					assert(said == Pieces.tucked(sex, { top = hash }), `{sex} {hash}: the page is told the other way round`)
				end
			end
		end
		assert(marked > 20 and colours > 100, `{sex}: {marked} of {colours}`)
	end
end)

test("the straps of a bag are as wide over a bulky top as over a jacket", function()
	local look = Pieces.checked("f", { top = "bf7e9978", bag = "47977d9f" })
	assert(table.find(Pieces.list("f", look), "47977d9f:79928467"), "they sink into it")
	look.top = "20616232"
	assert(table.find(Pieces.list("f", look), "47977d9f:9e0d4d5c"), "too wide over a shirt")
end)

test("the straps of a bag are wider over a jacket and a vest", function()
	for _, sex in { "m", "f" } do
		local parts = Looks[sex].parts
		for bag in Kit[sex].straps:gmatch("%x+") do
			assert(Pieces.checked(sex, { bag = bag }).bag == bag, bag .. " can't be chosen")
			local function worn(look)
				look.bag = bag
				return Pieces.list(sex, Pieces.checked(sex, look))
			end
			assert(table.find(worn({}), bag .. ":9e0d4d5c"), "not over a shirt")
			assert(table.find(worn({ jacket = Pieces.hash(parts.jacket[1]) }), bag .. ":79928467"), "not over a jacket")
			assert(table.find(worn({ vest = Pieces.hash(parts.vest[1]) }), bag .. ":79928467"), "not over a vest")
		end
	end
end)

test("a piece that needs somebody near says who, and is left out without them", function()
	for _, sex in { "m", "f" } do
		for hash, model in Kit[sex].near do
			local part
			for name, list in Looks[sex].parts do
				part = table.find(list, hash) and name or part
			end
			assert(part and #model == 16, hash .. " is no choice, or its owner no model")
			local look = Pieces.checked(sex, { [part] = hash })
			assert(look[part] == hash and table.find(Pieces.donors(sex, look), model), hash .. ": nobody is brought")
			assert(Pieces.without(sex, look, { [model] = true })[part] ~= hash, hash .. ": asked for without them")
		end
	end
end)

test("a uniform takes the place of their clothes, and only of these", function()
	local look = Pieces.first("m")
	look.watch = Pieces.hash(Looks.m.parts.watch[1])
	local top = look.top
	local at_work = Pieces.uniform(look, { "24323a74", "03b49e0f:1e2f0834" })
	assert(at_work.top == nil and at_work.shoes == nil and at_work.watch == look.watch and at_work.face == look.face, "not the uniform")
	assert(look.top == top, "their own clothes changed")
	local list = Pieces.list("m", at_work)
	assert(table.find(list, "03b49e0f:1e2f0834") and table.find(list, "24323a74") and not table.find(list, top), "not worn")
end)

test("nothing over the hair while it is chosen, and nothing lost", function()
	local look = Pieces.first("m")
	look.hat, look.glasses = Pieces.hash(Looks.m.parts.hat[1]), Pieces.hash(Looks.m.parts.glasses[1])
	local bare = Pieces.bare(look)
	assert(bare.hat == nil and bare.glasses == nil and bare.top == look.top and look.hat, "not bare")
end)

-- Every piece of the street people: sex, part, hash, state, model.
local function street(fn)
	for _, sex in { "m", "f" } do
		local people = Street[sex].donors:split("\n")
		for part, text in Street[sex] do
			for line in part ~= "donors" and text:gmatch("[^\n]+") or function() end do
				local donor = nil
				for word in line:gmatch("%S+") do
					if word:sub(1, 1) == "@" then
						donor = people[tonumber(word:sub(2))]
					else
						fn(sex, part, word:sub(1, 8), word:sub(10), donor)
					end
				end
			end
		end
	end
end

test("the street people's clothes: off unless the owner says so, and then each with who has it", function()
	local n, everybody, seen = 0, {}, {}
	for _, sex in { "m", "f" } do
		for part, list in Looks[sex].parts do
			for _, option in list do
				for hash in (type(option) == "table" and option[1] or option):gmatch("%x+") do
					everybody[hash] = true
				end
			end
		end
	end
	street(function(sex, part, hash, state, donor)
		n += 1
		assert(#hash == 8 and (state == "" or #state == 8) and (donor == nil or #donor == 16), hash)
		assert(not everybody[hash] and not seen[hash], hash .. " twice")
		assert(table.find(Pieces.garments, part) and Looks[sex].parts[part], part)
		seen[hash] = true
		if n % 7 == 0 then -- all of them would take a minute
			Pieces.street = false
			assert(Pieces.checked(sex, { [part] = hash })[part] ~= hash, "taken while off")
			Pieces.street = true
			local look = Pieces.checked(sex, { [part] = hash })
			assert(look[part] == hash and Pieces.donor(sex, part, hash) == donor, part .. hash)
			assert(Pieces.donors(sex, look)[1] == donor, "who has to be there")
			assert(table.find(Pieces.list(sex, look), state ~= "" and `{hash}:{state}` or hash), "not in the list")
			assert(#Pieces.donors(sex, Pieces.without(sex, look)) == 0, "still needs somebody")
		end
	end)
	Pieces.street = false
	assert(n > 10000, `{n} pieces`)
end)

test("without them, or without one who didn't come, everybody is whole and dressed", function()
	Pieces.street = true
	local some = {}
	street(function(sex, part, hash, _, donor)
		some[sex] = some[sex] or {}
		if donor and part ~= "dress" then
			some[sex][part] = some[sex][part] or hash
		end
	end)
	for _, sex in { "m", "f" } do
		local look = Pieces.checked(sex, some[sex])
		look.hair = Pieces.first(sex).hair
		local need = Pieces.donors(sex, look)
		assert(#need > 1 and #need <= 15, `{#need} people`)
		local bare = Pieces.without(sex, look)
		for _, part in { "top", "legs", "shoes" } do
			assert(bare[part] == Pieces.first(sex)[part], "no " .. part)
		end
		assert(not bare.jacket and not bare.hat and bare.hair == look.hair, "too much or too little left")
		local one = Pieces.without(sex, look, { [need[1]] = true })
		assert(one[Pieces.garments[1]] ~= look[Pieces.garments[1]] and #Pieces.donors(sex, one) == #need - 1, "not only theirs")
	end
	Pieces.street = false
	-- Kept from when it was on: the server reads it like anything it doesn't know.
	assert(Pieces.checked("m", some.m).top == Pieces.first("m").top, "a look from before")
	-- At work the clothes stay off.
	assert(Pieces.without("m", Pieces.uniform(some.m, { "24323a74" })).top == nil, "a top under the uniform")
end)

test("they come after the others, in messages of the right size, without who has them", function()
	Pieces.street = true
	for _, sex in { "m", "f" } do
		local got, now = {}, os.clock()
		local messages = Pieces.stock(sex, names(sex))
		local took = os.clock() - now
		for _, parts in messages do
			local size = 0
			for part, text in parts do
				size += #part + #text + 8
				got[part] = got[part] and got[part] .. "|" .. text or text
			end
			assert(size < 32 * 1024 - 512, `{size} bytes`)
		end
		local last, count = got.top:split("|"), 0
		assert(#last > #Looks[sex].parts.top and last[#Looks[sex].parts.top]:sub(1, 8) == Pieces.hash(Looks[sex].parts.top[#Looks[sex].parts.top]), "not after them")
		for _, line in Street[sex].top:split("\n") do
			count += line ~= "" and 1 or 0
		end
		assert(#last == #Looks[sex].parts.top + count and not got.top:find("[@:]"), "not all, or with who has them")
		assert(took < 0.05, `{took} s`) -- the game stops a script after a tenth
	end
	Pieces.street = false
end)

test("as many styles only the street people have as the page is sent, for their sheet of pictures", function()
	local function sent(sex, part)
		local texts = {}
		for _, message in Pieces.stock(sex, { part }) do
			table.insert(texts, message[part])
		end
		return #table.concat(texts, "|"):split("|")
	end
	for _, sex in { "m", "f" } do
		for _, part in { "top", "vest", "hat" } do
			Pieces.street = false
			local usual = #Looks[sex].parts[part]
			Pieces.street = true
			assert(sent(sex, part) == math.max(1, usual + Pieces.rare(sex, part)), `{sex} {part}`)
		end
	end
	Pieces.street = false
	assert(Pieces.rare("m", "donors") == 0 and Pieces.rare("m", "face") == 0, "no garments")
end)

test("the tattoos both bodies have follow those of each", function()
	for _, sex in { "m", "f" } do
		for part, list in Tattoos.parts do
			local all, sheet = Looks[sex].parts[part], Sheets[sex][part]
			local own = #all - #list
			assert(not sheet or sheet.count == own, `{sex} {part}: a picture that is not theirs`)
			assert(all[own + 1] == list[1] and all[#all] == list[#list], "not after them")
			local seen = {}
			for _, hash in all do
				assert(not seen[hash], `{hash} twice`)
				seen[hash] = true
			end
			local look = Pieces.first(sex)
			look[part] = list[1]
			assert(Pieces.checked(sex, look)[part] == list[1], "refused")
		end
	end
end)

test("trousers that are no longer sold give way to plain ones, and the rest of the look stays", function()
	local look = Pieces.first("f")
	local top = Looks.f.parts.top[3]:sub(1, 8)
	look.top = top
	for _, old in { "68aae0d2", "1e38a1be", "b6776ef6" } do
		look.legs = old
		local now = Pieces.checked("f", look)
		assert(now.legs == Pieces.first("f").legs and now.top == top, "still worn, or the top went too")
	end
end)

HOST.print(`\n{passed} passed, {failed} failed`)
