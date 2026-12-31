-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The game's own way of asking: its button in the world ("F  Refuel") and its own list of choices, with our words. The
-- platform draws both (`ui.prompt`, `ui.list_menu`, after build 198); elsewhere the page has them. The game has one of
-- each for all resources: only the core asks for them.

GameMenu = {}

local ROWS = 12 -- the most the game's list takes
local WORDS = 100 -- bytes of a row; a prompt takes 60

local open = nil -- {def, map: row of the list -> row of the menu, at, told: the row the game was told last, count, answer, instead, since, done}

local function wanted(): boolean
	return Page.settings ~= nil and Page.settings.gameMenus == true
end

local function lists(): boolean
	return type(ui.list_menu) == "function" and type(ui.list_menu_highlight) == "function" and type(ui.list_menu_pressed) == "function"
end

local function cut(text: string, bytes: number): string
	text = text:gsub("%c", " ")
	if #text <= bytes then
		return text
	end
	local last = bytes
	while last > 0 and bit32.band(text:byte(last + 1), 0xC0) == 0x80 do
		last -= 1 -- not in the middle of a letter
	end
	return text:sub(1, last)
end

-- Whether the game's list draws it: its script said so (`game = true`), as the list shows the rows alone, without the
-- title, the subtitle and the line under a row, and what can't be chosen is left out. Too many rows, or none: the page.
function GameMenu.fits(def): boolean
	if def.game ~= true or def.hold == true or type(def.items) ~= "table" or not wanted() or not lists() then
		return false
	end
	local can = 0
	for _, item in def.items do
		can += if item.disabled then 0 else 1
	end
	return can >= 1 and can <= ROWS
end

-- A menu for the game's list with one row, and that one only to read ("None of your vehicles is here"): its words, for a
-- notice. Nil when there is something to look at.
function GameMenu.only(def): string?
	local item = type(def.items) == "table" and #def.items == 1 and def.items[1]
	if not item or not item.disabled or def.game ~= true or def.hold == true or not wanted() or not lists() then
		return nil
	end
	return tostring(item.label)
end

local function row_of(item): string
	if type(item.short) == "string" and item.short ~= "" then
		return cut(item.short, WORDS)
	end
	local right = item.right ~= nil and tostring(item.right) or ""
	return cut(tostring(item.label) .. (if right ~= "" then ` ({right})` else ""), WORDS)
end

-- The game keeps its own row, and passes over being told the one it was told last: another one first, only then.
local function hold_row()
	if open and open.count > 1 then
		if open.told == open.at then
			ui.list_menu_highlight(open.at % open.count + 1)
		end
		ui.list_menu_highlight(open.at)
		open.told = open.at
	end
end

-- `answer`: hears the row chosen (its place in def.items), "back" or false. `instead`: draws the menu another way, for a
-- build that says yes and then can't.
function GameMenu.open(def, answer, instead: () -> ()): boolean
	local rows, map, at = {}, {}, 1
	for i, item in def.items do
		if not item.disabled then
			table.insert(rows, row_of(item))
			table.insert(map, i)
			at = if i == def.at then #rows else at
		end
	end
	if ui.list_menu(rows, at) ~= true then
		return false
	end
	GameMenu.unprompt()
	open = { def = def, map = map, at = at, told = at, count = #rows, answer = answer, instead = instead, since = now() }
	return true
end

function GameMenu.close()
	if open then
		open = nil
		ui.list_menu()
	end
end

-- The menu on screen, as its script described it: until it is taken down, so that nothing shows between two menus.
function GameMenu.menuOpen()
	return open and open.def or nil
end

-- The row the game has lit, whatever moved it. Nil: a build that can't tell.
local function lit(): number?
	return type(ui.list_menu_row) == "function" and ui.list_menu_row() or nil
end

-- W and S, and a controller's left stick, move the game's own row, and no script hears of it. Where the game says which row
-- is lit, that is all there is to it. On a build that can't tell, what is lit would not be what is chosen: they are read
-- here, moved with, and the game's row is put on ours until a moment after (it flickers).
local DELAY, EVERY = 0.4, 0.12
local way, due, until_ = 0, 0, 0
local function leaning(): number
	local pad = type(input.pad) == "function" and input.pad() or nil
	local y = type(pad) == "table" and tonumber(pad.ly) or 0
	if input.down("s") or y < -0.4 then
		return 1
	elseif input.down("w") or input.down("z") or y > 0.4 then
		return -1
	end
	return 0
end

local function move(by: number)
	open.at = (open.at - 1 + by) % open.count + 1
	hold_row()
end

-- What the player sees is what is chosen.
local function chosen()
	return open.map[lit() or open.at] or open.map[open.at]
end

local function finish(value)
	local answer = open.answer
	open.done = true -- it stays in sight until the core takes it down: the next menu may come at once
	answer(value)
end

on("tick", function()
	if not open or open.done then
		return
	end
	if input.pressed("escape") then
		return finish(false) -- closes it all, as in the page's menus; the game's list doesn't know this key
	end
	local b, lean = ui.list_menu_pressed(), if lit() then 0 else leaning()
	if b == "gone" then
		-- At once: this build can't show it after all (it says no from then on). Later: another resource's list took its place.
		local instead, answer, young = open.instead, open.answer, now() - open.since < 1
		open = nil
		if young then
			return instead()
		end
		return answer(false)
	elseif b == "up" or b == "down" then
		if lit() then
			return -- the game has moved it
		end
		way, due = lean, now() + DELAY -- told of it after all: not twice
		return move(if b == "down" then 1 else -1)
	elseif b == "accept" then
		return finish(chosen())
	elseif b == "back" then
		return finish(if open.def.back then "back" else false)
	end
	if lean ~= way then
		way, due = lean, now() + DELAY
		if lean ~= 0 then
			move(lean)
		end
	elseif lean ~= 0 and now() >= due then
		due = now() + EVERY
		move(lean)
	end
	if lean ~= 0 then
		until_ = now() + 0.3
	end
	if now() < until_ then
		hold_row()
	end
end)

---------------------------------------------------------------------------
-- The game's button, with our words
---------------------------------------------------------------------------

local REACH = 1.5 -- the game shows it to who stands no further than this, turned to it
local STILL = 1.5 -- metres a second: slower than this a vehicle has stopped
local up = nil -- {text, at, point, riding}

local function position()
	local self = me()
	local p = self and player(self.id)
	return p and p.pos
end

local function riding(): boolean
	if type(seat) == "table" and type(seat.current) == "function" then
		return seat.current() ~= nil
	end
	return type(car) == "table" and type(car.model) == "function" and car.model() ~= nil
end

-- A place has a radius: its button stands on its mark, and shows once they are at it. Somebody has none, and may stand
-- behind a counter: theirs is as near to them as the game still shows it.
local function mark(at): boolean
	return tonumber(at.radius) ~= nil
end

-- How high it stands: at their chest, or where `at` says to the letter (`exact`: in an open boot), if that is within reach.
local function height(at, from): number
	return if at.exact and math.abs(at.z - from.z) <= 1 then at.z else from.z + 0.3
end

local function point_for(at, from)
	local away = XEL.distance(at, from)
	local x, y = at.x, at.y
	if away > REACH and not mark(at) then
		local share = 1.2 / away
		x, y = from.x + (at.x - from.x) * share, from.y + (at.y - from.y) * share
	end
	return { x = x, y = y, z = height(at, from) }
end

-- Shows it, or keeps it: false where the game can't, and the page's own is for the caller to draw. `at`: what it is
-- about; without one it stands in the corner of the screen, with another key. So it does in a vehicle: the key of the one
-- in the world is the game's own to get out with, and they couldn't any more.
function GameMenu.prompt(text: string, at): boolean
	if not wanted() or type(ui.prompt) ~= "function" or type(ui.prompt_pressed) ~= "function" then
		return false
	end
	local inside = riding()
	local from = at and not inside and position() or nil
	if up and up.text == text and up.at == at and up.riding == inside then
		if not from then
			return true
		end
		local fits = if mark(at) then math.abs(up.point.z - height(at, from)) <= 0.5 else XEL.distance(up.point, from) <= REACH + 0.2
		if fits and XEL.distance(up.was, at) <= 0.4 then
			return true
		end
	end
	if not up then
		ui.prompt_pressed() -- a press from before this one
	end
	local point = from and point_for(at, from) or nil
	local words = cut(text, 60)
	local ok = if point then ui.prompt(words, nil, point.x, point.y, point.z) else ui.prompt(words)
	if ok ~= true then
		GameMenu.unprompt()
		return false
	end
	up = { text = text, at = at, was = at and { x = at.x, y = at.y, z = at.z }, point = point, riding = inside }
	return true
end

function GameMenu.unprompt()
	if up then
		up = nil
		ui.prompt()
		ui.prompt_pressed() -- a press nobody waited for
	end
end

-- On a keyboard the key of the one in the world also gets into a vehicle, from any side of it and from metres away: one
-- press did both. The game sees to that for its own buttons, not for ours. So nobody gets in while ours is in reach, nor
-- just after a press, until what it opened has the keys. Not where a vehicle stands on the mark of a place, as one just
-- taken out of a garage may: they would never get into it.
local AFTER = 2 -- seconds
local held_till, looked, covered = 0, 0, false

-- Whether something that isn't the map stands on the mark.
local function on_it(point, from): boolean
	if now() - looked >= 0.3 then
		looked = now()
		local ok, hit
		if type(world) == "table" and type(world.raycast) == "function" then
			ok, hit = pcall(world.raycast, { x = point.x, y = point.y, z = from.z + 2.5 }, { x = point.x, y = point.y, z = from.z - 0.7 })
		end
		covered = ok == true and type(hit) == "table" and hit.entity ~= nil
	end
	return covered
end

on("tick", function()
	local keep = now() < held_till
	if not keep and up and up.point and not up.riding then
		local from = position()
		keep = from ~= nil and XEL.distance(up.point, from) <= REACH + 0.2 and not (mark(up.at) and on_it(up.point, from))
	end
	Body.block("prompt", { "enter" }, keep)
end)

-- In a vehicle its key is the handbrake too: it counts once the vehicle stands.
function GameMenu.promptPressed(): boolean
	if not up or ui.prompt_pressed() ~= true then
		return false
	end
	if up.riding and type(car.speed) == "function" then
		local speed = car.speed() -- the first of two: whether its engine runs comes after it
		return math.abs(speed or 0) <= STILL
	end
	if up.point then
		held_till = now() + AFTER
	end
	return true
end
