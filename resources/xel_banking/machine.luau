-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The game's own cash machine, its page "Transactions": the character's movements in place of the save's (the platform's
-- `atm.movements`). The page stays the game's. It only shows what the server says, asked for as they come to a machine and
-- after each movement made there.

if type(atm) ~= "table" or type(atm.movements) ~= "function" or type(atm.near) ~= "function" then
	return
end

local LONGEST = 34 -- letters of a movement's own words: the date has to fit too
local MOST = 1000000000 -- the page's own limit
local AGAIN = 3 -- seconds before they are asked for again

local near = false
local stale = true
local asked = -math.huge
local whose = nil -- the character the rows are of

local function cut(text: string, most: number): string
	local stop = utf8.len(text) and utf8.len(text) > most and utf8.offset(text, most) or nil
	return if stop then text:sub(1, stop - 1) .. "..." else text
end

local function show(list)
	local rows = {}
	for _, m in list do
		table.insert(rows, {
			label = `{cut(tostring(m.label), LONGEST)}  {m.date}`,
			amount = math.clamp(math.round(tonumber(m.amount) or 0), -MOST, MOST),
		})
	end
	pcall(atm.movements, rows)
end

local function ask()
	local me_ = XEL.player
	if not near or not stale or not me_ or now() - asked < AGAIN then
		return
	end
	asked, stale = now(), false
	local id = me_.citizenid
	XEL.callback("statement", function(list)
		if whose ~= id then
			return -- another character by now
		end
		if type(list) == "table" then
			show(list)
		else
			stale = true -- not answered: again in a moment
		end
	end)
end

-- Never the save's: empty until the server has said, and for whoever has no character.
local function begin(id: string?)
	whose, stale = id, true
	show({})
end

XEL.on("playerLoaded", function()
	begin(XEL.player and XEL.player.citizenid)
	ask()
end)
XEL.on("playerUnloaded", function()
	begin(nil)
end)
XEL.on("moneyChanged", function()
	stale = true
	ask()
end)

set_interval(500, function()
	local ok, machine = pcall(atm.near, 4)
	near = ok and type(machine) == "table"
	if whose == nil and XEL.isLoaded() and XEL.player then
		begin(XEL.player.citizenid) -- they were there before this script
	end
	ask()
end)
