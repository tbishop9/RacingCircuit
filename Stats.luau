-- Persistent profile (wins, time, laps, coins, upgrades, cosmetics, ghosts) + garage leaderboards.
-- Needs the place to be published and "Enable Studio Access to API Services" on to save in Studio.
local function main()
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local Shop = require(game.ReplicatedStorage:WaitForChild("Shop"))
local world = workspace:WaitForChild("Midnight Circuit")
local boards = world:WaitForChild("Garage"):WaitForChild("Boards")

local Stats = {}
Stats.onChange = nil   -- set by the race server: called with (player, coins) whenever the wallet changes
local profile = {}
-- data stores can be unavailable (unpublished place / API access off): never let that break the module
local function openStore(ordered, name)
	local ok, result = pcall(function()
		if ordered then return DataStoreService:GetOrderedDataStore(name) end
		return DataStoreService:GetDataStore(name)
	end)
	if ok and result then return result end
	warn("DataStore unavailable:", result)
	local function fail() error("DataStore unavailable") end
	return {GetAsync = fail, SetAsync = fail, UpdateAsync = fail, GetSortedAsync = fail}
end
local store = openStore(false, "MidnightCircuitStats_v1")
local ghostStore = openStore(false, "MidnightCircuitGhosts_v1")
local winsBoard = openStore(true, "MidnightCircuitWins_v1")
local timeBoard = openStore(true, "MidnightCircuitTime_v1")
local lapStores = {}
local KINDS = Shop.kinds

local function lapStore(track)
	if not lapStores[track] then
		lapStores[track] = openStore(true, "MidnightCircuitLap_v1_" .. (track:gsub("%s", "")))
	end
	return lapStores[track]
end

local function newProfile()
	local owned, eq = {}, {}
	for kind in pairs(KINDS) do owned[kind], eq[kind] = {[1] = true}, 1 end
	return {
		wins = 0, time = 0, laps = {}, coins = 0, ghosts = {},
		up = {Engine = 0, Accel = 0, Handling = 0, Boost = 0},
		owned = owned, eq = eq,
		daily = {last = 0, streak = 0}, welcomed = false,
		loaded = false, ready = false,
	}
end

local function showStats(player)
	local p, ls = profile[player], player:FindFirstChild("leaderstats")
	if p and ls then
		ls.Wins.Value = p.wins
		ls.Minutes.Value = p.time // 60
		ls.Coins.Value = p.coins
	end
end

local function today() return os.time() // 86400 end   -- UTC day number

-- returns (claimable, day number) - day is the one you'd claim, or the streak day you already claimed today
local function dailyState(p)
	local d = today()
	if p.daily.last == d then return false, p.daily.streak end
	local nextDay = (p.daily.last == d - 1) and p.daily.streak + 1 or 1
	return true, nextDay
end

-- mirror the wallet to player attributes so the menu UI can read it
local function sync(player)
	local p = profile[player]
	if not p then return end
	local ready, day = dailyState(p)
	player:SetAttribute("DailyReady", p.ready and ready)
	player:SetAttribute("DailyDay", day)
	player:SetAttribute("Coins", p.coins)
	if Stats.onChange then pcall(Stats.onChange, player, p.coins) end
	for id, level in pairs(p.up) do player:SetAttribute("Up_" .. id, level) end
	for kind in pairs(KINDS) do
		player:SetAttribute("Eq_" .. kind, p.eq[kind])
		local list = {}
		for index in pairs(p.owned[kind]) do table.insert(list, index) end
		table.sort(list)
		player:SetAttribute("Own_" .. kind, table.concat(list, ","))
	end
end

local function toList(set)
	local list = {}
	for index in pairs(set) do table.insert(list, index) end
	table.sort(list)
	return list
end

local function save(player)
	local p = profile[player]
	if not p or not p.loaded then return end
	local key = tostring(player.UserId)
	local owned = {}
	for kind in pairs(KINDS) do owned[kind] = toList(p.owned[kind]) end
	pcall(store.SetAsync, store, key, {wins = p.wins, time = p.time, laps = p.laps, coins = p.coins,
		up = p.up, owned = owned, eq = p.eq, daily = p.daily, welcomed = p.welcomed})
	if p.wins > 0 then pcall(winsBoard.SetAsync, winsBoard, key, p.wins) end
	if p.time > 0 then pcall(timeBoard.SetAsync, timeBoard, key, math.floor(p.time)) end
end

local function load(player)
	local key, saved = tostring(player.UserId), nil
	for _ = 1, 3 do
		local ok, result = pcall(store.GetAsync, store, key)
		if ok then saved = result or {} break end
		task.wait(2)
	end
	local p = profile[player]
	if not p then return end
	if saved then
		p.wins += saved.wins or 0
		p.time += saved.time or 0
		p.coins += saved.coins or 0
		for track, ms in pairs(saved.laps or {}) do
			if not p.laps[track] or ms < p.laps[track] then p.laps[track] = ms end
		end
		for id, level in pairs(saved.up or {}) do p.up[id] = level end
		for kind in pairs(KINDS) do
			for _, index in ipairs((saved.owned or {})[kind] or {}) do p.owned[kind][index] = true end
			p.eq[kind] = (saved.eq or {})[kind] or 1
		end
		if saved.daily then p.daily = {last = saved.daily.last or 0, streak = saved.daily.streak or 0} end
		p.welcomed = saved.welcomed or false
		p.loaded = true
		-- one-time welcome bonus for brand new players (only when we could really read their data)
		if not saved.welcomed and next(saved) == nil then
			p.welcomed = true
			p.coins += 300
			player:SetAttribute("WelcomeBonus", 300)
			task.spawn(save, player)
		elseif not saved.welcomed then
			p.welcomed = true   -- existing players from before this feature: no bonus
		end
	end
	p.ready = true
	sync(player)
	showStats(player)
end

local function add(player)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	for _, name in ipairs({"Wins", "Minutes", "Coins"}) do
		local v = Instance.new("IntValue")
		v.Name = name
		v.Parent = ls
	end
	ls.Parent = player
	profile[player] = newProfile()
	sync(player)
	task.spawn(load, player)
end

Players.PlayerAdded:Connect(add)
for _, p in ipairs(Players:GetPlayers()) do add(p) end
Players.PlayerRemoving:Connect(function(player)
	save(player)
	profile[player] = nil
end)
pcall(function()
	game:BindToClose(function()
		for _, player in ipairs(Players:GetPlayers()) do save(player) end
	end)
end)

function Stats.win(player)
	local p = profile[player]
	if not p then return end
	p.wins += 1
	showStats(player)
	task.spawn(save, player)
end

function Stats.addCoins(player, amount)
	local p = profile[player]
	if not p then return nil end
	p.coins += amount
	sync(player)
	showStats(player)
	return p.coins
end

function Stats.coins(player)
	local p = profile[player]
	return p and p.coins or 0
end

-- daily login reward ---------------------------------------------------------------
function Stats.claimDaily(player)
	local p = profile[player]
	if not p or not p.ready then return false, "Still loading your data..." end
	local ready, day = dailyState(p)
	if not ready then return false, "Already claimed today - come back tomorrow!" end
	local coins = Shop.dailyCoins(day)
	local itemText
	if day % 7 == 0 then
		local pool = {}
		for kind, listName in pairs(KINDS) do
			for index, item in ipairs(Shop[listName]) do
				if index > 1 and item.cost > 0 and not p.owned[kind][index] then
					table.insert(pool, {kind = kind, index = index, name = item.name})
				end
			end
		end
		if #pool > 0 then
			local pick = pool[math.random(#pool)]
			p.owned[pick.kind][pick.index] = true
			itemText = string.upper(pick.kind) .. ": " .. pick.name
		else
			coins += 500   -- everything owned already
			itemText = "bonus 500 coins"
		end
	end
	p.coins += coins
	p.daily = {last = today(), streak = day}
	sync(player)
	showStats(player)
	task.spawn(save, player)
	return true, day, coins, itemText
end

-- returns true when this is a new personal best on that map
function Stats.lap(player, track, seconds)
	local p = profile[player]
	if not p or seconds < 5 then return false end
	local ms = math.floor(seconds * 1000 + .5)
	if p.laps[track] and p.laps[track] <= ms then return false end
	p.laps[track] = ms
	task.spawn(function()
		pcall(lapStore(track).UpdateAsync, lapStore(track), tostring(player.UserId), function(old)
			if old and old <= ms then return nil end
			return ms
		end)
	end)
	return true
end

-- shop ----------------------------------------------------------------------
function Stats.buy(player, kind, key)
	local p = profile[player]
	if not p or not p.ready then return false, "Still loading your data..." end
	if kind == "up" then
		local def
		for _, u in ipairs(Shop.upgrades) do if u.id == key then def = u end end
		if not def then return false, "Unknown upgrade" end
		local level = p.up[key] or 0
		if level >= def.max then return false, "Already maxed" end
		local cost = def.costs[level + 1]
		if p.coins < cost then return false, "Not enough coins" end
		p.coins -= cost
		p.up[key] = level + 1
	elseif KINDS[kind] then
		local item = type(key) == "number" and Shop[KINDS[kind]][key]
		if not item then return false, "Unknown item" end
		if not p.owned[kind][key] then
			if p.coins < item.cost then return false, "Not enough coins" end
			p.coins -= item.cost
			p.owned[kind][key] = true
		end
		p.eq[kind] = key
	else
		return false, "Unknown item"
	end
	sync(player)
	showStats(player)
	task.spawn(save, player)
	return true, "Done"
end

function Stats.look(player)
	local p = profile[player]
	local look = {}
	if p then
		look.paint = Shop.paints[p.eq.paint].color
		look.rims = Shop.rims[p.eq.rims].color
		look.glow = Shop.glows[p.eq.glow].color
		look.stripe = Shop.stripes[p.eq.stripe].color
		look.flame = Shop.flames[p.eq.flame].color
		look.smoke = Shop.smokes[p.eq.smoke].color
		look.avatar = {helmet = p.eq.helmet, face = p.eq.face, back = p.eq.back, aura = p.eq.aura}
	end
	return look
end

function Stats.up(player)
	local p = profile[player]
	return p and p.up or {Engine = 0, Accel = 0, Handling = 0, Boost = 0}
end

-- ghosts (best-lap recordings) ---------------------------------------------------
function Stats.saveGhost(player, track, data)
	local p = profile[player]
	if p then p.ghosts[track] = data end
	task.spawn(function()
		pcall(ghostStore.SetAsync, ghostStore, player.UserId .. "_" .. track, data)
	end)
end

function Stats.getGhost(player, track)
	local p = profile[player]
	if not p then return nil end
	if p.ghosts[track] then return p.ghosts[track] end
	local ok, data = pcall(ghostStore.GetAsync, ghostStore, player.UserId .. "_" .. track)
	if ok and data then
		p.ghosts[track] = data
		return data
	end
end

-- play time + autosave
task.spawn(function()
	local elapsed = 0
	while true do
		task.wait(5)
		elapsed += 5
		for player, p in pairs(profile) do
			p.time += 5
			showStats(player)
			if elapsed % 60 == 0 then task.spawn(save, player) end
		end
	end
end)

-- leaderboards ------------------------------------------------------------
local nameCache = {}
local function nameOf(id)
	if not nameCache[id] then
		local ok, name = pcall(Players.GetNameFromUserIdAsync, Players, tonumber(id))
		nameCache[id] = ok and name or ("Player" .. id)
	end
	return nameCache[id]
end

local function fetch(ds, ascending)
	local ok, pages = pcall(ds.GetSortedAsync, ds, ascending, 10)
	if not ok then return nil end
	local ok2, page = pcall(pages.GetCurrentPage, pages)
	return ok2 and page or nil
end

local function fmtLap(ms)
	local s = ms / 1000
	return string.format("%d:%06.3f", s // 60, s % 60)
end
local function fmtTime(sec)
	return string.format("%dh %02dm", sec // 3600, sec % 3600 // 60)
end
local function fmtWins(n) return n .. (n == 1 and " win" or " wins") end

local function rowsText(page, fmt)
	if not page or #page == 0 then return "No records yet" end
	local lines = {}
	for i, e in ipairs(page) do
		lines[i] = string.format("%2d. %-16s %s", i, string.sub(nameOf(e.key), 1, 16), fmt(e.value))
	end
	return table.concat(lines, "\n")
end

local function setBoard(part, title, text)
	local gui = part and part:FindFirstChild("SurfaceGui")
	if gui then
		if title then gui.Title.Text = title end
		gui.Rows.Text = text
	end
end

task.spawn(function()
	task.wait(3)
	local names = {}
	for _, m in ipairs(world.Tracks:GetChildren()) do table.insert(names, m.Name) end
	table.sort(names)
	local lapRows, tick = {}, 0
	while true do
		if tick % 10 == 0 then
			setBoard(boards:FindFirstChild("Wins"), nil, rowsText(fetch(winsBoard, false), fmtWins))
			setBoard(boards:FindFirstChild("Time"), nil, rowsText(fetch(timeBoard, false), fmtTime))
			for _, name in ipairs(names) do lapRows[name] = rowsText(fetch(lapStore(name), true), fmtLap) end
		end
		local name = names[tick % #names + 1]
		setBoard(boards:FindFirstChild("Laps"), "FASTEST LAP  -  " .. string.upper(name), lapRows[name] or "Loading...")
		tick += 1
		task.wait(8)
	end
end)

return Stats
end

-- run the module inside a protected call so a failure reports its real error message
local ok, result = pcall(main)
if ok then return result end
warn("Stats failed to start:", result)
return {loadError = tostring(result)}
