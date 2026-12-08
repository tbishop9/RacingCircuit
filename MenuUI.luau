-- Menu UI: coins, shop (upgrades + cosmetics), private lobbies, replay button and emotes.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Input = game:GetService("UserInputService")
local SocialService = game:GetService("SocialService")
local player = Players.LocalPlayer
local mobile = Input.TouchEnabled and not Input.KeyboardEnabled
local meta = RS:WaitForChild("Meta")
local Shop = require(RS:WaitForChild("Shop"))
local world = workspace:WaitForChild("Midnight Circuit")

local white = Color3.fromRGB(238,245,255)
local muted = Color3.fromRGB(162,184,211)
local ink = Color3.fromRGB(13,21,35)
local blue = Color3.fromRGB(31,48,70)
local cyan = Color3.fromRGB(74,239,224)
local gold = Color3.fromRGB(255,206,84)

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "Menu", false, 5
gui.Parent = player:WaitForChild("PlayerGui")

local function round(o, r) Instance.new("UICorner", o).CornerRadius = UDim.new(0, r or 10) end
local function frame(parent, pos, size, color, transparency)
	local f = Instance.new("Frame")
	f.Position, f.Size, f.BackgroundColor3, f.BackgroundTransparency, f.BorderSizePixel = pos, size, color or ink, transparency or 0, 0
	f.Parent = parent
	return f
end
local function text(parent, pos, size, value, textSize, color, bold, align)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency, t.Position, t.Size, t.Text = 1, pos, size, value
	t.TextColor3, t.TextSize = color or white, textSize
	t.Font = bold and Enum.Font.GothamBold or Enum.Font.Gotham
	t.TextXAlignment = align or Enum.TextXAlignment.Left
	t.TextWrapped = true
	t.Parent = parent
	return t
end
local function button(parent, pos, size, title, callback, color)
	local b = Instance.new("TextButton")
	b.Position, b.Size, b.BackgroundColor3, b.TextColor3 = pos, size, color or blue, white
	b.Font, b.TextSize, b.Text, b.AutoButtonColor = Enum.Font.GothamBold, 13, title, true
	b.Parent = parent
	round(b, 8)
	if callback then b.Activated:Connect(callback) end
	return b
end

-- toast -------------------------------------------------------------------------
local toast = text(gui, UDim2.new(.5, -220, 0, 64), UDim2.fromOffset(440, 30), "", 15, white, true, Enum.TextXAlignment.Center)
toast.BackgroundTransparency, toast.BackgroundColor3 = .15, ink
round(toast, 8)
toast.Visible = false
local toastId = 0
local function say(message)
	toastId += 1
	local id = toastId
	toast.Text, toast.Visible = message, true
	task.delay(3.2, function() if id == toastId then toast.Visible = false end end)
end

-- coins (top center) -----------------------------------------------------------------
local coinBox = frame(gui, UDim2.new(.5, -80, 0, 16), UDim2.fromOffset(160, 36), ink, .15)
round(coinBox)
local coinText = text(coinBox, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1), "0", 18, gold, true, Enum.TextXAlignment.Center)
local walletOverride
local errorBanner = text(gui, UDim2.new(.5, -300, 0, 56), UDim2.fromOffset(600, 40), "", 13, Color3.fromRGB(255,120,120), true, Enum.TextXAlignment.Center)
errorBanner.BackgroundTransparency, errorBanner.BackgroundColor3 = .2, Color3.fromRGB(60,10,16)
errorBanner.Visible = false
local function updateCoins()
	coinText.Text = "COINS  " .. (walletOverride or player:GetAttribute("Coins") or 0)
	local problem = workspace:GetAttribute("StatsError")
	errorBanner.Visible = problem ~= nil
	if problem then errorBanner.Text = "SERVER PROBLEM (tell the developer): " .. tostring(problem) end
end
task.spawn(function()
	while true do
		updateCoins()
		task.wait(.4)
	end
end)

-- bottom-left menu row ---------------------------------------------------------------
local row = frame(gui, UDim2.new(0, 16, 1, -62), UDim2.fromOffset(560, 46), ink, 1)
local shopBtn = button(row, UDim2.fromOffset(0, 0), UDim2.fromOffset(120, 44), "SHOP")
local lobbyBtn = button(row, UDim2.fromOffset(130, 0), UDim2.fromOffset(150, 44), "PRIVATE RACE")
local replayBtn = button(row, UDim2.fromOffset(290, 0), UDim2.fromOffset(130, 44), "WATCH REPLAY", nil, Color3.fromRGB(70,40,110))
local dailyBtn = button(row, UDim2.fromOffset(430, 0), UDim2.fromOffset(130, 44), "DAILY REWARD")

-- shop window --------------------------------------------------------------------------
local shop = frame(gui, UDim2.new(.5, -290, .5, -230), UDim2.fromOffset(580, 460), ink, .05)
round(shop, 14)
shop.Visible = false
text(shop, UDim2.fromOffset(20, 12), UDim2.fromOffset(300, 30), "GARAGE SHOP", 22, white, true)
local shopCoins = text(shop, UDim2.fromOffset(340, 14), UDim2.fromOffset(160, 28), "", 18, gold, true, Enum.TextXAlignment.Right)
button(shop, UDim2.fromOffset(512, 12), UDim2.fromOffset(52, 30), "X", function() shop.Visible = false end)
local tabs = {
	{key = "up", title = "UPGRADES"}, {key = "paint", title = "PAINT"}, {key = "rims", title = "RIMS"},
	{key = "glow", title = "GLOW"}, {key = "stripe", title = "STRIPES"}, {key = "flame", title = "FLAMES"},
	{key = "smoke", title = "SMOKE"}, 
	{key = "helmet", title = "HELMETS", row = 2}, {key = "face", title = "FACE", row = 2}, {key = "back", title = "BACK", row = 2},
	{key = "aura", title = "AURA", row = 2}, {key = "robux", title = "ROBUX", row = 2},
}
local tab = "up"
local tabButtons = {}
local list = Instance.new("ScrollingFrame")
list.Position, list.Size, list.BackgroundTransparency, list.BorderSizePixel = UDim2.fromOffset(16, 130), UDim2.fromOffset(548, 318), 1, 0
list.ScrollBarThickness, list.CanvasSize, list.AutomaticCanvasSize = 6, UDim2.new(), Enum.AutomaticSize.Y
list.Parent = shop
local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 6)
layout.Parent = list

local function owns(kind, index)
	for n in string.gmatch(player:GetAttribute("Own_" .. kind) or "1", "%d+") do
		if tonumber(n) == index then return true end
	end
	return false
end

local function render()
	local coins = player:GetAttribute("Coins") or 0
	shopCoins.Text = "COINS  " .. coins
	for _, t in ipairs(tabs) do tabButtons[t.key].BackgroundColor3 = t.key == tab and Color3.fromRGB(40,110,120) or blue end
	for _, child in ipairs(list:GetChildren()) do
		if child:IsA("Frame") then child:Destroy() end
	end
	local order = 0
	local function entry(name, detail, buttonText, enabled, onClick, swatch)
		order += 1
		local r = frame(list, UDim2.new(), UDim2.new(1, -8, 0, 46), blue, .2)
		r.LayoutOrder = order
		round(r, 8)
		local left = 12
		if swatch then
			local s = frame(r, UDim2.fromOffset(10, 9), UDim2.fromOffset(28, 28), swatch)
			round(s, 6)
			left = 48
		end
		text(r, UDim2.fromOffset(left, 4), UDim2.fromOffset(300, 20), name, 15, white, true)
		text(r, UDim2.fromOffset(left, 24), UDim2.fromOffset(330, 18), detail, 12, muted, false)
		local b = button(r, UDim2.new(1, -128, 0, 8), UDim2.fromOffset(116, 30), buttonText, enabled and onClick or nil,
			enabled and Color3.fromRGB(40,120,90) or Color3.fromRGB(50,56,70))
		b.AutoButtonColor = enabled
	end
	if tab == "robux" then
		local gold = Color3.fromRGB(255,200,70)
		for index, pass in ipairs(Shop.robux.passes) do
			local owned = player:GetAttribute("Pass_" .. pass.id) == true
			local ready = pass.passId > 0
			entry(pass.name, pass.desc, owned and "OWNED" or (ready and "R$  BUY" or "SOON"), ready and not owned,
				function() meta:FireServer("RobuxBuy", "pass", index) end, gold)
		end
		for index, pack in ipairs(Shop.robux.packs) do
			local ready = pack.productId > 0
			entry(pack.name, "Instant coins - buy as many times as you like", ready and "R$  BUY" or "SOON", ready,
				function() meta:FireServer("RobuxBuy", "pack", index) end, gold)
		end
	elseif tab == "up" then
		for _, u in ipairs(Shop.upgrades) do
			local level = player:GetAttribute("Up_" .. u.id) or 0
			local maxed = level >= u.max
			local cost = u.costs[level + 1]
			entry(string.format("%s   Lv %d/%d", u.name, level, u.max), u.desc,
				maxed and "MAXED" or ("BUY  " .. cost), not maxed and coins >= cost,
				function() meta:FireServer("Buy", "up", u.id) end)
		end
	else
		local items = Shop[Shop.kinds[tab]]
		local equipped = player:GetAttribute("Eq_" .. tab) or 1
		for index, item in ipairs(items) do
			local have = owns(tab, index)
			local label, enabled = "", true
			if index == equipped then label, enabled = "EQUIPPED", false
			elseif have then label = "EQUIP"
			else label, enabled = "BUY  " .. item.cost, coins >= item.cost end
			entry(item.name, have and "Owned" or (item.cost .. " coins"), label, enabled,
				function() meta:FireServer("Buy", tab, index) end,
					type(item.color) == "table" and Color3.fromRGB(item.color[1], item.color[2], item.color[3]) or item.color or Color3.fromRGB(190,198,208))
		end
	end
end

for i, t in ipairs(tabs) do
	tabButtons[t.key] = button(shop, UDim2.fromOffset(16 + (((t.row or 1) == 1) and (i - 1) or (i - 8)) * 79, (t.row or 1) == 1 and 52 or 88), UDim2.fromOffset(75, 32), t.title, function()
		tab = t.key
		render()
	end)
	tabButtons[t.key].TextSize = 11
end
shopBtn.Activated:Connect(function() shop.Visible = not shop.Visible if shop.Visible then render() end end)
player.AttributeChanged:Connect(function(name)
	if name == "Coins" then updateCoins() end
	if shop.Visible and (name == "Coins" or string.sub(name, 1, 3) == "Up_" or string.sub(name, 1, 3) == "Eq_" or string.sub(name, 1, 4) == "Own_" or string.sub(name, 1, 5) == "Pass_") then
		render()
	end
end)
updateCoins()

-- private lobby window -------------------------------------------------------------------
local lob = frame(gui, UDim2.new(.5, -230, .5, -220), UDim2.fromOffset(460, 440), ink, .05)
round(lob, 14)
lob.Visible = false
text(lob, UDim2.fromOffset(20, 12), UDim2.fromOffset(300, 30), "PRIVATE RACE", 22, white, true)
button(lob, UDim2.fromOffset(392, 12), UDim2.fromOffset(52, 30), "X", function() lob.Visible = false end)

local join = frame(lob, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1), ink, 1)       -- not in a lobby
local inside = frame(lob, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1), ink, 1)     -- inside a lobby
inside.Visible = false

text(join, UDim2.fromOffset(20, 56), UDim2.fromOffset(420, 20), "JOIN A FRIEND'S LOBBY", 13, muted, true)
local codeBox = Instance.new("TextBox")
codeBox.Position, codeBox.Size, codeBox.BackgroundColor3 = UDim2.fromOffset(20, 80), UDim2.fromOffset(250, 38), blue
codeBox.PlaceholderText, codeBox.Text, codeBox.TextColor3 = "ENTER 4-LETTER CODE", "", white
codeBox.Font, codeBox.TextSize, codeBox.ClearTextOnFocus = Enum.Font.GothamBold, 18, false
codeBox.Parent = join
round(codeBox, 8)
button(join, UDim2.fromOffset(282, 80), UDim2.fromOffset(150, 38), "JOIN", function()
	meta:FireServer("LobbyJoin", codeBox.Text)
end, Color3.fromRGB(40,120,90))
text(join, UDim2.fromOffset(20, 138), UDim2.fromOffset(420, 20), "OR HOST YOUR OWN - PICK A MAP", 13, muted, true)
local mapNames = {}
for _, m in ipairs(world:WaitForChild("Tracks"):GetChildren()) do table.insert(mapNames, m.Name) end
table.sort(mapNames)
for i, name in ipairs(mapNames) do
	button(join, UDim2.fromOffset(20, 164 + (i - 1) * 52), UDim2.fromOffset(412, 44), "CREATE LOBBY  -  " .. string.upper(name), function()
		meta:FireServer("LobbyCreate", name)
	end)
end

local codeLabel = text(inside, UDim2.fromOffset(20, 56), UDim2.fromOffset(420, 56), "", 44, cyan, true, Enum.TextXAlignment.Center)
local mapLabel = text(inside, UDim2.fromOffset(20, 112), UDim2.fromOffset(420, 22), "", 15, muted, true, Enum.TextXAlignment.Center)
local membersLabel = text(inside, UDim2.fromOffset(40, 146), UDim2.fromOffset(380, 150), "", 15, white, false)
membersLabel.TextYAlignment = Enum.TextYAlignment.Top
local startBtn = button(inside, UDim2.fromOffset(20, 312), UDim2.fromOffset(200, 44), "START RACE", function()
	meta:FireServer("LobbyStart")
end, Color3.fromRGB(40,120,90))
button(inside, UDim2.fromOffset(232, 312), UDim2.fromOffset(200, 44), "INVITE FRIENDS", function()
	local ok, can = pcall(SocialService.CanSendGameInviteAsync, SocialService, player)
	if ok and can then
		pcall(SocialService.PromptGameInvite, SocialService, player)
	else
		say("Share the code with friends - they join the game and enter it.")
	end
end)
button(inside, UDim2.fromOffset(20, 366), UDim2.fromOffset(412, 40), "LEAVE LOBBY", function()
	meta:FireServer("LobbyLeave")
end, Color3.fromRGB(120,40,50))

local inLobby = false
lobbyBtn.Activated:Connect(function() lob.Visible = not lob.Visible end)

meta.OnClientEvent:Connect(function(kind, a, b, c, d)
	if kind == "Lobby" then
		inLobby = true
		join.Visible, inside.Visible, lob.Visible = false, true, true
		codeLabel.Text = a
		mapLabel.Text = string.upper(b)
		local lines = {}
		for i, name in ipairs(c) do lines[i] = (i == 1 and "★  " or "     ") .. name end
		membersLabel.Text = table.concat(lines, "\n")
		startBtn.Visible = d == true
	elseif kind == "LobbyClosed" then
		inLobby = false
		join.Visible, inside.Visible = true, false
		if a then say(a) end
	elseif kind == "Notice" then
		say(a)
	elseif kind == "Bought" then
		say(a)
	elseif kind == "Wallet" then
		if type(a) == "number" and walletOverride and a > walletOverride then say("+" .. (a - walletOverride) .. " coins") end
		walletOverride = a
		updateCoins()
	elseif kind == "DailyResult" then
		say(string.format("Day %d reward: +%d coins%s", a, b, c and ("  +  FREE " .. c) or ""))
		renderDaily()
	end
end)

replayBtn.Activated:Connect(function()
	shop.Visible, lob.Visible = false, false
	player:SetAttribute("ReplayRequest", os.clock())
end)

-- daily reward window ----------------------------------------------------------------
local daily = frame(gui, UDim2.new(.5, -300, .5, -190), UDim2.fromOffset(600, 380), ink, .05)
round(daily, 14)
daily.Visible = false
text(daily, UDim2.fromOffset(20, 12), UDim2.fromOffset(400, 30), "DAILY REWARD", 22, white, true)
local dailySub = text(daily, UDim2.fromOffset(20, 44), UDim2.fromOffset(560, 22), "", 14, muted, false)
button(daily, UDim2.fromOffset(528, 12), UDim2.fromOffset(52, 30), "X", function() daily.Visible = false end)
local tiles = {}
for i = 1, 7 do
	local t = frame(daily, UDim2.fromOffset(20 + (i - 1) * 80, 84), UDim2.fromOffset(74, 150), blue, .1)
	round(t, 8)
	local d = text(t, UDim2.fromOffset(0, 6), UDim2.new(1, 0, 0, 18), "", 12, muted, true, Enum.TextXAlignment.Center)
	local r = text(t, UDim2.fromOffset(2, 34), UDim2.new(1, -4, 0, 60), "", 16, gold, true, Enum.TextXAlignment.Center)
	local st = text(t, UDim2.fromOffset(0, 118), UDim2.new(1, 0, 0, 24), "", 12, white, true, Enum.TextXAlignment.Center)
	tiles[i] = {frame = t, day = d, reward = r, status = st}
end
local claimBtn = button(daily, UDim2.fromOffset(150, 256), UDim2.fromOffset(300, 54), "CLAIM TODAY'S REWARD", function()
	meta:FireServer("ClaimDaily")
end, Color3.fromRGB(40,120,90))
claimBtn.TextSize = 17
local dailyNote = text(daily, UDim2.fromOffset(20, 322), UDim2.fromOffset(560, 40),
	"Log in every day to keep your streak going. Day 7, 14, 21... also gives a FREE shop item! Miss a day and the streak restarts.",
	12, muted, false, Enum.TextXAlignment.Center)

local function renderDaily()
	local ready = player:GetAttribute("DailyReady") == true
	local day = player:GetAttribute("DailyDay") or 1
	if day < 1 then day = 1 end
	local base = ((day - 1) // 7) * 7
	for i, t in ipairs(tiles) do
		local d = base + i
		t.day.Text = "DAY " .. d
		local isItemDay = d % 7 == 0
		t.reward.Text = Shop.dailyCoins(d) .. "\ncoins" .. (isItemDay and "\n+ FREE ITEM" or "")
		local state, color
		if d < day or (d == day and not ready) then state, color = "CLAIMED", Color3.fromRGB(34,70,52)
		elseif d == day then state, color = "TODAY", Color3.fromRGB(40,110,120)
		else state, color = "", blue end
		t.status.Text = state
		t.frame.BackgroundColor3 = isItemDay and d >= day and Color3.fromRGB(80,60,20) or color
	end
	claimBtn.Active = ready
	claimBtn.AutoButtonColor = ready
	claimBtn.BackgroundColor3 = ready and Color3.fromRGB(40,120,90) or Color3.fromRGB(50,56,70)
	claimBtn.Text = ready and "CLAIM TODAY'S REWARD" or "COME BACK TOMORROW"
	dailySub.Text = ready and ("Day " .. day .. " of your streak is ready!") or ("Streak: " .. day .. " day" .. (day == 1 and "" or "s") .. ". Next reward available tomorrow (UTC).")
	dailyBtn.BackgroundColor3 = ready and Color3.fromRGB(150,110,20) or blue
	dailyBtn.Text = ready and "DAILY REWARD !" or "DAILY REWARD"
end

dailyBtn.Activated:Connect(function()
	shop.Visible, lob.Visible = false, false
	renderDaily()
	daily.Visible = not daily.Visible
end)
local dailyShownOnce = false
local function maybeShowDaily()
	renderDaily()
	if dailyShownOnce or player:GetAttribute("DailyReady") ~= true then return end
	if player:GetAttribute("CamOverride") or (player:GetAttribute("Mode") or "Lobby") ~= "Lobby" then return end
	dailyShownOnce = true
	daily.Visible = true
end
for _, attr in ipairs({"DailyReady", "DailyDay", "CamOverride", "Mode"}) do
	player:GetAttributeChangedSignal(attr):Connect(maybeShowDaily)
end

-- emotes ------------------------------------------------------------------------------
local emoteBar = frame(gui, UDim2.new(.5, 128, 1, -150), UDim2.fromOffset(150, 132), ink, 1)
local emotes = {
	{"HORN  (H)", "Horn", Enum.KeyCode.H}, {"LIGHTS  (L)", "Flash", Enum.KeyCode.L}, {"PARTY  (C)", "Celebrate", Enum.KeyCode.C},
}
for i, e in ipairs(emotes) do
	button(emoteBar, UDim2.fromOffset(0, (i - 1) * 46), UDim2.fromOffset(150, 40), e[1], function()
		meta:FireServer("Emote", e[2])
	end)
end
Input.InputBegan:Connect(function(input, processed)
	if processed or not emoteBar.Visible then return end
	for _, e in ipairs(emotes) do
		if input.KeyCode == e[3] then meta:FireServer("Emote", e[2]) end
	end
end)

-- welcome bonus -----------------------------------------------------------------------
local function welcome()
	local bonus = player:GetAttribute("WelcomeBonus")
	if bonus then
		say("Welcome to Midnight Circuit!  +" .. bonus .. " coins to get you started")
		player:SetAttribute("WelcomeBonus", nil)
	end
end
player:GetAttributeChangedSignal("WelcomeBonus"):Connect(welcome)
task.delay(2, welcome)

-- visibility -----------------------------------------------------------------------------
local function refresh()
	local mode = player:GetAttribute("Mode") or "Lobby"
	local cinematic = player:GetAttribute("CamOverride") == true
	local home = (mode == "Lobby" or mode == "Results" or mode == "Queue") and not cinematic
	row.Visible = home
	replayBtn.Visible = player:GetAttribute("HasReplay") == true
	-- phones: no emote buttons, the screen is needed for the driving controls
	emoteBar.Visible = not mobile and (mode == "Race" or mode == "Free" or mode == "Finish") and not cinematic
	coinBox.Visible = not cinematic or player:GetAttribute("Mode") ~= "Race"
	if not home then shop.Visible, lob.Visible, daily.Visible = false, false, false end
end
for _, attr in ipairs({"Mode", "CamOverride", "HasReplay"}) do
	player:GetAttributeChangedSignal(attr):Connect(refresh)
end
refresh()
task.delay(1, maybeShowDaily)
