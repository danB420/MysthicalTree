--!strict
-- World blockout generator. Run in Studio Edit mode. Builds Workspace.World + terrain.
-- World map schema (Game Design Bible): one circle. Mother Tree hub at the centre; inner blue zone = regions 1-4,
-- middle yellow zone = regions 5-11, outer red zone = regions 12-15 (future). Each ring is split into equal wedges.
-- Region 1 Enchanted Forest = inner wedge centred on +X (angle -45..45 deg).
-- Provisional radii (studs), owner asked for a large map and a wide open hub (2026-12-18):
--   hub 0..350, inner 350..2000, middle 2000..4000, outer 4000..5600 (owner: 2.5x was too large).
-- Props: if ServerStorage.PropLibrary holds a Model named after a prop kind (Willow, BroadTree, RockLarge, RuneArch),
-- clones of it are placed; otherwise a part placeholder is built. Trees get an invisible trunk-only collider (D036).

local Blockout = {}

local ServerStorage = game:GetService("ServerStorage")
local Terrain = workspace.Terrain
local RNG = Random.new(1842)

local HUB_R = 350
local RIVER_IN, RIVER_OUT = 330, 370 -- the ring river IS the hub border: safe zone inside, biomes outside
local INNER_R = 2000
local MIDDLE_R = 4000
local OUTER_R = 5600
local FOREST_MIN_R = RIVER_OUT + 30
Blockout.radii = { hub = HUB_R, inner = INNER_R, middle = MIDDLE_R, outer = OUTER_R }

-- Subregions of the Enchanted Forest (polar: radius, degrees)
local function polar(r: number, deg: number): Vector3
	local a = math.rad(deg)
	return Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
end
local LAKE = polar(1050, 22)
local LAKE_R = 160
local RUINS = polar(950, -24)
local GROVE = polar(1700, -4)
local GROVE_R = 90
local BRIDGE_X = RIVER_OUT

local function placeholder(inst: Instance)
	inst:SetAttribute("Placeholder", true)
end

local function part(props: { [string]: any }, parent: Instance): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in props do
		(p :: any)[k] = v
	end
	placeholder(p)
	p.Parent = parent
	return p
end

local function folder(name: string, parent: Instance): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function inForestWedge(x: number, z: number, margin: number): boolean
	local r = math.sqrt(x * x + z * z)
	if r < FOREST_MIN_R + margin or r > INNER_R - margin then
		return false
	end
	return math.abs(math.deg(math.atan2(z, x))) < 45 - math.deg(margin / r)
end
Blockout.inForestWedge = inForestWedge

-- Gentle hills only (GDD: small hills/groves, minimal elevation)
local function forestHeight(x: number, z: number): number
	local n = math.noise(x / 420, z / 420, 0.37) * 14 + math.noise(x / 120, z / 120, 2.1) * 3
	return math.max(n, -2)
end
Blockout.forestHeight = forestHeight

-- Tree density 0..1: groves with clearings between them
local function groveDensity(x: number, z: number): number
	return math.clamp(math.noise(x / 260, z / 260, 7.7) * 1.4 + 0.45, 0, 1)
end

function Blockout.clear()
	local old = workspace:FindFirstChild("World")
	if old then
		old:Destroy()
	end
	for x = -INNER_R - 200, INNER_R + 200, 800 do
		Terrain:FillBlock(
			CFrame.new(x + 400, -10, 0),
			Vector3.new(800, 140, (INNER_R + 200) * 2),
			Enum.Material.Air
		)
		task.wait()
	end
end

function Blockout.terrain()
	-- Inner disc (hub + regions 1-4) as flat ground, built from 400-stud tiles
	local tile = 400
	for x = -INNER_R, INNER_R - tile, tile do
		for z = -INNER_R, INNER_R - tile, tile do
			local c = Vector3.new(x + tile / 2, 0, z + tile / 2)
			if c.Magnitude < INNER_R + tile * 0.4 then
				Terrain:FillBlock(CFrame.new(c.X, -12, c.Z), Vector3.new(tile, 24, tile), Enum.Material.Grass)
			end
		end
		task.wait()
	end
	-- Hub: wide open meadow around the Mother Tree; the ring river at its edge is the safe-zone border
	Terrain:FillCylinder(CFrame.new(0, -4, 0), 10, RIVER_OUT, Enum.Material.Air)
	Terrain:FillCylinder(CFrame.new(0, -8, 0), 2, RIVER_OUT, Enum.Material.Mud)
	Terrain:FillCylinder(CFrame.new(0, -4, 0), 6, RIVER_OUT, Enum.Material.Water)
	Terrain:FillCylinder(CFrame.new(0, -5, 0), 10, RIVER_IN, Enum.Material.Grass)
	task.wait()
	-- Forest wedge: gentle height field in 50-stud columns
	local step = 50
	for x = FOREST_MIN_R - step, INNER_R, step do
		for z = -INNER_R, INNER_R, step do
			local cx, cz = x + step / 2, z + step / 2
			if inForestWedge(cx, cz, 0) then
				local top = forestHeight(cx, cz)
				if top > 0.5 then
					Terrain:FillBlock(
						CFrame.new(cx, (top - 30) / 2, cz),
						Vector3.new(step, top + 30, step),
						Enum.Material.Grass
					)
				end
			end
		end
		task.wait()
	end
	for _ = 1, 160 do
		local x, z = RNG:NextNumber(FOREST_MIN_R, INNER_R), RNG:NextNumber(-INNER_R, INNER_R)
		local r = RNG:NextNumber(40, 110)
		if inForestWedge(x, z, r + 30) and (Vector3.new(x, 0, z) - LAKE).Magnitude > LAKE_R + r + 40 then
			Terrain:FillBall(Vector3.new(x, forestHeight(x, z) - r * 0.8, z), r, Enum.Material.Grass)
		end
	end
	task.wait()
	-- Leafy grass patches inside groves for colour variation
	for _ = 1, 400 do
		local x, z = RNG:NextNumber(FOREST_MIN_R, INNER_R), RNG:NextNumber(-INNER_R, INNER_R)
		if inForestWedge(x, z, 20) and groveDensity(x, z) > 0.6 then
			Terrain:FillCylinder(
				CFrame.new(x, forestHeight(x, z) - 1, z),
				2,
				RNG:NextNumber(20, 45),
				Enum.Material.LeafyGrass
			)
		end
	end
	task.wait()
	-- Lake landmark
	Terrain:FillCylinder(CFrame.new(LAKE.X, -1, LAKE.Z), 2, LAKE_R + 18, Enum.Material.Sand) -- shore ring
	Terrain:FillCylinder(CFrame.new(LAKE.X, 4, LAKE.Z), 50, LAKE_R, Enum.Material.Air)
	Terrain:FillCylinder(CFrame.new(LAKE.X, -16, LAKE.Z), 4, LAKE_R, Enum.Material.Mud)
	Terrain:FillCylinder(CFrame.new(LAKE.X, -7, LAKE.Z), 14, LAKE_R, Enum.Material.Water) -- surface at y=0
	-- Top 4-stud voxel layer must be cleared first or the shore sand stays on top of the water
	Terrain:FillCylinder(CFrame.new(LAKE.X, -2, LAKE.Z), 4, LAKE_R - 2, Enum.Material.Air)
	Terrain:FillCylinder(CFrame.new(LAKE.X, -2, LAKE.Z), 4, LAKE_R - 2, Enum.Material.Water)
	task.wait()
	-- Worn paths: bridge -> crossroads -> lake / ruins / guardian grove
	local function path(a: Vector3, b: Vector3)
		local d = b - a
		local n = math.ceil(d.Magnitude / 10)
		for i = 0, n do
			local p = a + d * (i / n)
			Terrain:FillCylinder(
				CFrame.new(p.X, forestHeight(p.X, p.Z) - 0.6, p.Z),
				1.5,
				9,
				Enum.Material.Ground
			)
		end
		task.wait()
	end
	local cross = polar(750, 0)
	path(Vector3.new(BRIDGE_X + 10, 0, 0), cross)
	path(cross, LAKE + (cross - LAKE).Unit * (LAKE_R + 30))
	path(cross, RUINS)
	path(cross, GROVE - Vector3.new(GROVE_R + 40, 0, 0))
end

-- Prop placement: library model if available, else part placeholder
local function libraryModel(kind: string): Model?
	local lib = ServerStorage:FindFirstChild("PropLibrary")
	local m = lib and lib:FindFirstChild(kind)
	return if m and m:IsA("Model") then m else nil
end

local function addTrunkCollider(m: Model, base: CFrame, radius: number, height: number)
	part({
		Name = "TrunkCollider",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(height, radius * 2, radius * 2),
		CFrame = base * CFrame.new(0, height / 2, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Transparency = 1,
		CanCollide = true,
		CanQuery = true,
	}, m)
end

local function placeholderTree(kind: string, base: CFrame, scale: number, m: Model)
	local trunkH = (kind == "Willow" and 30 or 40) * scale
	local trunk = part({
		Name = "Trunk",
		Size = Vector3.new(5 * scale, trunkH, 5 * scale),
		CFrame = base * CFrame.new(0, trunkH / 2 - 1, 0),
		Color = Color3.fromRGB(110, 72, 52),
		Material = Enum.Material.Wood,
		CanCollide = true,
	}, m)
	local leafColor = kind == "Willow" and Color3.fromRGB(96, 150, 140) or Color3.fromRGB(70, 128, 72)
	for _ = 1, (kind == "Willow" and 6 or 5) do
		local off = Vector3.new(RNG:NextNumber(-8, 8), RNG:NextNumber(-2, 4), RNG:NextNumber(-8, 8)) * scale
		local size = Vector3.new(RNG:NextNumber(10, 16), RNG:NextNumber(7, 10), RNG:NextNumber(10, 16))
			* scale
		if kind == "Willow" then
			size = Vector3.new(size.X * 0.7, size.Y * 2, size.Z * 0.7)
			off -= Vector3.new(0, size.Y * 0.3, 0)
		end
		part({
			Name = "Foliage",
			Size = size,
			CFrame = CFrame.new(trunk.Position + Vector3.new(0, trunkH / 2, 0) + off)
				* CFrame.Angles(RNG:NextNumber(-0.4, 0.4), RNG:NextNumber(0, 6.28), RNG:NextNumber(-0.4, 0.4)),
			Color = leafColor,
			CanCollide = false, -- D036
			CanTouch = false,
		}, m)
	end
end

local function placeholderRock(base: CFrame, scale: number, m: Model)
	for i = 1, 3 do
		local s = Vector3.new(RNG:NextNumber(8, 14), RNG:NextNumber(7, 12), RNG:NextNumber(8, 14)) * scale / i
		part({
			Name = "Rock",
			Size = s,
			CFrame = base
				* CFrame.new(RNG:NextNumber(-4, 4) * scale, s.Y / 2 - 1, RNG:NextNumber(-4, 4) * scale)
				* CFrame.Angles(RNG:NextNumber(-0.3, 0.3), RNG:NextNumber(0, 6.28), RNG:NextNumber(-0.3, 0.3)),
			Color = Color3.fromRGB(128, 112, 150),
			Material = Enum.Material.Slate,
		}, m)
	end
end

local function placeholderArch(base: CFrame, m: Model)
	local stone = Color3.fromRGB(128, 118, 145)
	local glow = Color3.fromRGB(180, 120, 255)
	part({
		Name = "PillarL",
		Size = Vector3.new(5, 22, 5),
		CFrame = base * CFrame.new(-9, 11, 0),
		Color = stone,
		Material = Enum.Material.Slate,
	}, m)
	part({
		Name = "PillarR",
		Size = Vector3.new(5, 22, 5),
		CFrame = base * CFrame.new(9, 11, 0),
		Color = stone,
		Material = Enum.Material.Slate,
	}, m)
	part({
		Name = "Lintel",
		Size = Vector3.new(24, 4, 5),
		CFrame = base * CFrame.new(0, 23, 0),
		Color = stone,
		Material = Enum.Material.Slate,
	}, m)
	part({
		Name = "RuneL",
		Size = Vector3.new(2, 5, 0.3),
		CFrame = base * CFrame.new(-9, 12, -2.6),
		Color = glow,
		Material = Enum.Material.Neon,
		CanCollide = false,
	}, m)
	part({
		Name = "RuneR",
		Size = Vector3.new(2, 5, 0.3),
		CFrame = base * CFrame.new(9, 12, -2.6),
		Color = glow,
		Material = Enum.Material.Neon,
		CanCollide = false,
	}, m)
end

-- Collision per prop kind (D036): "trunk" = mesh non-colliding + invisible trunk collider,
-- "none" = walk-through foliage, anything else = full mesh collision.
local COLLISION: { [string]: string } = {
	Willow = "trunk",
	BroadTree = "trunk",
	GoldenAppleTree = "trunk",
	Bush = "none",
	Fern = "none",
	Lotus = "none",
}

-- kind = a Model name in ServerStorage.PropLibrary. base = ground contact frame. scale = 1 nominal.
local function placeProp(kind: string, base: CFrame, scale: number, parent: Instance): Model
	-- Until a BroadTree model exists, the willow stands in for it
	local src = libraryModel(kind) or (if kind == "BroadTree" then libraryModel("Willow") else nil)
	local m: Model
	if src then
		m = src:Clone()
		local target = (src:GetAttribute("NominalHeight") :: number?) or 40
		local _, size = src:GetBoundingBox()
		m:ScaleTo(m:GetScale() * (target * scale) / size.Y)
		m:PivotTo(base.Rotation + base.Position)
		local cf, s2 = m:GetBoundingBox()
		local bottom = Vector3.new(cf.Position.X, cf.Position.Y - s2.Y / 2 + 0.5, cf.Position.Z)
		m:PivotTo(m:GetPivot() + (base.Position - bottom))
		local mode = COLLISION[kind] or "full"
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				if mode ~= "full" then
					d.CanCollide = false -- D036: tree meshes include leaves; trunk collider added below
					d.CanTouch = false
				end
			end
		end
		if mode == "trunk" then
			local tr = ((src:GetAttribute("TrunkRadius") :: number?) or 2.5) * scale
			local th = ((src:GetAttribute("TrunkHeight") :: number?) or 20) * scale
			addTrunkCollider(m, base, tr, th)
		end
	else
		m = Instance.new("Model")
		placeholder(m)
		if kind == "Willow" or kind == "BroadTree" then
			placeholderTree(kind, base, scale, m)
		elseif kind == "RockLarge" then
			placeholderRock(base, scale, m)
		elseif kind == "RuneArch" then
			placeholderArch(base, m)
		end -- other kinds: empty marker model until the library has them
	end
	m.Name = kind
	m.Parent = parent
	return m
end
Blockout.placeProp = placeProp

local function labelOn(p: BasePart, text: string, color: Color3, size: UDim2, maxDist: number)
	local bb = Instance.new("BillboardGui")
	bb.Size = size
	bb.StudsOffset = Vector3.new(0, 10, 0)
	bb.MaxDistance = maxDist
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.TextColor3 = color
	t.TextStrokeTransparency = 0.2
	t.TextScaled = true
	t.Font = Enum.Font.GothamBold
	t.Text = text
	t.Parent = bb
	bb.Parent = p
end

function Blockout.hub(world: Instance)
	local hub = folder("HomeTreeHub", world)
	-- Mother Tree: huge trunk, glowing roots, canopy without collision
	local tree = Instance.new("Model")
	tree.Name = "PH_MotherTree"
	placeholder(tree)
	part({
		Name = "Trunk",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(340, 120, 120),
		CFrame = CFrame.new(0, 168, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(118, 78, 58),
		Material = Enum.Material.Wood,
	}, tree)
	for i = 0, 9 do
		local a = i / 10 * math.pi * 2 + 0.2
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local cf = CFrame.lookAt(dir * 80 + Vector3.new(0, 3, 0), dir * 160)
			* CFrame.Angles(math.rad(-6), 0, 0)
		part({
			Name = "Root",
			Size = Vector3.new(14, 10, 80),
			CFrame = cf,
			Color = Color3.fromRGB(104, 70, 52),
			Material = Enum.Material.Wood,
		}, tree)
		part({
			Name = "RootGlow",
			Size = Vector3.new(1.6, 0.8, 70),
			CFrame = cf * CFrame.new(0, 5.2, 0),
			Color = Color3.fromRGB(170, 110, 255),
			Material = Enum.Material.Neon,
			CanCollide = false,
		}, tree)
	end
	for _ = 1, 26 do
		local off = Vector3.new(RNG:NextNumber(-150, 150), RNG:NextNumber(-20, 50), RNG:NextNumber(-150, 150))
		part({
			Name = "Foliage",
			Size = Vector3.new(RNG:NextNumber(80, 130), RNG:NextNumber(40, 60), RNG:NextNumber(80, 130)),
			CFrame = CFrame.new(Vector3.new(0, 350, 0) + off)
				* CFrame.Angles(RNG:NextNumber(-0.3, 0.3), RNG:NextNumber(0, 6.28), RNG:NextNumber(-0.3, 0.3)),
			Color = Color3.fromRGB(84, 140, 96),
			CanCollide = false,
			CanTouch = false,
		}, tree)
	end
	tree.Parent = hub
	-- 4 bridges over the border river, one toward each inner region (EF = +X)
	for i = 0, 3 do
		local dir = polar(1, i * 90)
		part({
			Name = "RingBridge",
			Size = Vector3.new(28, 1.6, RIVER_OUT - RIVER_IN + 30),
			CFrame = CFrame.lookAt(
				dir * ((RIVER_IN + RIVER_OUT) / 2) + Vector3.new(0, 0.8, 0),
				dir * 1000 + Vector3.new(0, 0.8, 0)
			),
			Color = Color3.fromRGB(150, 110, 76),
			Material = Enum.Material.WoodPlanks,
		}, hub)
	end
	-- Plots close around the Mother Tree, facilities spread across the open meadow
	for i = 0, 5 do
		local a = i * 60 + 30
		part({
			Name = "PlotPad_" .. (i + 1),
			Size = Vector3.new(44, 0.6, 44),
			CFrame = CFrame.new(polar(140, a) + Vector3.new(0, 0.9, 0)) * CFrame.Angles(0, -math.rad(a), 0),
			Color = Color3.fromRGB(120, 165, 92),
			Material = Enum.Material.LeafyGrass,
		}, hub)
	end
	local facilities =
		{ "Hatchery", "SoulSeedStorage", "Forge", "Shop", "QuestNPC", "TravelNPC", "FoodVendor" }
	for i, name in facilities do
		local a = -160 + (i - 1) * 48
		local pad = part({
			Name = "Facility_" .. name,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(1, 40, 40),
			CFrame = CFrame.new(polar(260, a) + Vector3.new(0, 1, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(205, 188, 150),
			Material = Enum.Material.Cobblestone,
		}, hub)
		labelOn(pad, name, Color3.new(1, 1, 1), UDim2.fromOffset(180, 40), 400)
	end
	-- Lanterns ringing the meadow edge, with gateway gaps toward each inner region
	for i = 0, 47 do
		local deg = i * 7.5
		local gap = deg % 90
		if gap > 9 and gap < 81 then
			local p = polar(RIVER_IN - 15, deg)
			part({
				Name = "LanternPost",
				Size = Vector3.new(1, 9, 1),
				Position = p + Vector3.new(0, 4.5, 0),
				Color = Color3.fromRGB(90, 70, 60),
				Material = Enum.Material.Wood,
			}, hub)
			local lamp = part({
				Name = "Lantern",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(2.4, 2.4, 2.4),
				Position = p + Vector3.new(0, 9.6, 0),
				Color = Color3.fromRGB(255, 210, 140),
				Material = Enum.Material.Neon,
				CanCollide = false,
			}, hub)
			local l = Instance.new("PointLight")
			l.Color = Color3.fromRGB(255, 200, 140)
			l.Range = 18
			l.Brightness = 1
			l.Parent = lamp
		end
	end
	-- Safe zone volume: server combat/AI systems read it (no creatures, no PvE damage)
	local safe = part({
		Name = "SafeZone",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(200, RIVER_IN * 2, RIVER_IN * 2),
		CFrame = CFrame.new(0, 90, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = true,
	}, hub)
	safe:SetAttribute("Zone", "Hub")
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "HubSpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(16, 1, 16)
	spawn.Position = Vector3.new(240, 1, 0)
	spawn.Transparency = 0.6
	spawn.Neutral = true
	spawn.Duration = 0
	placeholder(spawn)
	spawn.Parent = hub
end

function Blockout.forest(world: Instance)
	local forest = folder("EnchantedForest", world)
	local props = folder("Props", forest)
	local function nearPath(p: Vector3): boolean
		return math.abs(p.Z) < 18 and p.X < 760
	end
	local function blocked(p: Vector3): boolean
		return (p - LAKE).Magnitude < LAKE_R + 25
			or (p - GROVE).Magnitude < GROVE_R + 15
			or (p - RUINS).Magnitude < 90
			or nearPath(p)
	end
	local function scatter(
		kind: string,
		n: number,
		attempts: number,
		margin: number,
		minScale: number,
		maxScale: number,
		accept: (Vector3) -> boolean,
		into: Instance
	)
		local placed = 0
		for _ = 1, attempts do
			if placed >= n then
				break
			end
			local p = Vector3.new(RNG:NextNumber(FOREST_MIN_R, INNER_R), 0, RNG:NextNumber(-INNER_R, INNER_R))
			if inForestWedge(p.X, p.Z, margin) and not blocked(p) and accept(p) then
				local base = CFrame.new(p.X, forestHeight(p.X, p.Z), p.Z)
					* CFrame.Angles(0, RNG:NextNumber(0, 6.28), 0)
				placeProp(kind, base, RNG:NextNumber(minScale, maxScale), into)
				placed += 1
				if placed % 40 == 0 then
					task.wait()
				end
			end
		end
	end
	local function inGrove(p: Vector3): boolean
		return RNG:NextNumber() < groveDensity(p.X, p.Z)
	end
	local nearLake = function(p: Vector3): boolean
		return (p - LAKE).Magnitude < LAKE_R + 220
	end
	-- Ancient trees (owner: ~2x bigger, they must feel old): broad trees in groves, willows around the lake
	scatter("Willow", 70, 6000, 30, 0.85, 1.25, nearLake, props)
	scatter("BroadTree", 420, 20000, 30, 0.8, 1.3, function(p)
		return not nearLake(p) and inGrove(p)
	end, props)
	-- Undergrowth: bushes and ferns mostly inside groves, a few in clearings
	scatter("Bush", 380, 8000, 15, 0.7, 1.4, function(p)
		return inGrove(p) or RNG:NextNumber() < 0.15
	end, props)
	scatter("Fern", 500, 8000, 10, 0.7, 1.5, function(p)
		return inGrove(p) or RNG:NextNumber() < 0.2
	end, props)
	task.wait()
	-- Fallen logs, rocks, toxic gas mushrooms (hazard, tagged for the combat system)
	scatter("LogMossy", 60, 3000, 20, 0.8, 1.4, inGrove, props)
	scatter("RockLarge", 120, 3000, 20, 0.6, 1.6, function()
		return true
	end, props)
	local hazards = folder("ToxicMushrooms", forest)
	scatter("ToxicMushroom", 24, 3000, 30, 0.8, 1.3, function(p)
		return (p - Vector3.new(BRIDGE_X, 0, 0)).Magnitude > 250 -- none right at the entrance
	end, hazards)
	for _, m in hazards:GetChildren() do
		m:SetAttribute("Hazard", "ToxicGas")
	end
	-- Golden Apple trees = the forest's food gathering points, near paths and clearings
	local food = folder("GoldenAppleTrees", forest)
	scatter("GoldenAppleTree", 12, 4000, 40, 0.9, 1.1, function(p)
		return groveDensity(p.X, p.Z) < 0.4
	end, food)
	for _, m in food:GetChildren() do
		m:SetAttribute("GatherNode", "GoldenApple")
	end
	task.wait()
	-- Glow mushrooms (1 in 4 carries a light)
	local shrooms = folder("Mushrooms", forest)
	for i = 1, 600 do
		local p = Vector3.new(RNG:NextNumber(FOREST_MIN_R, INNER_R), 0, RNG:NextNumber(-INNER_R, INNER_R))
		if inForestWedge(p.X, p.Z, 10) and (p - LAKE).Magnitude > LAKE_R + 5 then
			local y = forestHeight(p.X, p.Z)
			part({
				Name = "Stem",
				Size = Vector3.new(0.6, 2, 0.6),
				Position = Vector3.new(p.X, y + 1, p.Z),
				Color = Color3.fromRGB(235, 220, 245),
				CanCollide = false,
			}, shrooms)
			local cap = part({
				Name = "Cap",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(2.4, 1.2, 2.4),
				Position = Vector3.new(p.X, y + 2.2, p.Z),
				Color = Color3.fromRGB(176, 110, 255),
				Material = Enum.Material.Neon,
				CanCollide = false,
			}, shrooms)
			if i % 4 == 0 then
				local l = Instance.new("PointLight")
				l.Color = Color3.fromRGB(170, 110, 255)
				l.Range = 12
				l.Brightness = 1.2
				l.Parent = cap
			end
		end
		if i % 150 == 0 then
			task.wait()
		end
	end
	-- Lotus and lily pads floating on the lake (surface y = 0)
	for _ = 1, 36 do
		local a, r = RNG:NextNumber(0, 6.28), RNG:NextNumber(15, LAKE_R - 15)
		placeProp(
			"Lotus",
			CFrame.new(LAKE.X + math.cos(a) * r, -0.3, LAKE.Z + math.sin(a) * r)
				* CFrame.Angles(0, RNG:NextNumber(0, 6.28), 0),
			RNG:NextNumber(0.7, 1.4),
			props
		)
	end
	-- Hidden lake cave entrance on the far shore, facing the lake (subregion POI)
	local cavePos = LAKE + polar(LAKE_R + 45, 40)
	local cave = placeProp(
		"CaveEntrance",
		CFrame.lookAt(
			Vector3.new(cavePos.X, forestHeight(cavePos.X, cavePos.Z), cavePos.Z),
			Vector3.new(LAKE.X, forestHeight(cavePos.X, cavePos.Z), LAKE.Z)
		),
		1,
		forest
	)
	cave:SetAttribute("POI", "HiddenLakeCave")
	-- Tier 1 secret chest tucked behind the ruins
	local chestPos = RUINS + polar(95, -60)
	local chest = placeProp(
		"ChestT1",
		CFrame.new(chestPos.X, forestHeight(chestPos.X, chestPos.Z), chestPos.Z)
			* CFrame.Angles(0, math.rad(120), 0),
		1,
		forest
	)
	chest:SetAttribute("ChestTier", 1)
	-- Ruins: a small cluster of rune arches (very sparse architecture, GDD) plus 3 lone arches elsewhere
	local ruins = folder("Ruins", forest)
	for i = 0, 4 do
		local p = RUINS + polar(RNG:NextNumber(20, 70), i * 72 + RNG:NextNumber(-15, 15))
		placeProp(
			"RuneArch",
			CFrame.new(p.X, forestHeight(p.X, p.Z), p.Z) * CFrame.Angles(0, RNG:NextNumber(0, 6.28), 0),
			1,
			ruins
		)
	end
	for _, pp in { polar(650, 30), polar(1350, -30), polar(1500, 25) } do
		placeProp(
			"RuneArch",
			CFrame.new(pp.X, forestHeight(pp.X, pp.Z), pp.Z) * CFrame.Angles(0, RNG:NextNumber(0, 6.28), 0),
			1,
			ruins
		)
	end
	-- Guardian grove: boss arena ring with a west-facing gate
	local grove = folder("GuardianGrove", forest)
	local gy = forestHeight(GROVE.X, GROVE.Z)
	for i = 0, 23 do
		if i ~= 12 then
			local p = GROVE + polar(GROVE_R, i * 15)
			part({
				Name = "ArenaStone",
				Size = Vector3.new(8, RNG:NextNumber(14, 24), 8),
				Position = Vector3.new(p.X, gy + 6, p.Z),
				Color = Color3.fromRGB(112, 108, 120),
				Material = Enum.Material.Slate,
			}, grove)
		end
	end
	part({
		Name = "BossGate",
		Size = Vector3.new(2, 20, 30),
		Position = Vector3.new(GROVE.X - GROVE_R, gy + 10, GROVE.Z),
		Color = Color3.fromRGB(170, 110, 255),
		Material = Enum.Material.ForceField,
		CanCollide = false,
		Transparency = 0.4,
	}, grove)
	-- Discovery zones for the three subregions
	local discovery = folder("DiscoveryZones", forest)
	for _, z in
		{
			{ "Subregion_Lake", LAKE, LAKE_R * 2 + 200 },
			{ "Subregion_Ruins", RUINS, 300 },
			{ "Subregion_GuardianGrove", GROVE, GROVE_R * 2 + 120 },
		}
	do
		local c = z[2] :: Vector3
		local s = z[3] :: number
		part({
			Name = z[1],
			Size = Vector3.new(s, 60, s),
			Position = c + Vector3.new(0, 20, 0),
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
			CanTouch = true,
		}, discovery)
	end
	-- Creature spawn points (radius deg): species from the Creature Database
	local spawns = folder("SpawnPoints", forest)
	local plan = {
		{ "ef_gigantic_rabbit", 640, 15 },
		{ "ef_gigantic_rabbit", 700, -28 },
		{ "ef_gigantic_rabbit", 910, 34 },
		{ "ef_star_deer", 880, 8 },
		{ "ef_star_deer", 1190, -12 },
		{ "ef_star_deer", 1400, 30 },
		{ "ef_witch_frog", 1020, 32 },
		{ "ef_witch_frog", 1190, 20 },
		{ "ef_foxcat", 1330, -25 },
		{ "ef_foxcat", 1610, 12 },
		{ "ef_mutated_tail_squirrel", 800, 38 },
		{ "ef_mutated_tail_squirrel", 1540, -36 },
		{ "ef_prancy", 1120, -38 },
		{ "ef_prancy", 1750, 30 },
		{ "ef_golden_barn_owl", 1790, 18 },
		{ "ef_rune_bear", 980, -32 },
	}
	for i, s in plan do
		local p = polar(s[2] :: number, s[3] :: number)
		local marker = part({
			Name = "Spawn_" .. i,
			Size = Vector3.new(6, 0.4, 6),
			Position = Vector3.new(p.X, forestHeight(p.X, p.Z) + 0.3, p.Z),
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
		}, spawns)
		marker:SetAttribute("SpeciesPool", s[1])
	end
end

function Blockout.mapSchema(world: Instance)
	local schema = folder("MapSchema", world)
	local blue, yellow, red =
		Color3.fromRGB(90, 150, 255), Color3.fromRGB(255, 215, 80), Color3.fromRGB(255, 90, 90)
	local function post(p: Vector3, color: Color3)
		part({
			Name = "BorderPost",
			Size = Vector3.new(4, 20, 4),
			Position = p + Vector3.new(0, 9, 0),
			Color = color,
			Material = Enum.Material.Neon,
			CanCollide = false,
			Transparency = 0.3,
		}, schema)
	end
	local function label(p: Vector3, text: string, color: Color3)
		local anchor = part({
			Name = "Label",
			Size = Vector3.new(2, 2, 2),
			Position = p + Vector3.new(0, 80, 0),
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
		}, schema)
		labelOn(anchor, text, color, UDim2.fromOffset(280, 50), 12000)
	end
	for i = 0, 89 do
		post(polar(INNER_R, i * 4), blue)
		post(polar(MIDDLE_R, i * 4), yellow)
		post(polar(OUTER_R, i * 4), red)
	end
	local function rays(n: number, r0: number, r1: number, color: Color3)
		for k = 0, n - 1 do
			for r = r0, r1, 120 do
				post(polar(r, -45 + k * 360 / n), color)
			end
		end
	end
	rays(4, HUB_R + 60, INNER_R, blue)
	rays(7, INNER_R, MIDDLE_R, yellow)
	rays(4, MIDDLE_R, OUTER_R, red)
	label(polar(1200, 0), "1  Enchanted Forest", Color3.fromRGB(160, 255, 160))
	for k = 1, 3 do
		label(polar(1200, k * 90), `Region {k + 1} (inner)`, blue)
	end
	for k = 0, 6 do
		label(polar((INNER_R + MIDDLE_R) / 2, -45 + (k + 0.5) * 360 / 7), `Region {k + 5} (middle)`, yellow)
	end
	for k = 0, 3 do
		label(polar((MIDDLE_R + OUTER_R) / 2, k * 90), `Region {k + 12} (future)`, red)
	end
end

function Blockout.lighting()
	local Lighting = game:GetService("Lighting")
	-- Animated terrain grass as base ground cover; palette nudged toward the reference sheets
	Terrain.Decoration = true
	Terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(84, 138, 74))
	Terrain:SetMaterialColor(Enum.Material.LeafyGrass, Color3.fromRGB(66, 118, 84))
	Terrain:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(128, 94, 112))
	Terrain:SetMaterialColor(Enum.Material.Sand, Color3.fromRGB(176, 158, 150))
	Lighting.ClockTime = 14.5
	Lighting.Brightness = 2.4
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.3
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 140, 170)
	local atm = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atm.Density = 0.22
	atm.Haze = 0.8
	atm.Color = Color3.fromRGB(205, 198, 222)
	atm.Decay = Color3.fromRGB(120, 108, 150)
	atm.Parent = Lighting
	local cc = (
		Lighting:FindFirstChild("WorldColor") or Instance.new("ColorCorrectionEffect")
	) :: ColorCorrectionEffect
	cc.Name = "WorldColor"
	cc.Saturation = 0.15 -- owner: slightly more vivid
	cc.Contrast = 0.05
	cc.Parent = Lighting
end

function Blockout.build()
	Blockout.clear()
	local world = folder("World", workspace)
	Blockout.terrain()
	Blockout.hub(world)
	Blockout.forest(world)
	Blockout.mapSchema(world)
	Blockout.lighting()
	return world
end

return Blockout
