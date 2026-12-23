-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- What the other files of this resource share, in one table.

Jobs = {}

local record = player -- the platform's player(id): elsewhere `player` is a character
local english = Config.text.en
-- The server's language, unless this config names another. Known once the core has
-- answered, so it is looked up each time.
local mine = setmetatable({}, {
	__index = function(_, key)
		return (Config.text[XEL.language(Config.locale)] or english)[key]
	end,
})

-- A line of Config.text, English where the translation lacks it.
local function say(key: string, values): string
	local text = mine[key] or english[key] or key
	if values then
		text = text:gsub("{(%w+)}", values)
	end
	return text
end
Jobs.say = say

-- What something of the config is called: Jobs.name("licences", "weapon").
function Jobs.name(kind: string, id): string
	return (mine[kind] and mine[kind][id]) or english[kind][id] or tostring(id)
end

function Jobs.item(name: string): string
	local item = XEL.shared.items[name]
	return item and item.label or name
end

-- The core's short reason, in words.
function Jobs.why(reason): string
	local code = tostring(reason)
	local list = mine.reasons or english.reasons
	local text = list[code] or english.reasons[code]
	if not text then
		print("refused: " .. code) -- one config.luau has no words for: the owner should see it
		text = list.other or english.reasons.other
	end
	return text
end

-- Still connected, and still playing this character.
function Jobs.here(player): boolean
	return player.source ~= nil and XEL.getPlayer(player.source) == player
end

-- In reach, and in the same world (zone).
function Jobs.close(player, target): boolean
	return table.find(XEL.nearbyPlayers(player.source, Config.reach), target) ~= nil
end

-- Whether `player` may do this to `target` now; tells them why not. Asked before a
-- wait and again after it: either of them may have moved, left, gone down or lost
-- the job in between. `kind` is the job's type; `target` may be left out.
function Jobs.can(player, kind: string, grade: number?, target): boolean
	if not Jobs.here(player) then
		return false
	end
	local no
	if player.job.type ~= kind then
		no = "notYourJob"
	elseif not player.job.onDuty then
		no = "offDuty"
	elseif player.job.grade.level < (grade or 0) then
		no = "lowGrade"
	elseif player.metadata.isDead or player.metadata.cuffed then
		no = "unable"
	elseif target and target ~= player and not Jobs.close(player, target) then
		no = "tooFar"
	end
	if no then
		player:notify(say(no), "error")
		return false
	end
	return true
end

-- The nearest other player within `reach` metres for whom `fits(player, other)` is true, as the
-- server sees where everyone stands; nil for nobody. For job menu lines that choose for themselves.
function Jobs.nearest(player, reach: number, fits)
	local here = record(player.source)
	local best, least = nil, math.huge
	for _, p in XEL.nearbyPlayers(player.source, reach) do
		local there = record(p.source)
		local d = here and here.pos and there and there.pos and XEL.distance(here.pos, there.pos) or math.huge
		if d < least and fits(player, p) then
			best, least = p, d
		end
	end
	return best
end

-- Runs `fn` unless the same thing is already under way: two officers can't fine one
-- person at once. Let go of even if `fn` fails. False when it was under way.
local busy = {}
function Jobs.once(key: string, fn): boolean
	if busy[key] then
		return false
	end
	busy[key] = true
	local ok, reason = pcall(fn)
	busy[key] = nil
	if not ok then
		error(reason, 0)
	end
	return true
end

-- "240 m to the north-east" of `from`, for someone who has to go there.
function Jobs.where(from, to): string
	local a = from.source and record(from.source)
	local b = to.source and record(to.source)
	if not a or not b or not a.pos or not b.pos or a.zone ~= b.zone then
		return say("whereUnknown")
	end
	local meters = XEL.distance(a.pos, b.pos)
	-- x grows to the east and y to the north. Clockwise from north, in eighths.
	local turn = math.deg(math.atan2(b.pos.x - a.pos.x, b.pos.y - a.pos.y))
	local eighth = math.floor(turn / 45 + 0.5) % 8 + 1
	return say("whereKnown", {
		distance = meters < 100 and math.floor(meters) or math.floor(meters / 10) * 10,
		direction = Jobs.name("directions", eighth),
	})
end

-- A gesture of Config.gestures on `player`'s own body, played by their game. Nothing with `cuffs.anims` false.
function Jobs.gesture(player, kind: string)
	local g = Config.cuffs.anims ~= false and Config.gestures and Config.gestures[kind]
	if type(g) == "table" and player.source then
		net.emit(player.source, "xel_jobs:gesture", { dict = g.dict, clip = g.clip, ms = g.ms })
	end
end

-- Whether the platform puts people in handcuffs from the server (`cuff`): police.luau does it then, and their game doesn't.
local by_server = type(cuff) == "function"

-- What a player's game needs for handcuffs, which it can't read from this config: whether the hold is full, whether
-- the game's own stance is used where there is one and who puts it on (`server`: we do, their game keeps its hands off),
-- and else the pose while in them (false for none).
function Jobs.cuffSettings()
	local anims = Config.cuffs.anims ~= false
	local pose = anims and Config.gestures and Config.gestures.cuffed
	return {
		freeze = Config.cuffs.freeze ~= false,
		game = anims and Config.cuffs.game ~= false,
		server = by_server,
		pose = type(pose) == "table" and { dict = pose.dict, clip = pose.clip } or false,
	}
end
