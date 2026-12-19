--!strict
-- Gameplay input through the Input Action System: one action per verb, bindings per device.
--   Attack (LMB / R2 / touch), Defense (RMB / L2 / touch), Signature (E / Y / touch),
--   Inventory (B / D-pad up), Stats (C / D-pad down).

local Players = game:GetService("Players")

local Signal = require(game:GetService("ReplicatedStorage").Shared.Util.Signal)

export type Verb = "Attack" | "Defense" | "Signature" | "Inventory" | "Stats" | "Interact"

local BINDINGS: { [Verb]: { Enum.KeyCode } } = {
	Attack = { Enum.KeyCode.MouseLeftButton, Enum.KeyCode.ButtonR2 },
	Defense = { Enum.KeyCode.MouseRightButton, Enum.KeyCode.ButtonL2 },
	Signature = { Enum.KeyCode.E, Enum.KeyCode.ButtonY },
	Inventory = { Enum.KeyCode.B, Enum.KeyCode.DPadUp },
	Stats = { Enum.KeyCode.C, Enum.KeyCode.DPadDown },
	Interact = { Enum.KeyCode.F, Enum.KeyCode.ButtonX },
}

local Input = {}
Input.Pressed = Signal.new() :: Signal.Signal<Verb>
Input.Released = Signal.new() :: Signal.Signal<Verb>
-- kept for older callers
Input.AttackPressed = Signal.new() :: Signal.Signal<>

local actions: { [string]: InputAction } = {}

function Input.bindTouchButton(button: GuiButton, verb: Verb?)
	local action = actions[verb or "Attack"]
	if not action then
		return
	end
	local b = Instance.new("InputBinding")
	b.Name = "Touch"
	b.UIButton = button
	b.Parent = action
end

function Input.init()
	local ctx = Instance.new("InputContext")
	ctx.Name = "Gameplay"
	for verb, keys in BINDINGS do
		local action = Instance.new("InputAction")
		action.Name = verb
		action.Type = Enum.InputActionType.Bool
		action.Parent = ctx
		for _, key in keys do
			local b = Instance.new("InputBinding")
			b.KeyCode = key
			b.Parent = action
		end
		action.Pressed:Connect(function()
			Input.Pressed:Fire(verb)
			if verb == "Attack" then
				Input.AttackPressed:Fire()
			end
		end)
		action.Released:Connect(function()
			Input.Released:Fire(verb)
		end)
		actions[verb] = action
	end
	ctx.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerScripts")
end

return Input
