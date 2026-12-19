--!strict
-- Minimal M1 HUD: player HP bar, creature name/HP bars, touch attack button, respawn notice.
-- PLACEHOLDER styling until the UI art pass.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Input = require(script.Parent.Input)

local player = Players.LocalPlayer :: Player
local VIOLET = Color3.fromRGB(150, 110, 255)

local Hud = {}

local function corner(parent: Instance, px: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, px)
	c.Parent = parent
end

local function bar(parent: Instance, size: UDim2, fillColor: Color3): (Frame, Frame)
	local back = Instance.new("Frame")
	back.Size = size
	back.BackgroundColor3 = Color3.fromRGB(20, 18, 35)
	back.BackgroundTransparency = 0.25
	back.BorderSizePixel = 0
	corner(back, 6)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = fillColor
	fill.BorderSizePixel = 0
	corner(fill, 6)
	fill.Parent = back
	back.Parent = parent
	return back, fill
end

local function buildPlayerHud(gui: ScreenGui)
	local back, fill = bar(gui, UDim2.fromOffset(320, 18), Color3.fromRGB(120, 220, 140))
	back.AnchorPoint = Vector2.new(0.5, 1)
	back.Position = UDim2.new(0.5, 0, 1, -64)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextSize = 13
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.5
	label.ZIndex = 2
	label.Parent = back

	local notice = Instance.new("TextLabel")
	notice.BackgroundTransparency = 1
	notice.AnchorPoint = Vector2.new(0.5, 0.5)
	notice.Position = UDim2.fromScale(0.5, 0.4)
	notice.Size = UDim2.fromOffset(500, 50)
	notice.Font = Enum.Font.GothamBold
	notice.TextSize = 28
	notice.TextColor3 = Color3.fromRGB(230, 220, 255)
	notice.TextStrokeTransparency = 0.4
	notice.Text = "You fell. Returning..."
	notice.Visible = false
	notice.Parent = gui

	local function hook(char: Model)
		local hum = char:WaitForChild("Humanoid") :: Humanoid
		notice.Visible = false
		local function update()
			local f = math.clamp(hum.Health / math.max(1, hum.MaxHealth), 0, 1)
			fill.Size = UDim2.fromScale(f, 1)
			fill.BackgroundColor3 = if f < 0.3
				then Color3.fromRGB(230, 80, 80)
				else Color3.fromRGB(120, 220, 140)
			label.Text = `{math.ceil(hum.Health)} / {hum.MaxHealth}`
		end
		hum.HealthChanged:Connect(update)
		hum:GetPropertyChangedSignal("MaxHealth"):Connect(update)
		hum.Died:Connect(function()
			notice.Visible = true
		end)
		update()
	end
	player.CharacterAdded:Connect(hook)
	if player.Character then
		task.spawn(hook, player.Character)
	end
end

local function buildTouchButton(gui: ScreenGui)
	local btn = Instance.new("TextButton")
	btn.Name = "AttackButton"
	btn.AnchorPoint = Vector2.new(1, 1)
	btn.Position = UDim2.new(1, -40, 1, -150)
	btn.Size = UDim2.fromOffset(90, 90)
	btn.BackgroundColor3 = Color3.fromRGB(40, 30, 70)
	btn.BackgroundTransparency = 0.2
	btn.Text = "⚔"
	btn.TextScaled = true
	btn.TextColor3 = VIOLET
	corner(btn, 45)
	btn.Parent = gui
	Input.bindTouchButton(btn)
	local function refresh()
		btn.Visible = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refresh)
	refresh()
end

local function attachCreatureBar(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local root = model:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	if not root or model:FindFirstChild("HpBar") then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "HpBar"
	gui.Size = UDim2.fromOffset(130, 34)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 5.5, 0)
	gui.MaxDistance = 90
	gui.Adornee = root
	local name = Instance.new("TextLabel")
	name.BackgroundTransparency = 1
	name.Size = UDim2.new(1, 0, 0, 16)
	name.Font = Enum.Font.GothamBold
	name.TextSize = 13
	name.TextColor3 = Color3.fromRGB(225, 215, 255)
	name.TextStrokeTransparency = 0.5
	name.Text = tostring(model:GetAttribute("DisplayName") or model.Name)
	name.Parent = gui
	local back, fill = bar(gui, UDim2.new(1, 0, 0, 9), VIOLET)
	back.Position = UDim2.fromOffset(0, 20)
	local function update()
		local hp = tonumber(model:GetAttribute("HP")) or 0
		local max = tonumber(model:GetAttribute("MaxHP")) or 1
		fill.Size = UDim2.fromScale(math.clamp(hp / max, 0, 1), 1)
		gui.Enabled = hp > 0
	end
	model:GetAttributeChangedSignal("HP"):Connect(update)
	update()
	gui.Parent = model
end

function Hud.start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.Parent = player:WaitForChild("PlayerGui")
	buildPlayerHud(gui)
	buildTouchButton(gui)
	for _, m in CollectionService:GetTagged("Creature") do
		task.spawn(attachCreatureBar, m)
	end
	CollectionService:GetInstanceAddedSignal("Creature"):Connect(attachCreatureBar)
end

return Hud
