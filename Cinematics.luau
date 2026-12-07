-- Cinematics: garage intro sweep, pre-race track fly-over, and the replay camera.
-- Anything here takes over the camera by setting the CamOverride attribute (RaceClient then stays out of the way).
local Players = game:GetService("Players")
local Run = game:GetService("RunService")
local Input = game:GetService("UserInputService")
local player = Players.LocalPlayer
local remote = game.ReplicatedStorage:WaitForChild("Circuit")
local world = workspace:WaitForChild("Midnight Circuit")
local live = world:WaitForChild("Race Cars")

local white = Color3.fromRGB(238,245,255)
local ink = Color3.fromRGB(13,21,35)
local blue = Color3.fromRGB(31,48,70)

local skip = false
Input.InputBegan:Connect(function(input, processed)
	local t = input.UserInputType
	if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch
		or input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.Return then
		skip = true
	end
end)

local function ease(t) t = math.clamp(t, 0, 1) return t * t * (3 - 2 * t) end
local function cam() return workspace.CurrentCamera end

local function takeCamera()
	player:SetAttribute("CamOverride", true)
	cam().CameraType = Enum.CameraType.Scriptable
	skip = false
end
local function releaseCamera(toCustom)
	if toCustom then cam().CameraType = Enum.CameraType.Custom end
	player:SetAttribute("CamOverride", false)
end

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "Cinematics", false, 50
gui.Parent = player:WaitForChild("PlayerGui")
local function caption(textValue, sub)
	local f = Instance.new("TextLabel")
	f.BackgroundTransparency, f.Text, f.TextColor3 = 1, textValue, white
	f.Font, f.TextSize, f.TextStrokeTransparency = Enum.Font.GothamBlack, 44, .4
	f.AnchorPoint, f.Position, f.Size = Vector2.new(.5, 0), UDim2.fromScale(.5, .1), UDim2.fromOffset(700, 60)
	f.Parent = gui
	local s = Instance.new("TextLabel")
	s.BackgroundTransparency, s.Text, s.TextColor3 = 1, sub or "", Color3.fromRGB(74,239,224)
	s.Font, s.TextSize, s.TextStrokeTransparency = Enum.Font.GothamBold, 18, .5
	s.AnchorPoint, s.Position, s.Size = Vector2.new(.5, 0), UDim2.fromScale(.5, .1), UDim2.fromOffset(700, 24)
	s.Position = UDim2.new(.5, 0, .1, 56)
	s.Parent = gui
	return function() f:Destroy() s:Destroy() end
end

-- 1. Garage intro ------------------------------------------------------------
task.spawn(function()
	local waited = 0
	while not player:GetAttribute("LoadingDone") and waited < 45 do task.wait(.25) waited += .25 end
	local char = player.Character or player.CharacterAdded:Wait()
	char:WaitForChild("HumanoidRootPart", 10)
	takeCamera()
	local clear = caption("MIDNIGHT CIRCUIT", "click or press space to skip")
	local center, duration, t0 = Vector3.new(0, 22, -10), 8, os.clock()
	while not skip do
		local t = (os.clock() - t0) / duration
		if t >= 1 then break end
		local e = ease(t)
		local ang = math.rad(210) * (1 - e)
		local radius, height = 380 - e * 190, 190 - e * 150
		cam().CFrame = CFrame.lookAt(center + Vector3.new(math.sin(ang) * radius, height, math.cos(ang) * radius),
			center + Vector3.new(0, 14 * (1 - e) + 6, 0))
		Run.RenderStepped:Wait()
	end
	clear()
	releaseCamera(true)
end)

-- 2. Pre-race fly-over ---------------------------------------------------------
local function spline(pts, u)
	-- Catmull-Rom through an open list of points, u in [0,1]
	local n = #pts - 1
	local f = math.clamp(u, 0, .9999) * n
	local i = math.floor(f) + 1
	local t = f - math.floor(f)
	local p1, p2 = pts[i], pts[i + 1]
	local p0, p3 = pts[i - 1] or p1, pts[i + 2] or p2
	return 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t * t * t)
end

local function flyover(trackName, raceStart)
	local model = world.Tracks:FindFirstChild(trackName)
	if not model then return end
	local gates = {}
	for _, g in ipairs(model.Gates:GetChildren()) do gates[tonumber(g.Name)] = g.Position end
	if #gates < 3 then return end
	local pts = {}
	for i = 1, #gates do pts[#pts + 1] = gates[i] + Vector3.new(0, 70, 0) end
	pts[#pts + 1] = gates[1] + Vector3.new(0, 70, 0)
	local available = raceStart - workspace:GetServerTimeNow() - 3.2
	if available < 2.5 then return end
	local duration = math.min(available, 6.5)
	takeCamera()
	local clear = caption(string.upper(trackName), "click to skip")
	Run.RenderStepped:Wait()   -- let RaceClient register the race mode first
	local t0 = os.clock()
	while not skip and player:GetAttribute("Mode") == "Race" do
		local t = (os.clock() - t0) / duration
		if t >= 1 then break end
		local e = ease(t)
		local here, ahead = spline(pts, e), spline(pts, math.min(e + .04, 1))
		local look = ahead - Vector3.new(0, 55, 0)
		local target = CFrame.lookAt(here, look)
		-- in the last moments blend into the chase camera
		local live1 = live:FindFirstChild(tostring(player.UserId))
		local chassis = live1 and live1:FindFirstChild("Chassis")
		if chassis and t > .8 then
			local at = chassis.CFrame
			local chase = CFrame.lookAt((at * CFrame.new(0, 8, 17)).Position, at.Position + at.LookVector * 10 + Vector3.new(0, 1.7, 0))
			target = target:Lerp(chase, ease((t - .8) / .2))
		end
		cam().CFrame = target
		Run.RenderStepped:Wait()
	end
	clear()
	releaseCamera(false)   -- RaceClient takes over the chase camera
end

-- 3. Race recording (for the replay) ---------------------------------------------
local rec, clones = nil, {}

local function startRecording()
	for _, c in pairs(clones) do c:Destroy() end
	table.clear(clones)
	rec = {active = true, times = {}, cars = {}, clock0 = os.clock(), me = false}
	player:SetAttribute("HasReplay", false)
	task.delay(1.5, function()
		for _, m in ipairs(live:GetChildren()) do
			if m:IsA("Model") then
				local ok, copy = pcall(function() return m:Clone() end)
				if ok and copy then clones[m.Name] = copy end
			end
		end
	end)
end

local accum = 0
Run.Heartbeat:Connect(function(dt)
	if not rec or not rec.active then return end
	accum += dt
	if accum < .05 then return end
	accum = 0
	local i = #rec.times + 1
	rec.times[i] = os.clock() - rec.clock0
	for _, m in ipairs(live:GetChildren()) do
		local chassis = m:FindFirstChild("Chassis")
		if chassis then
			local list = rec.cars[m.Name]
			if not list then list = {} rec.cars[m.Name] = list end
			list[i] = chassis.CFrame
			if m.Name == tostring(player.UserId) then rec.me = true end
		end
	end
end)

-- 3. Winner cutscene -----------------------------------------------------------
local function winCutscene(results)
	if not results or #results == 0 or player:GetAttribute("CamOverride") then return end
	takeCamera()
	player:SetAttribute("Podium", true)
	local c = cam()
	c.FieldOfView = 60
	local done = caption("WINNER: " .. string.upper(results[1].name), string.format("%.2f seconds", results[1].time))
	local t0, DURATION = os.clock(), 11
	while true do
		local t = os.clock() - t0
		if skip or t > DURATION then break end
		local pos, look
		if t < 4 then
			local a = ease(t / 4)
			pos = Vector3.new(0, 16, 0):Lerp(Vector3.new(0, 12, -22), a)
			look = Vector3.new(0, 5, -52)
		else
			local a = ease((t - 4) / 7)
			pos = Vector3.new(-16, 8, -30):Lerp(Vector3.new(5, 9, -33), a)
			look = Vector3.new(0, 5, -52):Lerp(Vector3.new(3, 8, -52), a)
		end
		c.CFrame = CFrame.lookAt(pos, look)
		Run.RenderStepped:Wait()
	end
	done()
	c.FieldOfView = 70
	player:SetAttribute("Podium", false)
	releaseCamera(true)
end

remote.OnClientEvent:Connect(function(kind, a, b, c)
	if kind == "Race" then
		startRecording()
		task.spawn(flyover, a, c)
	elseif kind == "Results" then
		if rec and rec.active then
			rec.active = false
			if rec.me and #rec.times > 40 then player:SetAttribute("HasReplay", true) end
		end
		task.spawn(winCutscene, b)
	end
end)

-- 4. Replay ------------------------------------------------------------------
local replaying = false
local function sampleCar(list, i)
	for k = i, math.max(i - 30, 1), -1 do
		if list[k] then return list[k], k end
	end
end

local function startReplay()
	if replaying or not rec or rec.active or #rec.times < 40 then return end
	if player:GetAttribute("CamOverride") then return end
	replaying = true
	takeCamera()
	player:SetAttribute("InRace", true)   -- show the race weather during the replay

	local folder = Instance.new("Folder")
	folder.Name = "Replay"
	folder.Parent = workspace
	local models = {}
	for name, source in pairs(clones) do
		local m = source:Clone()
		m.Parent = folder
		models[name] = m
	end
	local mine = tostring(player.UserId)
	local focusName = models[mine] and mine or next(models)

	local bar = Instance.new("Frame")
	bar.AnchorPoint, bar.Position, bar.Size = Vector2.new(.5, 1), UDim2.new(.5, 0, 1, -20), UDim2.fromOffset(470, 84)
	bar.BackgroundColor3, bar.BackgroundTransparency = ink, .2
	Instance.new("UICorner", bar).CornerRadius = UDim.new(0, 10)
	bar.Parent = gui
	local function btn(x, w, title)
		local b = Instance.new("TextButton")
		b.Position, b.Size, b.BackgroundColor3, b.TextColor3 = UDim2.fromOffset(x, 44), UDim2.fromOffset(w, 30), blue, white
		b.Font, b.TextSize, b.Text = Enum.Font.GothamBold, 13, title
		Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
		b.Parent = bar
		return b
	end
	local title = Instance.new("TextLabel")
	title.BackgroundTransparency, title.Position, title.Size = 1, UDim2.fromOffset(12, 6), UDim2.fromOffset(446, 18)
	title.Font, title.TextSize, title.TextColor3, title.TextXAlignment = Enum.Font.GothamBold, 13, white, Enum.TextXAlignment.Left
	title.Parent = bar
	local trackBack = Instance.new("Frame")
	trackBack.Position, trackBack.Size, trackBack.BackgroundColor3 = UDim2.fromOffset(12, 28), UDim2.fromOffset(446, 8), blue
	Instance.new("UICorner", trackBack).CornerRadius = UDim.new(1, 0)
	trackBack.Parent = bar
	local fill = Instance.new("Frame")
	fill.Size, fill.BackgroundColor3 = UDim2.fromScale(0, 1), Color3.fromRGB(74, 239, 224)
	Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)
	fill.Parent = trackBack
	local pauseB, speedB, camB, exitB = btn(12, 100, "PAUSE"), btn(122, 100, "SPEED 1x"), btn(232, 110, "CAMERA"), btn(352, 106, "EXIT REPLAY")

	local paused, speed, view, viewT = false, 1, 1, 0
	local speeds = {.5, 1, 2, 4}
	local speedIndex = 2
	local anchor
	local total = rec.times[#rec.times]
	local tcur = 0
	local views = {"CHASE", "TRACKSIDE", "HELICOPTER", "FRONT"}
	local done = false

	pauseB.Activated:Connect(function() paused = not paused pauseB.Text = paused and "PLAY" or "PAUSE" end)
	speedB.Activated:Connect(function()
		speedIndex = speedIndex % #speeds + 1
		speed = speeds[speedIndex]
		speedB.Text = "SPEED " .. speed .. "x"
	end)
	camB.Activated:Connect(function() view = view % #views + 1 anchor = nil viewT = 0 end)
	exitB.Activated:Connect(function() done = true end)

	local conn
	conn = Run.RenderStepped:Connect(function(dt)
		if done then return end
		player:SetAttribute("InRace", true)
		if not paused then tcur = math.min(total, tcur + dt * speed) end
		-- find sample index
		local lo, hi = 1, #rec.times
		while lo < hi do
			local mid = (lo + hi + 1) // 2
			if rec.times[mid] <= tcur then lo = mid else hi = mid - 1 end
		end
		local i = lo
		local alpha = i < #rec.times and (tcur - rec.times[i]) / (rec.times[i + 1] - rec.times[i]) or 0
		local focusCF
		for name, m in pairs(models) do
			local list = rec.cars[name]
			if list then
				local a = sampleCar(list, i)
				local b = sampleCar(list, math.min(i + 1, #rec.times)) or a
				if a then
					local cf = a:Lerp(b or a, alpha)
					m:PivotTo(cf)
					if name == focusName then focusCF = cf end
				end
			end
		end
		fill.Size = UDim2.fromScale(total > 0 and tcur / total or 0, 1)
		title.Text = string.format("REPLAY  -  %s   %d:%02d / %d:%02d", views[view], tcur // 60, tcur % 60, total // 60, total % 60)
		if focusCF then
			viewT += dt
			if viewT > 7 and not paused then view = view % #views + 1 anchor = nil viewT = 0 end
			local pos = focusCF.Position
			local target
			if views[view] == "CHASE" then
				target = CFrame.lookAt((focusCF * CFrame.new(0, 7, 18)).Position, pos + focusCF.LookVector * 8 + Vector3.new(0, 1.5, 0))
			elseif views[view] == "TRACKSIDE" then
				anchor = anchor or (pos + focusCF.RightVector * 45 + focusCF.LookVector * 50 + Vector3.new(0, 9, 0))
				target = CFrame.lookAt(anchor, pos)
			elseif views[view] == "HELICOPTER" then
				target = CFrame.lookAt(pos + Vector3.new(0, 95, 0) - focusCF.LookVector * 30, pos)
			else
				target = CFrame.lookAt((focusCF * CFrame.new(0, 3.5, -16)).Position, pos + Vector3.new(0, 1.5, 0))
			end
			cam().CFrame = cam().CFrame:Lerp(target, 1 - math.exp(-dt * 6))
		end
	end)

	while not done and player:GetAttribute("Mode") ~= "Queue" and player:GetAttribute("Mode") ~= "Race" do
		task.wait(.1)
	end
	conn:Disconnect()
	bar:Destroy()
	folder:Destroy()
	replaying = false
	player:SetAttribute("InRace", false)
	releaseCamera(true)
end

player:GetAttributeChangedSignal("ReplayRequest"):Connect(function()
	task.spawn(startReplay)
end)
