-- Ghost car: replays your personal-best lap on this map while you race.
local Players = game:GetService("Players")
local Run = game:GetService("RunService")
local player = Players.LocalPlayer
local remote = game.ReplicatedStorage:WaitForChild("Circuit")

local DT = .125   -- must match the server's recording interval
local data, lapT0, raceStart = nil, 0, 0

local function buildGhost()
	local m = Instance.new("Model")
	m.Name = "Ghost"
	local function box(name, size, offset)
		local p = Instance.new("Part")
		p.Name, p.Size, p.Color, p.Material = name, size, Color3.fromRGB(110,235,255), Enum.Material.Neon
		p.Transparency, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = .62, true, false, false, false, false
		p.CFrame = CFrame.new(offset)
		p.Parent = m
		return p
	end
	m.PrimaryPart = box("Body", Vector3.new(5.6, 1.1, 9.4), Vector3.zero)
	box("Cabin", Vector3.new(4, 1.1, 3.4), Vector3.new(0, 1, .5))
	for _, x in ipairs({-2.6, 2.6}) do
		for _, z in ipairs({-2.9, 2.9}) do box("Wheel", Vector3.new(1.1, 1.8, 1.8), Vector3.new(x, -.4, z)) end
	end
	local bb = Instance.new("BillboardGui")
	bb.Size, bb.StudsOffsetWorldSpace, bb.AlwaysOnTop = UDim2.fromOffset(110, 22), Vector3.new(0, 5, 0), true
	local t = Instance.new("TextLabel")
	t.Size, t.BackgroundTransparency, t.Text = UDim2.fromScale(1, 1), 1, "GHOST - BEST LAP"
	t.TextColor3, t.Font, t.TextSize, t.TextStrokeTransparency = Color3.fromRGB(110,235,255), Enum.Font.GothamBold, 12, .4
	t.Parent = bb
	bb.Parent = m.PrimaryPart
	return m
end

local ghost = buildGhost()

remote.OnClientEvent:Connect(function(kind, a, b, c)
	if kind == "Race" then
		data, lapT0, raceStart = nil, c, c
	elseif kind == "Ghost" then
		data = b
	elseif kind == "Lap" and c then
		lapT0 = c
	elseif kind == "Results" or kind == "Lobby" or kind == "Queue" or kind == "Free" then
		data = nil
	end
end)

Run.RenderStepped:Connect(function()
	local mode = player:GetAttribute("Mode")
	if not data or (mode ~= "Race" and mode ~= "Finish") then
		ghost.Parent = nil
		return
	end
	local t = math.max(0, workspace:GetServerTimeNow() - lapT0)
	local count = #data / 4
	local f = t / DT
	local i = math.floor(f) + 1
	if i >= count then
		ghost.Parent = nil
		return
	end
	local alpha = f - math.floor(f)
	local o1, o2 = (i - 1) * 4, i * 4
	local p1 = Vector3.new(data[o1 + 1], data[o1 + 2], data[o1 + 3])
	local p2 = Vector3.new(data[o2 + 1], data[o2 + 2], data[o2 + 3])
	local y1, y2 = data[o1 + 4], data[o2 + 4]
	local dy = (y2 - y1 + math.pi) % (2 * math.pi) - math.pi
	ghost:PivotTo(CFrame.new(p1:Lerp(p2, alpha)) * CFrame.Angles(0, y1 + dy * alpha, 0))
	ghost.Parent = workspace
end)
