-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The owner's own pictures of items (server/images.luau), for our page and those of other resources that show items
-- (ui/pictures.js asks). They are in this game already, with the resource xel_images: nothing here goes over the network.

local version = os.time() -- goes up when a page has to ask again; not one it had before a restart
local seen = "" -- the pictures there were

local function file_of(name: any): string?
	local items = type(name) == "string" and XEL.shared and XEL.shared.items
	local item = type(items) == "table" and items[name]
	local file = type(item) == "table" and item.image
	return type(file) == "string" and file or nil
end

local function again()
	version += 1
	Page.send({ action = "pictures", version = version })
end

-- Which of these items have one: {name = file}; and the version of it all.
local function which(names)
	local files = {}
	for i, name in type(names) == "table" and names or {} do
		if type(i) == "number" and i <= 100 then
			files[name] = file_of(name)
		end
	end
	return files, version
end

-- One part of a file and how many there are; false when this game doesn't have it, nil when it can't be known now.
local function part(file, n)
	if type(file) ~= "string" or type(n) ~= "number" then
		return false
	end
	local text, parts = call("xel_images", "part", file, n)
	if type(text) == "string" then
		return text, parts
	end
	return if text == false then false else nil
end

local told = {}
local function bad(file)
	if type(file) == "string" and #file <= 80 and not told[file] then
		told[file] = true
		net.emit("xel:page:image", file)
	end
end

local function look()
	local list = {}
	for name, item in XEL.shared and type(XEL.shared.items) == "table" and XEL.shared.items or {} do
		if type(item) == "table" and item.image then
			table.insert(list, `{name}={item.image}`)
		end
	end
	table.sort(list)
	local now_ = table.concat(list, " ")
	if now_ ~= seen then
		seen = now_
		again()
	end
end
net.on("xel:client:load", look)
net.on("xel:client:shared", function(key)
	if key == "items" then
		look()
	end
end)

if type(provide) == "function" then
	provide("itemImages", which)
	provide("itemImage", part)
	provide("itemImageBad", bad)
	provide("itemImagesAgain", function()
		table.clear(told)
		again()
		return true
	end)
end

if type(RegisterNUICallback) == "function" then
	RegisterNUICallback("itemImages", function(data, cb)
		cb({ files = (which(type(data) == "table" and data.names)) })
	end)
	RegisterNUICallback("itemImage", function(data, cb)
		local text, parts = part(type(data) == "table" and data.file, type(data) == "table" and data.part)
		cb({ text = text, parts = parts })
	end)
	RegisterNUICallback("itemImageBad", function(data, cb)
		cb({ ok = true })
		bad(type(data) == "table" and data.file)
	end)
end
