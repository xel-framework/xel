-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- `Config.demo`: a feed with made-up posts, to see the screen. Nothing of it is kept, or seen by anyone else.

if not Config.demo then
	return
end

local function picture(name: string): string?
	local ok, key = pcall(phone.picture, name, PHONE_ICONS[name])
	return ok and type(key) == "string" and key or nil
end

local function posts()
	local taxi, cars, ads = picture("taxi"), picture("cars"), picture("ads")
	return {
		{ name = "@downtown.cab", avatar = taxi, picture = taxi, verified = true, caption = "Out all night. Two presses and we're there.",
			place = "Downtown", likes = 128, thread = { { name = "@lea", text = "Best driver in town" }, { name = "@marco", text = "Still waiting..." } } },
		{ name = "@marco", avatar = ads, picture = cars, caption = "New wheels. Who's up for a ride?", likes = 42, thread = { { name = "@lea", text = "Me!" } } },
		{ name = "@lea", avatar = cars, picture = ads, caption = "Selling my old bike, ask for the price", likes = 7 },
	}
end

local liked = {}

local function start()
	if not XEL.isLoaded() then
		return
	end
	local list = posts()
	PHONE_SCREENS.feed("demo", "Feed", list, function(action, post)
		if action == "like" and post then
			liked[post] = not liked[post]
			post.likes += liked[post] and 1 or -1
			PHONE_SCREENS.posts("demo", list)
		end
	end)
end

XEL.on("playerLoaded", start)
XEL.on("playerUnloaded", function()
	PHONE_SCREENS.close("demo")
end)
