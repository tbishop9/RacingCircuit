-- Client-side weather loop: 5 min sunny -> 5 min storm -> repeat forever.
-- All clients stay in sync using the server clock and an epoch set by the server.
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local Run = game:GetService("RunService")
local Debris = game:GetService("Debris")
local player = Players.LocalPlayer

local SUNNY, RAINY, FADE = 90, 90, 15     -- seconds
-- Optional audio. Paste Roblox audio asset ids here (Creator Store) to hear the storm.
local RAIN_SOUND = "rbxassetid://1516791621"        -- looping rain ambience, e.g. "rbxassetid://123456"
local THUNDER_SOUNDS = {"rbxassetid://139319051979882", "rbxassetid://130457325001606"}    -- e.g. {"rbxassetid://111", "rbxassetid://222"}

local epoch = workspace:GetAttribute("WeatherEpoch")
while not epoch do
	workspace:GetAttributeChangedSignal("WeatherEpoch"):Wait()
	epoch = workspace:GetAttribute("WeatherEpoch")
end

local function smooth(x) x = math.clamp(x, 0, 1) return x * x * (3 - 2 * x) end
local function phase()
	local t = (workspace:GetServerTimeNow() - epoch) % (SUNNY + RAINY)
	local s
	if t < SUNNY - FADE then s = 0
	elseif t < SUNNY then s = smooth((t - (SUNNY - FADE)) / FADE)
	elseif t < SUNNY + RAINY - FADE then s = 1
	else s = 1 - smooth((t - (SUNNY + RAINY - FADE)) / FADE) end
	return s, t
end

local atmosphere = Lighting:WaitForChild("Atmosphere")
local grade = Lighting:WaitForChild("ColorCorrection")
local rgb = Color3.fromRGB
local sunny = {
	ClockTime = 14.3, Brightness = 3.2, Exposure = .1, Diffuse = 1,
	Ambient = rgb(112,122,142), Outdoor = rgb(140,150,172),
	Density = .3, Offset = .25, Color = rgb(196,208,226), Decay = rgb(170,150,130), Glare = .3, Haze = 1,
	Saturation = .15, Contrast = .08, Tint = rgb(255,248,238),
}
local storm = {
	ClockTime = 23.4, Brightness = 1.1, Exposure = .35, Diffuse = .6,
	Ambient = rgb(20,24,36), Outdoor = rgb(34,40,60),
	Density = .55, Offset = 0, Color = rgb(58,64,80), Decay = rgb(26,30,42), Glare = 0, Haze = 2.8,
	Saturation = -.18, Contrast = .18, Tint = rgb(205,218,245),
}
local function mix(a, b, s) return a + (b - a) * s end

local flashAmount = 0
local effective, blend = 0, 0   -- effective storm = cycle storm, but only while racing (garage is always sunny)
local function applyLighting(s)
	local f = flashAmount
	Lighting.ClockTime = mix(sunny.ClockTime, storm.ClockTime, s)
	Lighting.Brightness = mix(sunny.Brightness, storm.Brightness, s) + f * 5
	Lighting.ExposureCompensation = mix(sunny.Exposure, storm.Exposure, s) + f * .8
	Lighting.EnvironmentDiffuseScale = mix(sunny.Diffuse, storm.Diffuse, s)
	Lighting.Ambient = sunny.Ambient:Lerp(storm.Ambient, s):Lerp(rgb(170,185,230), f)
	Lighting.OutdoorAmbient = sunny.Outdoor:Lerp(storm.Outdoor, s):Lerp(rgb(200,212,255), f)
	atmosphere.Density = mix(sunny.Density, storm.Density, s)
	atmosphere.Offset = mix(sunny.Offset, storm.Offset, s)
	atmosphere.Color = sunny.Color:Lerp(storm.Color, s)
	atmosphere.Decay = sunny.Decay:Lerp(storm.Decay, s)
	atmosphere.Glare = mix(sunny.Glare, storm.Glare, s)
	atmosphere.Haze = mix(sunny.Haze, storm.Haze, s)
	grade.Saturation = mix(sunny.Saturation, storm.Saturation, s)
	grade.Contrast = mix(sunny.Contrast, storm.Contrast, s)
	grade.TintColor = sunny.Tint:Lerp(storm.Tint, s)
end

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset, gui.DisplayOrder = "Storm", false, true, -5
gui.Parent = player:WaitForChild("PlayerGui")

-- Weather indicator (top right)
local hudGui = Instance.new("ScreenGui")
hudGui.Name, hudGui.ResetOnSpawn = "WeatherHUD", false
hudGui.Parent = player.PlayerGui
local tag = Instance.new("TextLabel")
tag.AnchorPoint, tag.Position, tag.Size = Vector2.new(1,0), UDim2.new(1,-16,0,16), UDim2.fromOffset(250,30)
tag.BackgroundColor3, tag.BackgroundTransparency = Color3.fromRGB(13,21,35), .25
tag.TextColor3, tag.Font, tag.TextSize = Color3.fromRGB(238,245,255), Enum.Font.GothamBold, 14
Instance.new("UICorner", tag).CornerRadius = UDim.new(0,10)
tag.Parent = hudGui

-- Rain streaks drawn over the screen
local drops, DROPS = {}, 170
for i = 1, DROPS do
	local f = Instance.new("Frame")
	f.BackgroundColor3 = Color3.fromRGB(190, 205, 225)
	f.BorderSizePixel, f.Rotation, f.AnchorPoint = 0, 12, Vector2.new(.5, .5)
	f.Size = UDim2.fromOffset(math.random(1, 2), math.random(28, 70))
	f.BackgroundTransparency = .55 + math.random() * .3
	f.Visible = false
	f.Parent = gui
	drops[i] = {frame = f, x = math.random(), y = math.random(), speed = .9 + math.random() * .7}
end

local emitterPart = Instance.new("Part")
emitterPart.Anchored, emitterPart.CanCollide, emitterPart.CanTouch, emitterPart.CanQuery = true, false, false, false
emitterPart.Transparency, emitterPart.Size = 1, Vector3.new(90, 1, 90)
local rain = Instance.new("ParticleEmitter")
rain.Rate, rain.Lifetime = 0, NumberRange.new(.8, 1)
rain.Speed, rain.EmissionDirection = NumberRange.new(150, 190), Enum.NormalId.Bottom
rain.SpreadAngle = Vector2.new(4, 4)
rain.Orientation = Enum.ParticleOrientation.VelocityParallel
rain.Size, rain.Squash = NumberSequence.new(.35), NumberSequence.new(-3)
rain.Transparency = NumberSequence.new(.55)
rain.Color = ColorSequence.new(Color3.fromRGB(200, 215, 235))
rain.LightEmission, rain.LightInfluence = .2, .6
rain.Parent = emitterPart
emitterPart.Parent = workspace

local rainSound
if RAIN_SOUND ~= "" then
	rainSound = Instance.new("Sound")
	rainSound.SoundId, rainSound.Looped, rainSound.Volume = RAIN_SOUND, true, 0
	rainSound.Parent = gui
	rainSound:Play()
end

local flash = Instance.new("Frame")
flash.Size, flash.BackgroundColor3, flash.BackgroundTransparency, flash.BorderSizePixel = UDim2.fromScale(1,1), Color3.fromRGB(215,225,255), 1, 0
flash.ZIndex = 50
flash.Parent = gui

local function setFlash(amount)
	flashAmount = amount
	flash.BackgroundTransparency = 1 - amount * .35
end

local function bolt(origin)
	local folder = Instance.new("Folder")
	folder.Name = "Lightning"
	local points, steps = {}, 16
	local top = origin + Vector3.new(0, 520, 0)
	for i = 0, steps do
		local p = top:Lerp(origin, i / steps)
		if i > 0 and i < steps then p += Vector3.new(math.random(-40,40), 0, math.random(-40,40)) end
		points[i] = p
	end
	for i = 1, steps do
		local a, b = points[i-1], points[i]
		local seg = Instance.new("Part")
		seg.Anchored, seg.CanCollide, seg.CanTouch, seg.CanQuery, seg.CastShadow = true, false, false, false, false
		seg.Material, seg.Color = Enum.Material.Neon, Color3.fromRGB(225, 232, 255)
		seg.Size = Vector3.new(2.2, 2.2, (b-a).Magnitude)
		seg.CFrame = CFrame.lookAt((a+b)/2, b)
		seg.Parent = folder
	end
	local glow = Instance.new("PointLight")
	glow.Range, glow.Brightness, glow.Color = 140, 8, Color3.fromRGB(200,215,255)
	glow.Parent = folder:GetChildren()[steps]
	folder.Parent = workspace
	Debris:AddItem(folder, .35)
end

local function thunder(delay, strength)
	task.delay(delay, function()
		if #THUNDER_SOUNDS > 0 then
			local s = Instance.new("Sound")
			s.SoundId = THUNDER_SOUNDS[math.random(#THUNDER_SOUNDS)]
			s.Volume = math.clamp(strength, .3, 1.4)
			s.Parent = gui
			s:Play()
			Debris:AddItem(s, 20)
		end
		local t0 = os.clock()
		local conn
		conn = Run.RenderStepped:Connect(function()
			local k = 1 - (os.clock() - t0) / 1.1
			if k <= 0 then conn:Disconnect() return end
			local mag = .18 * k * strength
			workspace.CurrentCamera.CFrame *= CFrame.new((math.random()-.5)*mag, (math.random()-.5)*mag, 0)
		end)
	end)
end

task.spawn(function()
	task.wait(4)
	while true do
		if effective < .7 then
			task.wait(1)
		else
			local cam = workspace.CurrentCamera
			local dir = Vector3.new(math.random()-.5, 0, math.random()-.5).Unit
			local dist = math.random(250, 1100)
			bolt(Vector3.new(cam.CFrame.Position.X, 0, cam.CFrame.Position.Z) + dir * dist)
			for _, amount in ipairs({1, .1, .75, .05, .5, 0}) do
				setFlash(amount)
				task.wait(.05 + math.random() * .05)
			end
			setFlash(0)
			thunder(dist / 340, 1.2 - dist / 1200)
			task.wait(math.random(6, 17))
		end
	end
end)

local labelTimer = 0
Run.RenderStepped:Connect(function(dt)
	local cycle, t = phase()
	blend += ((player:GetAttribute("InRace") and 1 or 0) - blend) * (1 - math.exp(-dt * 1.2))
	local s = cycle * blend
	effective = s
	applyLighting(s)
	rain.Rate = 1800 * s
	if rainSound then rainSound.Volume = .45 * s end
	local cam = workspace.CurrentCamera
	emitterPart.CFrame = CFrame.new(cam.CFrame.Position + Vector3.new(0, 55, 0))
	local viewport = gui.AbsoluteSize
	local visible = math.floor(DROPS * s)
	for i, d in ipairs(drops) do
		d.frame.Visible = i <= visible
		if i <= visible then
			d.y += dt * d.speed * 1.6
			d.x -= dt * d.speed * .25
			if d.y > 1.1 then d.y, d.x = -.1, math.random() * 1.2 end
			d.frame.Position = UDim2.fromOffset(d.x * viewport.X, d.y * viewport.Y)
		end
	end
	labelTimer += dt
	if labelTimer > .5 then
		labelTimer = 0
		local raining = t >= SUNNY
		local left = math.ceil(raining and (SUNNY + RAINY - t) or (SUNNY - t))
		tag.Text = string.format("%s   •   race weather: %s %d:%02d%s", raining and "STORM" or "SUNNY",
			raining and "clears in" or "rain in", left // 60, left % 60, blend < .5 and "   (garage: always sunny)" or "")
		tag.Size = UDim2.fromOffset(blend < .5 and 520 or 330, 30)
	end
end)
