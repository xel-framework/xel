-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Pictures of items that are the owner's own: `image = "file.png"` on an item, or a line of `Config.itemImages`, and the file
-- in the resource xel_images. A file is looked at once, and an item says `image` to the players' games only when it is a
-- good one: they then take it from their own copy of xel_images, never from here.

local Images = {}
Core.images = Images

local AT_ONCE = 20 -- files looked at in one go: a server's disk can be slow
local wanted = {} -- item -> file
local good = {} -- file -> true, false (no good), nil (not looked at yet)
local reasons = {} -- file -> why it is no good
local said = {} -- item -> what was said about its picture: once
local reached = {} -- file -> true: said that it doesn't show in a player's game
local looking, looked = false, -math.huge -- since when they have been looked at

-- A plain name of a file, nothing else: no folder, no address.
function Images.plain(file: any): string?
	local ending = type(file) == "string" and #file <= 80 and not file:find("..", 1, true) and file:match("^[%w_-][%w_.-]*%.(%a+)$")
	ending = ending and ending:lower()
	return (ending == "png" or ending == "webp") and file or nil
end

-- Every item as its picture is known now; told only if that changed something.
local function settle()
	local changed = false
	for name, item in Core.shared.items do
		local file = wanted[name]
		local image = file and good[file] and file or nil
		if item.image ~= image then
			item.image, changed = image, true
		end
	end
	if changed then
		Core.registry.tell("items")
	end
end

local function say(name: string, about: string, text: string)
	if said[name] ~= about then
		said[name] = about
		print(`xel_core: the item {name} keeps its usual picture: {text}`)
	end
end

local look
local function later()
	if not looking then
		looking = true
		set_timeout(0, look)
	end
end

function look()
	looking, looked = false, now()
	local left = AT_ONCE
	for _, file in wanted do
		if good[file] == nil then
			if left == 0 then
				return later()
			end
			local fine, why = call("xel_images", "check", file)
			if fine == nil then
				return -- it isn't running, or not yet: it says so when it is
			end
			left -= 1
			good[file], reasons[file] = fine == true, tostring(why)
		end
	end
	for name, file in wanted do
		if not good[file] then
			say(name, file, `{file}: {reasons[file]}`)
		end
	end
	settle()
end

-- The picture for an item that is being registered: its file, or nil while that isn't known to be good.
function Images.of(name: string, given: any): string?
	local value = given
	if type(Config.itemImages) == "table" and Config.itemImages[name] ~= nil then
		value = Config.itemImages[name] -- the owner's word goes before a script's; false: the usual picture
	end
	local file = Images.plain(value)
	if value and not file then
		say(name, tostring(value), '`image` is the name of a .png or .webp file of resources/xel_images/images, such as "water.png"')
	end
	wanted[name] = file
	if file and good[file] == nil then
		later()
	end
	return file and good[file] and file or nil
end

-- xel_images started, maybe with other files.
provide("itemImagesAgain", function()
	table.clear(good)
	if now() - looked > 5 then
		table.clear(said) -- both start together with the server: once is enough
	end
	table.clear(reached)
	later()
	return true
end)

-- A picture that was good here and doesn't show in a player's game. A game can say anything: only a file in use, once each.
if type(net.limit) == "function" then
	net.limit("xel:page:image", 5, 60000)
end
net.on("xel:page:image", function(source, file)
	if type(source) ~= "number" or type(file) ~= "string" or not good[file] or reached[file] then
		return
	end
	reached[file] = true
	print(`xel_core: resources/xel_images/images/{file} doesn't show in a player's game: look at the capital letters of its name, and try saving it again`)
end)

-- What nobody else would say.
function Images.start()
	set_timeout(15000, function()
		local waits = 0
		for _, file in wanted do
			waits += good[file] == nil and 1 or 0
		end
		if waits > 0 then
			print(`xel_core: {waits} items have a picture of their own, but the resource xel_images isn't running: they keep the usual ones`)
		end
		for name in type(Config.itemImages) == "table" and Config.itemImages or {} do
			if not Core.shared.items[name] then
				print(`xel_core: Config.itemImages: there is no item called {name}`)
			end
		end
	end)
end
