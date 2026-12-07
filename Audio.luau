-- Client audio: engine, drifting, boost, countdown, finish, coins, music.
-- Roblox sounds need asset ids. Paste ids from the Creator Store (Audio) between the quotes,
-- e.g. engine = "rbxassetid://1234567890". Anything left empty is simply skipped.
local IDS = {
	engine = "rbxassetid://137048982817372",       -- looping engine hum (pitch follows your speed)
	drift = "rbxassetid://9120079072",        -- looping tire squeal while drifting
	boost = "rbxassetid://92846521526596",        -- one-shot whoosh when a boost starts
	countdown = "rbxassetid://103155773421232",    -- one-shot beep for each countdown second
	go = "rbxassetid://84766291779256",           -- one-shot on the green light
	finish = "rbxassetid://125367748123159",       -- one-shot fanfare when you finish
	coins = "rbxassetid://70806075507145",        -- one-shot when you earn coins
	podiumMusic = "rbxassetid://97988612347800",  -- music during the winner cutscene
}

-- Music playlists: add as many songs as you like, they play one after another and loop.
local GARAGE_PLAYLIST = {"rbxassetid://106314560213465", "rbxassetid://70830861190945"}   -- garage / menu music
local RACE_PLAYLIST = {"rbxassetid://105100687162073", "rbxassetid://105615711446834"}     -- race music

local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local Run = game:GetService("RunService")
local player = Players.LocalPlayer
local remote = game.ReplicatedStorage:WaitForChild("Circuit")
local live = workspace:WaitForChild("Midnight Circuit"):WaitForChild("Race Cars")

-- Output-window diagnostics: tells you which sound ids Roblox refuses to play
local function check(s, label)
	task.delay(10, function()
		if s.Parent and not s.IsLoaded then
			warn("[Audio] could not load " .. label .. " (" .. s.SoundId .. ") - the asset is private / not allowed in this experience, or the id is wrong")
		end
	end)
end

local function make(id, looped, volume)
	if id == "" then return nil end
	local s = Instance.new("Sound")
	s.SoundId, s.Looped, s.Volume = id, looped, volume
	s.Parent = SoundService
	check(s, "sound")
	if looped then s.Volume = 0 s:Play() end
	return s
end

local engine = make(IDS.engine, true, 0)
local drift = make(IDS.drift, true, 0)
local function playlist(ids)
	local list = {}
	for _, id in ipairs(ids) do
		if id ~= "" then
			local s = Instance.new("Sound")
			s.SoundId, s.Volume, s.Parent = id, 0, SoundService
			check(s, "music track")
			table.insert(list, s)
		end
	end
	if #list == 0 then return nil end
	local p = {list = list, i = math.random(#list)}
	for _, s in ipairs(list) do
		s.Ended:Connect(function()
			p.i = p.i % #list + 1
			list[p.i].Volume = s.Volume
			s.Volume = 0
			list[p.i]:Play()
		end)
	end
	list[p.i]:Play()
	p.set = function(volume, dt)
		local cur = list[p.i]
		cur.Volume += (volume - cur.Volume) * (1 - math.exp(-dt * 3))
	end
	return p
end
local garageMusic = playlist(GARAGE_PLAYLIST)
local raceMusic = playlist(RACE_PLAYLIST)
local podiumMusic = make(IDS.podiumMusic, true, 0)
local boostSound = make(IDS.boost, false, .8)
local beep = make(IDS.countdown, false, .7)
local goSound = make(IDS.go, false, .9)
local finishSound = make(IDS.finish, false, .9)
local coinSound = make(IDS.coins, false, .7)

local function once(s) if s then s:Play() end end
local function approach(s, target, dt)
	if s then s.Volume += (target - s.Volume) * (1 - math.exp(-dt * 4)) end
end

local raceStart, lastCount, lastPos = 0, nil, nil
remote.OnClientEvent:Connect(function(kind, a, b, c)
	if kind == "Race" then raceStart, lastCount = c, nil
	elseif kind == "Finish" then once(finishSound)
	elseif kind == "Reward" then once(coinSound) end
end)

local wasBoosting = false
Run.Heartbeat:Connect(function(dt)
	local mode = player:GetAttribute("Mode")
	local driving = mode == "Race" or mode == "Free" or mode == "Finish"
	local model = driving and live:FindFirstChild(tostring(player.UserId))
	local car = model and model:FindFirstChild("Chassis")

	local speed = 0
	if car then
		speed = lastPos and (car.Position - lastPos).Magnitude / math.max(dt, 1/120) or 0
		lastPos = car.Position
	else
		lastPos = nil
	end
	local boosting = player:GetAttribute("Boosting") == true
	if engine then
		engine.PlaybackSpeed = .6 + math.clamp(speed / 100, 0, 1.2) * 1.5 + (boosting and .25 or 0)
		approach(engine, car and .5 or 0, dt)
	end
	if drift then approach(drift, (car and player:GetAttribute("Drifting")) and .55 or 0, dt) end
	if boosting and not wasBoosting then once(boostSound) end
	wasBoosting = boosting

	local podium = player:GetAttribute("Podium") == true
	if garageMusic then garageMusic.set(((mode == "Lobby" or mode == "Queue" or mode == "Results") and not podium) and .35 or 0, dt) end
	if raceMusic then raceMusic.set((mode == "Race" or mode == "Finish") and .3 or 0, dt) end
	approach(podiumMusic, podium and .5 or 0, dt)
	if podiumMusic and podium and not podiumMusic.IsPlaying then podiumMusic.TimePosition = 0 podiumMusic:Play() end

	if mode == "Race" then
		local left = math.ceil(raceStart - workspace:GetServerTimeNow())
		if left ~= lastCount then
			if left >= 1 and left <= 4 then once(beep) end
			if left == 0 then once(goSound) end
			lastCount = left
		end
	end
end)
