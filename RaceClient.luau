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
-- phones / tablets without a keyboard get the touch layout
local mobile = Input.TouchEnabled and not Input.KeyboardEnabled
local function scaled(object, factor)
	if mobile then Instance.new("UIScale",object).Scale = factor end
end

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
if mobile then panel.Position = UDim2.fromOffset(8,8) end
round(panel)
scaled(panel,.82)
local heading = label(panel,UDim2.fromOffset(15,10),UDim2.fromOffset(254,28),"MIDNIGHT CIRCUIT",20,white,true)
local info = label(panel,UDim2.fromOffset(15,42),UDim2.fromOffset(254,46),"Enter any portal to race.",14,muted,false)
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

-- car picker: a one-off pop-up shown when you join a race queue / private lobby
local pickerGui = Instance.new("ScreenGui")
pickerGui.Name, pickerGui.ResetOnSpawn, pickerGui.DisplayOrder, pickerGui.Enabled = "Car Picker", false, 10, false
pickerGui.Parent = gui.Parent
local picker = Instance.new("Frame",pickerGui)
picker.AnchorPoint, picker.Position, picker.Size = Vector2.new(.5,.5), UDim2.fromScale(.5,.5), UDim2.fromScale(.94,.9)
picker.BackgroundColor3, picker.BackgroundTransparency = ink,.04
round(picker)
local pickerLimit = Instance.new("UISizeConstraint",picker)
pickerLimit.MaxSize = Vector2.new(620,420)
local pickerTitle = label(picker,UDim2.fromOffset(16,8),UDim2.new(1,-32,0,28),"CHOOSE YOUR CAR",20,white,true)
local pickerSub = label(picker,UDim2.fromOffset(16,34),UDim2.new(1,-32,0,18),"",13,muted,false)
pickerSub.TextTruncate = Enum.TextTruncate.AtEnd
local grid = Instance.new("ScrollingFrame",picker)
grid.Position, grid.Size = UDim2.fromOffset(12,58), UDim2.new(1,-24,1,-118)
grid.BackgroundTransparency, grid.BorderSizePixel, grid.ScrollBarThickness = 1,0,5
grid.CanvasSize, grid.AutomaticCanvasSize = UDim2.new(), Enum.AutomaticSize.Y
grid.ScrollingDirection = Enum.ScrollingDirection.Y
local gridLayout = Instance.new("UIGridLayout",grid)
gridLayout.CellSize, gridLayout.CellPadding = UDim2.fromOffset(186,86), UDim2.fromOffset(8,8)
gridLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
local ready = button(picker,0,"READY",function() pickerGui.Enabled = false end)
ready.AnchorPoint, ready.Position, ready.Size = Vector2.new(.5,1), UDim2.new(.5,0,1,-10), UDim2.fromOffset(220,44)
ready.BackgroundColor3, ready.TextSize = Color3.fromRGB(40,120,90), 18

local function range(field)
	local low, high = math.huge, -math.huge
	for _, spec in ipairs(cars) do low, high = math.min(low,spec[field]), math.max(high,spec[field]) end
	return low, high
end
local stats = {{"SPD","speed"},{"ACC","accel"},{"HDL","turn"}}
for _, s in ipairs(stats) do s[3], s[4] = range(s[2]) end

local buttons = {}
for index, spec in ipairs(cars) do
	local card = Instance.new("TextButton")
	card.Text, card.AutoButtonColor, card.BackgroundColor3 = "", true, blue
	card.LayoutOrder = index
	card.Parent = grid
	round(card)
	local stroke = Instance.new("UIStroke",card)
	stroke.Color, stroke.Thickness = spec.color, 0
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	local swatch = Instance.new("Frame",card)
	swatch.Position, swatch.Size, swatch.BackgroundColor3 = UDim2.fromOffset(8,8), UDim2.fromOffset(6,70), spec.color
	round(swatch)
	local title = label(card,UDim2.fromOffset(22,4),UDim2.fromOffset(160,20),spec.name,15,white,true)
	label(card,UDim2.fromOffset(22,22),UDim2.fromOffset(160,16),spec.style,12,muted,false)
	for k, s in ipairs(stats) do
		local y = 42+(k-1)*13
		label(card,UDim2.fromOffset(22,y-3),UDim2.fromOffset(30,14),s[1],10,muted,true)
		local back = Instance.new("Frame",card)
		back.Position, back.Size, back.BackgroundColor3, back.BorderSizePixel = UDim2.fromOffset(54,y+1),UDim2.fromOffset(120,6),ink,0
		round(back)
		local fill = Instance.new("Frame",back)
		fill.Size = UDim2.fromScale(.2+.8*(spec[s[2]]-s[3])/math.max(s[4]-s[3],1e-6),1)
		fill.BackgroundColor3, fill.BorderSizePixel = spec.color, 0
		round(fill)
	end
	card.Activated:Connect(function() remote:FireServer("Pick",index) end)
	buttons[index] = {card = card, stroke = stroke, title = title}
end

local function openPicker(context)
	pickerSub.Text = (context and (string.upper(context).."  •  ") or "").."Tap a car, then READY"
	pickerGui.Enabled = true
end

local carButton = button(panel,93,"",function() openPicker() end)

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
local function syncSelection()
	local chosen = player:GetAttribute("SelectedCar") or 1
	for index, spec in ipairs(cars) do
		local selected = index == chosen
		local b = buttons[index]
		b.card.BackgroundColor3 = selected and spec.color:Lerp(ink,.6) or blue
		b.stroke.Thickness = selected and 3 or 0
		b.title.Text = (selected and "✓ " or "")..spec.name
	end
	local spec = cars[chosen]
	carButton.Text = "CAR: "..(spec and spec.name or "?").."   ▸ CHANGE"
end
player:GetAttributeChangedSignal("SelectedCar"):Connect(syncSelection)
syncSelection()

-- default Roblox thumbstick / jump button are useless while driving (character is anchored)
local playerControls
pcall(function()
	playerControls = require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule",5)):GetControls()
end)

local function change(nextMode)
	local wasDriving = mode == "Race" or mode == "Free"
	mode = nextMode
	player:SetAttribute("Mode", mode)
	player:SetAttribute("InRace", mode == "Race" or mode == "Finish")
	local driving = mode == "Race" or mode == "Free"
	-- stack the visible panel buttons under the info text
	local y = 93
	local function place(b, show)
		b.Visible = show
		if show then
			b.Position = UDim2.fromOffset(15,y)
			y += 40
		end
	end
	place(carButton, mode == "Lobby" or mode == "Queue")
	place(reset, driving)
	place(leave, mode == "Queue" or driving or mode == "Finish")
	leave.Text = mode == "Queue" and "LEAVE QUEUE" or "RETURN TO GARAGE"
	panel.Size = UDim2.fromOffset(284,y+4)
	if mode ~= "Queue" and mode ~= "Lobby" then pickerGui.Enabled = false end
	if not driving then marker.Parent = nil end
	if playerControls and driving ~= wasDriving then
		pcall(function() if driving then playerControls:Disable() else playerControls:Enable() end end)
	end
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
			end,false,3000,table.unpack(bindings[i]))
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
		local joined = mode ~= "Queue" or raceName ~= a
		raceName,queueSize,deadline,busy = a,b,c,d
		change("Queue")
		if joined then openPicker(a) end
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

-- joining / hosting a private lobby is also a "race queue": show the picker once
local inPrivate = false
game.ReplicatedStorage:WaitForChild("Meta").OnClientEvent:Connect(function(kind, code, map)
	if kind == "Lobby" then
		if not inPrivate and mode == "Lobby" then openPicker(map) end
		inPrivate = true
	elseif kind == "LobbyClosed" then
		inPrivate = false
	end
end)

change("Lobby")
local inputTimer = 0
local cameraActive, lastPos, smoothed = false, nil, nil
local function active(name)
	return controls[name] and next(controls[name]) and 1 or 0
end

-- touch driving controls: steering on the left, pedals + drift/boost on the right
local touch = {steer = 0}
local touchGui = Instance.new("ScreenGui")
touchGui.Name, touchGui.ResetOnSpawn, touchGui.Enabled = "Touch Drive", false, false
touchGui.Parent = gui.Parent
local held, steerInput, steerOrigin = {}, nil, 0
local pressable = {[Enum.UserInputType.Touch] = true, [Enum.UserInputType.MouseButton1] = true}

-- left: drag anywhere in the lower-left area; the pill shows how far you're steering
local steerZone = Instance.new("Frame",touchGui)
steerZone.Position, steerZone.Size, steerZone.BackgroundTransparency, steerZone.Active = UDim2.fromScale(0,.3), UDim2.fromScale(.42,.7), 1, true
local track = Instance.new("Frame",steerZone)
track.AnchorPoint, track.Position, track.Size = Vector2.new(0,1), UDim2.new(0,24,1,-28), UDim2.fromOffset(220,84)
track.BackgroundColor3, track.BackgroundTransparency = ink, .35
Instance.new("UICorner",track).CornerRadius = UDim.new(.5,0)
for side = -1, 1, 2 do
	local arrow = label(track,UDim2.new(.5,side*76-20,0,0),UDim2.fromOffset(40,84),side < 0 and "◀" or "▶",30,muted,true)
	arrow.TextXAlignment = Enum.TextXAlignment.Center
end
local knob = Instance.new("Frame",track)
knob.AnchorPoint, knob.Position, knob.Size = Vector2.new(.5,.5), UDim2.fromScale(.5,.5), UDim2.fromOffset(72,72)
knob.BackgroundColor3, knob.BackgroundTransparency = white, .15
Instance.new("UICorner",knob).CornerRadius = UDim.new(.5,0)
local STEER_RANGE = 70
steerZone.InputBegan:Connect(function(io)
	if steerInput or not pressable[io.UserInputType] then return end
	steerInput = io
	local left, width = track.AbsolutePosition.X, track.AbsoluteSize.X
	local x = io.Position.X
	-- touching the pill itself steers from its centre (so tapping an arrow turns at once)
	steerOrigin = (x >= left and x <= left+width) and left+width/2 or x
	touch.steer = math.clamp((x-steerOrigin)/STEER_RANGE,-1,1)
end)

-- right: pedals and drift/boost
local function pedal(title, position, size, tint, key)
	local b = Instance.new("TextButton",touchGui)
	b.AnchorPoint, b.Position, b.Size = Vector2.new(1,1), position, size
	b.BackgroundColor3, b.BackgroundTransparency, b.AutoButtonColor = tint, .3, false
	b.Text, b.TextColor3, b.Font, b.TextSize = title, white, Enum.Font.GothamBold, 16
	b.TextStrokeTransparency = .6
	round(b)
	b.InputBegan:Connect(function(io)
		if pressable[io.UserInputType] then held[key] = io end
	end)
	return b
end
local pedals = {
	gas = pedal("GAS",UDim2.new(1,-16,1,-16),UDim2.fromOffset(104,124),Color3.fromRGB(40,150,90),"gas"),
	brake = pedal("BRAKE",UDim2.new(1,-128,1,-16),UDim2.fromOffset(92,92),Color3.fromRGB(170,50,55),"brake"),
	boost = pedal("BOOST",UDim2.new(1,-16,1,-148),UDim2.fromOffset(104,58),Color3.fromRGB(200,130,30),"boost"),
	drift = pedal("DRIFT",UDim2.new(1,-128,1,-116),UDim2.fromOffset(92,58),Color3.fromRGB(60,90,170),"drift"),
}

local function released(io)
	if io == steerInput or (steerInput and io.UserInputType == Enum.UserInputType.MouseButton1
		and steerInput.UserInputType == Enum.UserInputType.MouseButton1) then
		steerInput, touch.steer = nil, 0
	end
	for key, h in pairs(held) do
		if h == io or (io.UserInputType == Enum.UserInputType.MouseButton1 and h.UserInputType == Enum.UserInputType.MouseButton1) then
			held[key] = nil
		end
	end
end
Input.InputEnded:Connect(released)
Input.TouchEnded:Connect(released)
Input.InputChanged:Connect(function(io)
	if steerInput and (io == steerInput or (io.UserInputType == Enum.UserInputType.MouseMovement
		and steerInput.UserInputType == Enum.UserInputType.MouseButton1)) then
		touch.steer = math.clamp((io.Position.X-steerOrigin)/STEER_RANGE,-1,1)
	end
end)
local function touchHeld(key) return held[key] and 1 or 0 end
local function updateTouchVisuals()
	knob.Position = UDim2.new(.5,touch.steer*(110-36),.5,0)
	for key, b in pairs(pedals) do b.BackgroundTransparency = held[key] and .05 or .3 end
end
local function setTouchEnabled(on)
	if touchGui.Enabled == on then return end
	touchGui.Enabled = on
	if not on then table.clear(held) steerInput, touch.steer = nil, 0 end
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
if mobile then
	boostHint.Visible = false
	speedo.Size, speedo.Position = UDim2.fromOffset(230,118), UDim2.new(.5,0,1,-8)
	scaled(speedo,.7)
end
local shownSpeed, shownBoost = 0, 0

-- live positions board (1st - 8th)
local board = Instance.new("Frame",gui)
board.AnchorPoint, board.Position, board.Size = Vector2.new(.5,0), UDim2.new(.5,0,0,60), UDim2.fromOffset(210,34+8*26)
board.BackgroundColor3, board.BackgroundTransparency, board.Visible = ink,.2,false
round(board)
-- on phones the board sits top-right, smaller, and shows at most 5 rows (top 4 + you)
local maxRows = 8
if mobile then
	board.AnchorPoint, board.Position, maxRows = Vector2.new(1,0), UDim2.new(1,-8,0,8), 5
	scaled(board,.72)
end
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
	local count = names and math.min(#names,maxRows) or 0
	board.Visible = (mode == "Race" or mode == "Finish") and count > 0 and not player:GetAttribute("CamOverride")
	if not board.Visible then return end
	board.Size = UDim2.fromOffset(210,34+count*26)
	local mine = table.find(ids,player.UserId)
	for slot = 1,8 do
		local r = rows[slot]
		r.row.Visible = slot <= count
		if slot <= count then
			-- last slot shows your own position if you're further back
			local i = (slot == count and mine and mine > count) and mine or slot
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
		local throttle = math.clamp(active("Accelerate")-active("Brake")+touchHeld("gas")-touchHeld("brake"),-1,1)
		local steer = math.clamp(active("Right")-active("Left")+touch.steer,-1,1)
		local drift = active("Drift") == 1 or held.drift ~= nil
		local boost = active("Boost") == 1 or held.boost ~= nil
		remote:FireServer("Drive",focused and 0 or throttle,focused and 0 or steer,not focused and drift,not focused and boost)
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
	setTouchEnabled(mobile and (mode == "Race" or mode == "Free") and not player:GetAttribute("CamOverride"))
	if touchGui.Enabled then updateTouchVisuals() end
	if mode == "Race" then
		local countdown = math.ceil(raceStart-now)
		heading.Text = string.upper(raceName)
		info.Text = countdown > 0 and ("START IN "..countdown.."  •  "..racers.." driver"..(racers == 1 and "" or "s"))
			or string.format("LAP %d/%d   •   %.1fs\n%s",lap,laps,now-raceStart,
			lastLap and string.format("Last lap %d:%05.2f%s",lastLap//60,lastLap%60,lastBest and "   NEW BEST" or "")
			or (mobile and "" or "WASD / arrows to drive"))
		sendInput(dt)
	elseif mode == "Free" then
		heading.Text = "GARAGE DRIVE"
		info.Text = mobile and "Free roam  •  tap RESPAWN if stuck" or "WASD / arrows to drive  •  R to respawn"
		sendInput(dt)
	elseif mode == "Queue" then
		heading.Text = string.upper(raceName)
		info.Text = busy and string.format("%d queued • current race running",queueSize)
			or string.format("%d queued • starts in %ds",queueSize,math.max(0,math.ceil(deadline-now)))
	elseif mode == "Lobby" then
		heading.Text = "MIDNIGHT CIRCUIT"
		info.Text = inPrivate and "In a private lobby." or "Enter any portal to race."
	end
end)
