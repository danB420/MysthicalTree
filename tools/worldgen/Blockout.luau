--!strict
-- World blockout generator (M0/M1). Run in Studio Edit mode (command bar or MCP execute).
-- Builds PLACEHOLDER layout only: terrain shape, hub, bridge, Enchanted Forest zones, placeholder props,
-- spawn markers. Every generated instance carries Attribute Placeholder=true so it can be found and replaced.
-- Layout (studs): Home Tree hub at origin, river ring r=120..140, hub island r=200.
-- World map schema (Game Design Bible): a circle. Hub (Mother Tree) at centre; inner blue zone = regions 1-4,
-- middle yellow zone = regions 5-11, outer red zone = regions 12-15 (future). Each zone ring is split into
-- equal wedges. Region 1 Enchanted Forest = inner wedge centred on +X (angle -45..45 deg).
-- Provisional radii (studs): hub 200, inner zone 200..1150, middle zone 1150..2300, outer 2300..3200.
-- Re-running deletes Workspace.World and regenerates terrain in the region.

local Blockout = {}

local Terrain = workspace.Terrain
local RNG = Random.new(1842) -- fixed seed: same layout every run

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

-- Ground height of the Enchanted Forest at (x, z): gentle hills only (GDD: small hills, little elevation).
local HUB_R = 200
local INNER_R = 1150
Blockout.HUB_R = HUB_R
Blockout.INNER_R = INNER_R

-- Inside the Enchanted Forest wedge (region 1), with a margin from the wedge edges.
local function inForestWedge(x: number, z: number, margin: number): boolean
	local r = math.sqrt(x * x + z * z)
	if r < HUB_R + 60 + margin or r > INNER_R - margin then
		return false
	end
	local ang = math.deg(math.atan2(z, x))
	return math.abs(ang) < 45 - math.deg(margin / r)
end
Blockout.inForestWedge = inForestWedge

local function forestHeight(x: number, z: number): number
	local n = math.noise(x / 180, z / 180, 0.37) * 9 + math.noise(x / 60, z / 60, 2.1) * 2.5
	return math.max(n, -2)
end
Blockout.forestHeight = forestHeight

function Blockout.clear()
	local old = workspace:FindFirstChild("World")
	if old then
		old:Destroy()
	end
	Terrain:FillBlock(CFrame.new(0, -10, 0), Vector3.new(2500, 120, 2500), Enum.Material.Air)
end

function Blockout.terrain()
	-- Base ground: the hub plus the whole inner zone as one flat disc (top at y=0)
	for i = 0, 3 do
		local a = math.rad(i * 90)
		Terrain:FillBlock(
			CFrame.new(math.cos(a) * 575, -12, math.sin(a) * 575) * CFrame.Angles(0, -a, 0),
			Vector3.new(1150, 24, 1150),
			Enum.Material.Grass
		)
		task.wait()
	end
	Terrain:FillCylinder(CFrame.new(0, -12, 0), 24, 1150, Enum.Material.Grass)
	task.wait()
	-- Trim to a circle: remove corners beyond the inner zone radius
	for i = 0, 35 do
		local a = math.rad(i * 10)
		local p = Vector3.new(math.cos(a), 0, math.sin(a)) * (INNER_R + 600)
		Terrain:FillBlock(
			CFrame.lookAt(p + Vector3.new(0, -12, 0), Vector3.new(0, -12, 0)),
			Vector3.new(420, 30, 1200),
			Enum.Material.Air
		)
	end
	task.wait()
	-- River ring around the Mother Tree: carve channel r=120..145, fill water, restore the inner island
	Terrain:FillCylinder(CFrame.new(0, -4, 0), 10, 145, Enum.Material.Air)
	Terrain:FillCylinder(CFrame.new(0, -8, 0), 2, 145, Enum.Material.Mud)
	Terrain:FillCylinder(CFrame.new(0, -4, 0), 6, 145, Enum.Material.Water)
	Terrain:FillCylinder(CFrame.new(0, -5, 0), 10, 120, Enum.Material.Grass)
	task.wait()
	-- Stream between hub and forest (the forest bridge crosses it)
	Terrain:FillBlock(CFrame.new(250, -4, 0), Vector3.new(40, 10, 420), Enum.Material.Air)
	Terrain:FillBlock(CFrame.new(250, -8, 0), Vector3.new(40, 2, 420), Enum.Material.Mud)
	Terrain:FillBlock(CFrame.new(250, -4, 0), Vector3.new(40, 6, 420), Enum.Material.Water)
	task.wait()
	-- Enchanted Forest gentle hills in 50-stud columns following forestHeight
	local step = 50
	for x = 250, 1150 - step, step do
		for z = -1150, 1150 - step, step do
			local cx, cz = x + step / 2, z + step / 2
			if inForestWedge(cx, cz, 0) then
				local top = forestHeight(cx, cz)
				Terrain:FillBlock(
					CFrame.new(cx, (top - 30) / 2, cz),
					Vector3.new(step, top + 30, step),
					Enum.Material.Grass
				)
			end
		end
		task.wait()
	end
	-- Smooth hill bumps
	for _ = 1, 60 do
		local x, z = RNG:NextNumber(340, 1080), RNG:NextNumber(-700, 700)
		local r = RNG:NextNumber(30, 70)
		if not inForestWedge(x, z, r + 20) then
			continue
		end
		Terrain:FillBall(Vector3.new(x, forestHeight(x, z) - r * 0.75, z), r, Enum.Material.Grass)
	end
	task.wait()
	-- Lake (landmark) with mud bed: centre (820, 250), radius ~95
	Terrain:FillCylinder(CFrame.new(820, 2, 250), 40, 95, Enum.Material.Air)
	Terrain:FillCylinder(CFrame.new(820, -14, 250), 4, 95, Enum.Material.Mud)
	Terrain:FillCylinder(CFrame.new(820, -6, 250), 12, 95, Enum.Material.Water)
	task.wait()
	-- Paths (worn ground) from bridge to the three areas
	local function path(a: Vector3, b: Vector3)
		local d = (b - a)
		local n = math.ceil(d.Magnitude / 10)
		for i = 0, n do
			local p = a + d * (i / n)
			Terrain:FillCylinder(
				CFrame.new(p.X, forestHeight(p.X, p.Z) - 0.5, p.Z),
				1.5,
				7,
				Enum.Material.Ground
			)
		end
	end
	path(Vector3.new(300, 0, 0), Vector3.new(560, 0, -40))
	path(Vector3.new(560, 0, -40), Vector3.new(700, 0, 150)) -- toward the lake
	path(Vector3.new(560, 0, -40), Vector3.new(660, 0, -260)) -- toward the ruins
	path(Vector3.new(700, 0, 150), Vector3.new(980, 0, -40)) -- toward the guardian grove
end

local function placeholderTree(pos: Vector3, scale: number, kind: string, parent: Instance)
	local m = Instance.new("Model")
	m.Name = kind == "willow" and "PH_WillowTree" or "PH_BroadTree"
	placeholder(m)
	local trunkH = (kind == "willow" and 26 or 34) * scale
	local trunk = part({
		Name = "Trunk",
		Size = Vector3.new(4.5 * scale, trunkH, 4.5 * scale),
		CFrame = CFrame.new(pos + Vector3.new(0, trunkH / 2 - 1, 0))
			* CFrame.Angles(0, RNG:NextNumber(0, 6.28), 0),
		Color = Color3.fromRGB(110, 72, 52),
		CanCollide = true, -- D036: only trunks collide
	}, m)
	trunk.Material = Enum.Material.Wood
	local leafColor = kind == "willow" and Color3.fromRGB(122, 150, 62) or Color3.fromRGB(70, 118, 66)
	local top = pos + Vector3.new(0, trunkH, 0)
	for i = 1, (kind == "willow" and 6 or 5) do
		local off = Vector3.new(RNG:NextNumber(-7, 7), RNG:NextNumber(-2, 4), RNG:NextNumber(-7, 7)) * scale
		local size = Vector3.new(RNG:NextNumber(9, 14), RNG:NextNumber(6, 9), RNG:NextNumber(9, 14)) * scale
		if kind == "willow" then
			size = Vector3.new(size.X * 0.7, size.Y * 1.9, size.Z * 0.7)
			off -= Vector3.new(0, size.Y * 0.3, 0)
		end
		part({
			Name = "Foliage",
			Size = size,
			CFrame = CFrame.new(top + off)
				* CFrame.Angles(RNG:NextNumber(-0.4, 0.4), RNG:NextNumber(0, 6.28), RNG:NextNumber(-0.4, 0.4)),
			Color = leafColor,
			CanCollide = false, -- D036: leaves never collide
			CanTouch = false,
			CastShadow = true,
		}, m)
	end
	m.PrimaryPart = trunk
	m.Parent = parent
end

local function glowMushroom(pos: Vector3, parent: Instance)
	local m = Instance.new("Model")
	m.Name = "PH_GlowMushroom"
	placeholder(m)
	part({
		Name = "Stem",
		Size = Vector3.new(0.6, 2, 0.6),
		Position = pos + Vector3.new(0, 1, 0),
		Color = Color3.fromRGB(235, 220, 245),
		CanCollide = false,
	}, m)
	local cap = part({
		Name = "Cap",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(2.4, 1.2, 2.4),
		Position = pos + Vector3.new(0, 2.2, 0),
		Color = Color3.fromRGB(176, 110, 255),
		CanCollide = false,
		Material = Enum.Material.Neon,
	}, m)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(170, 110, 255)
	light.Range = 10
	light.Brightness = 1.2
	light.Parent = cap
	m.Parent = parent
end

local function runeArch(cf: CFrame, parent: Instance)
	local m = Instance.new("Model")
	m.Name = "PH_RuneArch"
	placeholder(m)
	local stone = Color3.fromRGB(120, 118, 132)
	part({
		Name = "PillarL",
		Size = Vector3.new(5, 22, 5),
		CFrame = cf * CFrame.new(-9, 11, 0),
		Color = stone,
		Material = Enum.Material.Slate,
	}, m)
	part({
		Name = "PillarR",
		Size = Vector3.new(5, 18, 5),
		CFrame = cf * CFrame.new(9, 9, 0) * CFrame.Angles(0, 0, 0.06),
		Color = stone,
		Material = Enum.Material.Slate,
	}, m)
	part({
		Name = "Lintel",
		Size = Vector3.new(24, 4, 5),
		CFrame = cf * CFrame.new(-1, 23, 0) * CFrame.Angles(0, 0, -0.08),
		Color = stone,
		Material = Enum.Material.Slate,
	}, m)
	part({
		Name = "RuneL",
		Size = Vector3.new(2, 5, 0.3),
		CFrame = cf * CFrame.new(-9, 10, -2.6),
		Color = Color3.fromRGB(180, 120, 255),
		Material = Enum.Material.Neon,
		CanCollide = false,
	}, m)
	part({
		Name = "RuneR",
		Size = Vector3.new(2, 5, 0.3),
		CFrame = cf * CFrame.new(9, 9, -2.6),
		Color = Color3.fromRGB(180, 120, 255),
		Material = Enum.Material.Neon,
		CanCollide = false,
	}, m)
	m.Parent = parent
end

function Blockout.hub(world: Instance)
	local hub = folder("HomeTreeHub", world)
	-- Mother Tree placeholder: massive trunk, glowing roots, canopy without collision
	local tree = Instance.new("Model")
	tree.Name = "PH_MotherTree"
	placeholder(tree)
	part({
		Name = "Trunk",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(240, 80, 80),
		CFrame = CFrame.new(0, 118, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(104, 70, 50),
		Material = Enum.Material.Wood,
	}, tree)
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2 + 0.2
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		part({
			Name = "Root",
			Size = Vector3.new(9, 7, 46),
			CFrame = CFrame.lookAt(dir * 52 + Vector3.new(0, 2, 0), dir * 100)
				* CFrame.Angles(math.rad(-8), 0, 0),
			Color = Color3.fromRGB(96, 64, 46),
			Material = Enum.Material.Wood,
		}, tree)
		part({
			Name = "RootGlow",
			Size = Vector3.new(1.2, 0.6, 40),
			CFrame = CFrame.lookAt(dir * 52 + Vector3.new(0, 5.8, 0), dir * 100)
				* CFrame.Angles(math.rad(-8), 0, 0),
			Color = Color3.fromRGB(170, 110, 255),
			Material = Enum.Material.Neon,
			CanCollide = false,
		}, tree)
	end
	for _ = 1, 20 do
		local off = Vector3.new(RNG:NextNumber(-100, 100), RNG:NextNumber(-15, 35), RNG:NextNumber(-100, 100))
		part({
			Name = "Foliage",
			Size = Vector3.new(RNG:NextNumber(60, 90), RNG:NextNumber(30, 44), RNG:NextNumber(60, 90)),
			CFrame = CFrame.new(Vector3.new(0, 245, 0) + off)
				* CFrame.Angles(RNG:NextNumber(-0.3, 0.3), RNG:NextNumber(0, 6.28), RNG:NextNumber(-0.3, 0.3)),
			Color = Color3.fromRGB(78, 128, 70),
			CanCollide = false,
			CanTouch = false,
		}, tree)
	end
	tree.Parent = hub

	-- Bridges over the river ring (4) and the main bridge east to the forest
	for i = 0, 3 do
		local a = i / 4 * math.pi * 2
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		part({
			Name = "RingBridge",
			Size = Vector3.new(14, 1.5, 40),
			CFrame = CFrame.lookAt(dir * 132 + Vector3.new(0, 0.8, 0), dir * 200 + Vector3.new(0, 0.8, 0)),
			Color = Color3.fromRGB(140, 102, 70),
			Material = Enum.Material.WoodPlanks,
		}, hub)
	end
	part({
		Name = "ForestBridge",
		Size = Vector3.new(64, 2, 16),
		Position = Vector3.new(250, 0.8, 0),
		Color = Color3.fromRGB(140, 102, 70),
		Material = Enum.Material.WoodPlanks,
	}, hub)

	-- Facility pads on the outer ring (r=165) and plot pads inside the ring near the trunk (r=80)
	local facilities =
		{ "Hatchery", "SoulSeedStorage", "Forge", "Shop", "QuestNPC", "TravelNPC", "FoodVendor" }
	for i, name in facilities do
		local a = math.rad(-150 + (i - 1) * 50)
		local p = Vector3.new(math.cos(a) * 165, 1.0, math.sin(a) * 165)
		local pad = part({
			Name = "Facility_" .. name,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(1, 22, 22),
			CFrame = CFrame.new(p) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(200, 180, 140),
			Material = Enum.Material.Cobblestone,
		}, hub)
		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromOffset(160, 36)
		bb.StudsOffset = Vector3.new(0, 8, 0)
		bb.AlwaysOnTop = false
		bb.MaxDistance = 200
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.TextColor3 = Color3.new(1, 1, 1)
		label.TextStrokeTransparency = 0.3
		label.TextScaled = true
		label.Text = name
		label.Parent = bb
		bb.Parent = pad
	end
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2 + math.pi / 6
		part({
			Name = "PlotPad_" .. (i + 1),
			Size = Vector3.new(26, 0.6, 26),
			CFrame = CFrame.new(math.cos(a) * 85, 0.9, math.sin(a) * 85) * CFrame.Angles(0, -a, 0),
			Color = Color3.fromRGB(120, 160, 90),
			Material = Enum.Material.LeafyGrass,
		}, hub)
	end
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "HubSpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(12, 1, 12)
	spawn.Position = Vector3.new(180, 1, 0)
	spawn.Transparency = 0.6
	spawn.Neutral = true
	spawn.Duration = 0
	placeholder(spawn)
	spawn.Parent = hub
end

function Blockout.forest(world: Instance)
	local forest = folder("EnchantedForest", world)
	local props = folder("Props", forest)
	local function inLake(x: number, z: number): boolean
		return (Vector2.new(x, z) - Vector2.new(820, 250)).Magnitude < 112
	end
	local function onPath(x: number, z: number): boolean
		return math.abs(z) < 14 and x < 560
	end
	local function inGrove(x: number, z: number): boolean
		return (Vector2.new(x, z) - Vector2.new(980, -40)).Magnitude < 70
	end
	local count = 0
	for _ = 1, 4000 do
		if count >= 340 then
			break
		end
		local x, z = RNG:NextNumber(260, 1150), RNG:NextNumber(-1150, 1150)
		if inForestWedge(x, z, 15) and not inLake(x, z) and not onPath(x, z) and not inGrove(x, z) then
			local lakeD = (Vector2.new(x, z) - Vector2.new(820, 250)).Magnitude
			local kind = (lakeD < 170 or RNG:NextNumber() < 0.25) and "willow" or "broad"
			placeholderTree(Vector3.new(x, forestHeight(x, z), z), RNG:NextNumber(0.8, 1.35), kind, props)
			count += 1
			if count % 40 == 0 then
				task.wait()
			end
		end
	end
	for _ = 1, 500 do
		local x, z = RNG:NextNumber(260, 1150), RNG:NextNumber(-1150, 1150)
		if inForestWedge(x, z, 10) and not inLake(x, z) then
			glowMushroom(Vector3.new(x, forestHeight(x, z), z), props)
		end
	end
	task.wait()
	-- Lotus placeholders on the lake
	for _ = 1, 14 do
		local a, r = RNG:NextNumber(0, 6.28), RNG:NextNumber(10, 80)
		part({
			Name = "PH_Lotus",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.4, 4, 4),
			CFrame = CFrame.new(820 + math.cos(a) * r, 0.3, 250 + math.sin(a) * r)
				* CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(255, 150, 215),
			Material = Enum.Material.Neon,
			CanCollide = false,
		}, props)
	end
	-- Ruins subregion: a few rune arches, very sparse (GDD)
	local ruins = folder("Ruins", forest)
	for _, spot in { Vector3.new(660, 0, -260), Vector3.new(610, 0, -310), Vector3.new(720, 0, -330) } do
		runeArch(
			CFrame.new(spot.X, forestHeight(spot.X, spot.Z) - 1, spot.Z)
				* CFrame.Angles(0, RNG:NextNumber(0, 6.28), 0),
			ruins
		)
	end
	-- Guardian grove: boss arena ring with gate
	local grove = folder("GuardianGrove", forest)
	local gy = forestHeight(980, -40)
	for i = 0, 15 do
		local a = i / 16 * math.pi * 2
		if i ~= 8 then -- gap = gate facing west
			part({
				Name = "ArenaStone",
				Size = Vector3.new(6, RNG:NextNumber(10, 18), 6),
				Position = Vector3.new(980 + math.cos(a) * 62, gy + 5, -40 + math.sin(a) * 62),
				Color = Color3.fromRGB(105, 110, 98),
				Material = Enum.Material.Slate,
			}, grove)
		end
	end
	part({
		Name = "BossGate",
		Size = Vector3.new(2, 16, 22),
		Position = Vector3.new(1048, gy + 8, -40),
		Color = Color3.fromRGB(170, 110, 255),
		Material = Enum.Material.ForceField,
		CanCollide = false,
		Transparency = 0.4,
	}, grove)

	-- Discovery triggers for the three subregions (invisible volumes)
	local discovery = folder("DiscoveryZones", forest)
	for _, z in
		{
			{ "Subregion_Lake", Vector3.new(820, 10, 250), Vector3.new(260, 40, 260) },
			{ "Subregion_Ruins", Vector3.new(665, 10, -290), Vector3.new(200, 40, 180) },
			{ "Subregion_GuardianGrove", Vector3.new(980, 10, -40), Vector3.new(180, 40, 180) },
		}
	do
		part({
			Name = z[1],
			Size = z[3],
			Position = z[2],
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
			CanTouch = true,
		}, discovery)
	end

	-- Creature spawn markers (server reads these; content IDs from Creature Database)
	local spawns = folder("SpawnPoints", forest)
	local plan = {
		{ "ef_gigantic_rabbit", Vector3.new(420, 0, 160) },
		{ "ef_gigantic_rabbit", Vector3.new(480, 0, -200) },
		{ "ef_star_deer", Vector3.new(560, 0, 120) },
		{ "ef_star_deer", Vector3.new(700, 0, -120) },
		{ "ef_witch_frog", Vector3.new(720, 0, 330) },
		{ "ef_witch_frog", Vector3.new(900, 0, 170) },
		{ "ef_foxcat", Vector3.new(950, 0, -260) },
		{ "ef_mutated_tail_squirrel", Vector3.new(500, 0, 360) },
		{ "ef_mutated_tail_squirrel", Vector3.new(1000, 0, 380) },
		{ "ef_prancy", Vector3.new(880, 0, -420) },
		{ "ef_golden_barn_owl", Vector3.new(1000, 0, 300) },
		{ "ef_rune_bear", Vector3.new(640, 0, -380) },
	}
	for i, s in plan do
		local p = s[2]
		local marker = part({
			Name = "Spawn_" .. i,
			Size = Vector3.new(4, 0.4, 4),
			Position = Vector3.new(p.X, forestHeight(p.X, p.Z) + 0.3, p.Z),
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
		}, spawns)
		marker:SetAttribute("SpeciesPool", s[1])
	end
end

-- Zone rings and wedge borders so the 15-region circle is readable during blockout.
function Blockout.mapSchema(world: Instance)
	local schema = folder("MapSchema", world)
	local function label(pos: Vector3, text: string, color: Color3)
		local p = part(
			{
				Name = "Label",
				Size = Vector3.new(2, 2, 2),
				Position = pos,
				Transparency = 1,
				CanCollide = false,
				CanQuery = false,
				CanTouch = false,
			},
			schema
		)
		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromOffset(260, 50)
		bb.MaxDistance = 4000
		bb.AlwaysOnTop = true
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
	local function borderPost(pos: Vector3, color: Color3)
		part(
			{
				Name = "BorderPost",
				Size = Vector3.new(3, 14, 3),
				Position = pos + Vector3.new(0, 6, 0),
				Color = color,
				Material = Enum.Material.Neon,
				CanCollide = false,
				Transparency = 0.3,
			},
			schema
		)
	end
	local blue, yellow, red =
		Color3.fromRGB(90, 150, 255), Color3.fromRGB(255, 215, 80), Color3.fromRGB(255, 90, 90)
	-- Ring boundaries (inner/middle and middle/outer), posts every 6 degrees
	for i = 0, 59 do
		local a = math.rad(i * 6)
		local d = Vector3.new(math.cos(a), 0, math.sin(a))
		borderPost(d * INNER_R, blue)
		borderPost(d * 2300, yellow)
		borderPost(d * 3200, red)
	end
	-- Wedge borders: inner zone 4 wedges (Enchanted Forest = -45..45 deg), middle 7, outer 4
	local function rays(n: number, offsetDeg: number, r0: number, r1: number, color: Color3)
		for k = 0, n - 1 do
			local a = math.rad(offsetDeg + k * 360 / n)
			local d = Vector3.new(math.cos(a), 0, math.sin(a))
			for r = r0, r1, 60 do
				borderPost(d * r, color)
			end
		end
	end
	rays(4, -45, HUB_R + 40, INNER_R, blue)
	rays(7, -45, INNER_R, 2300, yellow)
	rays(4, -45, 2300, 3200, red)
	-- Region labels (positions are provisional; only region 1 is built)
	label(Vector3.new(700, 90, 0), "1  Enchanted Forest", Color3.fromRGB(160, 255, 160))
	for k = 1, 3 do
		local a = math.rad(k * 90)
		label(
			Vector3.new(math.cos(a), 0, math.sin(a)) * 700 + Vector3.new(0, 60, 0),
			`Region {k + 1} (inner, later)`,
			blue
		)
	end
	for k = 0, 6 do
		local a = math.rad(-45 + (k + 0.5) * 360 / 7)
		label(
			Vector3.new(math.cos(a), 0, math.sin(a)) * 1725 + Vector3.new(0, 60, 0),
			`Region {k + 5} (middle)`,
			yellow
		)
	end
	for k = 0, 3 do
		local a = math.rad(k * 90)
		label(
			Vector3.new(math.cos(a), 0, math.sin(a)) * 2750 + Vector3.new(0, 60, 0),
			`Region {k + 12} (future)`,
			red
		)
	end
end

function Blockout.lighting()
	local Lighting = game:GetService("Lighting")
	Lighting.ClockTime = 14.5
	Lighting.Brightness = 2.2
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.3
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 140, 170)
	local atm = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atm.Density = 0.25
	atm.Haze = 1
	atm.Color = Color3.fromRGB(200, 195, 215)
	atm.Decay = Color3.fromRGB(115, 105, 145)
	atm.Parent = Lighting
	local cc = Lighting:FindFirstChild("WorldColor") :: ColorCorrectionEffect?
		or Instance.new("ColorCorrectionEffect")
	cc.Name = "WorldColor"
	cc.Saturation = 0.12 -- owner: slightly more vivid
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
