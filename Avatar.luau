-- Builds racing gear (helmets, face wear, back items, auras) on a character or rig, from parts.
-- Used for the player's own avatar in the garage and for the winner on the podium.
-- Everything is sized from the character's own head / torso, and curved shapes are ellipsoids
-- (a Part with a Sphere SpecialMesh stretches to any size, unlike a Ball part).
local Shop = require(game.ReplicatedStorage:WaitForChild("Shop"))

local Avatar = {}

local function c(t) return Color3.fromRGB(t[1], t[2], t[3]) end
local DARK = Color3.fromRGB(22, 24, 30)
local TRIM = Color3.fromRGB(62, 66, 78)
local SMOOTH, NEON, METAL, FABRIC = Enum.Material.SmoothPlastic, Enum.Material.Neon, Enum.Material.Metal, Enum.Material.Fabric

-- one welded, non-colliding piece. o = {mat, refl, transp, ell = true (ellipsoid), shape}
local function piece(folder, anchor, size, cf, color, o)
	o = o or {}
	local p = Instance.new("Part")
	p.Size, p.Color = size, color
	p.Material = o.mat or SMOOTH
	p.Reflectance, p.Transparency = o.refl or 0, o.transp or 0
	p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, true
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	if o.shape then p.Shape = o.shape end
	if o.ell then
		local m = Instance.new("SpecialMesh")
		m.MeshType = Enum.MeshType.Sphere
		m.Parent = p
	end
	p.CFrame = anchor.CFrame * cf
	p.Parent = folder
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1, w.Parent = anchor, p, p
	return p
end
local function ell(folder, anchor, size, cf, color, o)
	o = o or {}
	o.ell = true
	return piece(folder, anchor, size, cf, color, o)
end

-- visible head size. An R6 head part is a 2x1x1 block holding a ~1.25-stud round mesh.
local function headDims(head)
	local s = head.Size
	if s.X > s.Y * 1.5 then
		local u = s.Y * 1.25
		return Vector3.new(u, u, u)
	end
	return s
end

-- z of the front surface of an ellipsoid (centre cen, half-axes half) at (x, y), in the anchor's space
local function frontZ(cen, half, x, y)
	local t = 1 - ((x - cen.X) / half.X) ^ 2 - ((y - cen.Y) / half.Y) ^ 2
	return cen.Z - half.Z * math.sqrt(math.max(t, 0))
end

---------------------------------------------------------------------------- helmets
local function finish(item)
	if item.finish == "chrome" then return METAL, .45 end
	if item.finish == "gold" then return METAL, .3 end
	return SMOOTH, .12
end

local function fullHelmet(folder, head, d, item, faceItem)
	local function hv(x, y, z) return Vector3.new(x * d.X, y * d.Y, z * d.Z) end
	local col = c(item.color)
	local mat, refl = finish(item)
	local stripe = c(item.stripe or {240, 245, 255})
	local cen, size = hv(0, .1, .05), hv(1.3, 1.36, 1.4)
	local half = size / 2

	-- shell, with a dark padded rim showing at the neck
	ell(folder, head, size, CFrame.new(cen), col, {mat = mat, refl = refl})
	ell(folder, head, hv(1.12, .16, 1.2), CFrame.new(hv(0, -.5, .08)), DARK)

	-- visor: a dark gasket ellipsoid with the visor ellipsoid just in front of it, so only a
	-- wraparound window pokes out of the shell's face
	local neonVisor = item.neon or (faceItem and faceItem.kind == "neon")
	local visorCol = c((faceItem and faceItem.kind == "neon" and faceItem.color) or item.visor or {20, 24, 32})
	ell(folder, head, hv(1.18, .5, 1.38), CFrame.new(hv(0, .12, -.02)), TRIM)
	ell(folder, head, hv(1.14, .42, 1.4), CFrame.new(hv(0, .12, -.04)), visorCol,
		neonVisor and {mat = NEON} or {refl = .5})
	for _, s in ipairs({-1, 1}) do   -- visor pivots
		piece(folder, head, Vector3.new(.05, .17 * d.Y, .17 * d.Y), CFrame.new(s * .645 * d.X, .12 * d.Y, -.05 * d.Z),
			TRIM, {shape = Enum.PartType.Cylinder, mat = METAL, refl = .2})
	end

	-- centre stripe, front to back over the crown
	ell(folder, head, hv(.2, 1.4, 1.45), CFrame.new(cen), stripe, item.neon and {mat = NEON} or {refl = refl})

	-- vents: one under the visor on the chin, two slits on the forehead
	local y = -.28 * d.Y
	ell(folder, head, hv(.36, .1, .12), CFrame.new(0, y, frontZ(cen, half, 0, y) + .02 * d.Z), DARK)
	y = .44 * d.Y
	for _, s in ipairs({-1, 1}) do
		local x = s * .17 * d.X
		ell(folder, head, hv(.16, .05, .1), CFrame.new(x, y, frontZ(cen, half, x, y) + .01 * d.Z) * CFrame.Angles(math.rad(40), 0, 0), DARK)
	end

	-- small rear spoiler sitting on the top of the shell
	ell(folder, head, hv(.56, .1, .34), CFrame.new(hv(0, .7, .42)) * CFrame.Angles(math.rad(-15), 0, 0), stripe, {refl = refl})

	return {full = true, cen = cen, half = half}
end

local function openHelmet(folder, head, d, item)
	local function hv(x, y, z) return Vector3.new(x * d.X, y * d.Y, z * d.Z) end
	local col = c(item.color)
	local mat, refl = finish(item)
	-- a dome set high and back on the head, so the face stays visible
	local cen, size = hv(0, .24, .14), hv(1.26, 1.12, 1.3)
	ell(folder, head, size, CFrame.new(cen), col, {mat = mat, refl = refl})
	ell(folder, head, hv(.18, 1.15, 1.33), CFrame.new(cen), c(item.stripe or {240, 245, 255}), {refl = refl})
	-- peak, tilted up at the front
	ell(folder, head, hv(.92, .06, .5), CFrame.new(hv(0, .3, -.55)) * CFrame.Angles(math.rad(10), 0, 0), col, {mat = mat, refl = refl})
	-- ear flaps and a chin strap under the jaw
	for _, s in ipairs({-1, 1}) do
		ell(folder, head, hv(.16, .52, .56), CFrame.new(hv(s * .58, -.1, .1)), TRIM, {mat = FABRIC})
	end
	ell(folder, head, hv(1.12, .07, .9), CFrame.new(hv(0, -.42, .02)) * CFrame.Angles(math.rad(-20), 0, 0), DARK, {mat = FABRIC})
	return {full = false, cen = cen, half = size / 2}
end

---------------------------------------------------------------------------- face wear
local function goggleLenses(folder, head, d, col, at, tilt)
	-- at(x) gives the CFrame of each lens centre in head space
	for _, s in ipairs({-1, 1}) do
		local cf = at(s * .22 * d.X) * CFrame.Angles(math.rad(tilt), 0, 0)
		ell(folder, head, Vector3.new(.42 * d.X, .3 * d.Y, .16 * d.Z), cf, DARK)
		ell(folder, head, Vector3.new(.34 * d.X, .23 * d.Y, .1 * d.Z), cf * CFrame.new(0, 0, -.05 * d.Z), col, {mat = NEON, transp = .1})
	end
end

local function face(folder, head, d, item, helm)
	local function hv(x, y, z) return Vector3.new(x * d.X, y * d.Y, z * d.Z) end
	local col = c(item.color)

	if helm and helm.full then
		-- under a full-face helmet: a neon visor already tinted the helmet visor, shades and masks
		-- are hidden, and goggles are pushed up onto the shell above the visor
		if item.kind ~= "goggles" then return end
		local cen, half = helm.cen, helm.half
		local y = cen.Y + half.Y * .55
		local k = math.sqrt(1 - .55 ^ 2) * 1.03
		ell(folder, head, Vector3.new(half.X * 2 * k, .12 * d.Y, half.Z * 2 * k), CFrame.new(cen.X, y, cen.Z), DARK, {mat = FABRIC})
		goggleLenses(folder, head, d, col, function(x) return CFrame.new(x, y, frontZ(cen, half, x, y)) end, 32)
		return
	end

	if item.kind == "goggles" then
		ell(folder, head, hv(1.12, .14, 1.12), CFrame.new(hv(0, .12, 0)), DARK, {mat = FABRIC})
		goggleLenses(folder, head, d, col, function(x) return CFrame.new(x, .12 * d.Y, -.56 * d.Z) end, 0)
		ell(folder, head, hv(.12, .08, .08), CFrame.new(hv(0, .12, -.6)), DARK)
	elseif item.kind == "shades" then
		local frame = item.frame and c(item.frame) or (item.finish == "gold" and col or DARK)
		for _, s in ipairs({-1, 1}) do
			ell(folder, head, hv(.38, .24, .06), CFrame.new(hv(s * .21, .1, -.53)), frame)
			ell(folder, head, hv(.34, .2, .06), CFrame.new(hv(s * .21, .1, -.545)), col, {refl = .45, transp = .05})
			piece(folder, head, hv(.12, .04, .04), CFrame.new(hv(s * .44, .15, -.52)), frame)   -- hinge
			piece(folder, head, hv(.03, .04, .52), CFrame.new(hv(s * .51, .15, -.26)), frame)   -- arm
		end
		piece(folder, head, hv(.1, .035, .04), CFrame.new(hv(0, .16, -.54)), frame)   -- bridge
	elseif item.kind == "neon" then
		ell(folder, head, hv(1.08, .2, 1.0), CFrame.new(hv(0, .12, -.14)), col, {mat = NEON})
		ell(folder, head, hv(1.1, .05, 1.02), CFrame.new(hv(0, .23, -.14)), DARK)
	elseif item.kind == "mask" then
		ell(folder, head, hv(1.06, .48, 1.02), CFrame.new(hv(0, -.22, -.1)), col, {mat = FABRIC})
		ell(folder, head, hv(1.08, .06, 1.04), CFrame.new(hv(0, .0, -.1)), TRIM, {mat = FABRIC})   -- hem
		ell(folder, head, hv(.22, .2, .14), CFrame.new(hv(.12, -.05, .56)), col, {mat = FABRIC})   -- knot at the back
	end
end

---------------------------------------------------------------------------- back items
local function back(folder, torso, item)
	local col = c(item.color)
	local T = torso.Size
	local s = T.X / 2                    -- 1 on a standard R15 / R6 torso
	local top, bz = T.Y / 2, T.Z / 2     -- top of the torso, its back surface
	local function v(x, y, z) return Vector3.new(x * s, y * s, z * s) end

	if item.kind == "cape" then
		local trim = c(item.trim or {240, 200, 70})
		-- collar across the shoulders with clasps at each end
		ell(folder, torso, v(1.9, .22, .4), CFrame.new(0, top - .06 * s, bz + .02 * s), trim, {mat = METAL, refl = .2})
		for _, x in ipairs({-.85, .85}) do
			piece(folder, torso, v(.08, .22, .22), CFrame.new(x * s, top - .12 * s, -bz + .02 * s) * CFrame.Angles(0, math.pi / 2, 0), trim,
				{shape = Enum.PartType.Cylinder, mat = METAL, refl = .3})
		end
		-- the cape itself: segments flaring out and back, each a little wider than the last
		local p = Vector3.new(0, top - .1 * s, bz + .08 * s)
		for i = 1, 5 do
			local a = math.rad(3 + i * 3.5)
			local len = .62 * s
			local dir = Vector3.new(0, -math.cos(a), math.sin(a))
			local w = (1.7 + i * .08) * s
			piece(folder, torso, Vector3.new(w, len * 1.06, .08 * s), CFrame.new(p + dir * len / 2) * CFrame.Angles(-a, 0, 0), col, {mat = FABRIC})
			if i == 5 then   -- trimmed hem
				piece(folder, torso, Vector3.new(w + .02, .1 * s, .1 * s), CFrame.new(p + dir * len) * CFrame.Angles(-a, 0, 0), trim, {mat = FABRIC})
			end
			p += dir * len
		end
	elseif item.kind == "spoiler" then
		piece(folder, torso, v(.9, .8, .12), CFrame.new(0, top - .6 * s, bz + .06 * s), DARK, {mat = METAL})          -- mount plate
		for _, x in ipairs({-.35, .35}) do                                                                            -- struts
			piece(folder, torso, v(.12, .8, .14), CFrame.new(x * s, top + .02 * s, bz + .3 * s) * CFrame.Angles(math.rad(-18), 0, 0), DARK, {mat = METAL})
		end
		local wing = CFrame.new(0, top + .44 * s, bz + .48 * s) * CFrame.Angles(math.rad(-8), 0, 0)
		ell(folder, torso, v(2.4, .16, .72), wing, col, {refl = .15})                                                   -- main plane
		piece(folder, torso, v(2.36, .05, .3), wing * CFrame.new(0, .08 * s, .42 * s) * CFrame.Angles(math.rad(-16), 0, 0), col, {refl = .15})   -- flap
		for _, x in ipairs({-1.21, 1.21}) do                                                                          -- end plates
			piece(folder, torso, v(.05, .5, .95), wing * CFrame.new(x * s, 0, .1 * s), DARK)
		end
	elseif item.kind == "jet" then
		piece(folder, torso, v(1.15, 1.3, .16), CFrame.new(0, -.05 * s, bz + .08 * s), DARK, {mat = METAL})            -- back plate
		for _, x in ipairs({-.45, .45}) do                                                                            -- shoulder straps
			piece(folder, torso, Vector3.new(.2 * s, .05 * s, T.Z + .1), CFrame.new(x * s, top + .02, 0), DARK, {mat = FABRIC})
			piece(folder, torso, Vector3.new(.2 * s, T.Y * .7, .05 * s), CFrame.new(x * s, top - T.Y * .35, -bz - .03), DARK, {mat = FABRIC})
		end
		for _, x in ipairs({-.38, .38}) do
			local base = Vector3.new(x * s, 0, bz + .45 * s)
			local up = CFrame.Angles(0, 0, math.pi / 2)   -- cylinders run along X; turn them upright
			piece(folder, torso, v(1.3, .55, .55), CFrame.new(base) * up, col, {shape = Enum.PartType.Cylinder, mat = METAL, refl = .25})
			ell(folder, torso, v(.55, .36, .55), CFrame.new(base + v(0, .65, 0)), col, {mat = METAL, refl = .25})       -- dome cap
			piece(folder, torso, v(.1, .59, .59), CFrame.new(base + v(0, .3, 0)) * up, c(item.trim or {255, 170, 40}), {shape = Enum.PartType.Cylinder})   -- band
			piece(folder, torso, v(.32, .4, .4), CFrame.new(base + v(0, -.8, 0)) * up, DARK, {shape = Enum.PartType.Cylinder, mat = METAL})   -- nozzle
			local glow = ell(folder, torso, v(.3, .1, .3), CFrame.new(base + v(0, -.97, 0)), c({255, 150, 50}), {mat = NEON})
			local e = Instance.new("ParticleEmitter")
			e.Rate, e.Lifetime, e.Speed = 40, NumberRange.new(.3, .6), NumberRange.new(4, 7)
			e.EmissionDirection, e.SpreadAngle = Enum.NormalId.Bottom, Vector2.new(8, 8)
			e.Size, e.LightEmission = NumberSequence.new({NumberSequenceKeypoint.new(0, .5 * s), NumberSequenceKeypoint.new(1, 0)}), 1
			e.Color = ColorSequence.new(c({255, 190, 70}), c({255, 60, 30}))
			e.Parent = glow
		end
	elseif item.kind == "wings" then
		local lengths = {2.5, 2.25, 1.95, 1.6, 1.2}
		for _, side in ipairs({-1, 1}) do
			local base = Vector3.new(side * .3 * s, .35 * s, bz + .15 * s)
			ell(folder, torso, v(.3, .3, .2), CFrame.new(base), col, {mat = NEON})
			for i, len in ipairs(lengths) do
				local th = math.rad(30 + (i - 1) * 19)   -- fan from near-vertical to below horizontal
				local dir = Vector3.new(side * math.sin(th), math.cos(th), .3).Unit
				local x = dir:Cross(Vector3.new(0, 0, 1)).Unit
				local L = len * s
				local cf = CFrame.fromMatrix(base + dir * (L / 2), x, dir)
				ell(folder, torso, Vector3.new(.34 * s, L, .06 * s), cf, col, {mat = NEON, transp = .15 + i * .04})
			end
			if item.fx == "fire" then
				local holder = piece(folder, torso, v(1.6, 1.4, .2), CFrame.new(base + Vector3.new(side * .9 * s, .6 * s, .3 * s)), col, {transp = 1})
				local e = Instance.new("ParticleEmitter")
				e.Rate, e.Lifetime, e.Speed = 30, NumberRange.new(.4, .8), NumberRange.new(.5, 1.5)
				e.Acceleration, e.LightEmission = Vector3.new(0, 4, 0), 1
				e.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, .7 * s), NumberSequenceKeypoint.new(1, 0)})
				e.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, .2), NumberSequenceKeypoint.new(1, 1)})
				e.Color = ColorSequence.new(c({255, 200, 80}), c({255, 60, 20}))
				e.Shape = Enum.ParticleEmitterShape.Box
				e.Parent = holder
			end
		end
	end
end

---------------------------------------------------------------------------- auras
local function aura(folder, head, d, root, item, helm)
	local col = c(item.color)
	if item.kind == "halo" then
		local r = .5 * d.X
		local y = (helm and helm.cen.Y + helm.half.Y or .5 * d.Y) + .45 * d.Y
		local n = 24
		for i = 1, n do
			local a = i / n * math.pi * 2
			piece(folder, head, Vector3.new(2 * math.pi * r / n * 1.15, .07 * d.Y, .1 * d.Y),
				CFrame.new(math.cos(a) * r, y, math.sin(a) * r) * CFrame.Angles(0, -a + math.pi / 2, 0), col, {mat = NEON})
		end
	else
		local holder = piece(folder, root, Vector3.new(.5, .5, .5), CFrame.new(0, -.5, 0), col, {transp = 1})
		local e = Instance.new("ParticleEmitter")
		e.Color, e.LightEmission = ColorSequence.new(col), item.kind == "fire" and 1 or .8
		e.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, item.kind == "fire" and 1.1 or .5), NumberSequenceKeypoint.new(1, 0)})
		e.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, .1), NumberSequenceKeypoint.new(1, 1)})
		if item.kind == "fire" then
			e.Rate, e.Lifetime, e.Speed, e.Acceleration = 45, NumberRange.new(.6, 1), NumberRange.new(1, 3), Vector3.new(0, 5, 0)
			e.Shape, e.ShapeStyle = Enum.ParticleEmitterShape.Cylinder, Enum.ParticleEmitterShapeStyle.Surface
		else
			e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			e.Rate, e.Lifetime, e.Speed = 22, NumberRange.new(1, 1.8), NumberRange.new(.5, 2)
			e.Acceleration, e.RotSpeed = Vector3.new(0, 2, 0), NumberRange.new(-120, 120)
		end
		e.Parent = holder
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = col, 10, 1.2
		light.Parent = holder
	end
end

---------------------------------------------------------------------------- hiding clashing accessories
local ZONE_BY_ATTACHMENT = {
	HatAttachment = "Hat", HairAttachment = "Hair",
	FaceFrontAttachment = "Face", FaceCenterAttachment = "Face",
	BodyBackAttachment = "Back",
}
local function zoneOf(acc)
	local t = acc.AccessoryType
	if t ~= Enum.AccessoryType.Unknown then return t.Name end
	local handle = acc:FindFirstChild("Handle")
	if handle then
		for _, a in ipairs(handle:GetChildren()) do
			if a:IsA("Attachment") and ZONE_BY_ATTACHMENT[a.Name] then return ZONE_BY_ATTACHMENT[a.Name] end
		end
	end
	return "Other"
end

-- hide accessories whose zone is in `hide`, restore the rest to how they were
local function maskAccessory(acc, hide)
	local hidden = hide[zoneOf(acc)] == true
	for _, p in ipairs(acc:GetDescendants()) do
		if p:IsA("BasePart") then
			local orig = p:GetAttribute("RG_T")
			if hidden then
				if orig == nil then p:SetAttribute("RG_T", p.Transparency) end
				p.Transparency = 1
			elseif orig ~= nil then
				p.Transparency = orig
				p:SetAttribute("RG_T", nil)
			end
		end
	end
end

local watchers = setmetatable({}, {__mode = "k"})

-- idx = {helmet = n, face = n, back = n, aura = n}: indices into the Shop lists (1 = nothing)
function Avatar.apply(character, idx)
	if not character then return end
	local old = character:FindFirstChild("RacingGear")
	if old then old:Destroy() end
	if watchers[character] then watchers[character]:Disconnect() watchers[character] = nil end
	local head = character:FindFirstChild("Head")
	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not head or not idx then return end
	local folder = Instance.new("Folder")
	folder.Name = "RacingGear"
	local H = Shop.helmets[idx.helmet or 1]
	local F = Shop.faces[idx.face or 1]
	local B = Shop.backs[idx.back or 1]
	local A = Shop.auras[idx.aura or 1]
	H = H and H.color and H or nil
	F = F and F.color and F or nil
	B = B and B.color and torso and B or nil
	A = A and A.color and A or nil

	local d = headDims(head)
	local helm
	if H then
		helm = (H.style == "open" and openHelmet or fullHelmet)(folder, head, d, H, F)
	end
	if F then face(folder, head, d, F, helm) end
	if B then back(folder, torso, B) end
	if A then aura(folder, head, d, root or head, A, helm) end
	folder.Parent = character

	-- hide the player's own hats / hair / glasses / back items where our gear takes their place
	local hide = {}
	if H then hide.Hat, hide.Hair = true, true end
	if (H and H.style ~= "open") or F then hide.Face = true end
	if B then hide.Back = true end
	for _, acc in ipairs(character:GetChildren()) do
		if acc:IsA("Accessory") then maskAccessory(acc, hide) end
	end
	watchers[character] = character.ChildAdded:Connect(function(acc)
		if acc:IsA("Accessory") then task.defer(maskAccessory, acc, hide) end
	end)
end

return Avatar
