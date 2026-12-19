--!strict
-- Equipped weapon per player. M1: Warrior starter sword only, attached as a PLACEHOLDER model.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WeaponDefs = require(ReplicatedStorage.Shared.Content.Weapons)
local PlayerData = require(script.Parent.PlayerData)

local DEFAULT_WEAPON = "w_sword_starter"

local Weapons = {}

function Weapons.getEquipped(player: Player): WeaponDefs.WeaponDef
	local data = PlayerData.get(player)
	local id = data and data.equippedWeaponId
	return WeaponDefs[id or DEFAULT_WEAPON] or WeaponDefs[DEFAULT_WEAPON]
end

-- PLACEHOLDER sword (tracked in Asset_Register). Replace with the generated model when approved.
local function buildPlaceholderSword(): Model
	local model = Instance.new("Model")
	model.Name = "Weapon_PLACEHOLDER"
	local function part(name: string, size: Vector3, color: Color3, material: Enum.Material): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = material
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CastShadow = false
		p.Parent = model
		return p
	end
	local grip = part("Grip", Vector3.new(0.3, 1.1, 0.3), Color3.fromRGB(60, 40, 30), Enum.Material.Wood)
	local guard =
		part("Guard", Vector3.new(0.25, 0.2, 1.1), Color3.fromRGB(120, 110, 140), Enum.Material.Metal)
	local blade =
		part("Blade", Vector3.new(0.12, 3.6, 0.45), Color3.fromRGB(200, 205, 230), Enum.Material.Metal)
	guard.CFrame = grip.CFrame * CFrame.new(0, 0.6, 0)
	blade.CFrame = grip.CFrame * CFrame.new(0, 2.5, 0)
	for _, p in { guard, blade } do
		local w = Instance.new("WeldConstraint")
		w.Part0 = grip
		w.Part1 = p
		w.Parent = grip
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
	local old = char:FindFirstChild("Weapon_PLACEHOLDER")
	if old then
		old:Destroy()
	end
	local sword = buildPlaceholderSword()
	sword:SetAttribute("WeaponId", def.id)
	local grip = sword.PrimaryPart :: BasePart
	-- Held point forward, blade up from the fist.
	sword:PivotTo(hand.CFrame * CFrame.new(0, -0.3, 0) * CFrame.Angles(math.rad(-90), 0, 0))
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = hand
	weld.Part1 = grip
	weld.Parent = grip
	sword.Parent = char
end

return Weapons
