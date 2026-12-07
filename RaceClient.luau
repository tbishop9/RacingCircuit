local Players = game:GetService("Players")
local Input = game:GetService("UserInputService")
local Actions = game:GetService("ContextActionService")
local Run = game:GetService("RunService")
local player = Players.LocalPlayer
local remote = game.ReplicatedStorage:WaitForChild("Circuit")
local cars = require(game.ReplicatedStorage.Garage)
local live = workspace:WaitForChild("Midnight Circuit"):WaitForChild("Race Cars")
local white = Color3.fromRGB(238,245,255)
local muted = Color3.fromRGB(162,184,211)
local ink = Color3.fromRGB(13,21,35)
local blue = Color3.fromRGB(31,48,70)
local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn = "Circuit HUD", false
gui.Parent = player:WaitForChild("PlayerGui")

local function round(object)
	local corner = Instance.new("UICorner",object)
	corner.CornerRadius = UDim.new(0,10)
end

local function label(parent, position, size, value, fontSize, tint, bold)
	local item = Instance.new("TextLabel")
	item.BackgroundTransparency = 1
	item.Position, item.Size, item.Text = position,size,value
	item.TextXAlignment = Enum.TextXAlignment.Left
	item.TextColor3, item.TextSize = tint,fontSize
	item.Font = bold and Enum.Font.GothamBold or Enum.Font.Gotham
	item.Parent = parent
	return item
end

local panel = Instance.new("Frame",gui)
panel.Position, panel.Size = UDim2.fromOffset(16,16), UDim2.fromOffset(284,224)
panel.BackgroundColor3, panel.BackgroundTransparency = ink,.08
round(panel)
local heading = label(panel,UDim2.fromOffset(15,10),UDim2.fromOffset(254,28),"MIDNIGHT CIRCUIT",20,white,true)
local info = label(panel,UDim2.fromOffset(15,42),UDim2.fromOffset(254,46),"Choose a car, then enter any portal.",14,muted,false)
info.TextWrapped = true
info.TextYAlignment = Enum.TextYAlignment.Top

local function button(parent, y, title, callback)
	local b = Instance.new("TextButton")
	b.Position, b.Size = UDim2.fromOffset(15,y),UDim2.fromOffset(254,34)
	b.BackgroundColor3, b.TextColor3 = blue, white
	b.Font,b.TextSize,b.Text = Enum.Font.GothamBold,14,title
	b.Parent = parent
	round(b)
	b.Activated:Connect(callback)
	return b
end

local buttons = {}
for index, spec in ipairs(cars) do
	buttons[index] = button(panel,93+(index-1)*34,spec.name.."  /  "..spec.style,function()
		remote:FireServer("Pick",index)
	end)
	buttons[index].Size = UDim2.fromOffset(254,30)
end

local leave = button(panel,93,"LEAVE QUEUE",function() remote:FireServer("Leave") end)
local reset = button(panel,93,"RESPAWN CAR",function() remote:FireServer("Reset") end)
local marker = Instance.new("Part")
marker.Name, marker.Shape = "Next checkpoint", Enum.PartType.Ball
marker.Size, marker.Anchored = Vector3.new(2.4,2.4,2.4),true
marker.CanCollide, marker.CanTouch, marker.CanQuery = false,false,false
marker.Material, marker.Color = Enum.Material.Neon,Color3.fromRGB(69,244,230)
local beacon = Instance.new("BillboardGui",marker)
beacon.Size, beacon.AlwaysOnTop = UDim2.fromOffset(120,28),true
beacon.StudsOffsetWorldSpace = Vector3.new(0,2,0)
local nextText = label(beacon,UDim2.new(),UDim2.fromScale(1,1),"▼ CHECKPOINT",13,marker.Color,true)
nextText.TextStrokeTransparency = .3
nextText.TextXAlignment = Enum.TextXAlignment.Center

local mode, raceName, queueSize, deadline = "Lobby","",0,0
local busy, raceStart, lap, laps, racers = false,0,1,1,1
local controls = {}
local lastLap, lastBest = nil, false
local names = {"Accelerate","Brake","Left","Right","Drift","Boost"}
local bindings = {
	{Enum.KeyCode.W,Enum.KeyCode.Up,Enum.KeyCode.ButtonR2},
	{Enum.KeyCode.S,Enum.KeyCode.Down,Enum.KeyCode.ButtonL2},
	{Enum.KeyCode.A,Enum.KeyCode.Left,Enum.KeyCode.DPadLeft},
	{Enum.KeyCode.D,Enum.KeyCode.Right,Enum.KeyCode.DPadRight},
	{Enum.KeyCode.LeftShift,Enum.KeyCode.RightShift,Enum.KeyCode.ButtonL1},
	{Enum.KeyCode.Space,Enum.KeyCode.ButtonR1},
}
local positions = {UDim2.new(1,-105,1,-135),UDim2.new(1,-175,1,-75),UDim2.new(0,28,1,-85),UDim2.new(0,102,1,-85),
	UDim2.new(1,-185,1,-210),UDim2.new(1,-105,1,-215)}
local controlTitles = {"GO","BRAKE","LEFT","RIGHT","DRIFT","BOOST"}

local function syncSelection()
	for index, spec in ipairs(cars) do
		local selected = index == player:GetAttribute("SelectedCar")
		buttons[index].BackgroundColor3 = selected and spec.color:Lerp(ink,.55) or blue
		buttons[index].Text = (selected and "✓  " or "")..spec.name.."  /  "..spec.style
	end
end
player:GetAttributeChangedSignal("SelectedCar"):Connect(syncSelection)
syncSelection()

local function change(nextMode)
	local wasDriving = mode == "Race" or mode == "Free"
	mode = nextMode
	player:SetAttribute("Mode", mode)
	player:SetAttribute("InRace", mode == "Race" or mode == "Finish")
	local driving = mode == "Race" or mode == "Free"
	local garage = mode == "Lobby" or mode == "Queue"
	for _, b in ipairs(buttons) do
		b.Visible = garage
		b.Position = UDim2.fromOffset(15,(mode == "Queue" and 133 or 93)+34*(table.find(buttons,b)-1))
	end
	leave.Visible = mode == "Queue" or driving or mode == "Finish"
	leave.Text = mode == "Queue" and "LEAVE QUEUE" or "RETURN TO GARAGE"
	leave.Position = UDim2.fromOffset(15,driving and 133 or 93)
	reset.Visible = driving
	panel.Size = UDim2.fromOffset(284,mode == "Queue" and 143+#cars*34 or (mode == "Lobby" and 103+#cars*34 or 178))
	if not driving then marker.Parent = nil end
	if wasDriving and not driving then
		for _, name in ipairs(names) do Actions:UnbindAction(name) end
		Actions:UnbindAction("ResetRaceCar")
		table.clear(controls)
	elseif driving and not wasDriving then
		for i, name in ipairs(names) do
			controls[name] = {}
			Actions:BindActionAtPriority(name,function(_, state, object)
				local keys = controls[name]
				if keys then
					local key = object.KeyCode
					keys[key] = state == Enum.UserInputState.Begin or (state == Enum.UserInputState.Change and object.Position.Z > .12) or nil
				end
				return Enum.ContextActionResult.Sink
			end,true,3000,table.unpack(bindings[i]))
			Actions:SetTitle(name,controlTitles[i])
			Actions:SetPosition(name,positions[i])
		end
		Actions:BindAction("ResetRaceCar",function(_,state)
			if state == Enum.UserInputState.Begin then remote:FireServer("Reset") end
			return Enum.ContextActionResult.Sink
		end,false,Enum.KeyCode.R)
	end
end

local function mark(position)
	marker.Position = position + Vector3.new(0,6,0)
	marker.Parent = workspace
end

local order = nil
remote.OnClientEvent:Connect(function(kind,a,b,c,d,e)
	if kind == "Queue" then
		raceName,queueSize,deadline,busy = a,b,c,d
		change("Queue")
	elseif kind == "Race" then
		raceName,laps,raceStart,racers,lap = a,b,c,d,1
		lastLap = nil
		order = nil
		change("Race")
		mark(e)
	elseif kind == "Lap" then
		lastLap, lastBest = a, b
	elseif kind == "Free" then
		change("Free")
	elseif kind == "Gate" then
		lap = a
		mark(b)
	elseif kind == "Finish" then
		change("Finish")
		heading.Text = "FINISHED"
		info.Text = string.format("Position %d   •   %.2fs",a,b)
	elseif kind == "Reward" then
		info.Text = info.Text.."\n+"..a.." coins"
	elseif kind == "Results" then
		change("Results")
		heading.Text = "RACE RESULTS"
		local lines = {}
		for i,result in ipairs(b) do
			table.insert(lines,string.format("%d. %s   %.2fs",i,result.name,result.time))
		end
		info.Text = #lines > 0 and table.concat(lines,"\n") or "Time expired. No finishers."
		info.Size = UDim2.fromOffset(254,20*math.max(#lines,1)+10)
		panel.Size = UDim2.fromOffset(284,65+20*math.max(#lines,1))
		task.delay(8,function()
			if mode == "Results" then
				change("Lobby")
				info.Size = UDim2.fromOffset(254,46)
			end
		end)
	elseif kind == "Order" then
		order = {a, b}
	elseif kind == "Lobby" then
		change("Lobby")
	elseif kind == "Notice" then
		info.Text = a
	end
	if mode ~= "Results" then info.Size = UDim2.fromOffset(254,46) end
end)

change("Lobby")
local inputTimer = 0
local cameraActive, lastPos, smoothed = false, nil, nil
local function active(name)
	return controls[name] and next(controls[name]) and 1 or 0
end

-- speedometer + boost meter
local speedo = Instance.new("Frame",gui)
speedo.AnchorPoint, speedo.Position, speedo.Size = Vector2.new(.5,1), UDim2.new(.5,0,1,-18), UDim2.fromOffset(230,132)
speedo.BackgroundColor3, speedo.BackgroundTransparency, speedo.Visible = ink,.25,false
round(speedo)
local speedNum = label(speedo,UDim2.fromOffset(0,4),UDim2.fromOffset(230,56),"0",50,white,true)
speedNum.TextXAlignment = Enum.TextXAlignment.Center
local speedUnit = label(speedo,UDim2.fromOffset(0,58),UDim2.fromOffset(230,18),"KM/H",14,muted,true)
speedUnit.TextXAlignment = Enum.TextXAlignment.Center
local barBack = Instance.new("Frame",speedo)
barBack.Position, barBack.Size, barBack.BackgroundColor3 = UDim2.fromOffset(15,84),UDim2.fromOffset(200,8),blue
round(barBack)
local barFill = Instance.new("Frame",barBack)
barFill.Size, barFill.BackgroundColor3 = UDim2.fromScale(0,1),Color3.fromRGB(69,244,230)
round(barFill)
local boostLabel = label(speedo,UDim2.fromOffset(15,98),UDim2.fromOffset(60,16),"BOOST",12,muted,true)
local boostBack = Instance.new("Frame",speedo)
boostBack.Position, boostBack.Size, boostBack.BackgroundColor3 = UDim2.fromOffset(70,102),UDim2.fromOffset(145,10),blue
round(boostBack)
local boostFill = Instance.new("Frame",boostBack)
boostFill.Size, boostFill.BackgroundColor3 = UDim2.fromScale(0,1),Color3.fromRGB(255,184,64)
round(boostFill)
local boostHint = label(speedo,UDim2.fromOffset(15,114),UDim2.fromOffset(200,14),"SHIFT drift  •  SPACE boost",11,muted,false)
boostHint.TextXAlignment = Enum.TextXAlignment.Center
local shownSpeed, shownBoost = 0, 0

-- live positions board (1st - 8th)
local board = Instance.new("Frame",gui)
board.AnchorPoint, board.Position, board.Size = Vector2.new(.5,0), UDim2.new(.5,0,0,60), UDim2.fromOffset(210,34+8*26)
board.BackgroundColor3, board.BackgroundTransparency, board.Visible = ink,.2,false
round(board)
label(board,UDim2.fromOffset(12,6),UDim2.fromOffset(186,22),"POSITIONS",15,muted,true)
local rows = {}
for i = 1,8 do
	local row = Instance.new("Frame",board)
	row.Position, row.Size, row.BackgroundTransparency = UDim2.fromOffset(6,32+(i-1)*26),UDim2.fromOffset(198,24),1
	round(row)
	local place = label(row,UDim2.fromOffset(6,0),UDim2.fromOffset(34,24),tostring(i),15,muted,true)
	local name = label(row,UDim2.fromOffset(40,0),UDim2.fromOffset(152,24),"",14,white,false)
	name.TextTruncate = Enum.TextTruncate.AtEnd
	rows[i] = {row = row, place = place, name = name}
end
local function suffix(n) return n == 1 and "1st" or n == 2 and "2nd" or n == 3 and "3rd" or n.."th" end
local function refreshBoard()
	local names, ids = order and order[1], order and order[2]
	local count = names and math.min(#names,8) or 0
	board.Visible = (mode == "Race" or mode == "Finish") and count > 0 and not player:GetAttribute("CamOverride")
	if not board.Visible then return end
	board.Size = UDim2.fromOffset(210,34+count*26)
	for i = 1,8 do
		local r = rows[i]
		r.row.Visible = i <= count
		if i <= count then
			local me = ids[i] == player.UserId
			r.place.Text = suffix(i)
			r.name.Text = names[i]
			r.name.Font = me and Enum.Font.GothamBold or Enum.Font.Gotham
			r.place.TextColor3 = i == 1 and Color3.fromRGB(255,200,70) or (me and white or muted)
			r.row.BackgroundTransparency = me and .55 or 1
			r.row.BackgroundColor3 = Color3.fromRGB(69,244,230)
		end
	end
end
task.spawn(function()
	while true do task.wait(.2) refreshBoard() end
end)

local function sendInput(dt)
	inputTimer += dt
	if inputTimer >= .05 then
		inputTimer = 0
		local focused = Input:GetFocusedTextBox() ~= nil
		remote:FireServer("Drive",focused and 0 or active("Accelerate")-active("Brake"),focused and 0 or active("Right")-active("Left"),
			not focused and active("Drift") == 1, not focused and active("Boost") == 1)
	end
end

Run.RenderStepped:Connect(function(dt)
	local camera = workspace.CurrentCamera
	local now = workspace:GetServerTimeNow()
	local follow = mode == "Race" or mode == "Finish" or mode == "Free"
	local model = follow and live:FindFirstChild(tostring(player.UserId))
	local car = model and model:FindFirstChild("Chassis")
	speedo.Visible = false
	if player:GetAttribute("CamOverride") then
		-- a cinematic (intro / fly-over / replay) is controlling the camera
		cameraActive = false
	elseif car then
		smoothed = (cameraActive and smoothed) and smoothed:Lerp(car.CFrame,1-math.exp(-dt*16)) or car.CFrame
		local at = smoothed
		local boosting = player:GetAttribute("Boosting")
		local back = boosting and 21 or 17
		local target = CFrame.lookAt((at*CFrame.new(0,8,back)).Position,at.Position+at.LookVector*10+Vector3.new(0,1.7,0))
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = cameraActive and camera.CFrame:Lerp(target,1-math.exp(-dt*10)) or target
		camera.Focus = CFrame.new(at.Position)
		local speed = lastPos and dt > 0 and (at.Position - lastPos).Magnitude / dt or 0
		lastPos = at.Position
		camera.FieldOfView += (66 + math.clamp(speed/90,0,1)*24 + (boosting and 14 or 0) - camera.FieldOfView) * (1-math.exp(-dt*4))
		shownSpeed += (speed - shownSpeed) * (1-math.exp(-dt*8))
		local fraction = math.clamp(shownSpeed/100,0,1)
		speedNum.Text = tostring(math.floor(shownSpeed*2+.5))
		barFill.Size = UDim2.fromScale(fraction,1)
		barFill.BackgroundColor3 = Color3.fromRGB(69,244,230):Lerp(Color3.fromRGB(255,70,60),fraction^2)
		speedNum.TextColor3 = white:Lerp(Color3.fromRGB(255,120,100),fraction^3)
		local meter = (player:GetAttribute("Boost") or 0) / 100
		shownBoost += (meter - shownBoost) * (1-math.exp(-dt*12))
		boostFill.Size = UDim2.fromScale(shownBoost,1)
		boostFill.BackgroundColor3 = boosting and Color3.fromRGB(255,255,255)
			or (meter >= .25 and Color3.fromRGB(255,184,64) or Color3.fromRGB(150,150,170))
		speedo.Visible = mode == "Race" or mode == "Free"
		cameraActive = true
	elseif cameraActive then
		camera.CameraType = Enum.CameraType.Custom
		camera.FieldOfView, lastPos = 70, nil
		cameraActive = false
	end
	if mode == "Race" then
		local countdown = math.ceil(raceStart-now)
		heading.Text = string.upper(raceName)
		info.Text = countdown > 0 and ("START IN "..countdown.."  •  "..racers.." driver"..(racers == 1 and "" or "s"))
			or string.format("LAP %d/%d   •   %.1fs\n%s",lap,laps,now-raceStart,
			lastLap and string.format("Last lap %d:%05.2f%s",lastLap//60,lastLap%60,lastBest and "   NEW BEST" or "") or "WASD / arrows to drive")
		sendInput(dt)
	elseif mode == "Free" then
		heading.Text = "GARAGE DRIVE"
		info.Text = "WASD / arrows to drive  •  R to respawn"
		sendInput(dt)
	elseif mode == "Queue" then
		heading.Text = string.upper(raceName)
		info.Text = busy and string.format("%d queued • current race running",queueSize)
			or string.format("%d queued • starts in %ds",queueSize,math.max(0,math.ceil(deadline-now)))
	elseif mode == "Lobby" then
		heading.Text = "MIDNIGHT CIRCUIT"
		info.Text = "Choose a car, then enter any portal."
	end
end)
