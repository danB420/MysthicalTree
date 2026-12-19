--!strict
-- Drives procedural creature animation on this client (Motor6D.Transform is local, never replicated).
-- Server creatures carry attribute Motion (style in shared/Anim/CreatureMotion) and State; speed comes from
-- the replicated root velocity. Far creatures are skipped.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CreatureMotion = require(game:GetService("ReplicatedStorage").Shared.Anim.CreatureMotion)

local TAG = "Creature"
local MAX_DIST = 220

type Entry = { model: Model, body: BasePart, root: BasePart, style: string, t0: number }

local CreatureAnimator = {}
local entries: { [Model]: Entry } = {}

local function attach(inst: Instance)
	if not inst:IsA("Model") then
		return
	end
	local style = inst:GetAttribute("Motion")
	local body = inst:FindFirstChild("Body")
	local root = inst:FindFirstChild("HumanoidRootPart")
	if type(style) == "string" and body and body:IsA("BasePart") and root and root:IsA("BasePart") then
		entries[inst] = { model = inst, body = body, root = root, style = style, t0 = math.random() * 10 }
	end
end

local function detach(inst: Instance)
	if inst:IsA("Model") then
		entries[inst] = nil
	end
end

local function pose(e: Entry, t: number): CreatureMotion.Pose?
	local state = (e.model:GetAttribute("State") :: string?) or "Idle"
	if e.style == "deer" then
		local v = e.root.AssemblyLinearVelocity
		return CreatureMotion.deer(state, t, Vector3.new(v.X, 0, v.Z).Magnitude)
	elseif e.style == "rabbit" then
		local v = e.root.AssemblyLinearVelocity
		return CreatureMotion.rabbit(state, t, Vector3.new(v.X, 0, v.Z).Magnitude)
	end
	return nil
end

function CreatureAnimator.start()
	for _, inst in CollectionService:GetTagged(TAG) do
		task.defer(attach, inst) -- children may still be streaming in
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(function(inst)
		task.defer(attach, inst)
	end)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(detach)
	RunService.PreSimulation:Connect(function()
		local cam = Workspace.CurrentCamera
		local eye = cam and cam.CFrame.Position or Vector3.zero
		local now = os.clock()
		for model, e in entries do
			if not model.Parent then
				entries[model] = nil
			elseif (e.root.Position - eye).Magnitude < MAX_DIST then
				local p = pose(e, now + e.t0)
				if p then
					CreatureMotion.apply(e.body, p)
				end
			end
		end
	end)
end

return CreatureAnimator
