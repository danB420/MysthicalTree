--!strict
-- Gameplay input through the Input Action System: one action, bindings per device.

local Players = game:GetService("Players")

local Signal = require(game:GetService("ReplicatedStorage").Shared.Util.Signal)

local Input = {}
Input.AttackPressed = Signal.new() :: Signal.Signal<>

local attackAction: InputAction

function Input.bindTouchButton(button: GuiButton)
	local b = Instance.new("InputBinding")
	b.Name = "Touch"
	b.UIButton = button
	b.Parent = attackAction
end

function Input.init()
	local ctx = Instance.new("InputContext")
	ctx.Name = "Gameplay"
	attackAction = Instance.new("InputAction")
	attackAction.Name = "Attack"
	attackAction.Type = Enum.InputActionType.Bool
	attackAction.Parent = ctx
	for _, key in { Enum.KeyCode.MouseLeftButton, Enum.KeyCode.ButtonR2 } do
		local b = Instance.new("InputBinding")
		b.KeyCode = key
		b.Parent = attackAction
	end
	attackAction.Pressed:Connect(function()
		Input.AttackPressed:Fire()
	end)
	ctx.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerScripts")
end

return Input
