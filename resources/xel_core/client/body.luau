-- The character in the game: putting them where they were, as who they were, and
-- what happens when they go down.

Body = { down = false, placed = false, gen = 0 }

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

-- What the move to the scene and the spawn did, in the server's window.
local function trace(text: string)
	net.emit("xel:body:trace", text)
end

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
-- Whether they sit in a car (`car.health` is nil on foot, and for a wrecked car).
local function in_car(): boolean
	return type(car) == "table" and type(car.health) == "function" and car.health() ~= nil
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

-- Whether the view is on them again. A direct move holds the view still where they
-- left until they stand at the end, and no camera of ours shows before it hands back.
local function view_on_them(): boolean
	if type(camera) ~= "table" or type(camera.get) ~= "function" then
		return true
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
		if p and math.abs(p.x - at.x) < room and math.abs(p.y - at.y) < room then
			return true
		end
		if try == 1 or try == most then
			trace(string.format("move %d to %.0f, %.0f did not get there (at %s)", try, at.x, at.y,
				p and string.format("%.0f, %.0f, %.0f", p.x, p.y, p.z) or "?"))
		end
		XEL.wait(1000)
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

-- Becomes `model` made of `pieces` (a character from the creator). False where that can't be done.
local function become_made(model: string, pieces, still: () -> boolean): boolean
	if type(skin.make) ~= "function" or type(skin.made) ~= "function" then
		return false
	end
	local started = false
	wait_for(function()
		local called, ok, why = pcall(skin.make, model, pieces)
		started = called and ok == true
		-- Asked again only when it was too soon after the last change.
		return started or not still() or not called or (why ~= "too soon" and why ~= "changing already")
	end, 15)
	if not started then
		return false
	end
	wait_for(function()
		return skin.made() ~= "making"
	end, 20)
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

-- The scene's camera made again: dropped and set, so the game renders it afresh.
function Body.recamera()
	if scene_on and scene_now and type(camera) == "table" and camera.held() then
		camera.clear(0)
		camera.set(scene_camera(scene_now))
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
	return w and (w.model .. ":" .. (w.preset or "") .. ":" .. (w.roll or "") .. ":" .. (w.pieces and table.concat(w.pieces, " ") or "")) or ""
end

-- Whether the person pointed at stands there now: asked for, and made by the game
-- (`peds.presets` has false for one still being made).
function Preview.ready(): boolean
	if preview_wanted == nil or key_of(preview_wanted) ~= preview_shown then
		return false
	end
	if preview_wanted.pieces then
		local states = peds.states()
		if states[1] == "failed" then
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
-- `pieces`: a character from the creator, made of these instead.
local can_make = can_preview and type(peds.states) == "function"
function Preview.want(model: string?, preset: string?, roll: number?, pieces: { string }?)
	preview_wanted = model and { model = full(model), preset = preset_of(preset), roll = roll, pieces = can_make and pieces or nil } or nil
end

-- Whether a new character's outfit can be picked at random and kept.
function Preview.outfits(): boolean
	return can_read and Preview.on()
end

-- The character pointed at in the list: shown as a person while the scene shows people,
-- put on their own player otherwise. Kept until the scene is ready, which decides.
local pointed = nil
function Body.point(model: string, preset: string?, roll: number?, pieces: { string }?)
	pointed = { model = model, preset = preset, roll = roll, pieces = pieces }
	if Preview.on() then
		Preview.want(model, preset, roll, pieces)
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
		if w.pieces then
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
	-- A step away (after a /logout): a blink, and no words. Back from playing: a spinner;
	-- the city's name only on joining.
	Page.loading(true, Body.gen > 0 and not far(sc.at), Body.gen > 0)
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
		trace(previewing and "scene: people shown, waiting out of the picture" or "scene: their own look shown")
		if not previewing and type(ped) == "table" and type(ped.face) == "function" then
			local ok, why = ped.face(tonumber(sc.heading) or 0)
			if not ok then
				trace("turning: " .. tostring(why))
			end
		end
		if there and type(camera) == "table" then
			local ok, why = camera.set(scene_camera(sc))
			if not ok then
				trace("camera: " .. tostring(why))
			end
		end
		trace(there and "scene ready" or "scene: never got there, the game's camera stays")
		scene_on, scene_now = there, there and sc or nil
		if pointed and Preview.on() then
			Preview.want(pointed.model, pointed.preset, pointed.roll, pointed.pieces)
		elseif pointed then
			Look.want(pointed.model, pointed.preset)
		end
		-- The screen opens on the scene itself: the camera there (the move's still view
		-- hands it over a moment late), and the person shown standing in it.
		if there and type(camera) == "table" and type(camera.get) == "function" then
			local want = scene_camera(sc)
			wait_for(function()
				local c = camera.get()
				return c ~= nil and math.abs(c.x - want.x) < 1 and math.abs(c.y - want.y) < 1
			end, 3)
		end
		if Preview.on() and pointed then
			wait_for(Preview.ready, 4)
		end
		XEL.wait(400) -- a person just made settles on their feet
		if gen == scene_gen then
			Look.paused = false
			Page.loading(false)
			fade(0, 700)
		end
	end)
end

-- They chose: black until they stand where they play. Asked back if the server says no.
function Body.leaving()
	if scene_now and scene_now.sky then
		return -- the scene stays in sight until the camera goes up
	end
	Page.loading(true, false, true)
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
		local made = false
		local function dress()
			made = type(where.pieces) == "table" and become_made(where.model, where.pieces, current)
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
				-- FasterMP hands the view back a moment later, and would take it from the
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
			local up = sky and function() end or nil
			local there = go_to(where.position, 10, current, not where.dead, up)
			-- Their last spot can't be reached (under the map, a building that never
			-- loads): where new characters start instead.
			if not there and current() and type(where.fallback) == "table" then
				trace("spawn: last spot out of reach, going to the start")
				go_to(where.fallback, 10, current, not where.dead, up)
			end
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
		if where.dead and has_health then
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

-- The game's own controls, kept from it (FasterMP after build 192). Unlike HoldKeys, the
-- chat, menus and the rest of the keyboard go on working.
local FIGHT = { "attack", "aim", "punch", "grapple", "wheel", "jump", "enter" }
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

-- Keeps them on the ground: they can't move, and lie down if a pose for it is known.
local function lie()
	HoldKeys("down", true)
	Body.block("down", WALK, true)
	Body.block("down", FIGHT, true)
	Anim.play("down")
end

local function stand()
	HoldKeys("down", false)
	Body.block("down", WALK, false)
	Body.block("down", FIGHT, false)
	Anim.stop()
end

-- In handcuffs, or tied up (`cuffed` is then "rope"): they walk, and that is all.
local function follow_cuffs()
	local p = XEL.player
	Body.block("cuffs", FIGHT, p ~= nil and p.metadata.cuffed and true or false)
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
		Body.down = true
		respawn_at = now() + d.seconds
		d.key = Page.keyLabel("hospital")
		d.spawnKey = Page.keyLabel("respawn")
		death_shown = d
		Page.dismiss()
		Page.show("death", d)
		if not Page.works then
			ui.notify("You are down. Wait for help.", 8000)
		end
	else
		Body.down, respawn_at, death_shown = false, nil, nil
		stand()
		Page.hide("death", { visible = false })
	end
end)

Page.onInput(function()
	if death_shown and respawn_at then
		death_shown.key = Page.keyLabel("hospital")
		death_shown.spawnKey = Page.keyLabel("respawn")
		death_shown.seconds = math.max(0, respawn_at - now())
		Page.show("death", death_shown)
	end
end)

-- The hospital key (E, D-pad left): paid before the time is up, free after. The respawn
-- key (G, D-pad right): where new characters start, always paid. The server checks both.
local asked_at = 0
local function ask(where: string)
	if now() - asked_at < 5 then
		return -- asked; again in a moment if nothing came of it
	end
	asked_at = now()
	net.emit("xel:respawn", where)
end
Body.respawn = ask

on("tick", function()
	local d = death_shown
	if not d or not respawn_at then
		return
	end
	local paid = d.canPay == true
	if Page.pressed("hospital") and (now() >= respawn_at or paid) then
		ask("hospital")
	elseif paid and d.spawn == true and Page.pressed("respawn") then
		ask("spawn")
	end
end)

net.on("xel:body:revive", function(at)
	if not has_health then
		return
	end
	XEL.thread(function()
		-- Taken somewhere else (the hospital, the spawn): the loading screen hides the
		-- trip, as on the way from the character screen. Got up where they lie: none.
		local from = here()
		local far = at ~= nil and from ~= nil and not near(at, from)
		if far then
			Page.loading(true, false, true)
			fade(1, 250)
			XEL.wait(300)
		end
		local function arrived()
			if not far then
				return
			end
			local till = now() + 25
			repeat
				XEL.wait(250)
				local p = here()
				-- On the map only: the game may set them down a little higher or lower.
				local there = p ~= nil and math.abs(p.x - at.x) < 8 and math.abs(p.y - at.y) < 8
					and (not teleport or not teleport.busy() or view_on_them())
			until there or now() > till
			XEL.wait(400) -- standing still before it lifts
			fade(0, 400)
			Page.loading(false)
		end
		-- Still dead for the game: both at once. Else they were only lying there.
		for _ = 1, 4 do
			local ok = if at then health.revive(at.x, at.y, at.z) else health.revive()
			if ok then
				return arrived()
			end
			XEL.wait(250)
		end
		health.set(100000)
		if at and teleport then
			jump(at.x, at.y, at.z)
		end
		arrived()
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

-- `/wp`. `none`: what to say when there is no waypoint.
net.on("xel:body:waypoint", function(none)
	local x, y
	if type(waypoint) == "function" then
		x, y = waypoint()
	end
	if not x or not teleport then
		return Page.notify({ text = tostring(none), type = "warning" })
	end
	XEL.thread(function()
		if out_of_car() then
			teleport.to(x, y, 0, true, { direct = true })
		end
	end)
end)

net.on("xel:body:heal", function()
	if has_health then
		health.set(100000) -- the platform stops at the character's own maximum
	end
end)

net.on("xel:body:kill", function()
	if has_health then
		health.set(0)
	end
end)

net.on("xel:body:teleport", function(at)
	if teleport and type(at) == "table" then
		jump(at.x, at.y, at.z)
	end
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
	Look.want(nil)
	Preview.want(nil)
	pointed = nil
	Body.down, Body.placed, respawn_at = false, false, nil
	stand()
	Body.block("cuffs", FIGHT, false)
	hold(false)
	Page.dismiss()
	Page.hide("death", { visible = false })
end)
