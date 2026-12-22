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
				assert(not got[part], part .. " twice")
				got[part] = text:split("|")
			end
		end
		for part, list in Looks[sex].parts do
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
				local state = Looks[sex].states[hash]
				assert(part == "beardcolor" or table.find(sent, state and `{hash}:{state}` or hash), part .. " " .. hash)
				for _, under in Looks[sex].under do
					assert(table.find(sent, under), "no underwear with " .. hash)
				end
			end
		end
	end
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
			local pictures = sheet.count or choices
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

HOST.print(`\n{passed} passed, {failed} failed`)
