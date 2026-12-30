-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The game's own words with the passers-by (Config.passersBy): aim at one with empty hands, and the game's buttons are there, to
-- greet, to taunt, to calm down. On the game's own people alone. The game has them on players too, who have the button of
-- client/people.luau: so they are kept from the game all the time, and let go only while it says the one aimed at is a passer-by.

local CLAIM = "passers"
local WORDS = { "INPUT_INTERACT_LOCKON_POS", "INPUT_INTERACT_LOCKON_NEG", "INPUT_INTERACT_LOCKON_NEG_ALTERNATE" }
-- Never let go: to rob someone at gunpoint, to sell a car to a fence. They pay the game's own money.
local NEVER = { "INPUT_INTERACT_LOCKON_Y", "INPUT_INTERACT_LOCKON_A", "INPUT_INTERACT_LOCKON_VEH" }
local BARE = "5595784f"

local can_block = type(input) == "table" and type(input.block) == "function"
local can_see = type(peds) == "table" and type(peds.focus) == "function" and type(weapon) == "table" and type(weapon.current) == "function"

local kept = {} -- control -> true: ours to give back
local function keep(controls, on_: boolean)
	for _, control in controls do
		if (kept[control] == true) ~= on_ and pcall(input.block, control, on_, CLAIM) then
			kept[control] = on_ or nil
		end
	end
end

-- Whether the one aimed at now is one of the game's own people or animals, alive, and this player may talk to them.
local function passer(): boolean
	if not can_see or not (Page.settings and Page.settings.passers == true) or not XEL.player then
		return false
	elseif Body.down or XEL.player.metadata.cuffed or weapon.current() ~= BARE then
		return false
	end
	local ok, who = pcall(peds.focus)
	return ok and type(who) == "table" and (who.kind == "person" or who.kind == "animal") and not who.dead
end

if can_block then
	keep(NEVER, true)
	keep(WORDS, true)
	on("tick", function()
		keep(WORDS, not passer())
	end)
end
