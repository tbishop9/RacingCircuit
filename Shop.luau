-- Shared shop catalogue (used by the server for purchases and by the menu UI).
local function c(r, g, b) return Color3.fromRGB(r, g, b) end

return {
	paints = {
		{name = "Stock", cost = 0},
		{name = "Crimson", color = c(196,30,44), cost = 150},
		{name = "Midnight", color = c(18,22,44), cost = 150},
		{name = "Pearl", color = c(238,240,244), cost = 150},
		{name = "Gunmetal", color = c(78,84,92), cost = 150},
		{name = "Forest", color = c(30,96,52), cost = 150},
		{name = "Volt", color = c(190,255,40), cost = 200},
		{name = "Sunset", color = c(255,120,40), cost = 200},
		{name = "Royal", color = c(52,80,214), cost = 200},
		{name = "Sky", color = c(110,190,255), cost = 200},
		{name = "Burgundy", color = c(110,18,40), cost = 200},
		{name = "Magenta", color = c(230,50,190), cost = 250},
		{name = "Teal", color = c(30,200,180), cost = 250},
		{name = "Lavender", color = c(170,140,255), cost = 250},
		{name = "Bubblegum", color = c(255,140,200), cost = 250},
		{name = "Phantom", color = c(8,8,10), cost = 300},
		{name = "Copper", color = c(184,100,60), cost = 300},
		{name = "Chrome", color = c(205,212,222), cost = 400},
		{name = "Gold", color = c(224,176,48), cost = 400},
		{name = "Toxic", color = c(120,255,80), cost = 500},
	},
	rims = {
		{name = "Chrome", cost = 0},
		{name = "Gold", color = c(224,176,48), cost = 100},
		{name = "Black", color = c(20,22,26), cost = 100},
		{name = "Red", color = c(220,40,48), cost = 100},
		{name = "Blue", color = c(60,120,255), cost = 100},
		{name = "White", color = c(245,245,250), cost = 100},
		{name = "Acid", color = c(150,255,60), cost = 150},
		{name = "Bronze", color = c(176,112,64), cost = 150},
		{name = "Magenta", color = c(240,70,200), cost = 150},
		{name = "Cyan", color = c(70,235,230), cost = 150},
	},
	glows = {
		{name = "None", cost = 0},
		{name = "Cyan", color = c(74,239,224), cost = 200},
		{name = "Magenta", color = c(255,64,200), cost = 200},
		{name = "Red", color = c(255,50,60), cost = 200},
		{name = "Green", color = c(80,255,110), cost = 200},
		{name = "Blue", color = c(70,110,255), cost = 200},
		{name = "Purple", color = c(160,80,255), cost = 250},
		{name = "White", color = c(235,240,255), cost = 250},
		{name = "Orange", color = c(255,150,50), cost = 250},
		{name = "Gold", color = c(255,200,70), cost = 300},
	},
	stripes = {
		{name = "White (stock)", cost = 0, color = c(240,245,255)},
		{name = "Black", color = c(14,16,20), cost = 100},
		{name = "Red", color = c(230,40,50), cost = 100},
		{name = "Yellow", color = c(255,220,50), cost = 100},
		{name = "Blue", color = c(60,120,255), cost = 100},
		{name = "Orange", color = c(255,130,40), cost = 120},
		{name = "Pink", color = c(255,100,190), cost = 120},
		{name = "Gold", color = c(232,184,56), cost = 250},
	},
	flames = {
		{name = "Fire (stock)", cost = 0},
		{name = "Blue", color = c(90,160,255), cost = 150},
		{name = "Green", color = c(100,255,120), cost = 150},
		{name = "Purple", color = c(190,100,255), cost = 150},
		{name = "Pink", color = c(255,110,200), cost = 200},
		{name = "White", color = c(240,245,255), cost = 200},
		{name = "Cyan", color = c(80,240,230), cost = 200},
	},
	smokes = {
		{name = "Grey (stock)", cost = 0},
		{name = "Pink", color = c(255,130,200), cost = 150},
		{name = "Blue", color = c(100,170,255), cost = 150},
		{name = "Purple", color = c(180,110,255), cost = 150},
		{name = "Green", color = c(110,255,130), cost = 150},
		{name = "Red", color = c(255,80,80), cost = 200},
		{name = "Black", color = c(40,40,44), cost = 200},
	},
	-- avatar gear (built from parts by Avatar.luau): color = main colour, none-item has no colour.
	-- finish = "chrome" | "gold" for metal looks; fx = "fire" adds flames to wings
	helmets = {
		{name = "None", cost = 0},
		{name = "Rookie Red", cost = 150, color = {196,30,44}, visor = {20,24,32}, style = "full"},
		{name = "Midnight", cost = 150, color = {18,22,36}, visor = {60,200,255}, style = "full"},
		{name = "Pearl", cost = 150, color = {238,240,244}, visor = {30,36,50}, style = "full"},
		{name = "Retro Open-Face", cost = 200, color = {255,200,60}, style = "open", stripe = {20,20,24}},
		{name = "Volt Racer", cost = 250, color = {160,235,40}, visor = {20,24,32}, style = "full", stripe = {20,20,24}},
		{name = "Neon Cyan", cost = 350, color = {20,40,60}, visor = {74,239,224}, style = "full", neon = true, stripe = {74,239,224}},
		{name = "Hot Pink", cost = 350, color = {255,80,170}, visor = {255,255,255}, style = "full"},
		{name = "Chrome", cost = 500, color = {205,212,222}, visor = {20,24,32}, style = "full", finish = "chrome"},
		{name = "Gold Champion", cost = 800, color = {232,184,56}, visor = {40,20,10}, style = "full", stripe = {255,255,255}, finish = "gold"},
	},
	faces = {
		{name = "None", cost = 0},
		{name = "Dark Shades", cost = 80, color = {15,15,20}, kind = "shades"},
		{name = "Racing Goggles", cost = 120, color = {255,150,50}, kind = "goggles"},
		{name = "Ice Goggles", cost = 120, color = {110,200,255}, kind = "goggles"},
		{name = "Neon Visor", cost = 200, color = {255,64,200}, kind = "neon"},
		{name = "Cyber Visor", cost = 200, color = {74,239,224}, kind = "neon"},
		{name = "Gold Shades", cost = 300, color = {232,184,56}, kind = "shades", finish = "gold"},
		{name = "Bandit Mask", cost = 150, color = {30,30,36}, kind = "mask"},
	},
	backs = {
		{name = "None", cost = 0},
		{name = "Racing Cape (Red)", cost = 200, color = {190,30,44}, kind = "cape"},
		{name = "Midnight Cape", cost = 200, color = {20,24,50}, kind = "cape", trim = {74,239,224}},
		{name = "Spoiler Pack", cost = 250, color = {230,60,60}, kind = "spoiler"},
		{name = "Carbon Spoiler", cost = 250, color = {30,34,44}, kind = "spoiler"},
		{name = "Jet Pack", cost = 450, color = {170,176,188}, kind = "jet"},
		{name = "Neon Wings", cost = 500, color = {74,239,224}, kind = "wings"},
		{name = "Fire Wings", cost = 600, color = {255,110,40}, kind = "wings", fx = "fire"},
	},
	auras = {
		{name = "None", cost = 0},
		{name = "Cyan Sparkles", cost = 200, color = {74,239,224}, kind = "sparkle"},
		{name = "Pink Sparkles", cost = 200, color = {255,100,200}, kind = "sparkle"},
		{name = "Gold Halo", cost = 300, color = {255,210,80}, kind = "halo"},
		{name = "Blue Halo", cost = 300, color = {90,150,255}, kind = "halo"},
		{name = "Red Flames", cost = 450, color = {255,70,40}, kind = "fire"},
		{name = "Toxic Flames", cost = 450, color = {110,255,70}, kind = "fire"},
	},
	upgrades = {
		{id = "Engine", name = "Engine", desc = "+3% top speed per level", max = 5, costs = {150, 300, 500, 800, 1200}},
		{id = "Accel", name = "Transmission", desc = "+6% acceleration per level", max = 5, costs = {120, 250, 420, 650, 1000}},
		{id = "Handling", name = "Suspension", desc = "+4% steering per level", max = 5, costs = {120, 250, 420, 650, 1000}},
		{id = "Boost", name = "Turbo", desc = "Boost meter fills 20% faster per level", max = 5, costs = {100, 200, 350, 550, 900}},
	},
	-- Robux-only items. Create each one in the Creator Dashboard (Monetization) and paste its id here.
	-- passId = Game Pass id (bought once, kept forever); productId = Developer Product id (repeatable).
	-- An id of 0 means "not set up yet" and the shop shows the item greyed out.
	robux = {
		passes = {
			{id = "Double", name = "2x COINS", desc = "Double coins from every race, forever", passId = 0},
			{id = "Boost", name = "TURBO+ BOOST", desc = "Boost meter fills 50% faster, forever", passId = 0},
		},
		packs = {
			{name = "500 COINS", coins = 500, productId = 0},
			{name = "2,500 COINS", coins = 2500, productId = 0},
			{name = "10,000 COINS", coins = 10000, productId = 0},
		},
	},

	-- cosmetic categories: key used in the profile -> list name above
	kinds = {paint = "paints", rims = "rims", glow = "glows", stripe = "stripes", flame = "flames", smoke = "smokes", helmet = "helmets", face = "faces", back = "backs", aura = "auras"},

	-- daily login reward: coins for a given day number (day 7, 14, 21... also gives a free item)
	dailyCoins = function(day)
		return 50
	end,
}
