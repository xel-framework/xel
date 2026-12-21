-- Gestures, from config/anims.luau: players' games get the list, then are told which one.

local Anims = {}
Core.anims = Anims

local known = {} -- kind -> {dict, clip, ms, prop}

for kind, a in Config.anims or {} do
	if type(a) == "table" and type(a.dict) == "string" and type(a.clip) == "string" then
		known[kind] = { dict = a.dict, clip = a.clip, ms = a.ms, prop = a.prop, once = a.once == true or nil }
	else
		print(`config/anims.luau: "{kind}" needs a dict and a clip`)
	end
end

-- For the dev menu, which plays them one by one.
provide("gestures", function()
	return known
end)

function Anims.sendTo(source: number)
	net.emit(source, "xel:client:anims", known)
end

function Anims.play(source: number, kind: any): boolean
	if not known[kind] then
		return false
	end
	net.emit(source, "xel:body:anim", kind)
	return true
end
