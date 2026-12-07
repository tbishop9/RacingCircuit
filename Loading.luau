-- Loading screen (runs from ReplicatedFirst before the game appears).
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ContentProvider = game:GetService("ContentProvider")
ReplicatedFirst:RemoveDefaultLoadingScreen()

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local started = os.clock()

local gui = Instance.new("ScreenGui")
gui.Name, gui.IgnoreGuiInset, gui.ResetOnSpawn, gui.DisplayOrder = "Loading", true, false, 1000
gui.Parent = playerGui

local bg = Instance.new("Frame")
bg.Size, bg.BackgroundColor3, bg.BorderSizePixel = UDim2.fromScale(1, 1), Color3.fromRGB(7, 10, 20), 0
local gradient = Instance.new("UIGradient")
gradient.Rotation = 90
gradient.Color = ColorSequence.new(Color3.fromRGB(20, 8, 40), Color3.fromRGB(5, 12, 24))
gradient.Parent = bg
bg.Parent = gui

local function text(parent, value, size, color, pos, height, font)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency, t.Text, t.TextSize, t.TextColor3 = 1, value, size, color
	t.Font = font or Enum.Font.GothamBold
	t.AnchorPoint, t.Position, t.Size = Vector2.new(.5, .5), pos, UDim2.new(1, 0, 0, height)
	t.Parent = parent
	return t
end

local title = text(bg, "MIDNIGHT CIRCUIT", 64, Color3.fromRGB(238, 245, 255), UDim2.fromScale(.5, .38), 80, Enum.Font.GothamBlack)
local sub = text(bg, "RACE THE STORM", 22, Color3.fromRGB(74, 239, 224), UDim2.fromScale(.5, .48), 30)
local tip = text(bg, "", 18, Color3.fromRGB(162, 184, 211), UDim2.fromScale(.5, .74), 30, Enum.Font.Gotham)

local barBack = Instance.new("Frame")
barBack.AnchorPoint, barBack.Position, barBack.Size = Vector2.new(.5, .5), UDim2.fromScale(.5, .64), UDim2.fromOffset(420, 8)
barBack.BackgroundColor3, barBack.BorderSizePixel = Color3.fromRGB(31, 48, 70), 0
barBack.Parent = bg
Instance.new("UICorner", barBack).CornerRadius = UDim.new(1, 0)
local barFill = Instance.new("Frame")
barFill.Size, barFill.BackgroundColor3, barFill.BorderSizePixel = UDim2.fromScale(0, 1), Color3.fromRGB(74, 239, 224), 0
barFill.Parent = barBack
Instance.new("UICorner", barFill).CornerRadius = UDim.new(1, 0)
local status = text(bg, "Starting engines...", 14, Color3.fromRGB(162, 184, 211), UDim2.fromScale(.5, .68), 24, Enum.Font.Gotham)

local tips = {
	"Hold SHIFT in a corner to drift - it charges your boost meter.",
	"Press SPACE to spend your boost meter on a burst of speed.",
	"Race against your own ghost car to beat your best lap.",
	"Earn coins from every race and spend them on upgrades in the SHOP.",
	"Host a PRIVATE RACE and share the code with your friends.",
	"The weather changes every 5 minutes - the storm never reaches the garage.",
	"Press H to honk, L to flash your lights and C to celebrate.",
}
task.spawn(function()
	local i = 1
	while gui.Parent do
		tip.Text = "TIP: " .. tips[i]
		i = i % #tips + 1
		task.wait(2.6)
	end
end)

local function progress(p, message)
	TweenService:Create(barFill, TweenInfo.new(.25), {Size = UDim2.fromScale(math.clamp(p, 0, 1), 1)}):Play()
	if message then status.Text = message end
end

if not game:IsLoaded() then game.Loaded:Wait() end
progress(.1, "Loading world...")
local world = workspace:WaitForChild("Midnight Circuit", 30)
if world then
	local list = {world:WaitForChild("Garage", 10)}
	local tracks = world:WaitForChild("Tracks", 10)
	if tracks then for _, t in ipairs(tracks:GetChildren()) do table.insert(list, t) end end
	for i, inst in ipairs(list) do
		if inst then pcall(ContentProvider.PreloadAsync, ContentProvider, {inst}) end
		progress(.1 + .85 * i / #list, inst and ("Loading " .. inst.Name .. "...") or nil)
	end
end
progress(1, "Ready!")
while os.clock() - started < 4 do task.wait(.1) end

-- fade out
local info = TweenInfo.new(.8)
TweenService:Create(bg, info, {BackgroundTransparency = 1}):Play()
for _, t in ipairs({title, sub, tip, status}) do
	TweenService:Create(t, info, {TextTransparency = 1}):Play()
end
TweenService:Create(barBack, info, {BackgroundTransparency = 1}):Play()
TweenService:Create(barFill, info, {BackgroundTransparency = 1}):Play()
task.wait(.9)
gui:Destroy()
player:SetAttribute("LoadingDone", true)
