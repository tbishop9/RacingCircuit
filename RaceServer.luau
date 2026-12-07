local Players = game:GetService("Players")
local Debris = game:GetService("Debris")
local Run = game:GetService("RunService")
local okStats, Stats = pcall(function() return require(script.Parent:WaitForChild("Stats")) end)
if okStats and type(Stats) == "table" and Stats.loadError then
	okStats, Stats = false, Stats.loadError
end
if not okStats then
	warn("Stats module failed:", Stats)
	workspace:SetAttribute("StatsError", "Stats module failed: " .. tostring(Stats))
	-- fallback: keep coins in memory for this session so earning still works (nothing is saved)
	local wallet = {}
	local function setCoins(player, n)
		wallet[player] = n
		player:SetAttribute("Coins", n)
		return n
	end
	Stats = {
		win = function() end, lap = function() return false end,
		addCoins = function(player, n) return setCoins(player, (wallet[player] or 0) + n) end,
		coins = function(player) return wallet[player] or 0 end,
		claimDaily = function(player)
			setCoins(player, (wallet[player] or 0) + 50)
			return true, 1, 50, nil
		end,
		buy = function() return false, "Shop unavailable (stats module failed)" end, look = function() return {} end,
		up = function() return {Engine = 0, Accel = 0, Handling = 0, Boost = 0} end,
		saveGhost = function() end, getGhost = function() return nil end,
	}
end
workspace:SetAttribute("WeatherEpoch", workspace:GetServerTimeNow())
local statsOk = okStats
local remote = game.ReplicatedStorage:WaitForChild("Circuit")
local meta = game.ReplicatedStorage:WaitForChild("Meta")
local cars = require(game.ReplicatedStorage.Garage)
local world = workspace:WaitForChild("Midnight Circuit")
local lobby = world:WaitForChild("Garage")
local live = Instance.new("Folder", world)
live.Name = "Race Cars"
local podiumCars = Instance.new("Folder", world)
podiumCars.Name = "Podium Cars"
local states, tracks, lobbies = {}, {}, {}
local clock = workspace.GetServerTimeNow
local maxDrivers = 8
local COUNTDOWN = 10           -- seconds between the race starting and the green light (fly-over + lights)
local PAYOUT = {150, 100, 70, 50, 40, 30, 25, 20}
-- Optional audio: paste a Roblox audio asset id (e.g. "rbxassetid://123456") for the car horn.
local HORN_ID = "rbxassetid://127513531122725"
local STUDIO_TEST_COINS = 5000   -- coins given automatically when testing in Studio (set to 0 to turn off)

local function piece(model, name, size, at, color, shape)
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color = name, size, at, color
	p.Anchored, p.CanCollide, p.CanTouch = true, false, false
	if shape then p.Shape = shape end
	p.Parent = model
	return p
end

local function buildCar(name, spec, at, look)
	look = look or {}
	local c = Instance.new("Model")
	c.Name = name
	local fx = {smoke = {}, flame = {}}
	local kind, lift, wheel = spec.kind or "gt", spec.lift or 0, spec.wheel or 1
	local function add(pname, size, offset, color, material, extra)
		local cf = typeof(offset) == "CFrame" and offset or CFrame.new(offset)
		local fixed = pname == "Tire" or pname == "Rim" or pname == "Brake disc" or pname == "Hub"
		if lift ~= 0 and not fixed then cf = CFrame.new(0, lift, 0) * cf end
		local p = piece(c, pname, size, at * cf, color)
		p.Material = material or Enum.Material.SmoothPlastic
		if extra then p.Reflectance = extra end
		return p
	end
	local paint, SP = look.paint or spec.color, Enum.Material.SmoothPlastic
	local dark = Color3.fromRGB(14, 17, 24)
	local glass = Color3.fromRGB(26, 40, 52)
	local chrome = Color3.fromRGB(190, 198, 208)
	local rimColor = look.rims or chrome
	local body = add("Chassis", Vector3.new(5.6, .9, 9.4), Vector3.zero, paint, SP, .25)
	c.PrimaryPart = body
	if lift ~= 0 then
		body.Transparency = 1
		add("Body", Vector3.new(5.6, .9, 9.4), Vector3.zero, paint, SP, .25)
	end
	add("Hood", Vector3.new(4.9, .45, 3.3), Vector3.new(0, .62, -2.9), paint, SP, .3)
	add("Nose", Vector3.new(5.0, .55, 1.3), CFrame.new(0, .2, -4.55) * CFrame.Angles(math.rad(-10),0,0), paint, SP, .25)
	add("Rear deck", Vector3.new(5.0, .5, 2.2), Vector3.new(0, .62, 3.3), paint, SP, .3)
	add("Cabin", Vector3.new(4.1, spec.height*.8, 3.0), Vector3.new(0, .55+spec.height*.4, .55), glass, Enum.Material.Glass, .15)
	add("Roof", Vector3.new(3.9, .22, 2.4), Vector3.new(0, .62+spec.height*.8, .55), paint, SP, .3)
	add("Windshield", Vector3.new(3.9, .15, 2.1), CFrame.new(0, .55+spec.height*.4, -1.55) * CFrame.Angles(math.rad(-38),0,0), glass, Enum.Material.Glass, .2)
	add("Rear window", Vector3.new(3.9, .15, 1.8), CFrame.new(0, .55+spec.height*.4, 2.45) * CFrame.Angles(math.rad(34),0,0), glass, Enum.Material.Glass, .2)
	add("Splitter", Vector3.new(5.9, .25, 1.1), Vector3.new(0, -.5, -4.7), dark)
	add("Diffuser", Vector3.new(5.2, .3, 1.2), Vector3.new(0, -.48, 4.7), dark)
	if kind == "gt" or kind == "hyper" then
		add("Rear wing", Vector3.new(5.7,.2,1.1), Vector3.new(0, 1.55, 4.2), dark)
		add("Wing strut L", Vector3.new(.25,.9,.5), Vector3.new(-1.6, 1.1, 4.2), dark)
		add("Wing strut R", Vector3.new(.25,.9,.5), Vector3.new(1.6, 1.1, 4.2), dark)
	end
	local roofY = .62 + spec.height * .8
	if kind == "truck" then
		add("Bull bar", Vector3.new(5.2,.7,.5), Vector3.new(0,.1,-5.1), dark, Enum.Material.Metal)
		add("Roof rack", Vector3.new(3.8,.15,2.6), Vector3.new(0, roofY+.25, .55), dark)
		add("Light bar", Vector3.new(3,.25,.3), Vector3.new(0, roofY+.4, -.6), Color3.fromRGB(255,244,214), Enum.Material.Neon)
		add("Spare wheel", Vector3.new(.6,2,2), CFrame.new(0,.9,5.0) * CFrame.Angles(0, math.rad(90), 0), dark)
	elseif kind == "muscle" then
		add("Hood scoop", Vector3.new(1.5,.4,1.8), Vector3.new(0,.95,-2.7), dark)
		add("Spoiler", Vector3.new(5.0,.2,.6), Vector3.new(0,.98,4.6), dark)
		for _, x in ipairs({-.7, .7}) do
			add("Racing stripe hood", Vector3.new(.45,.04,3.3), Vector3.new(x,.87,-2.9), Color3.fromRGB(240,240,240))
			add("Racing stripe roof", Vector3.new(.45,.04,2.4), Vector3.new(x,roofY+.12,.55), Color3.fromRGB(240,240,240))
			add("Racing stripe deck", Vector3.new(.45,.04,2.2), Vector3.new(x,.9,3.3), Color3.fromRGB(240,240,240))
		end
	elseif kind == "hyper" then
		for _, x in ipairs({-1, 1}) do
			add("Side intake", Vector3.new(.3,.5,1.6), Vector3.new(x*2.82,.2,.8), dark)
			add("Canard", Vector3.new(.9,.08,.5), Vector3.new(x*2.9,-.2,-4.2), dark)
		end
		add("Center fin", Vector3.new(.15,.7,3), Vector3.new(0,roofY+.3,2.2), paint, SP, .3)
	elseif kind == "rally" then
		add("Roof scoop", Vector3.new(1.6,.4,1), Vector3.new(0,roofY+.25,-.4), dark)
		add("Big spoiler", Vector3.new(5.0,.25,1.2), Vector3.new(0,1.55,4.3), dark)
		for _, x in ipairs({-1.2,-.4,.4,1.2}) do
			add("Rally lamp", Vector3.new(.6,.35,.35), Vector3.new(x,.62,-5.05), Color3.fromRGB(255,244,200), Enum.Material.Neon)
		end
		add("Mud flap L", Vector3.new(.1,.9,.8), Vector3.new(-2.8,-.7,3.9), dark)
		add("Mud flap R", Vector3.new(.1,.9,.8), Vector3.new(2.8,-.7,3.9), dark)
	end
	local stripe = look.stripe or Color3.fromRGB(240,245,255)
	add("Center stripe", Vector3.new(.55,.05,3.2), Vector3.new(0,.87,-2.9), stripe)
	add("Center stripe rear", Vector3.new(.55,.05,2), Vector3.new(0,.9,3.3), stripe)
	add("Plate", Vector3.new(1.5,.5,.06), Vector3.new(0,.05,4.76), Color3.fromRGB(235,235,225))
	if look.glow then
		local g = add("Underglow", Vector3.new(4.6,.1,8.4), Vector3.new(0,-.6,0), look.glow, Enum.Material.Neon)
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness = look.glow, 16, 2
		l.Parent = g
	end
	for _, x in ipairs({-1, 1}) do
		add("Side skirt", Vector3.new(.35,.35,5), Vector3.new(x*2.75,-.35,0), dark)
		add("Door line", Vector3.new(.05,.5,.05), Vector3.new(x*2.82,.15,.2), dark)
		add("Mirror", Vector3.new(.6,.35,.4), Vector3.new(x*2.55, .95, -1.0), paint, SP, .25)
		local exhaust = add("Exhaust", Vector3.new(.7,.7,.5), Vector3.new(x*1.1,-.2,4.8), chrome, Enum.Material.Metal, .5)
		local flame = Instance.new("ParticleEmitter")
		flame.Enabled, flame.Rate, flame.Lifetime, flame.Speed = false, 140, NumberRange.new(.2,.35), NumberRange.new(24,32)
		flame.EmissionDirection = Enum.NormalId.Back
		flame.LightEmission, flame.Size = 1, NumberSequence.new({NumberSequenceKeypoint.new(0,1.4), NumberSequenceKeypoint.new(1,0)})
		if look.flame then
			flame.Color = ColorSequence.new(look.flame:Lerp(Color3.new(1,1,1), .45), look.flame)
		else
			flame.Color = ColorSequence.new(Color3.fromRGB(255,210,90), Color3.fromRGB(255,60,20))
		end
		flame.Parent = exhaust
		table.insert(fx.flame, flame)
		add("Intake", Vector3.new(1.2,.45,.12), Vector3.new(x*1.6,.2,-4.9), dark)
		for _, z in ipairs({-2.9, 2.9}) do
			local r = .95 * wheel
			local at2 = CFrame.new(x*2.65, -1.33 + r, z)
			add("Arch", Vector3.new(.5,.18,2.5), Vector3.new(x*2.65,.62,z), dark)
			local tire = add("Tire", Vector3.new(1.2*wheel, 1.9*wheel, 1.9*wheel), at2, dark, SP)
			tire.Shape = Enum.PartType.Cylinder
			local rim = add("Rim", Vector3.new(1.25*wheel,1.15*wheel,1.15*wheel), at2, rimColor, Enum.Material.Metal, .5)
			rim.Shape = Enum.PartType.Cylinder
			local disc = add("Brake disc", Vector3.new(1.3*wheel,.8*wheel,.8*wheel), at2, Color3.fromRGB(70,74,80), Enum.Material.Metal)
			disc.Shape = Enum.PartType.Cylinder
			local hub = add("Hub", Vector3.new(1.32*wheel,.35*wheel,.35*wheel), at2, paint, SP)
			hub.Shape = Enum.PartType.Cylinder
			if z > 0 then
				local smoke = Instance.new("ParticleEmitter")
				smoke.Enabled, smoke.Rate, smoke.Lifetime, smoke.Speed = false, 45, NumberRange.new(.6,1.1), NumberRange.new(3,7)
				smoke.EmissionDirection = Enum.NormalId.Bottom
				smoke.Size = NumberSequence.new({NumberSequenceKeypoint.new(0,1.2), NumberSequenceKeypoint.new(1,5)})
				smoke.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0,.45), NumberSequenceKeypoint.new(1,1)})
				smoke.Color = ColorSequence.new(look.smoke or Color3.fromRGB(205,205,205))
				smoke.Parent = tire
				table.insert(fx.smoke, smoke)
			end
		end
		local lamp = add("Headlamp", Vector3.new(1.1,.3,.13), Vector3.new(x*1.7,.2,-4.95), Color3.fromRGB(190,244,255), Enum.Material.Neon)
		local beam = Instance.new("SpotLight")
		beam.Face, beam.Angle, beam.Range, beam.Brightness, beam.Color = Enum.NormalId.Front, 60, 70, 3, Color3.fromRGB(220,240,255)
		beam.Parent = lamp
		local tail = add("Tail lamp", Vector3.new(1.2,.25,.13), Vector3.new(x*1.9,.25,4.78), Color3.fromRGB(255,50,72), Enum.Material.Neon)
		local glow = Instance.new("PointLight")
		glow.Color, glow.Range, glow.Brightness = Color3.fromRGB(255,40,60), 7, 1
		glow.Parent = tail
	end
	return c, fx
end

local function send(player, kind, ...)
	if player.Parent == Players then remote:FireClient(player, kind, ...) end
end

local function msend(player, kind, ...)
	if player.Parent == Players then meta:FireClient(player, kind, ...) end
end

-- keep every client's coin bar in sync: on every change, and again every few seconds
do
	Stats.onChange = function(player, coins) msend(player, "Wallet", coins) end
	task.spawn(function()
		while true do
			task.wait(3)
			for _, p in ipairs(Players:GetPlayers()) do msend(p, "Wallet", Stats.coins(p)) end
		end
	end)
end

local function rootOf(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then return character:FindFirstChild("HumanoidRootPart") end
end

local function clearAttributes(player)
	player:SetAttribute("Boost", 0)
	player:SetAttribute("Drifting", false)
	player:SetAttribute("Boosting", false)
end

local function returnToGarage(player, state)
	if state.car then state.car:Destroy() end
	state.car, state.race, state.fx = nil, nil, nil
	clearAttributes(player)
	local root = state.root
	if root and root.Parent then
		root.Anchored = false
		if player.Character == root.Parent then
			player.Character:PivotTo(lobby.Spawn.CFrame + Vector3.new(0,4,0))
		end
	end
	state.root = nil
end

local function setLights(track, count, green)
	local key = green and -1 or count
	if track.lightKey == key then return end
	track.lightKey = key
	for i, p in ipairs(track.lights) do
		local on = green or i <= count
		p.Color = on and (green and Color3.fromRGB(60,255,90) or Color3.fromRGB(255,40,40)) or Color3.fromRGB(45,12,12)
		p.Material = on and Enum.Material.Neon or Enum.Material.SmoothPlastic
		local l = p:FindFirstChildOfClass("PointLight")
		if l then l.Enabled, l.Color = on, p.Color end
	end
end

local function board(track)
	local count = #track.queue
	track.label.Text = string.upper(track.model.Name).."\n"..track.laps.." LAP"..(track.laps == 1 and "" or "S").."  -  "
		..(track.race and "RACE IN PROGRESS" or (count.."/"..maxDrivers.." IN QUEUE"))
	for _, p in ipairs(track.queue) do
		send(p, "Queue", track.model.Name, count, track.deadline or 0, track.race ~= nil)
	end
end

local function unqueue(player, state)
	local track = state.queue
	if not track then return end
	local index = table.find(track.queue, player)
	if index then table.remove(track.queue, index) end
	state.queue = nil
	if #track.queue == 0 then
		track.deadline = nil
	elseif #track.queue == 1 and track.deadline then
		track.deadline = math.max(track.deadline, clock(workspace) + 5)
	end
	board(track)
end

local function leave(player, state)
	unqueue(player, state)
	if state.race then
		state.race.drivers[player] = nil
		returnToGarage(player, state)
	elseif state.free then
		state.free = nil
		returnToGarage(player, state)
	end
	send(player, "Lobby")
end

-- per-car state shared by races and free roam ------------------------------------
local function initCar(player, state, car, fx, at)
	state.car, state.fx = car, fx
	state.position = at.Position - Vector3.new(0,1.31,0)
	state.pitch, state.height, state.slip = 0, nil, 0
	state.yaw = math.atan2(-at.LookVector.X, -at.LookVector.Z)
	state.speed, state.throttle, state.steer, state.lastInput = 0, 0, 0, 0
	state.driftHeld, state.boostHeld, state.drifting, state.boosting = false, false, false, false
	state.meter, state.boostT, state.meterShown = 0, 0, -1
	state.up = Stats.up(player)
	state.rec, state.recT = {}, 0
	state.safe = at
	state.finished, state.lastReset, state.touching = false, 0, false
	clearAttributes(player)
end

-- speed / steering / drift / boost model (shared) --------------------------------
local function simulate(player, state, spec, dt, now, topCap)
	local active = now - state.lastInput < .55
	local throttle = active and state.throttle or 0
	local steer = active and state.steer or 0
	local up = state.up
	local top = topCap * (1 + .03 * up.Engine)
	local rate = throttle == 0 and 25 or spec.accel * (1 + .06 * up.Accel)

	if active and state.boostHeld and state.boostT <= 0 and state.meter >= 25 then
		state.boostT = 1 + state.meter / 100 * 2.5
		state.meter = 0
	end
	if state.boostT > 0 then
		state.boostT -= dt
		top *= 1.3
		throttle = 1
		rate = math.max(rate, spec.accel * 2)
	end

	local drifting = active and state.driftHeld and state.speed > 35 and math.abs(steer) > .2
	if drifting then
		state.meter = math.min(100, state.meter + dt * 26 * (1 + .2 * up.Boost) * (player:GetAttribute("Pass_Boost") and 1.5 or 1) * math.abs(steer))
	end
	state.slip += ((drifting and steer * .45 or 0) - state.slip) * math.min(1, dt * 7)

	local target = throttle > 0 and top or (throttle < 0 and -20 or 0)
	if throttle < 0 and state.speed > 0 then rate = 94 end
	state.speed += math.clamp(target - state.speed, -rate * dt, rate * dt)
	local turn = spec.turn * (1 + .04 * up.Handling) * math.clamp(math.abs(state.speed) / 21, 0, 1) * (drifting and 1.35 or 1)
	state.yaw -= steer * turn * math.sign(state.speed) * dt

	if drifting ~= state.drifting then
		state.drifting = drifting
		for _, e in ipairs(state.fx.smoke) do e.Enabled = drifting end
		player:SetAttribute("Drifting", drifting)
	end
	local boosting = state.boostT > 0
	if boosting ~= state.boosting then
		state.boosting = boosting
		for _, e in ipairs(state.fx.flame) do e.Enabled = boosting end
		player:SetAttribute("Boosting", boosting)
	end
	local shown = math.floor(state.meter)
	if shown ~= state.meterShown then
		state.meterShown = shown
		player:SetAttribute("Boost", shown)
	end
end

-- races ---------------------------------------------------------------------------
local function start(track, now, list)
	local waiting = list
	if not waiting then
		waiting = track.queue
		track.queue, track.deadline = {}, nil
	end
	local race = {drivers = {}, results = {}, podium = {}, start = now + COUNTDOWN,
		expires = now + COUNTDOWN + track.limit, track = track}
	track.race = race
	local gridIndex = 0
	for _, player in ipairs(waiting) do
		local state, root = states[player], rootOf(player)
		if state then
			state.queue = nil
			if root then
				local offset = gridIndex % 2 == 0 and -4 or 4
				local at = track.gates[1] * CFrame.new(offset, 1.55, 6 + math.floor(gridIndex/2)*8)
				gridIndex += 1
				state.root, state.race = root, race
				root.Anchored = true
				player.Character:PivotTo(track.holding.CFrame + Vector3.new(0,4,0))
				local car, fx = buildCar(tostring(player.UserId), cars[state.pick], at, Stats.look(player))
				car.Parent = live
				initCar(player, state, car, fx, at)
				state.gate, state.lap, state.lapStart = 2, 1, race.start
				race.drivers[player] = state
				send(player, "Race", track.model.Name, track.laps, race.start, #waiting, track.gates[2].Position)
				task.spawn(function()
					local data = Stats.getGhost(player, track.model.Name)
					if data and state.race == race then send(player, "Ghost", track.model.Name, data) end
				end)
			else
				send(player, "Lobby")
			end
		end
	end
	race.racers = gridIndex
	board(track)
end

local function reset(state)
	local at = state.safe
	state.position = at.Position - Vector3.new(0,1.31,0)
	state.pitch, state.slip = 0, 0
	state.yaw = math.atan2(-at.LookVector.X, -at.LookVector.Z)
	state.speed, state.height = 0, nil
	state.car:PivotTo(at)
end

local BOUNDS = {x = 272, zMin = -272, zMax = 272}  -- the whole meadow

local function freeStart(player, state)
	local root = rootOf(player)
	if not root then return end
	local at = lobby.FreeSpawn.CFrame * CFrame.new(0, 1.31, 0)
	state.root, state.free = root, true
	root.Anchored = true
	player.Character:PivotTo(tracks[1].holding.CFrame + Vector3.new(0,4,0))
	local car, fx = buildCar(tostring(player.UserId), cars[state.pick], at, Stats.look(player))
	car.Parent = live
	initCar(player, state, car, fx, at)
	send(player, "Free")
end

local function freeDrive(player, state, dt, now)
	local spec = cars[state.pick]
	simulate(player, state, spec, dt, now, spec.speed)
	local angle = CFrame.Angles(0, state.yaw, 0)
	local p = state.position + angle.LookVector * (state.speed * dt)
	local x, z = math.clamp(p.X, -BOUNDS.x, BOUNDS.x), math.clamp(p.Z, BOUNDS.zMin, BOUNDS.zMax)
	if x ~= p.X or z ~= p.Z then state.speed *= -.25 end
	state.position = Vector3.new(x, 0, z)
	state.car:PivotTo(CFrame.new(state.position + Vector3.new(0,1.31,0)) * CFrame.Angles(0, state.yaw - state.slip, 0))
end

local function r1(v) return math.floor(v * 10 + .5) / 10 end

local WALL_LIMIT = 14.6   -- car centre limit: barrier inner face (17.2) minus half the car width

local function drive(player, state, race, dt, now)
	if state.finished or now < race.start then return end
	local spec, track = cars[state.pick], race.track
	local nearest, best, bestZ = math.huge, nil, 0
	for _, segment in ipairs(track.segments) do
		local point = segment.at:PointToObjectSpace(state.position)
		local length = math.max(0, math.abs(point.Z) - segment.half)
		local d = point.X * point.X + length * length
		if d < nearest then nearest, best, bestZ = d, segment, point.Z end
	end
	simulate(player, state, spec, dt, now, spec.speed)
	local angle = CFrame.Angles(0, state.yaw, 0)
	local previous = state.position
	state.position += angle.LookVector * (state.speed * dt)
	if nearest > 43^2 then reset(state) return end

	-- solid barriers: keep the car inside the walls, scrape along them and lose speed
	local lp = best.at:PointToObjectSpace(state.position)
	if math.abs(lp.X) > WALL_LIMIT then
		local right = best.at.RightVector
		right = Vector3.new(right.X, 0, right.Z).Unit
		state.position -= right * math.sign(lp.X) * (math.abs(lp.X) - WALL_LIMIT)
		if not state.touching then state.speed *= .7 end
		state.touching = true
		state.speed *= math.max(0, 1 - 1.6 * dt)
		if state.speed > 0 then
			local look = best.at.LookVector
			local trackYaw = math.atan2(-look.X, -look.Z)
			local diff = (trackYaw - state.yaw + math.pi) % (2 * math.pi) - math.pi
			state.yaw += diff * math.min(1, dt * 5)
		end
	else
		state.touching = false
	end
	local local_z = best.at:PointToObjectSpace(state.position).Z
	local surface = best.at:PointToWorldSpace(Vector3.new(0, best.top, math.clamp(local_z, -best.half, best.half))).Y
	state.height = state.height and state.height + (surface - state.height) * math.min(1, dt * 14) or surface
	state.position = Vector3.new(state.position.X, state.height, state.position.Z)
	state.pitch += (best.pitch - state.pitch) * math.min(1, dt * 6)
	local visualYaw = state.yaw - state.slip
	state.car:PivotTo(CFrame.new(state.position + Vector3.new(0,1.31,0)) * CFrame.Angles(0, visualYaw, 0) * CFrame.Angles(state.pitch, 0, 0))

	-- ghost recording (8 samples per second)
	state.recT += dt
	if state.recT >= .125 then
		state.recT -= .125
		local r, p = state.rec, state.position
		r[#r+1], r[#r+2], r[#r+3], r[#r+4] = r1(p.X), r1(p.Y + 1.31), r1(p.Z), math.floor(visualYaw * 100 + .5) / 100
	end

	local gate = track.gates[state.gate]
	local before = gate:PointToObjectSpace(previous)
	local after = gate:PointToObjectSpace(state.position)
	if before.Z <= 0 or after.Z > 0 then return end
	local crossing = before:Lerp(after, before.Z/(before.Z-after.Z))
	if math.abs(crossing.X) > 15.75 then return end
	state.safe = gate * CFrame.new(0,1.55,-2)
	if state.gate == 1 then
		local lapTime = now - state.lapStart
		state.lapStart = now
		local improved = Stats.lap(player, track.model.Name, lapTime)
		if improved then Stats.saveGhost(player, track.model.Name, state.rec) end
		state.rec, state.recT = {}, 0
		send(player, "Lap", lapTime, improved, now)
		if state.lap == track.laps then
			state.finished = true
			local position = #race.results + 1
			table.insert(race.results, {name = player.DisplayName, time = now-race.start})
			if position <= 3 then
				race.podium[position] = {name = player.DisplayName, time = now-race.start, pick = state.pick,
					look = Stats.look(player), userId = player.UserId}
			end
			if position == 1 and (race.racers or 0) >= 2 then Stats.win(player) end
			local reward = (race.racers or 0) >= 2 and (PAYOUT[position] or 20) or 20
			if improved then reward += 40 end
			if player:GetAttribute("Pass_Double") then reward *= 2 end
			local okCoins, total = pcall(Stats.addCoins, player, reward)
			if not okCoins then
				warn("addCoins failed:", total)
				workspace:SetAttribute("StatsError", "addCoins failed: " .. tostring(total))
			elseif total == nil then
				workspace:SetAttribute("StatsError", "No stats profile for " .. player.Name .. " - coins not saved")
			end
			send(player, "Finish", position, now-race.start)
			send(player, "Reward", reward)
			return
		end
		state.lap += 1
	end
	state.gate = state.gate % #track.gates + 1
	state.crossed = (state.crossed or 0) + 1
	send(player, "Gate", state.lap, track.gates[state.gate].Position)
end

-- podium --------------------------------------------------------------------------
local podiumToken = 0
local function clearPodium()
	podiumCars:ClearAllChildren()
	local podium = lobby:FindFirstChild("Podium")
	if podium then
		for _, slot in ipairs(podium:GetChildren()) do
			local tag = slot:FindFirstChild("Tag")
			if tag then tag.Enabled = false end
		end
	end
end

-- avatar racing gear (helmets etc.) ------------------------------------------------------
local okAvatar, Avatar = pcall(function() return require(script.Parent:WaitForChild("Avatar", 10)) end)
if not okAvatar then warn("Avatar module failed:", Avatar) end
local GEAR = {"helmet", "face", "back", "aura"}
local function refreshGear(player)
	if not okAvatar or not player.Character then return end
	local idx = {}
	for _, kind in ipairs(GEAR) do idx[kind] = player:GetAttribute("Eq_" .. kind) or 1 end
	local ok, err = pcall(Avatar.apply, player.Character, idx)
	if not ok then warn("Avatar gear failed:", err) end
end

local function makeTrophy()
	local m = Instance.new("Model")
	m.Name = "Trophy"
	local function bit(size, cf, shape)
		local p = Instance.new("Part")
		p.Size, p.CFrame, p.Color = size, cf, Color3.fromRGB(255,205,64)
		p.Material, p.CanCollide, p.Massless = Enum.Material.Metal, false, true
		p.Reflectance = .25
		if shape then p.Shape = shape end
		p.Parent = m
		return p
	end
	local base = bit(Vector3.new(.9,.25,.9), CFrame.new(0,0,0))
	bit(Vector3.new(.25,.7,.25), CFrame.new(0,.47,0))
	bit(Vector3.new(1.1,1.4,1.4), CFrame.new(0,1.3,0) * CFrame.Angles(0,0,math.pi/2), Enum.PartType.Cylinder)
	bit(Vector3.new(.2,.9,.2), CFrame.new(.8,1.35,0))
	bit(Vector3.new(.2,.9,.2), CFrame.new(-.8,1.35,0))
	for _, p in ipairs(m:GetChildren()) do
		if p ~= base then
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1, w.Parent = base, p, base
		end
	end
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = Color3.fromRGB(255,214,110), 12, 2
	light.Parent = base
	m.PrimaryPart = base
	return m
end

local function celebrateWinner(info, slot, token)
	local top = slot.Position.Y + slot.Size.Y / 2
	-- confetti cannon above the podium
	local cannon = Instance.new("Part")
	cannon.Anchored, cannon.CanCollide, cannon.Transparency, cannon.Size = true, false, 1, Vector3.new(1,1,1)
	cannon.Position = Vector3.new(slot.Position.X, top + 18, slot.Position.Z)
	cannon.Parent = podiumCars
	local e = Instance.new("ParticleEmitter")
	e.Rate, e.Lifetime, e.Speed = 0, NumberRange.new(2.5, 4), NumberRange.new(8, 22)
	e.EmissionDirection, e.SpreadAngle = Enum.NormalId.Bottom, Vector2.new(75, 75)
	e.Acceleration, e.Size = Vector3.new(0, -6, 0), NumberSequence.new(.45)
	e.RotSpeed, e.Rotation, e.LightEmission = NumberRange.new(-260, 260), NumberRange.new(0, 360), .25
	e.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255,80,90)), ColorSequenceKeypoint.new(.33, Color3.fromRGB(255,220,80)),
		ColorSequenceKeypoint.new(.66, Color3.fromRGB(90,230,255)), ColorSequenceKeypoint.new(1, Color3.fromRGB(230,90,255)),
	})
	e.Parent = cannon
	task.spawn(function()
		for _ = 1, 16 do
			if token ~= podiumToken then return end
			e:Emit(45)
			task.wait(.6)
		end
	end)

	-- the winner's avatar stands beside the car holding the trophy and cheering
	local trophy = makeTrophy()
	local rig
	local ok = pcall(function()
		local desc = Players:GetHumanoidDescriptionFromUserId(info.userId)
		rig = Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if token ~= podiumToken then if rig then rig:Destroy() end trophy:Destroy() return end
	local spot = Vector3.new(slot.Position.X + 4.4, top, slot.Position.Z)
	if ok and rig and rig:FindFirstChildOfClass("Humanoid") and rig:FindFirstChild("HumanoidRootPart") then
		rig.Name = "Winner"
		local hum = rig:FindFirstChildOfClass("Humanoid")
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		local root = rig.HumanoidRootPart
		root.Anchored = true
		rig.Parent = podiumCars
		if okAvatar and info.look and info.look.avatar then pcall(Avatar.apply, rig, info.look.avatar) end
		rig:PivotTo(CFrame.new(spot + Vector3.new(0, hum.HipHeight + root.Size.Y / 2, 0)) * CFrame.Angles(0, math.pi, 0))
		local hand = rig:FindFirstChild("RightHand")
		if hand then
			trophy.Parent = podiumCars
			trophy:PivotTo(hand.CFrame * CFrame.new(0, .6, 0))
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1, w.Parent = hand, trophy.PrimaryPart, trophy.PrimaryPart
		else
			trophy:Destroy()
		end
		local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum)
		local anim = Instance.new("Animation")
		anim.AnimationId = "rbxassetid://507770677"   -- Roblox's built-in R15 cheer
		local okAnim, track = pcall(function() return animator:LoadAnimation(anim) end)
		if okAnim and track then
			track.Looped = true
			track:Play()
		end
	else
		-- no avatar available: show the trophy floating above the winning car
		trophy.Parent = podiumCars
		trophy:PivotTo(CFrame.new(slot.Position.X, top + 6.5, slot.Position.Z) * CFrame.Angles(0, math.pi, 0))
		for _, p in ipairs(trophy:GetDescendants()) do if p:IsA("BasePart") then p.Anchored = true end end
	end
end

local function showPodium(race)
	local podium = lobby:FindFirstChild("Podium")
	if not podium or not race.podium[1] then return end
	clearPodium()
	local slots = {podium.First, podium.Second, podium.Third}
	local places = {"1ST", "2ND", "3RD"}
	for i, slot in ipairs(slots) do
		local info = race.podium[i]
		if info then
			local tag = slot.Tag
			tag.Label.Text = string.format("%s  %s\n%.2fs", places[i], info.name, info.time)
			tag.Enabled = true
			local top = slot.Position.Y + slot.Size.Y / 2
			local at = CFrame.new(slot.Position.X, top + 1.33, slot.Position.Z) * CFrame.Angles(0, math.pi, 0)
			local car = buildCar("Podium" .. i, cars[info.pick], at, info.look)
			car.Parent = podiumCars
		end
	end
	podiumToken += 1
	local token = podiumToken
	if race.podium[1] then
		task.spawn(celebrateWinner, race.podium[1], podium.First, token)
	end
	task.delay(40, function()
		if token == podiumToken then clearPodium() end
	end)
end

-- emotes --------------------------------------------------------------------------
local function flashLights(car)
	task.spawn(function()
		for _ = 1, 3 do
			for _, d in ipairs(car:GetDescendants()) do if d:IsA("SpotLight") then d.Brightness = 18 end end
			task.wait(.12)
			for _, d in ipairs(car:GetDescendants()) do if d:IsA("SpotLight") then d.Brightness = 3 end end
			task.wait(.12)
		end
	end)
end

local function emote(player, state, kind)
	local car = state.car
	if not car or not car.PrimaryPart then return end
	if kind == "Horn" then
		if HORN_ID ~= "" then
			local s = Instance.new("Sound")
			s.SoundId, s.Volume, s.RollOffMaxDistance = HORN_ID, 1.4, 350
			s.Parent = car.PrimaryPart
			s:Play()
			Debris:AddItem(s, 4)
		end
		flashLights(car)
	elseif kind == "Flash" then
		flashLights(car)
	elseif kind == "Celebrate" then
		local e = Instance.new("ParticleEmitter")
		e.Rate, e.Lifetime, e.Speed = 0, NumberRange.new(1.2, 2), NumberRange.new(25, 45)
		e.EmissionDirection, e.SpreadAngle = Enum.NormalId.Top, Vector2.new(70, 70)
		e.Acceleration, e.Size = Vector3.new(0, -35, 0), NumberSequence.new(.6)
		e.RotSpeed, e.LightEmission = NumberRange.new(-300, 300), .3
		e.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255,80,90)), ColorSequenceKeypoint.new(.33, Color3.fromRGB(255,220,80)),
			ColorSequenceKeypoint.new(.66, Color3.fromRGB(90,230,255)), ColorSequenceKeypoint.new(1, Color3.fromRGB(230,90,255)),
		})
		e.Parent = car.PrimaryPart
		e:Emit(90)
		Debris:AddItem(e, 3)
	end
end

-- private lobbies -----------------------------------------------------------------
local CODE_LETTERS = "ABCDEFGHJKLMNPQRSTUVWXYZ"
local function trackByName(name)
	for _, track in ipairs(tracks) do if track.model.Name == name then return track end end
end

local function lobbyBroadcast(l)
	local names = {}
	for _, m in ipairs(l.members) do table.insert(names, m.DisplayName) end
	for _, m in ipairs(l.members) do
		msend(m, "Lobby", l.code, l.track.model.Name, names, m == l.host)
	end
end

local function lobbyLeave(player, state)
	local l = state.lobby
	if not l then return end
	state.lobby = nil
	if l.host == player then
		lobbies[l.code] = nil
		for _, m in ipairs(l.members) do
			local s = states[m]
			if s then s.lobby = nil end
			msend(m, "LobbyClosed", m ~= player and "The host closed the lobby." or nil)
		end
	else
		local index = table.find(l.members, player)
		if index then table.remove(l.members, index) end
		msend(player, "LobbyClosed")
		lobbyBroadcast(l)
	end
end

local function lobbyCreate(player, state, trackName)
	if state.lobby or state.race or state.free or state.queue then
		msend(player, "Notice", "Leave your current queue / lobby first.") return
	end
	local track = type(trackName) == "string" and trackByName(trackName)
	if not track then return end
	local code
	repeat
		code = ""
		for _ = 1, 4 do
			local i = math.random(#CODE_LETTERS)
			code ..= string.sub(CODE_LETTERS, i, i)
		end
	until not lobbies[code]
	local l = {code = code, host = player, track = track, members = {player}}
	lobbies[code] = l
	state.lobby = l
	lobbyBroadcast(l)
end

local function lobbyJoin(player, state, code)
	if state.lobby or state.race or state.free or state.queue then
		msend(player, "Notice", "Leave your current queue / lobby first.") return
	end
	code = type(code) == "string" and string.upper(string.sub(code, 1, 4)) or ""
	local l = lobbies[code]
	if not l then msend(player, "Notice", "No lobby with code " .. code .. ".") return end
	if #l.members >= maxDrivers then msend(player, "Notice", "That lobby is full.") return end
	table.insert(l.members, player)
	state.lobby = l
	lobbyBroadcast(l)
end

local function lobbyStart(player, state)
	local l = state.lobby
	if not l or l.host ~= player then return end
	if l.track.race then msend(player, "Notice", "That track is busy - a race is running.") return end
	local list = {}
	for _, m in ipairs(l.members) do
		local s = states[m]
		if s then
			s.lobby = nil
			if not s.race and not s.free then table.insert(list, m) end
		end
		msend(m, "LobbyClosed")
	end
	lobbies[l.code] = nil
	start(l.track, clock(workspace), list)
end

-- car showroom: every car on a plinth with its stats ---------------------------------------
local function buildShowroom()
	local folder = Instance.new("Folder")
	folder.Name = "Showroom"
	folder.Parent = world
	local maxSpeed, maxAccel, maxTurn = 1, 1, 1
	for _, c in ipairs(cars) do
		maxSpeed, maxAccel, maxTurn = math.max(maxSpeed, c.speed), math.max(maxAccel, c.accel), math.max(maxTurn, c.turn)
	end
	local function mk(name, size, cf, color, material, solid)
		local p = piece(folder, name, size, cf, color)
		p.Material = material or Enum.Material.SmoothPlastic
		if solid then p.CanCollide = true end
		return p
	end
	local function label(parent, pos, size, text, textSize, color, align, bold)
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency, t.Position, t.Size, t.Text = 1, pos, size, text
		t.TextColor3, t.TextSize, t.TextXAlignment = color, textSize, align or Enum.TextXAlignment.Left
		t.Font = bold and Enum.Font.GothamBold or Enum.Font.Gotham
		t.Parent = parent
		return t
	end
	local function bar(parent, y, name, valueText, fraction, color)
		label(parent, UDim2.fromOffset(40, y), UDim2.fromOffset(360, 36), name, 26, Color3.fromRGB(162,184,211), nil, true)
		label(parent, UDim2.fromOffset(300, y), UDim2.fromOffset(360, 36), valueText, 30, Color3.fromRGB(238,245,255), Enum.TextXAlignment.Right, true)
		local back = Instance.new("Frame")
		back.Position, back.Size, back.BackgroundColor3, back.BorderSizePixel = UDim2.fromOffset(40, y + 40), UDim2.fromOffset(620, 14), Color3.fromRGB(31,48,70), 0
		back.Parent = parent
		local fill = Instance.new("Frame")
		fill.Size, fill.BackgroundColor3, fill.BorderSizePixel = UDim2.fromScale(math.clamp(fraction, 0, 1), 1), color, 0
		fill.Parent = back
	end

	local count, spacing, z = #cars, 26, 70
	for i, spec in ipairs(cars) do
		local x = (i - (count + 1) / 2) * spacing
		local yaw = math.rad(x > 0 and -26 or 26)
		if x == 0 then yaw = math.rad(18) end
		mk("Plinth", Vector3.new(17, 1.2, 19), CFrame.new(x, .6, z), Color3.fromRGB(22,28,40), Enum.Material.Concrete, true)
		mk("Plinth trim", Vector3.new(17.4, .15, .3), CFrame.new(x, 1.25, z - 9.7), spec.color, Enum.Material.Neon)
		local car = buildCar("Showroom" .. i, spec, CFrame.new(x, 1.2 + 1.33, z) * CFrame.Angles(0, yaw, 0), nil)
		for _, d in ipairs(car:GetDescendants()) do
			if d:IsA("SpotLight") then d:Destroy() end   -- no headlight glare in the showroom
		end
		car.Parent = folder
		local lamp = mk("Spot", Vector3.new(.5, .5, .5), CFrame.new(x, 17, z), Color3.fromRGB(255,255,255))
		lamp.Transparency = 1
		local spot = Instance.new("SpotLight")
		spot.Face, spot.Angle, spot.Range, spot.Brightness = Enum.NormalId.Bottom, 80, 40, 4
		spot.Parent = lamp

		local boardPart = mk("Stats board", Vector3.new(14, 10, .6), CFrame.new(x, 5, z + 12.6), Color3.fromRGB(12,17,28), Enum.Material.SmoothPlastic, true)
		local gui = Instance.new("SurfaceGui")
		gui.Face, gui.CanvasSize, gui.LightInfluence = Enum.NormalId.Front, Vector2.new(700, 500), 0
		gui.Parent = boardPart
		label(gui, UDim2.fromOffset(40, 24), UDim2.fromOffset(620, 56), string.upper(spec.name), 50, spec.color, nil, true)
		label(gui, UDim2.fromOffset(40, 82), UDim2.fromOffset(620, 30), spec.style, 24, Color3.fromRGB(162,184,211))
		bar(gui, 150, "TOP SPEED", string.format("%d KM/H", math.floor(spec.speed * 2 + .5)), spec.speed / maxSpeed, spec.color)
		bar(gui, 260, "ACCELERATION", string.format("%.1f / 10", spec.accel / maxAccel * 10), spec.accel / maxAccel, spec.color)
		bar(gui, 370, "HANDLING", string.format("%.1f / 10", spec.turn / maxTurn * 10), spec.turn / maxTurn, spec.color)
	end

	local sign = mk("Showroom sign", Vector3.new(46, 5, .6), CFrame.new(0, 15.5, z + 12.6), Color3.fromRGB(12,17,28), Enum.Material.SmoothPlastic, true)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.CanvasSize, gui.LightInfluence = Enum.NormalId.Front, Vector2.new(920, 100), 0
	gui.Parent = sign
	label(gui, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), "CAR SHOWROOM", 80, Color3.fromRGB(74,239,224), Enum.TextXAlignment.Center, true)
	mk("Showroom sign trim", Vector3.new(46.4, .3, .8), CFrame.new(0, 18.1, z + 12.6), Color3.fromRGB(74,239,224), Enum.Material.Neon)
end

local okShow, showError = pcall(buildShowroom)
if not okShow then warn("Showroom failed:", showError) end

-- world setup ---------------------------------------------------------------------
for _, model in ipairs(world.Tracks:GetChildren()) do
	local portal = lobby.Portals:WaitForChild(model.Name)
	local track = {model = model, laps = tonumber(model.Laps.Value), gates = {}, segments = {},
		queue = {}, label = portal.Sign.SurfaceGui.TextLabel, holding = model.Holding, lights = {}, limit = tonumber(model.TimeLimit.Value)}
	for _, p in ipairs(model.Gates:GetChildren()) do track.gates[tonumber(p.Name)] = p.CFrame end
	for _, p in ipairs(model.Road:GetChildren()) do
		table.insert(track.segments, {at = p.CFrame, half = p.Size.Z/2, top = p.Size.Y/2,
			pitch = math.asin(math.clamp(p.CFrame.LookVector.Y,-1,1))})
	end
	for _, p in ipairs(model.Lights:GetChildren()) do track.lights[tonumber(p.Name)] = p end
	table.insert(tracks, track)
	board(track)
	portal.Pad.ProximityPrompt.Triggered:Connect(function(player)
		local state, root = states[player], rootOf(player)
		if not state or not root or state.race or state.free or (root.Position-portal.Pad.Position).Magnitude > 14 then return end
		if state.lobby then msend(player, "Notice", "Leave your private lobby first.") return end
		if state.queue == track then leave(player,state) return end
		if #track.queue >= maxDrivers then send(player,"Notice","This queue is full.") return end
		unqueue(player,state)
		state.queue = track
		table.insert(track.queue,player)
		if not track.race then
			local now = clock(workspace)
			if #track.queue == 1 then track.deadline = now + 8 end
			if #track.queue == 2 then track.deadline = math.min(track.deadline, now + 5) end
			if #track.queue == maxDrivers then track.deadline = math.min(track.deadline, now+2) end
		end
		board(track)
	end)
end

lobby:WaitForChild("FreeDrive").ProximityPrompt.Triggered:Connect(function(player)
	local state, root = states[player], rootOf(player)
	if not state or not root or state.race or (root.Position-lobby.FreeDrive.Position).Magnitude > 14 then return end
	if state.free then leave(player, state) return end
	if state.lobby then msend(player, "Notice", "Leave your private lobby first.") return end
	unqueue(player, state)
	freeStart(player, state)
end)

local function addPlayer(player)
	local state = {pick = 1, lastCommand = 0}
	states[player] = state
	clearAttributes(player)
	player:SetAttribute("SelectedCar",1)
	-- Studio testing only: free coins every time you press Play (never runs in the published game)
	if Run:IsStudio() and STUDIO_TEST_COINS > 0 then
		task.spawn(function()
			for _ = 1, 60 do
				if player.Parent ~= Players then return end
				if player:GetAttribute("Coins") ~= nil then
					pcall(Stats.addCoins, player, STUDIO_TEST_COINS)
					return
				end
				task.wait(1)
			end
		end)
	end
	local pending = false
	player.AttributeChanged:Connect(function(name)
		if string.sub(name, 1, 3) == "Eq_" and not pending then
			pending = true
			task.delay(.2, function() pending = false refreshGear(player) end)
		end
	end)
	player.CharacterAppearanceLoaded:Connect(function() task.delay(.3, refreshGear, player) end)
	task.defer(refreshGear, player)
	player.CharacterRemoving:Connect(function() leave(player,state) end)
end
-- Robux items (game passes + coin packs) --------------------------------------------------
local Market = game:GetService("MarketplaceService")
local okShop, ShopData = pcall(function() return require(game.ReplicatedStorage:WaitForChild("Shop", 10)) end)
local robux = okShop and type(ShopData) == "table" and ShopData.robux or {passes = {}, packs = {}}

local function checkPasses(player)
	for _, pass in ipairs(robux.passes) do
		if pass.passId and pass.passId > 0 then
			local ok, owns = pcall(Market.UserOwnsGamePassAsync, Market, player.UserId, pass.passId)
			if ok and player.Parent then player:SetAttribute("Pass_" .. pass.id, owns) end
		end
	end
end
Players.PlayerAdded:Connect(function(player) task.spawn(checkPasses, player) end)
for _, player in ipairs(Players:GetPlayers()) do task.spawn(checkPasses, player) end

Market.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
	if not purchased then return end
	for _, pass in ipairs(robux.passes) do
		if pass.passId == passId then
			player:SetAttribute("Pass_" .. pass.id, true)
			msend(player, "Notice", pass.name .. " unlocked - thank you!")
		end
	end
end)

local handled = {}
Market.ProcessReceipt = function(info)
	if handled[info.PurchaseId] then return Enum.ProductPurchaseDecision.PurchaseGranted end
	local player = Players:GetPlayerByUserId(info.PlayerId)
	if not player then return Enum.ProductPurchaseDecision.NotProcessedYet end
	for _, pack in ipairs(robux.packs) do
		if pack.productId == info.ProductId and pack.productId > 0 then
			local ok = pcall(Stats.addCoins, player, pack.coins)
			if not ok then return Enum.ProductPurchaseDecision.NotProcessedYet end
			handled[info.PurchaseId] = true
			msend(player, "Notice", "+" .. pack.coins .. " coins - thank you!")
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

Players.PlayerAdded:Connect(addPlayer)
for _, p in ipairs(Players:GetPlayers()) do addPlayer(p) end
Players.PlayerRemoving:Connect(function(player)
	local state = states[player]
	if state then
		lobbyLeave(player, state)
		leave(player,state)
		states[player] = nil
	end
end)

remote.OnServerEvent:Connect(function(player, action, a, b, c, d)
	local state = states[player]
	if not state then return end
	local now = clock(workspace)
	if action == "Drive" then
		if (state.race or state.free) and not state.finished and now - state.lastInput >= 1/45
			and type(a) == "number" and type(b) == "number" and math.abs(a) <= 1 and math.abs(b) <= 1 then
			state.throttle, state.steer, state.lastInput = a, b, now
			state.driftHeld, state.boostHeld = c == true, d == true
		end
		return
	end
	if now - state.lastCommand < .15 then return end
	state.lastCommand = now
	if action == "Pick" and not state.race and not state.free and type(a) == "number" and a >= 1 and a <= #cars and a%1 == 0 then
		state.pick = a
		player:SetAttribute("SelectedCar",a)
	elseif action == "Leave" then
		leave(player,state)
	elseif action == "Reset" and ((state.race and not state.finished and now >= state.race.start) or state.free) and now - state.lastReset > 1 then
		state.lastReset = now
		reset(state)
	end
end)

meta.OnServerEvent:Connect(function(player, action, a, b)
	local state = states[player]
	if not state then return end
	local now = clock(workspace)
	if now - (state.lastMeta or 0) < .12 then return end
	state.lastMeta = now
	if action == "Buy" then
		if (a == "up" and type(b) == "string") or (type(a) == "string" and type(b) == "number") then
			local ok, message = Stats.buy(player, a, b)
			msend(player, ok and "Bought" or "Notice", ok and "Purchased!" or message)
		end
	elseif action == "RobuxBuy" then
		if type(a) == "string" and type(b) == "number" then
			if a == "pass" and robux.passes[b] and robux.passes[b].passId > 0 then
				pcall(Market.PromptGamePassPurchase, Market, player, robux.passes[b].passId)
			elseif a == "pack" and robux.packs[b] and robux.packs[b].productId > 0 then
				pcall(Market.PromptProductPurchase, Market, player, robux.packs[b].productId)
			end
		end
	elseif action == "ClaimDaily" then
		local ok, day, coins, item = Stats.claimDaily(player)
		if ok then
			msend(player, "DailyResult", day, coins, item)
			msend(player, "Wallet", Stats.coins and Stats.coins(player) or nil)
		else
			msend(player, "Notice", day)
		end
	elseif action == "Emote" then
		if now - (state.lastEmote or 0) >= .8 and (a == "Horn" or a == "Flash" or a == "Celebrate") then
			state.lastEmote = now
			emote(player, state, a)
		end
	elseif action == "LobbyCreate" then
		lobbyCreate(player, state, a)
	elseif action == "LobbyJoin" then
		lobbyJoin(player, state, a)
	elseif action == "LobbyLeave" then
		lobbyLeave(player, state)
	elseif action == "LobbyStart" then
		lobbyStart(player, state)
	end
end)

Run.Heartbeat:Connect(function(delta)
	local now = clock(workspace)
	local dt = math.min(delta,.08)
	for player, state in pairs(states) do
		if state.free and state.car then freeDrive(player, state, dt, now) end
	end
	for _, track in ipairs(tracks) do
		local race = track.race
		if race then
			local t = race.start - now
			if t > 0 then setLights(track, math.clamp(5 - math.ceil(t), 0, 4), false)
			elseif t > -2 then setLights(track, 4, true)
			else setLights(track, 0, false) end
			local pending = false
			for player, state in pairs(race.drivers) do
				drive(player,state,race,dt,now)
				pending = pending or not state.finished
			end
			-- live race order (5 times a second)
			race.orderT = (race.orderT or 0) + dt
			if race.orderT >= .2 and t < 1 then
				race.orderT = 0
				local list = {}
				for player, state in pairs(race.drivers) do
					local score
					if state.finished then
						score = 1e9
						for i, r in ipairs(race.results) do
							if r.name == player.DisplayName then score = 1e9 - i break end
						end
					else
						local g = track.gates[state.gate]
						local d = g and (g.Position - state.position).Magnitude or 0
						score = (state.crossed or 0) * 100000 - d
					end
					list[#list+1] = {score = score, name = player.DisplayName, id = player.UserId}
				end
				table.sort(list, function(a, b) return a.score > b.score end)
				local names, ids = {}, {}
				for i, e in ipairs(list) do names[i], ids[i] = e.name, e.id end
				for player in pairs(race.drivers) do send(player, "Order", names, ids) end
			end
			if not pending or now >= race.expires then
				race.endAt = race.endAt or (now + 4)
			end
			if race.endAt and now >= race.endAt then
				showPodium(race)
				for player, state in pairs(race.drivers) do
					returnToGarage(player,state)
					send(player,"Results",track.model.Name,race.results)
				end
				track.race = nil
				setLights(track, 0, false)
				if #track.queue > 0 then track.deadline = now + (#track.queue == 1 and 8 or 5) end
				board(track)
			end
		elseif track.deadline and now >= track.deadline then
			start(track,now)
		end
	end
end)
