--!strict
-- Owned and equipped weapons. Weapons are class-restricted; switching is blocked during combat (GDD §11).
-- Models are PLACEHOLDERS (tracked in Asset_Register) built from parts per weapon type.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WeaponDefs = require(ReplicatedStorage.Shared.Content.Weapons)
local PlayerData = require(script.Parent.PlayerData)

local DEFAULT_WEAPON = "w_sword_starter"
local MODEL_NAME = "Weapon_PLACEHOLDER"

local Weapons = {}

function Weapons.getEquipped(player: Player): WeaponDefs.WeaponDef
	local data = PlayerData.get(player)
	local id = data and data.equippedWeaponId
	return WeaponDefs[id or DEFAULT_WEAPON] or WeaponDefs[DEFAULT_WEAPON]
end

-- Adds a weapon record (or a duplicate toward its next star). Returns true if it was new.
function Weapons.grant(player: Player, weaponId: string): boolean
	local data = PlayerData.get(player)
	if not data or not WeaponDefs[weaponId] then
		return false
	end
	local rec = data.weapons[weaponId]
	if rec then
		rec.dupes += 1
		return false
	end
	data.weapons[weaponId] = { w = weaponId, stars = 1, dupes = 0, t = os.time() }
	return true
end

local function part(
	model: Model,
	name: string,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	if shape then
		p.Shape = shape
	end
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.Parent = model
	return p
end

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = a
end

-- Grip part points up the blade/shaft (+Y); all parts placed relative to it.
local function buildModel(weaponType: string): Model
	local model = Instance.new("Model")
	model.Name = MODEL_NAME
	local wood, metal = Enum.Material.Wood, Enum.Material.Metal
	local grip = part(model, "Grip", Vector3.new(0.3, 1.1, 0.3), Color3.fromRGB(60, 40, 30), wood)
	local function add(
		name: string,
		size: Vector3,
		color: Color3,
		mat: Enum.Material,
		offset: CFrame,
		shape: Enum.PartType?
	)
		local p = part(model, name, size, color, mat, shape)
		p.CFrame = grip.CFrame * offset
		weld(grip, p)
		return p
	end
	if weaponType == "sword" then
		add("Guard", Vector3.new(0.25, 0.2, 1.1), Color3.fromRGB(120, 110, 140), metal, CFrame.new(0, 0.6, 0))
		add(
			"Blade",
			Vector3.new(0.12, 3.6, 0.45),
			Color3.fromRGB(200, 205, 230),
			metal,
			CFrame.new(0, 2.5, 0)
		)
	elseif weaponType == "wand" then
		grip.Size = Vector3.new(0.22, 2.2, 0.22)
		local orb = add(
			"Orb",
			Vector3.new(0.6, 0.6, 0.6),
			Color3.fromRGB(170, 120, 255),
			Enum.Material.Neon,
			CFrame.new(0, 1.35, 0),
			Enum.PartType.Ball
		)
		local light = Instance.new("PointLight")
		light.Color = orb.Color
		light.Range = 6
		light.Brightness = 0.8
		light.Parent = orb
	elseif weaponType == "bow" then
		grip.Size = Vector3.new(0.25, 0.8, 0.25)
		for i, dy in { 1.1, -1.1 } do
			add(
				`Limb{i}`,
				Vector3.new(0.18, 1.6, 0.18),
				Color3.fromRGB(90, 60, 40),
				wood,
				CFrame.new(0, dy, -0.35) * CFrame.Angles(math.rad(dy > 0 and 20 or -20), 0, 0)
			)
		end
		add(
			"String",
			Vector3.new(0.04, 3.6, 0.04),
			Color3.fromRGB(230, 230, 230),
			Enum.Material.SmoothPlastic,
			CFrame.new(0, 0, 0.35)
		)
	elseif weaponType == "skull" then
		grip.Size = Vector3.new(0.3, 0.5, 0.3)
		local skull = add(
			"Skull",
			Vector3.new(0.9, 0.9, 0.9),
			Color3.fromRGB(225, 220, 200),
			Enum.Material.SmoothPlastic,
			CFrame.new(0, 0.6, 0),
			Enum.PartType.Ball
		)
		for i, dx in { -0.2, 0.2 } do
			add(
				`Eye{i}`,
				Vector3.new(0.18, 0.18, 0.18),
				Color3.fromRGB(120, 255, 170),
				Enum.Material.Neon,
				CFrame.new(dx, 0.7, -0.4),
				Enum.PartType.Ball
			)
		end
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(120, 255, 170)
		light.Range = 6
		light.Brightness = 0.6
		light.Parent = skull
	end
	model.PrimaryPart = grip
	return model
end

function Weapons.equip(player: Player, char: Model)
	local def = Weapons.getEquipped(player)
	local hand = char:WaitForChild("RightHand", 5) :: BasePart?
	if not hand then
		return
	end
	local old = char:FindFirstChild(MODEL_NAME)
	if old then
		old:Destroy()
	end
	local model = buildModel(def.weaponType)
	model:SetAttribute("WeaponId", def.id)
	local grip = model.PrimaryPart :: BasePart
	model:PivotTo(hand.CFrame * CFrame.new(0, -0.3, 0) * CFrame.Angles(math.rad(-90), 0, 0))
	weld(hand, grip)
	model.Parent = char
	char:SetAttribute("WeaponId", def.id)
end

return Weapons
