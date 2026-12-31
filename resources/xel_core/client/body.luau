-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The character in the game: putting them where they were, as who they were, and
-- what happens when they go down.

Body = { down = false, native = false, placed = false, gen = 0 } -- native: the platform keeps them down

local has_health = type(health) == "table" and type(health.revive) == "function"
local respawn_at = nil -- when they may give up waiting

local function wait_for(check, seconds: number): boolean
	local till = now() + seconds
	while now() < till do
		if check() then
			return true
		end
		XEL.wait(250)
	end
	return false
end

-- What the move to the scene and the spawn did, in the server's window. The server keeps one
-- line every fifth of a second from each player: what is said together goes as one line.
local traced = {}
local function trace(text: string)
	table.insert(traced, text)
	if #traced > 1 then
		return -- on its way
	end
	set_timeout(250, function()
		local line = table.concat(traced, "; ")
		table.clear(traced)
		net.emit("xel:body:trace", line)
	end)
end

-- The game's own food and drink: the server decides what it gives (`needs.game`). Older platform build: it never comes.
on("item_consumed", function(kind, times)
	for _ = 1, math.clamp(tonumber(times) or 1, 1, 5) do
		net.emit("xel:body:consumed", kind)
	end
end)

local function here()
	local self = me()
	local p = self and player(self.id)
	return p and p.pos
end

-- Moves them to `at`, asking again when the platform refused (it says why on screen
-- only). True once they stand within a few metres of it.
-- `tries`: right after joining, the game refuses moves for a while (the character is
-- still held, the ground under it not loaded yet), so the first scene tries longer.
-- `still`: false once the move is no longer wanted (they pressed Play meanwhile).
local function sound(): boolean
	return type(car) == "table" and type(car.health) == "function" and car.health() ~= nil
end

-- Whether they sit in a car. `car.health` is nil on foot and in a wrecked one, `car.model` only on foot.
local can_sit = type(seat) == "table" and type(seat.current) == "function"
local function in_car(): boolean
	if can_sit then
		return seat.current() ~= nil
	end
	return type(car) == "table" and type(car.model) == "function" and car.model() ~= nil or sound()
end

-- Whether a move takes the car they sit in along. The platform cancels it without a word with a wreck, or with a car it
-- doesn't share (one of the street).
local function car_comes(): boolean
	local at = can_sit and seat.current()
	return not at or at.object ~= nil and sound()
end

-- Out of the car they sit in, first: the platform cancels a move with a car it doesn't
-- share at once (the game's own car from the save, where they may join). True once on foot.
local can_leave = type(seat) == "table" and type(seat.leave) == "function"
local function out_of_car(): boolean
	if not in_car() then
		return true
	end
	if not can_leave then
		return false
	end
	-- The game's own way out: a moment's animation, under the fade.
	local ok, why = seat.leave()
	if not ok then
		trace("getting out of the car: " .. tostring(why))
		return false
	end
	if wait_for(function()
		return not in_car()
	end, 6) then
		return true
	end
	trace("getting out of the car: still in it")
	return false
end

-- A move in one cut: never the game's sky camera (up, across, down, with its sound),
-- which only made the wait longer behind the loading screen. Older games ignore it.
-- `sky`: with that camera, for a trip seen from the clouds and no loading screen.
local function jump(x: number, y: number, z: number, sky: boolean?)
	if sky then
		teleport.to(x, y, z)
	else
		teleport.to(x, y, z, false, { direct = true })
	end
end

-- Whether they stand at `at`: a few metres across (`most`), and not still above it on the way.
local function near(at, p, most: number?): boolean
	local m = most or 6
	return p ~= nil and math.abs(p.x - at.x) < m and math.abs(p.y - at.y) < m and math.abs(p.z - at.z) < 4
end

-- A trip long enough for the clouds. Shorter, they are there at once.
local function far(at): boolean
	local p = here()
	return p == nil or math.abs(p.x - at.x) > 60 or math.abs(p.y - at.y) > 60
end

-- How far above its place the camera waits, in metres, while a loading screen asks for quiet
-- (Body.quiet): 0 otherwise.
local raised = 0

-- Whether the view is on them again. A direct move holds the view still where they
-- left until they stand at the end, and no camera of ours shows before it hands back.
local function view_on_them(): boolean
	if raised > 0 or type(camera) ~= "table" or type(camera.get) ~= "function" then
		return true -- raised: the view is kept away on purpose, and covered
	end
	local c, p = camera.get(), here()
	return not c or not p or (math.abs(c.x - p.x) < 20 and math.abs(c.y - p.y) < 20 and math.abs(c.z - p.z) < 20)
end

-- `soon`: done once they stand there and see themselves. The platform still holds the move for some
-- seconds after (checking the ground carries them), which only matters when their
-- look changes next: a new ped then would end the move and take them back.
-- `sky`: seen from the clouds; runs once the move has begun, so what hid the wait can go.
local function go_to(at, tries: number?, still: (() -> boolean)?, soon: boolean?, sky: (() -> ())?): boolean
	local most = tries or 3
	-- A move of a few metres has to be seen too: from 6 metres away they would count as there already,
	-- and stay in the picture when the platform refused the move (it is busy for a while after another).
	local from = here()
	local room = from and math.clamp(math.max(math.abs(from.x - at.x), math.abs(from.y - at.y)) * 0.4, 1, 6) or 6
	for try = 1, most do
		-- The platform refuses a move while it still holds the one before, as from the characters' screen to the town: asked
		-- too soon, the next asking was a second and a half later.
		wait_for(function()
			return not teleport.busy() or (still ~= nil and not still())
		end, 10)
		if still and not still() then
			return false
		end
		-- Never a move with the car: the platform cancels it and puts them back in the seat.
		if out_of_car() then
			jump(at.x, at.y, at.z, sky ~= nil)
		end
		XEL.wait(500)
		if sky and teleport.busy() then
			sky()
		end
		wait_for(function()
			return not teleport.busy() or (soon and near(at, here(), room) and view_on_them())
		end, 60)
		local p = here()
		-- Above it is not there: a long move holds them high up (80 to 600 m) while the ground loads.
		if p and math.abs(p.x - at.x) < room and math.abs(p.y - at.y) < room and math.abs(p.z - at.z) < 20 then
			return true
		end
		if try == 1 or try == most then
			trace(string.format("move %d to %.0f, %.0f did not get there (at %s)", try, at.x, at.y,
				p and string.format("%.0f, %.0f, %.0f", p.x, p.y, p.z) or "?"))
		end
		-- Right after joining the game refuses moves for a while: asked less and less often.
		XEL.wait(math.min(500 + 500 * try, 3000))
	end
	return false
end

-- The platform writes a model as 16 hex digits.
local function full(model: string): string
	return string.rep("0", 16 - #model) .. model:lower()
end

-- The key of a look (8 hex digits), where the platform can give one and make a ped with it.
local has_preset = skin ~= nil and type(skin.preset) == "function"
local function preset_of(text: any): string?
	return has_preset and type(text) == "string" and #text == 8 and text:match("^%x+$") and text:lower() or nil
end

-- They look like `model`, and with that exact look when `preset` is given.
local function looks(model: string, preset: string?): boolean
	return skin.current() == full(model) and (not preset or skin.preset() == preset)
end

-- The look to have. The platform makes a new ped only some seconds after the last
-- change was done, and drops one asked sooner: a change waits here for its turn, so
-- going through the list never leaves someone looking like another character.
Look = { readyAt = 0, paused = false }
local SPACING = 8.5 -- the platform's 8 s, and a little
local wanted = nil -- {model, preset?}
local seen, asked_at = nil, nil

function Look.want(model: string?, preset: string?)
	wanted = model and { model = model, preset = preset } or nil
end

-- Whether the look wanted is the one on, and seconds before the next change may be asked.
function Look.status(): (boolean, number)
	local on_ = not wanted or (skin ~= nil and looks(wanted.model, wanted.preset))
	return on_, math.max(0, math.ceil(Look.readyAt - now()))
end

set_interval(200, function()
	if not skin then
		return
	end
	local key = tostring(skin.current()) .. ":" .. tostring(has_preset and skin.preset() or "")
	if seen ~= nil and key ~= seen then
		Look.readyAt, asked_at = now() + SPACING, nil
		-- A new ped under a still camera can leave the picture black: the camera again.
		Body.recamera()
	end
	seen = key
	local w = wanted
	if Look.paused or not w or looks(w.model, w.preset) or now() < Look.readyAt then
		return
	end
	if asked_at and now() - asked_at < 10 then
		return -- one asked is under way, or was dropped: again after a while
	end
	asked_at = now()
	if w.preset then
		skin.set(w.model, w.preset)
	else
		skin.set(w.model)
	end
end)

-- Becomes `model` with its look, waiting for the platform's turn. Up to 30 s.
local function become(model: string, preset: string?)
	Look.want(model, preset)
	wait_for(function()
		return looks(model, preset)
	end, 30)
	Look.want(nil)
end

-- Whether the platform brings who has a piece by itself (`donors`). No build takes this list: one that knows them says so.
local function can_bring(): boolean
	if type(peds) ~= "table" or type(peds.place) ~= "function" then
		return false
	end
	local ok, why = pcall(peds.place, { { x = 0, y = 0, z = 0, model = "0", preset = "00000000", pieces = { "00000001" }, donors = "?" } })
	return not ok and string.find(tostring(why), "donors", 1, true) ~= nil
end
local brings = can_bring()

-- Becomes `model` made of `pieces` (a character from the creator). False where that can't be done.
-- `donors`: who in the game has some of the pieces, when the model itself hasn't.
local function become_made(model: string, pieces, still: () -> boolean, donors: { string }?): boolean
	if type(skin.make) ~= "function" or type(skin.made) ~= "function" then
		return false
	end
	local started = false
	wait_for(function()
		local called, ok, why
		if donors then
			called, ok, why = pcall(skin.make, model, pieces, donors)
		else
			called, ok, why = pcall(skin.make, model, pieces)
		end
		started = called and ok == true
		-- Asked again only when it was too soon after the last change.
		return started or not still() or not called or (why ~= "too soon" and why ~= "changing already")
	end, 15)
	if not started then
		return false
	end
	wait_for(function()
		return skin.made() ~= "making"
	end, 20 + 5 * (donors and #donors or 0))
	local state, why = skin.made()
	if state ~= "made" then
		trace("their own look: " .. tostring(why))
	end
	return state == "made"
end

-- The screen black and back (the platform's fade; nothing on one without it).
local function fade(to: number, ms: number)
	if type(screen) == "table" and type(screen.fade) == "function" then
		screen.fade(to, ms)
	end
end
Body.fade = fade

-- Where someone choosing stands, and the camera on them (the server's `scene`).
local scene_on = false
local scene_gen = 0
local scene_now = nil -- the scene shown, for Body.recamera

local function scene_camera(sc)
	local h = math.rad(tonumber(sc.heading) or 0)
	local c = sc.camera
	-- The game's heading: 0 looks north (+y), counter-clockwise: ahead is (-sin, cos).
	local ax, ay = -math.sin(h), math.cos(h)
	-- Seen from the camera, its left is (cos, sin): moved that way, they stand right of the middle.
	local sx, sy = math.cos(h) * c.side, math.sin(h) * c.side
	local at = { x = sc.at.x + ax * c.distance + sx, y = sc.at.y + ay * c.distance + sy, z = sc.at.z + c.height }
	local look = { x = sc.at.x + sx, y = sc.at.y + sy, z = sc.at.z + 0.3 }
	return at, look, c.fov
end

-- Someone's last place may be by a wall, with the camera behind it. The same scene with nothing between them and the
-- camera, turned as little as that takes; where they are shut in all round, the longest way, with the camera nearer and
-- its view as much wider. `ray`: the platform's world.raycast. `standing`: somebody is shown there already, whom each
-- line meets first.
local OUT_OF_THEM = 0.45 -- metres from their middle
local function clear_scene(sc, ray, standing: boolean?)
	local function room(heading: number): number
		local turned = table.clone(sc)
		turned.heading = heading
		local to, least = scene_camera(turned), 1
		for _, up in { 0.6, -0.5 } do -- head and knees
			local from = { x = sc.at.x, y = sc.at.y, z = sc.at.z + up }
			local dx, dy, dz = to.x - from.x, to.y - from.y, to.z - from.z
			local far = math.sqrt(dx * dx + dy * dy + dz * dz)
			local k = (far + 0.4) / far -- a little further: the camera isn't to stand in the wall itself
			local till = { x = from.x + dx * k, y = from.y + dy * k, z = from.z + dz * k }
			local function free(start): number?
				local ok, hit = pcall(ray, start, till)
				if not ok or not hit then
					return nil
				end
				local hx, hy, hz = hit.x - from.x, hit.y - from.y, hit.z - from.z
				return math.sqrt(hx * hx + hy * hy + hz * hz)
			end
			local met = free(from)
			if met and standing and met < OUT_OF_THEM then
				local out = OUT_OF_THEM / far
				met = free({ x = from.x + dx * out, y = from.y + dy * out, z = from.z + dz * out })
			end
			if met then
				least = math.min(least, met / (far + 0.4))
			end
		end
		return least
	end
	local first = tonumber(sc.heading) or 0
	local best, most = first, -1
	for _, by in { 0, 30, -30, 60, -60, 90, -90, 120, -120, 150, -150, 180 } do
		local r = room(first + by)
		if r > most then
			best, most = first + by, r
		end
		if r >= 1 then
			break
		end
	end
	local out = table.clone(sc)
	out.heading = best
	if most < 1 then
		local c = table.clone(sc.camera)
		local k = math.clamp((c.distance * most - 0.3) / c.distance, math.min(1, 1.2 / c.distance), 1)
		c.distance, c.side, c.height = c.distance * k, c.side * k, c.height * k
		c.fov = math.min(100, math.deg(2 * math.atan(math.tan(math.rad(c.fov / 2)) / k)))
		out.camera = c
	end
	return out
end
Body.clearScene = clear_scene -- for the tests

-- Until when the scene's camera may still be on its way (an ease): not checked till then.
local steady_at = 0

local function place_camera(sc)
	local at, look, fov = scene_camera(sc)
	at.z += raised
	look.z += raised
	steady_at = now() + 1.5
	return camera.set(at, look, fov)
end

-- Whether what the player sees is the scene's camera: the platform may say it is held and yet show
-- another view, the game's own behind their player, after a move or a camera of its own (the
-- sky's) handed the view back. True where the game can't tell.
local function camera_there(sc): boolean
	if type(camera) ~= "table" or type(camera.get) ~= "function" then
		return true
	end
	local c = camera.get()
	if not c then
		return true
	end
	local at = scene_camera(sc)
	return math.abs(c.x - at.x) < 1.5 and math.abs(c.y - at.y) < 1.5 and math.abs(c.z - (at.z + raised)) < 1.5
end

-- Their own player out of sight on their own screen while people are shown in their place
-- (the platform's `ped.hide`, where it has it): the game's camera, should it ever show, finds nobody.
local self_hidden = false
local function hide_self(on_: boolean)
	if on_ == self_hidden or type(ped) ~= "table" or type(ped.hide) ~= "function" then
		return
	end
	self_hidden = on_
	local ok, why = pcall(ped.hide, on_)
	if not ok then
		trace("hiding their own player: " .. tostring(why))
	end
end

-- Whether the scene of the characters has the camera.
function Body.inScene(): boolean
	return scene_on
end

-- The scene's camera made again: dropped and set, so the game renders it afresh.
function Body.recamera()
	if scene_on and scene_now and type(camera) == "table" and camera.held() then
		camera.clear(0)
		place_camera(scene_now)
	end
end

-- No script can silence the game. So while a loading screen covers the picture, the camera
-- waits `height` metres above its place, where the people and cars of the street are too far
-- to hear. The world below stays loaded: the game loads it around the player. Said again and
-- again while it lasts, for a camera the game took back; 0 puts it where it belongs.
function Body.quiet(height: number)
	if type(camera) ~= "table" or type(camera.set) ~= "function" or type(camera.held) ~= "function" then
		return
	end
	if height == raised and (raised == 0 or camera.held()) then
		return
	end
	raised = height
	if scene_on and scene_now then
		place_camera(scene_now)
	elseif raised > 0 then
		local p = here()
		if p then
			camera.set({ x = p.x, y = p.y, z = p.z + raised }, { x = p.x, y = p.y + 10, z = p.z + raised })
		end
	elseif camera.held() then
		camera.clear(0)
	end
end

-- The loading screen goes: one shot, from high above and looking down at whoever stands in
-- the scene, to the scene's own camera in `ms`. The street is heard as it comes nearer. The
-- list waits out of sight until the camera is there, or until the screen is gone (Body.land).
local arriving = false
local arrival = 0 -- tells one from the next

function Body.arrive(ms: number)
	if type(camera) ~= "table" or type(camera.set) ~= "function" or type(camera.held) ~= "function" then
		return
	end
	if not scene_on or not scene_now then
		-- No list: they stand where they play, and the game has its camera back.
		if raised > 0 and camera.held() then
			raised = 0
			camera.clear(ms)
		end
		return
	end
	raised = 0
	steady_at = now() + ms / 1000 + 1.5
	local at, look, fov = scene_camera(scene_now)
	local dx, dy = at.x - look.x, at.y - look.y
	local d = math.max(math.sqrt(dx * dx + dy * dy), 0.1)
	-- Still covered: a cut to where the shot starts, above and behind the camera's place.
	camera.set({ x = at.x + dx / d * 50, y = at.y + dy / d * 50, z = at.z + 110 }, look, math.min(fov + 20, 90))
	Page.loading(true, true)
	arriving = true
	arrival += 1
	local mine = arrival
	XEL.thread(function()
		XEL.wait(100)
		if mine ~= arrival or not arriving then
			return
		end
		camera.set(at, look, fov, math.max(0, ms - 100))
		XEL.wait(ms)
		if mine == arrival then
			Body.land()
		end
	end)
end

-- There, or the rest of the shot cut short: the list is shown.
function Body.land()
	if not arriving then
		return
	end
	arriving = false
	if scene_on and scene_now then
		local at, look, fov = scene_camera(scene_now)
		steady_at = now() + 1.9
		camera.set(at, look, fov, 400) -- from wherever it is by now
		Page.loading(false)
	end
end

-- The character pointed at, standing on the scene's spot as a person of its own (the
-- platform's placed people), with their look. Their own player waits out of the picture,
-- so going through the list changes no model: the one change comes with Play.
local can_preview = type(peds) == "table" and type(peds.place) == "function"
local previewing = false -- this scene shows people, not their own player
Preview = {}
local preview_wanted = nil -- {model, preset?, roll?}
local preview_shown = ""
-- The look the game picked for a person shown without one (a new character's outfit at
-- random), once it can be read: {model, roll, preset}. `roll` tells one pick from the next.
local can_read = can_preview and type(peds.presets) == "function"
local preview_placed = nil -- what stands there now: {model, preset?, roll?}
-- What the game said stands there just before the last place, and whether it has said
-- since that the new one is being made: until then `peds.presets` may still be the
-- person from before (a new character got the look of the one shown before it).
local placed_before, placed_made = nil, false
Preview.read = nil

local function key_of(w): string
	return w and (w.model .. ":" .. (w.preset or "") .. ":" .. (w.roll or "") .. ":" .. (w.whole and table.concat(w.whole.pieces, " ") or w.pieces and table.concat(w.pieces, " ") or "")) or ""
end

-- Whether the person pointed at stands there now: asked for, and made by the game
-- (`peds.presets` has false for one still being made).
function Preview.ready(): boolean
	if preview_wanted == nil or key_of(preview_wanted) ~= preview_shown then
		return false
	end
	if preview_wanted.pieces then
		local states = peds.states()
		if states[1] == "failed" and preview_wanted.whole then
			trace("preview: who has their clothes didn't come")
			preview_wanted.whole = nil
		elseif states[1] == "failed" then
			-- A piece the game doesn't have: the body they have without them.
			trace("preview: not all their pieces are there")
			preview_wanted.pieces = nil
		end
		return states[1] == "here"
	end
	if type(peds.presets) ~= "function" then
		return true
	end
	local ok, looks = pcall(peds.presets)
	local got = ok and type(looks) == "table" and looks[1]
	if type(got) ~= "string" then
		Preview.fresh(got)
		return false
	end
	-- A person with a look of its own is that look. Other clothes on the same person put
	-- them on in place: no new person, so `fresh` would never say so.
	if preview_wanted.preset then
		return got == preview_wanted.preset
	end
	return Preview.fresh(got)
end

-- Whether `got` (the look standing there) is the person placed last, not the one before.
function Preview.fresh(got: any): boolean
	if got == false then
		placed_made = true -- being made: what comes next is the new one
		return false
	end
	return placed_made or (type(got) == "string" and got ~= placed_before)
end

-- Whether a person was pointed at and isn't in sight yet: being made, or out of sight
-- while its clothes go on.
function Preview.waiting(): boolean
	return preview_wanted ~= nil and not Preview.ready()
end

function Preview.on(): boolean
	return can_preview and previewing and scene_on and scene_now ~= nil
end

-- `roll`: a person in a look at random, a new one for each roll (with no preset).
-- `pieces`: a character from the creator, made of these instead. `whole`: {pieces, donors}, with what only others have.
local can_make = can_preview and type(peds.states) == "function"
function Preview.want(model: string?, preset: string?, roll: number?, pieces: { string }?, whole: any)
	preview_wanted = model and { model = full(model), preset = preset_of(preset), roll = roll, pieces = can_make and pieces or nil } or nil
	if preview_wanted and preview_wanted.pieces and brings and whole and type(whole.pieces) == "table" and type(whole.donors) == "table" then
		preview_wanted.whole = whole
	end
end

-- Whether a new character's outfit can be picked at random and kept.
function Preview.outfits(): boolean
	return can_read and Preview.on()
end

-- The character pointed at in the list: shown as a person while the scene shows people,
-- put on their own player otherwise. Kept until the scene is ready, which decides.
local pointed = nil
function Body.point(model: string, preset: string?, roll: number?, pieces: { string }?, whole: any)
	pointed = { model = model, preset = preset, roll = roll, pieces = pieces, whole = whole }
	if Preview.on() then
		Preview.want(model, preset, roll, pieces, whole)
	elseif not Look.paused then
		Look.want(model, preset)
	end
end

set_interval(250, function()
	if not can_preview then
		return
	end
	local sc = Preview.on() and scene_now or nil
	local w = sc and preview_wanted or nil
	local key = key_of(w)
	if key == preview_shown then
		-- Shown without a look of its own: read the one the game picked, once it stands.
		local p = preview_placed
		if can_read and p and not p.preset and p.roll and not (Preview.read and Preview.read.roll == p.roll) then
			local ok, looks = pcall(peds.presets)
			local got = ok and type(looks) == "table" and looks[1]
			if Preview.fresh(got) and type(got) == "string" then
				Preview.read = { model = p.model, roll = p.roll, preset = got }
			end
		end
		return
	end
	local ok, done = pcall(function()
		if not w then
			return peds.clear()
		end
		-- A new roll is a new person to the platform: the heading moves by a hair (a
		-- thousandth of a degree), which nobody sees, so the game picks a look again.
		local heading = (tonumber(sc.heading) or 0) + (w.preset and 0 or (w.roll or 0) % 100 * 0.001)
		local person = { x = sc.at.x, y = sc.at.y, z = sc.at.z, heading = heading, model = w.model }
		if w.whole then
			person.pieces, person.donors = w.whole.pieces, w.whole.donors
		elseif w.pieces then
			person.pieces = w.pieces
		elseif w.preset then
			person.preset = w.preset
		end
		local was = type(peds.presets) == "function" and select(2, pcall(peds.presets))
		local placed = peds.place({ person })
		if placed then
			placed_before = type(was) == "table" and was[1] or nil
			placed_made = false
		end
		return placed
	end)
	if not ok then
		trace("preview: " .. tostring(done))
		preview_shown = key -- the same again would fail the same way
	elseif done then
		preview_shown = key
		preview_placed = w
		World.again()
	end -- refused (changed less than a second ago): again on a later tick
end)

-- Where their own player waits while people are shown: the server's `wait`, or a
-- couple of metres behind the camera, which looks the other way.
local function wait_spot(sc)
	if type(sc.wait) == "table" then
		return sc.wait
	end
	local h = math.rad(tonumber(sc.heading) or 0)
	local back = sc.camera.distance + 2
	return { x = sc.at.x - math.sin(h) * back, y = sc.at.y + math.cos(h) * back, z = sc.at.z }
end

function Body.scene(sc)
	if scene_on or type(sc) ~= "table" or type(sc.at) ~= "table" or type(sc.camera) ~= "table" then
		return -- already there: the list was only redrawn
	end
	scene_gen += 1
	local gen = scene_gen
	-- No new look while they are moved and the camera is set: a ped made in between
	-- left the picture black.
	Look.paused = true
	-- A step away (after a /logout): a blink, and no words.
	Page.loading(true, Body.gen > 0 and not far(sc.at))
	XEL.thread(function()
		fade(1, 250)
		XEL.wait(300)
		if gen ~= scene_gen then
			return
		end
		-- The move first, the camera after: the game loads the world around the camera, and
		-- the platform moves nobody whose ground isn't loaded. The fade hides the trip.
		local function still(): boolean
			return gen == scene_gen
		end
		-- With people shown, they wait out of the picture; where that fails (no ground
		-- there), on the spot themselves, and the list puts looks on them as before.
		local tried = can_preview and teleport ~= nil
		-- From the clouds: black only until the move begins, the list kept out of sight.
		-- Not right after joining: the game takes the view back for itself at that time.
		local sky = sc.sky and Body.gen > 0 and far(sc.at) and function()
			Page.loading(true, true)
			fade(0, 400)
		end or nil
		previewing = tried and go_to(wait_spot(sc), 14, still, true, sky)
		local there = previewing or not teleport or go_to(sc.at, tried and 3 or 14, still, nil, sky)
		if gen ~= scene_gen then
			return
		end
		local given = sc
		local can_look = there and given.turn and type(world) == "table" and type(world.raycast) == "function"
		-- The scene as it has to be with what stands there now, or nil: it is right as it is.
		local function better(standing: boolean?)
			local new = can_look and clear_scene(given, world.raycast, standing) or sc
			local same = new.heading == sc.heading and math.abs(new.camera.distance - sc.camera.distance) < 0.2
			return if same then nil else new
		end
		local function turn_to(new)
			sc = new
			trace(string.format("scene: something in the way, turned by %d, the camera at %.1f m", sc.heading - given.heading, sc.camera.distance))
		end
		local first = better()
		if first then
			turn_to(first)
		end
		if not previewing and type(ped) == "table" and type(ped.face) == "function" then
			local ok, why = ped.face(tonumber(sc.heading) or 0)
			if not ok then
				trace("turning: " .. tostring(why))
			end
		end
		if there and type(camera) == "table" then
			local ok, why = place_camera(sc)
			if not ok then
				trace("camera: " .. tostring(why))
			end
		end
		scene_on, scene_now = there, there and sc or nil
		hide_self(previewing and there)
		if pointed and Preview.on() then
			Preview.want(pointed.model, pointed.preset, pointed.roll, pointed.pieces, pointed.whole)
		elseif pointed then
			Look.want(pointed.model, pointed.preset)
		end
		-- The screen opens on the scene itself: the camera there (the move's still view
		-- hands it over a moment late, and may take it back once more as the move ends:
		-- then it is set again), and the person shown standing in it.
		local seen = not there
		if there then
			local function on_scene(): boolean
				return gen ~= scene_gen or camera_there(sc)
			end
			seen = wait_for(on_scene, 3)
			if not seen and gen == scene_gen and type(camera.held) == "function" and camera.held() then
				Body.recamera()
				seen = wait_for(on_scene, 3)
			end
		end
		if gen ~= scene_gen then
			return
		end
		local who = previewing and "people shown, waiting out of the picture" or "their own look shown"
		if not there then
			trace(`scene: {who}; never got there, the game's camera stays`)
		elseif seen then
			trace(`scene ready: {who}, the camera on them`)
		else
			trace(`scene: {who}, but the camera isn't on them yet`)
		end
		local function settled()
			if Preview.on() and pointed then
				wait_for(Preview.ready, 4)
			end
			XEL.wait(400) -- a person just made settles on their feet
		end
		settled()
		-- Right after joining, the walls may be there only some time after the move: before that every side looks free. So it
		-- is looked at again before the screen opens, and for a while after.
		local function again(): boolean
			local new = gen == scene_gen and scene_on and better(previewing) or nil
			if not new then
				return false
			end
			turn_to(new)
			scene_now = sc
			place_camera(sc)
			if previewing then
				preview_shown = "" -- turned to the camera: placed again
			elseif type(ped) == "table" and type(ped.face) == "function" then
				ped.face(tonumber(sc.heading) or 0)
			end
			XEL.wait(300)
			settled()
			return true
		end
		again()
		if gen ~= scene_gen then
			return
		end
		Look.paused = false
		Page.loading(false)
		fade(0, 700)
		for _ = 1, can_look and 10 or 0 do
			XEL.wait(1000)
			if gen ~= scene_gen or not scene_on then
				return
			end
			-- Not under a camera of somebody else's (the editor's), nor while ours is on its way.
			local ours = now() >= steady_at and (type(camera.held) ~= "function" or camera.held())
			if ours and better(previewing) then
				fade(1, 250)
				XEL.wait(300)
				again()
				if gen == scene_gen then
					fade(0, 400)
				end
				return
			end
		end
	end)
end

-- The scene's camera, kept: the platform can say it is held and yet show the game's own view
-- (a move, or the sky's camera, handed the view back after it was set). Seen off its place
-- twice in a row, past any ease, it is made again. Another resource's camera (held false) is
-- left alone.
local off_scene, told_scene = 0, -1
set_interval(250, function()
	if not scene_on or not scene_now or arriving or now() < steady_at or type(camera) ~= "table"
		or type(camera.held) ~= "function" or not camera.held() or camera_there(scene_now) then
		off_scene = 0
		return
	end
	off_scene += 1
	if off_scene >= 2 then
		off_scene = 0
		if told_scene ~= scene_gen then
			told_scene = scene_gen -- said once a scene
			trace("scene: the camera was taken from it; set again")
		end
		Body.recamera()
	end
end)

-- They chose: black until they stand where they play. Asked back if the server says no.
function Body.leaving()
	if scene_now and scene_now.sky then
		return -- the scene stays in sight until the camera goes up
	end
	Page.loading(true)
	fade(1, 250)
end
function Body.stay()
	Page.loading(false)
	if scene_on then
		fade(0, 400)
	end
end

local function hold(on_: boolean)
	local settings = Page.settings
	if has_health and settings and settings.death then
		health.hold(on_)
	end
end

-- Each spawn has a number: one still under way when they leave it (a /logout while
-- it moves them) stops at its next step, and never puts the wrong ped back.
net.on("xel:client:spawn", function(where)
	Body.gen += 1
	scene_gen += 1 -- a scene still being set up stops too
	local step = scene_on and where.position ~= nil and not far(where.position)
	local sky = scene_on and scene_now ~= nil and scene_now.sky == true and where.position ~= nil and not step
	if step then
		Page.loading(true, true)
	end
	local function leave_scene()
		Look.paused, scene_now = false, nil
		previewing, preview_wanted, pointed = false, nil, nil
		preview_placed, Preview.read = nil, nil
	end
	-- Seen again before anything else: a hidden player is held still, and their new look and
	-- the move need them free.
	hide_self(false)
	if not sky then
		leave_scene()
	end
	local gen = Body.gen
	local function current(): boolean
		return gen == Body.gen
	end
	XEL.thread(function()
		Body.placed = false
		local dark = not sky and (scene_on or where.position ~= nil)
		local made: any = false -- "whole": in the clothes of the street people too
		local function dress()
			local w = where.whole
			made = brings and type(w) == "table" and become_made(where.model, w.pieces, current, w.donors) and "whole"
			if not made and current() then
				made = type(where.pieces) == "table" and become_made(where.model, where.pieces, current)
			end
			if not made and current() then
				become(where.model, preset_of(where.preset))
			end
		end
		if sky then
			-- The person chosen stands there while their own player, out of the picture,
			-- becomes them; then up into the clouds. No black screen, nothing to wait for.
			Page.loading(true, true)
			Look.paused = false
			if where.model and skin then
				dress()
			end
			if not current() then
				return
			end
		elseif dark then
			fade(1, 250)
			XEL.wait(300)
		end
		-- The camera goes before the move (see Body.scene), under the fade.
		if type(camera) == "table" and camera.held() then
			camera.clear(0)
			if sky then
				-- The platform hands the view back a moment later, and would take it from the
				-- sky camera too if that had gone up meanwhile.
				XEL.wait(250)
			end
		end
		-- Their look first, still out of everyone's sight: a new ped during the move
		-- would end it and take them back. Then the move, done once they stand there.
		if not sky and where.model and skin then
			dress()
		end
		if not current() then
			return
		end
		if where.position and teleport then
			go_to(where.position, 10, current, not where.dead, sky and function() end or nil)
		end
		if not current() then
			return
		end
		if sky then
			leave_scene()
		end
		scene_on = false
		Body.placed = true
		hold(true)
		-- The look they have now, for the server to keep when it has none yet.
		local now_preset = not made and where.model and has_preset and skin.current() == full(where.model) and skin.preset() or nil
		net.emit("xel:spawned", where.id, now_preset, made)
		trace(`spawn {where.id} done`)
		if where.dead and has_health and not where.native then
			health.set(0)
		end
		Page.loading(false)
		if dark then
			XEL.wait(300)
			fade(0, 800)
		end
	end)
end)

-- `/startspot`: the server knows where they stand, not the way they face.
net.on("xel:body:askHeading", function()
	local self = me()
	local p = self and player(self.id)
	if p and p.heading then
		net.emit("xel:body:heading", p.heading)
	end
end)

-- The platform lets a death go after a model change or a new character: ask again.
set_interval(3000, function()
	if XEL.player and Body.placed then
		hold(true)
	end
end)

-- The game's own controls, kept from it (the platform after build 192). Unlike HoldKeys, the
-- chat, menus and the rest of the keyboard go on working.
-- Right beside someone the button of a blow takes hold of them instead, by a control of its own: neither "punch" nor
-- "grapple" keeps that one from the game.
local HANDS = { "attack", "aim", "punch", "grapple", "INPUT_MELEE_GRAPPLE_HOLD_ON", "wheel", "enter" }
local FIGHT = table.clone(HANDS)
table.insert(FIGHT, "jump")
local WALK = { "INPUT_MOVE_UD", "INPUT_MOVE_LR", "INPUT_MOVE_UP_ONLY" }
local reasons = {} -- control -> {why = true}

function Body.block(why: string, controls, on_: boolean)
	if type(input.block) ~= "function" then
		return
	end
	for _, control in controls do
		local r = reasons[control] or {}
		local before = next(r) ~= nil
		r[why] = on_ or nil
		reasons[control] = r
		if before ~= (next(r) ~= nil) then
			pcall(input.block, control, not before)
		end
	end
end

-- With both hands in the boot of a vehicle: they stay where they are, looking around is the page's affair.
function Body.still(on_: boolean)
	Body.block("boot", WALK, on_)
	Body.block("boot", { "jump" }, on_)
end

-- What hands do, and nothing else: they go on walking, running and jumping.
function Body.hands(why: string, on_: boolean)
	Body.block(why, HANDS, on_)
end

-- Whether the platform flies them now (/noclip). Read from the platform, not from what we asked: it is the truth.
local function flying(): boolean
	if type(noclip) ~= "table" or type(noclip.on) ~= "function" then
		return false
	end
	local ok, on_ = pcall(noclip.on)
	return ok and on_ == true
end

function Body.onFoot(): boolean
	return not in_car() and not flying()
end

-- Staff's /noclip: the server says on or off (it decides who may), and gives the words to show.
-- The platform's guard can stop the game's moves for the rest of a run after a fault in a long flight:
-- noclip then still says it is on, and holds them in the air where they are. So it is watched: a
-- key that flies held for a while and nothing moved, and it is put off, they are told, and the
-- server's log says so. Off in the air, they fall: nothing puts them on the ground (an admin can
-- /revive himself).
local Noclip = { on = false, words = {}, since = nil, anchor = nil }
-- Only keys that are the same on every keyboard: Space up, Ctrl down. The platform's noclip reads the
-- letters W A S D as letters, not by their place, so which letter flies depends on the keyboard
-- (on a French one the key marked W, not Z): a letter held while nothing moves proves nothing.
local FLY_KEYS = { "space", "ctrl" }
-- The platform holds a step up to 3 s for the world ahead to load: longer than that, it is stuck.
local STUCK_SECONDS = 6

local function say_noclip(word: string, kind: string)
	local text = Noclip.words[word]
	if text then
		Page.notify({ text = tostring(text), type = kind })
	end
end

local function held(key: string): boolean
	local ok, down = pcall(input.down, key)
	return ok and down == true
end

-- Whether a key that flies them is held now.
local function fly_keys(): boolean
	if type(input) ~= "table" or type(input.down) ~= "function" then
		return false
	end
	-- Typing in the chat, the console or a page: the keys are not flying them.
	if (type(input.overlay_busy) == "function" and input.overlay_busy()) or (type(IsNuiFocused) == "function" and IsNuiFocused()) then
		return false
	end
	for _, key in FLY_KEYS do
		if held(key) then
			return true
		end
	end
	return false
end

-- Where they are, as a copy: the platform may hand the same table again, changed.
local function spot()
	local p = here()
	return p and { x = p.x, y = p.y, z = p.z }
end

local function far_from(a, b, metres: number): boolean
	local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
	return dx * dx + dy * dy + dz * dz > metres * metres
end

-- Off without being asked. `why` for the server's log: stuck, lost (the platform put it off), refused,
-- none (no noclip in this platform build), unloaded (back to the characters).
local function noclip_stopped(why: string)
	Noclip.on, Noclip.since, Noclip.anchor = false, nil, nil
	if type(noclip) == "table" and type(noclip.set) == "function" then
		pcall(noclip.set, false)
	end
	net.emit("xel:body:noclipStopped", why)
end

net.on("xel:body:noclip", function(on_, opts)
	opts = type(opts) == "table" and opts or {}
	if type(opts.words) == "table" then
		Noclip.words = opts.words
	end
	if type(noclip) ~= "table" or type(noclip.set) ~= "function" or type(noclip.on) ~= "function" then
		noclip_stopped("none")
		return say_noclip("none", "warning")
	end
	if on_ ~= true then
		Noclip.on, Noclip.since, Noclip.anchor = false, nil, nil
		pcall(noclip.set, false)
		return say_noclip("off", "info")
	end
	-- The server's speeds, where this platform build can take them (after build 197). Rubbish changes nothing.
	if type(noclip.set_speeds) == "function" and type(opts.speeds) == "table" then
		local speeds = {}
		for _, k in { "normal", "fast", "slow" } do
			local v = tonumber(opts.speeds[k])
			if v and v > 0 and v < math.huge then
				speeds[k] = v
			end
		end
		pcall(noclip.set_speeds, speeds)
	end
	if not pcall(noclip.set, true) or not flying() then
		noclip_stopped("refused")
		return say_noclip("refused", "warning")
	end
	Noclip.on, Noclip.since, Noclip.anchor = true, nil, nil
	say_noclip("on", "info")
end)

set_interval(500, function()
	if not Noclip.on then
		return
	end
	if not flying() then
		noclip_stopped("lost")
		return say_noclip("off", "info")
	end
	local p = spot()
	if not p then
		return
	end
	local counted = fly_keys()
	if not counted or (Noclip.anchor and far_from(p, Noclip.anchor, 0.5)) then
		Noclip.since, Noclip.anchor = if counted then now() else nil, if counted then p else nil
		return
	end
	if not Noclip.since then
		Noclip.since, Noclip.anchor = now(), p
	elseif now() - Noclip.since >= STUCK_SECONDS then
		noclip_stopped("stuck")
		say_noclip("stuck", "warning")
	end
end)

-- Keeps them on the ground: they can't move, and lie down if a pose for it is known. Where the platform does it, a pose of
-- ours would take them out of the arms of whoever carries them.
local function lie()
	HoldKeys("down", true)
	Body.block("down", WALK, true)
	Body.block("down", FIGHT, true)
	if not Body.native then
		Anim.play("down")
	end
end

local function stand()
	HoldKeys("down", false)
	Body.block("down", WALK, false)
	Body.block("down", FIGHT, false)
	Anim.stop()
end

-- Frozen by the staff (/freeze): no walking, no fighting; the chat, voice and phone work. At the wheel the engine is off:
-- blocked controls, and the platform's own `ped.freeze`, leave them driving (both seen in the game). Asked for on every
-- frame, as xel_keys does: the platform has one hold for all resources, and whoever lets go frees it.
local can_stop = type(car) == "table" and type(car.engine) == "function"
local frozen, stopped = false, false
net.on("xel:body:freeze", function(on_)
	on_ = on_ == true
	frozen = on_
	Body.block("frozen", WALK, on_)
	Body.block("frozen", FIGHT, on_)
end)
on("tick", function()
	if not can_stop then
		return
	elseif frozen then
		stopped = car.engine(false) == true -- false: not at the wheel
	elseif stopped then
		stopped = false
		car.engine() -- our own hold only: it stays off, but they may start it
	end
end)

-- In handcuffs, or tied up (`cuffed` is then "rope"): held as /freeze holds, by the mark the
-- server keeps, so it comes back with the character. A reason of its own: /freeze letting
-- go doesn't free them, and handcuffs coming off don't unfreeze them.
local CUFFS = table.move(WALK, 1, #WALK, #FIGHT + 1, table.clone(FIGHT))
local function follow_cuffs()
	local p = XEL.player
	Body.block("cuffs", CUFFS, p ~= nil and p.metadata.cuffed and true or false)
end
XEL.on("playerLoaded", follow_cuffs)
XEL.on("playerUpdated", follow_cuffs)

-- Weapons that left their pockets. The game refuses in a car or while they are dead, so
-- it is asked again for a while; the server doesn't let such a weapon hurt anyone.
net.on("xel:body:disarm", function(hashes)
	if type(weapon) ~= "table" or type(weapon.remove) ~= "function" or type(hashes) ~= "table" then
		return
	end
	XEL.thread(function()
		for _, hash in hashes do
			for _ = 1, 20 do
				local called, ok, why = pcall(weapon.remove, hash)
				if not called or ok or why == "not carried" or why == "bare hands" then
					break
				end
				XEL.wait(3000)
			end
		end
	end)
end)

-- The game's own interactions the server wants off (`weapons.gameActions`): picking a weapon up in the world, one handed
-- over. Only a platform build after build 196 has `interaction.block`; elsewhere the server takes such a weapon off once it is in
-- the hand. A name this platform build doesn't know raises: it is left out, said once in the F9 console.
local game_blocked = {}
-- One action of those given back for a while, by a script that needs it: its id -> {[resource] = true}. "pickup" is five
-- actions, and two of them also take what a robbed shop has (xel_robbery).
local freed = {}
local function free(id: string, on_: boolean)
	if type(interaction) ~= "table" or type(interaction.block) ~= "function" or type(interaction.list) ~= "function" then
		return
	end
	local ok, presets = pcall(interaction.list)
	for name in game_blocked do
		if name == id or (ok and type(presets) == "table" and type(presets[name]) == "table" and table.find(presets[name], id)) then
			pcall(interaction.block, id, not on_, { claim = "xel" })
			return
		end
	end
end
local function give_back(owner: string, id: string, on_: boolean)
	local had = freed[id] ~= nil
	local by = freed[id] or {}
	by[owner] = on_ and true or nil
	freed[id] = next(by) and by or nil
	if had ~= (freed[id] ~= nil) then
		free(id, not had)
	end
end
-- call("xel_core", "freeAction", "my_resource", "cbea2bf0", true), and false when it is done.
if type(provide) == "function" then
	provide("freeAction", function(owner, id, on_)
		if type(owner) ~= "string" or type(id) ~= "string" or not string.match(id, "^%x%x%x%x%x%x%x%x$") then
			return false
		end
		give_back(owner, id, on_ and true or false)
		return true
	end)
end
-- A melee weapon somebody threw lies near, or one of theirs does: the game's own way to pick a weapon up, the one of the
-- five that does it (seen in the game, 2026-12-27).
net.on("xel:body:pickup", function(on_)
	give_back("xel_core", "35bf351f", on_ == true)
end)
-- The melee weapon somebody throws or drops is an object of their own game alone. Theirs says where it came to rest, the
-- server lays an XEL pile there for everyone, and the game's one is put out of sight, with its button.
local MOST_HIDDEN = 40 -- the platform hides 100 at most
local STILL = 0.03 -- metres it may move and count as lying there
local LIES = 3 -- looks, half a second apart, it must have lain there: it rolls on for a good while
local TRIES = 60 -- looks at most: then it is laid where it left the hand
local SAME = 0.3 -- metres around its place in which the platform hides what looks like it
local looks = {} -- weapon -> the model of the object it was in the hand
local hidden, lying, done = {}, {}, {} -- what is out of sight; what was told to the server and waits for its word; what has it
local function apart(a, b): number
	return math.max(math.abs(a.x - b.x), math.abs(a.y - b.y), math.abs(a.z - b.z))
end
local function out_of_sight(o): boolean
	for _, h in hidden do
		if h.model == o.model and apart(o, h) < SAME then
			return true
		end
	end
	return false
end
-- Platforms have the two calls under `prop`, or under `objects`.
local function by_prop(): boolean
	return type(prop) == "table" and type(prop.nearest) == "function" and type(prop.hide) == "function"
end
local function finds(): boolean
	return (by_prop() or type(objects) == "table" and type(objects.nearest) == "function" and type(objects.hide) == "function")
		and type(ped) == "table" and type(ped.weapon_model) == "function"
end
-- The nearest object of that model in their game, and those out of sight.
local function find(model: string)
	if by_prop() then
		return prop.nearest(model, 60)
	end
	local x, y, z = objects.nearest({ model }, 60)
	return x and { model = model, x = x, y = y, z = z } or nil
end
local function keep_hidden()
	if not by_prop() then
		return objects.hide(hidden)
	end
	for i, o in hidden do
		prop.hide(`thrown{i}`, { model = o.model, x = o.x, y = o.y, z = o.z, radius = SAME })
	end
end
set_interval(500, function()
	if finds() then
		local weapon, model = ped.weapon(), ped.weapon_model()
		if weapon and model then
			looks[weapon] = model
		end
	end
end)
net.on("xel:body:slipped", function(id, weapon)
	local model = looks[weapon]
	if not finds() or not model then
		return
	end
	local before, still, tries = nil, 0, 0
	local timer
	timer = set_interval(500, function()
		tries += 1
		local over = done[id] or ped.weapon_model() == model -- it is dealt with, or in the hand again
		if over or tries > TRIES then
			done[id] = nil
			clear_timer(timer)
			if not over then -- it never lay still, or lies right where one thrown before does
				net.emit("xel:body:lies", id)
			end
			return
		end
		local o = find(model)
		if o and out_of_sight(o) then
			o = nil -- one thrown before: the new one is further off. They may still walk up to it
		end
		still = if o and before and apart(o, before) < STILL then still + 1 else 0
		if still == 0 then
			before = o -- the place it is measured from: a bat that rolls slowly is not one that lies there
		elseif still % LIES == 0 then
			lying[id] = o
			net.emit("xel:body:lies", id, o.x, o.y, o.z)
		end
	end)
end)
net.on("xel:body:hidden", function(id)
	local o = lying[id]
	lying[id] = nil
	if o then
		done[id] = true
		table.insert(hidden, o)
		if #hidden > MOST_HIDDEN then
			table.remove(hidden, 1)
		end
		keep_hidden()
	end
end)
on("resource_stopped", function(name)
	for id, by in table.clone(freed) do
		if by[name] then
			by[name] = nil
			if not next(by) then
				freed[id] = nil
				free(id, false)
			end
		end
	end
end)
net.on("xel:client:init", function(message)
	local list = type(message) == "table" and message.gameActions
	if type(interaction) ~= "table" or type(interaction.block) ~= "function" or type(list) ~= "table" then
		return
	end
	local want = {}
	for _, name in list do
		if type(name) == "string" then
			want[name] = true
		end
	end
	for name in table.clone(game_blocked) do
		if not want[name] then
			pcall(interaction.block, name, false, { claim = "xel" })
			game_blocked[name] = nil
		end
	end
	for name in want do
		if not game_blocked[name] then
			local ok, why = pcall(interaction.block, name, true, { claim = "xel" })
			if ok then
				game_blocked[name] = true
			else
				print(`XEL: the game's own "{name}" can't be switched off here: {why}`)
			end
		end
	end
	for id in freed do
		free(id, true)
	end
end)

-- The game's own buttons nobody sees here (`hidePrompts`), where the platform can hide them.
net.on("xel:client:init", function(message)
	local list = type(message) == "table" and message.hidePrompts
	if type(list) == "table" and type(interaction) == "table" and type(interaction.hide_prompts) == "function" then
		if not pcall(interaction.hide_prompts, list) then
			-- A build that knows no kinds of hints refuses the whole list: the buttons at least.
			local buttons = {}
			for _, one in list do
				if type(one) ~= "string" or string.sub(one, 1, 5) ~= "type:" then
					table.insert(buttons, one)
				end
			end
			pcall(interaction.hide_prompts, buttons)
		end
	end
end)

-- Out of the hand, if it is the one in it.
net.on("xel:body:putaway", function(hash)
	if type(weapon) == "table" and type(weapon.remove) == "function" and type(weapon.current) == "function" and type(hash) == "string" then
		local held = weapon.current()
		if held and tonumber(held, 16) == tonumber(hash, 16) then
			pcall(weapon.remove, hash)
		end
	end
end)

net.on("xel:body:clearStreet", function(at, radius, id)
	local count = 0
	if type(car) == "table" and type(car.clear_street) == "function" and type(radius) == "number" then
		XEL.thread(function()
			-- 32 at most each time, and 100 metres.
			for _ = 1, 6 do
				local called, n = pcall(car.clear_street, math.clamp(radius, 1, 100), at)
				if not called or type(n) ~= "number" or n == 0 then
					break
				end
				count += n
				XEL.wait(200)
			end
			if id then
				net.emit("xel:street:cleared", id, count)
			end
		end)
	elseif id then
		net.emit("xel:street:cleared", id, 0)
	end
end)

net.on("xel:body:heading", function(id)
	local self = me()
	local p = self and player(self.id)
	net.emit("xel:heading", id, p and p.heading)
end)

-- They just died: up again before the game does it its own way, and on the ground for us.
net.on("xel:body:lift", function()
	if not has_health then
		return
	end
	XEL.thread(function()
		XEL.wait(1200) -- the fall
		for _ = 1, 14 do
			if health.revive() then
				break
			end
			XEL.wait(400)
		end
		if Body.down then
			lie()
		end
	end)
end)

-- The death screen as last shown: shown again with the other button when the player changes
-- between the keyboard and a controller.
local death_shown = nil

net.on("xel:client:death", function(d)
	if d.visible then
		Body.down, Body.native = true, d.native == true
		if Body.native then
			lie()
		end
		respawn_at = now() + d.seconds
		d.key = Page.keyLabel("interact")
		death_shown = d
		Page.dismiss()
		Page.show("death", d)
		if not Page.works then
			ui.notify("You are down. Wait for help.", 8000)
		end
	else
		Body.down, Body.native, respawn_at, death_shown = false, false, nil, nil
		stand()
		Page.hide("death", { visible = false })
	end
end)

Page.onInput(function()
	if death_shown and respawn_at then
		death_shown.key = Page.keyLabel("interact")
		death_shown.seconds = math.max(0, respawn_at - now())
		Page.show("death", death_shown)
	end
end)

on("tick", function()
	if respawn_at and now() >= respawn_at and Page.pressed("interact") then
		respawn_at = now() + 5 -- asked; again in a moment if nothing came of it
		net.emit("xel:respawn")
	end
end)

net.on("xel:body:revive", function(at)
	if not has_health then
		return
	end
	XEL.thread(function()
		-- Still dead for the game: both at once. Else they were only lying there.
		for _ = 1, 4 do
			local ok = if at then health.revive(at.x, at.y, at.z) else health.revive()
			if ok then
				return
			end
			XEL.wait(250)
		end
		health.set(100000)
		if at and teleport then
			jump(at.x, at.y, at.z)
		end
	end)
end)

-- For the staff: another look, until they choose a character or ask for their own.
net.on("xel:body:look", function(model, preset)
	if skin and type(model) == "string" and model:match("^%x+$") then
		preset = preset_of(preset)
		if preset then
			skin.set(model, preset)
		else
			skin.set(model)
		end
	end
end)

-- `/repair`: only the game of who drives can. `words`: what to say, by how it went.
net.on("xel:body:repair", function(words)
	local ok = false
	if type(car) == "table" and type(car.repair) == "function" then
		ok = car.repair() == true
	end
	if type(words) == "table" then
		Page.notify({ text = tostring(ok and words.done or words.no), type = ok and "success" or "warning" })
	end
end)

-- A place whose height isn't known: onto the ground there, on foot.
local function to_ground(x: number, y: number)
	XEL.thread(function()
		if out_of_car() then
			teleport.to(x, y, 0, true, { direct = true })
		end
	end)
end

net.on("xel:body:ground", function(at)
	if teleport and type(at) == "table" then
		to_ground(at.x, at.y)
	end
end)

-- `/wp`. `none`: what to say when there is no waypoint.
net.on("xel:body:waypoint", function(none)
	local x, y
	if type(waypoint) == "function" then
		x, y = waypoint()
	end
	if not x or not teleport then
		return Page.notify({ text = tostring(none), type = "warning" })
	end
	to_ground(x, y)
end)

net.on("xel:body:heal", function()
	if has_health then
		health.set(100000) -- the platform stops at the character's own maximum
	end
end)

-- Hunger or thirst at zero: `percent` of their most health, gone, and never below `least` percent. On an older platform only
-- a resource of another kind can read how much they have: xel_vitals does it there, and without it nothing hurts.
net.on("xel:body:hurt", function(percent, least)
	percent, least = tonumber(percent) or 5, tonumber(least) or 0
	if Body.down then
		return
	elseif has_health and type(health.get) == "function" then
		local has, most = health.get()
		if not has or not most or has <= 0 then
			return
		end
		local left = math.max(math.floor(has - most * percent / 100), math.ceil(most * least / 100), 0)
		if left < has then
			health.set(left)
		end
	elseif type(call) == "function" then
		call("xel_vitals", "hurt", percent, least)
	end
end)

net.on("xel:body:kill", function()
	if has_health then
		health.set(0)
	end
end)

-- The platform refuses a move while it makes another, and whoever came in or went out just before would be left in the wrong
-- place. So it waits for its turn; of several, only the last is made.
local asked = 0
net.on("xel:body:teleport", function(at)
	if not teleport or type(at) ~= "table" then
		return
	end
	asked += 1
	local mine = asked
	if not teleport.busy() and car_comes() then
		return jump(at.x, at.y, at.z)
	end
	XEL.thread(function()
		wait_for(function()
			return mine ~= asked or not teleport.busy()
		end, 15)
		if mine == asked and (car_comes() or out_of_car()) and mine == asked then
			jump(at.x, at.y, at.z)
		end
	end)
end)

-- The car they sit in is being taken away. Out of it at once where the platform can;
-- otherwise a short move, which puts whoever moves by script down on foot in a car
-- the platform shares (one it doesn't share cancels the move).
net.on("xel:body:getOut", function()
	if can_leave then
		XEL.thread(out_of_car)
		return
	end
	local self = me()
	local p = self and player(self.id)
	if teleport and p and p.pos then
		jump(p.pos.x + 2.5, p.pos.y, p.pos.z + 0.3)
	end
end)

XEL.on("playerUnloaded", function()
	Body.gen += 1 -- a spawn still under way stops
	-- Back to the characters: no flying behind the list. The screen puts them where it wants them.
	if Noclip.on then
		noclip_stopped("unloaded")
	end
	Look.want(nil)
	Preview.want(nil)
	pointed = nil
	Body.down, Body.native, Body.placed, respawn_at = false, false, false, nil
	stand()
	Body.block("cuffs", CUFFS, false)
	hold(false)
	Page.dismiss()
	Page.hide("death", { visible = false })
end)
