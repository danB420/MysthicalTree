--!strict
-- Sends attack requests and plays combat feedback. Presentation only: the server decides hits.
-- Swing arc, hit flash and damage numbers are PLACEHOLDER VFX until the art pass.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net.Net)
local WeaponDefs = require(Shared.Content.Weapons)
local Input = require(script.Parent.Input)

local player = Players.LocalPlayer :: Player
local SWING_COLOR = Color3.fromRGB(190, 150, 255)
local lastSwing = -math.huge

local CombatClient = {}

local function rootOf(model: Instance?): BasePart?
	if not model or not model:IsA("Model") then
		return nil
	end
	return model:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function swingFx(char: Model, combo: number)
	local root = rootOf(char)
	if not root then
		return
	end
	local weapon = WeaponDefs.w_sword_starter
	local len = weapon.range
	local pivot = Instance.new("Part")
	pivot.Anchored = true
	pivot.CanCollide = false
	pivot.CanQuery = false
	pivot.CanTouch = false
	pivot.Material = Enum.Material.Neon
	pivot.Color = SWING_COLOR
	pivot.Transparency = 0.35
	pivot.CastShadow = false
	pivot.Size = Vector3.new(0.15, if combo == 3 then 0.5 else 0.25, len)
	local half = math.rad(weapon.arcDegrees / 2)
	local dir = if combo % 2 == 0 then -1 else 1
	local base = root.CFrame * CFrame.new(0, 0.4, 0)
	local function at(angle: number): CFrame
		return base * CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, -len / 2)
	end
	pivot.CFrame = at(half * dir)
	pivot.Parent = workspace
	local value = Instance.new("NumberValue")
	value.Value = half * dir
	value.Changed:Connect(function(a)
		local r = rootOf(char)
		if r then
			base = r.CFrame * CFrame.new(0, 0.4, 0)
		end
		pivot.CFrame = at(a)
	end)
	local info = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(value, info, { Value = -half * dir }):Play()
	TweenService:Create(pivot, TweenInfo.new(0.22), { Transparency = 1 }):Play()
	Debris:AddItem(pivot, 0.25)
	Debris:AddItem(value, 0.25)
end

local function flash(model: Instance, color: Color3, seconds: number)
	local h = Instance.new("Highlight")
	h.FillColor = color
	h.FillTransparency = 0.45
	h.OutlineColor = color
	h.OutlineTransparency = 0.2
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Parent = model
	Debris:AddItem(h, seconds)
end

local function damageNumber(model: Instance, amount: number, big: boolean, hurtsMe: boolean)
	local anchor = rootOf(model) or (model:IsA("Model") and model.PrimaryPart) or nil
	if not anchor then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(120, 40)
	gui.StudsOffsetWorldSpace = Vector3.new(math.random(-10, 10) / 10, 4, 0)
	gui.AlwaysOnTop = true
	gui.Adornee = anchor
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Text = tostring(amount)
	label.TextColor3 = if hurtsMe
		then Color3.fromRGB(255, 90, 90)
		elseif big then Color3.fromRGB(255, 220, 120)
		else Color3.fromRGB(235, 225, 255)
	label.TextStrokeTransparency = 0.4
	label.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	TweenService:Create(gui, TweenInfo.new(0.8, Enum.EasingStyle.Quad), {
		StudsOffsetWorldSpace = gui.StudsOffsetWorldSpace + Vector3.new(0, 3, 0),
	}):Play()
	TweenService:Create(label, TweenInfo.new(0.8), { TextTransparency = 1, TextStrokeTransparency = 1 })
		:Play()
	Debris:AddItem(gui, 0.85)
end

local function fadeOut(model: Instance)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			TweenService:Create(d, TweenInfo.new(1), { Transparency = 1 }):Play()
		end
	end
end

local function tryAttack()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not char or not hum or hum.Health <= 0 then
		return
	end
	local weapon = WeaponDefs.w_sword_starter
	local now = os.clock()
	if now - lastSwing < weapon.swingCooldown then
		return
	end
	lastSwing = now
	local cam = workspace.CurrentCamera
	local look = cam.CFrame.LookVector
	local aim = Vector3.new(look.X, 0, look.Z)
	if aim.Magnitude < 0.1 then
		local root = rootOf(char)
		aim = if root then root.CFrame.LookVector else Vector3.zAxis
	end
	Net.fire("RequestAttack", aim.Unit)
end

function CombatClient.start()
	Input.AttackPressed:Connect(tryAttack)
	Net.listen("CombatEvent", function(ev: any)
		if typeof(ev) ~= "table" or typeof(ev.target) ~= "Instance" then
			return
		end
		local target: Instance = ev.target
		if ev.t == "swing" and target:IsA("Model") then
			swingFx(target, tonumber(ev.combo) or 1)
		elseif ev.t == "hit" then
			local mine = target == player.Character
			flash(target, if mine then Color3.fromRGB(255, 60, 60) else Color3.fromRGB(255, 255, 255), 0.12)
			damageNumber(target, tonumber(ev.amount) or 0, ev.combo == 3, mine)
		elseif ev.t == "telegraph" then
			flash(target, Color3.fromRGB(255, 120, 40), tonumber(ev.duration) or 0.5)
		elseif ev.t == "death" then
			fadeOut(target)
		end
	end)
end

return CombatClient
