-- Saying hello, and keeping the HUD in step with the character.

-- Asked every few seconds until there is a character or a list to choose from: the
-- server may still be opening its database, or have trouble with it.
local settled = false
local function hello()
	if settled then
		return
	end
	local session = type(roster_session) == "function" and roster_session() or {}
	net.emit("xel:hello:player", session.mode == "story")
end

on("resource_started", hello)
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
-- The server side started again, and knows nobody yet.
net.on("xel:client:again", function()
	settled = false
	hello()
end)

local function hud_from(p)
	local self = me()
	return {
		visible = true,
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

-- Out of the way of the game's own map and menus.
set_interval(300, function()
	if XEL.player then
		Page.hud({ visible = not (type(IsTitleOverlayOpen) == "function" and IsTitleOverlayOpen()) })
	end
end)

-- A staff tool of another resource, chosen in /admin: run as if it had been typed. Only a
-- command's name comes; the command asks again who may use it.
net.on("xel:client:run", function(name)
	if type(name) == "string" and #name <= 32 and name:match("^[%w_%-]+$") and type(execute) == "function" then
		execute(name)
	end
end)

-- Held down: everything the HUD has, for a look.
on("tick", function()
	if Page.settings then
		local key = Page.settings.keys.hud
		Page.hud({ peek = XEL.player ~= nil and key ~= nil and key ~= "" and input.down(key) })
	end
end)

on("tick", function()
	if XEL.player and Page.settings and not Body.down and Page.pressed("inventory") and not Page.isOpen()
		and not (type(IsTitleOverlayOpen) == "function" and IsTitleOverlayOpen())
	then
		net.emit("xel:inv:open")
	end
end)
