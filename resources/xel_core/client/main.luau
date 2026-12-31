-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Saying hello, and keeping the HUD in step with the character.

-- Asked every few seconds until there is a character or a list to choose from: the
-- server may still be opening its database, or have trouble with it.
local settled = false
local function hello()
	if settled then
		return
	end
	local session = type(roster_session) == "function" and roster_session() or {}
	-- Whether this game gives a weapon without putting it in the hand, and empties a hand (the platform after p11.201).
	-- Only the platform's own weapons resource is told (`weapon_ways`); `weapon.carried`, which came right after, everyone sees.
	local ways = type(weapon) == "table" and type(weapon.carried) == "function"
	net.emit("xel:hello:player", session.mode == "story", ways, Platform.missing())
end

on("resource_started", function()
	Banner(XEL.version, false) -- a file, on the player's PC
	hello()
end)
set_interval(3000, hello)
net.on("xel:client:characters", function(message)
	settled = settled or message.open == true
end)
net.on("xel:client:load", function()
	settled = true
end)
net.on("xel:client:unload", function()
	settled = false
end)
-- The server side started again, and knows nobody yet. This side didn't when its files are the same: what was asked before
-- would stay on screen, with nobody to hear the answer.
net.on("xel:client:again", function()
	Page.dismiss()
	settled = false
	hello()
end)

-- The game's own map or pause menu is up: the HUD keeps out of its way.
local function overlay(): boolean
	return type(IsTitleOverlayOpen) == "function" and IsTitleOverlayOpen() == true
end

local function hud_from(p)
	local self = me()
	return {
		visible = not overlay(),
		id = self and self.id,
		fullname = p.fullname,
		job = p.job.label,
		grade = p.job.grade.label,
		onDuty = p.job.onDuty,
		gang = p.gang.name ~= "none" and p.gang.label or "",
		cash = p.money.cash,
		bank = p.money.bank,
		dirty = p.money.dirty,
		hunger = math.floor(tonumber(p.metadata.hunger) or 100),
		thirst = math.floor(tonumber(p.metadata.thirst) or 100),
	}
end

local zone = 0
local function follow()
	local p = XEL.player
	local wanted = tonumber(p.metadata.hudZone) or 0
	if wanted ~= zone and Page.settings then
		zone = wanted
		Page.init()
	end
	Page.hud(hud_from(p))
end
XEL.on("playerLoaded", follow)
XEL.on("playerUpdated", follow)
-- A boss sees what their company has; false: nothing to show.
net.on("xel:client:society", function(balance)
	Page.hud({ society = type(balance) == "number" and balance or false })
end)
XEL.on("playerUnloaded", function()
	Page.hud({ visible = false })
end)

-- Their health in percent, for a bar of our own (/ui), as the platform reads it (`health.get`). An older one tells it only to
-- resources of another kind: there, the resource xel_vitals asks, and says it here. Without either there is no such bar.
if type(health) == "table" and type(health.get) == "function" then
	set_interval(250, function()
		if XEL.player then
			local has, most = health.get()
			Page.hud({ health = has and most and most > 0 and math.clamp(math.floor(has / most * 100 + 0.5), 0, 100) or nil })
		end
	end)
elseif type(provide) == "function" then
	provide("vitals", function(values)
		local n = type(values) == "table" and tonumber(values.health)
		Page.hud({ health = n and n == n and math.clamp(math.floor(n + 0.5), 0, 100) or nil })
	end)
end

-- Out of the way of the game's own map and menus, from the frame they open (only a change is sent).
on("tick", function()
	if XEL.player then
		Page.hud({ visible = not overlay() })
	end
end)

-- A staff tool of another resource, chosen in /admin: run as if it had been typed. Only a
-- command's name comes; the command asks again who may use it.
net.on("xel:client:run", function(name)
	if type(name) == "string" and #name <= 32 and name:match("^[%w_%-]+$") and type(execute) == "function" then
		execute(name)
	end
end)

-- The job menu and the actions menu. Only that a key went down is sent: the server knows the job and whether there is
-- anything to show. One key for both (an older config): only the job menu's press, which then has both.
on("tick", function()
	if not (XEL.player and Page.settings and not Body.down) or People.on() then
		return -- the game's button on a person does it
	end
	local job, actions = Page.pressed("jobmenu"), Page.pressed("actions")
	if (job or actions) and not Page.isOpen() and not Page.clear() and not overlay() then
		net.emit(if job then "xel:jobmenu" else "xel:actions")
	end
end)

-- Held down: everything the HUD has, for a look.
on("tick", function()
	if Page.settings then
		local key = Page.settings.keys.hud
		-- Theirs is up: the player asked for a look, or the game had something to show.
		local theirs = Page.settings.hudWithGame ~= false and type(hud) == "table" and type(hud.visible) == "function" and hud.visible() == true
		Page.hud({ peek = XEL.player ~= nil and key ~= nil and key ~= "" and input.down(key), along = XEL.player ~= nil and theirs })
	end
end)

on("tick", function()
	-- Walking about with it, its keys are read here: the page has none.
	if Page.walks() then
		if Page.pressed("inventory") or input.pressed("escape") then
			Page.closeInventory()
		end
		return
	end
	-- Once clicked, the page hears the key too, and closes by it first: the same press doesn't open it again.
	if XEL.player and Page.settings and not Body.down and Page.pressed("inventory") and now() - Page.shutAt > 0.25 and not Page.isOpen() and not Page.clear()
		and not overlay()
	then
		net.emit("xel:inv:open")
	elseif Page.elsewhere() and Page.pressed("inventory") then
		Page.elsewhereKey()
	end
end)
