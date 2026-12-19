--!strict
-- M1 training creatures (M2 preview): server-owned agents with a small state machine
-- Idle/Wander -> Chase -> Attack (telegraphed) -> Return. Budgeted 10 Hz tick; far agents sleep.
-- Health lives in attributes (HP/MaxHP) so clients can draw bars; the server decides everything.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage.Shared
local SpeciesDefs = require(Shared.Content.Species)
local SpawnPools = require(Shared.Content.SpawnPools)
local Net = require(Shared.Net.Net)
local Signal = require(Shared.Util.Signal)
local Character = require(script.Parent.Character)

local TICK = 0.1
local SLEEP_RADIUS = 320
local CREATURE_TAG = "Creature"

export type Agent = {
	id: number,
	species: SpeciesDefs.SpeciesDef,
	model: Model,
	root: BasePart,
	hum: Humanoid,
	home: Vector3,
	state: "Idle" | "Wander" | "Chase" | "Windup" | "Return" | "Dead",
	hp: number,
	target: Player?,
	nextWander: number,
	lastAttack: number,
	windupEnd: number,
	radius: number,
}

local Creatures = {}
Creatures.Defeated = Signal.new() :: Signal.Signal<Agent, Player?>

local agents: { [number]: Agent } = {}
local nextId = 0
local folder: Folder
local rng = Random.new()

local function groundAt(x: number, z: number, ignore: { Instance }): Vector3?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	local hit = workspace:Raycast(Vector3.new(x, 400, z), Vector3.new(0, -800, 0), params)
	return hit and hit.Position
end

-- Builds ServerStorage.Creatures.<modelName> from the showcase mesh once (rig-less humanoid).
local function template(def: SpeciesDefs.SpeciesDef): Model?
	local lib = ServerStorage:FindFirstChild("Creatures")
	if not lib then
		lib = Instance.new("Folder")
		lib.Name = "Creatures"
		lib.Parent = ServerStorage
	end
	local existing = lib:FindFirstChild(def.modelName)
	if existing and existing:IsA("Model") then
		return existing
	end
	local showcase = ServerStorage:FindFirstChild("Showcase")
	local src = showcase and showcase:FindFirstChild("StarDeer_Showcase")
	local mesh = src and src:FindFirstChildWhichIsA("MeshPart", true)
	if not mesh then
		warn(`[Creatures] no source mesh for {def.id}`)
		return nil
	end
	local model = Instance.new("Model")
	model.Name = def.modelName
	local h = def.heightStuds
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 4)
	root.Transparency = 1
	root.CanCollide = true
	root.Parent = model
	local body = (mesh :: MeshPart):Clone()
	for _, d in body:GetChildren() do
		if d:IsA("PackageLink") then
			d:Destroy()
		end
	end
	body.Name = "Body"
	body.Anchored = false
	body.CanCollide = false
	body.CanTouch = false
	body.Massless = true
	local scale = h / body.Size.Y
	body.Size *= scale
	body.CFrame = root.CFrame * CFrame.Angles(0, math.rad(def.facingYawDegrees), 0)
	body.Parent = model
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = body
	weld.Parent = root
	local hum = Instance.new("Humanoid")
	hum.RigType = Enum.HumanoidRigType.R15
	hum.HipHeight = h / 2 - root.Size.Y / 2
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.MaxHealth = 1e9
	hum.Health = 1e9
	hum.Parent = model
	model.PrimaryPart = root
	model.Parent = lib
	return model
end

local function setState(a: Agent, s: any)
	a.state = s
	a.model:SetAttribute("State", s)
end

local function spawnAgent(def: SpeciesDefs.SpeciesDef, home: Vector3)
	local tpl = template(def)
	if not tpl then
		return
	end
	nextId += 1
	local model = tpl:Clone()
	local root = model.PrimaryPart :: BasePart
	local hum = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
	hum.WalkSpeed = def.walkSpeed
	model:PivotTo(
		CFrame.new(home + Vector3.new(0, def.heightStuds / 2 + 0.5, 0))
			* CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	)
	model:SetAttribute("SpeciesId", def.id)
	model:SetAttribute("DisplayName", def.displayName)
	model:SetAttribute("MaxHP", def.hp)
	model:SetAttribute("HP", def.hp)
	model:SetAttribute("AgentId", nextId)
	CollectionService:AddTag(model, CREATURE_TAG)
	model.Parent = folder
	local a: Agent = {
		id = nextId,
		species = def,
		model = model,
		root = root,
		hum = hum,
		home = home,
		state = "Idle",
		hp = def.hp,
		target = nil,
		nextWander = os.clock() + rng:NextNumber(1, 5),
		lastAttack = 0,
		windupEnd = 0,
		radius = 2.5,
	}
	agents[a.id] = a
	setState(a, "Idle")
end

local function nearestPlayerDistance(pos: Vector3): number
	local best = math.huge
	for _, p in Players:GetPlayers() do
		local _, _, root = Character.getAlive(p)
		if root then
			best = math.min(best, (root.Position - pos).Magnitude)
		end
	end
	return best
end

local function rootOf(player: Player?): BasePart?
	if not player then
		return nil
	end
	local _, _, root = Character.getAlive(player)
	return root
end

local function flatDist(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function beginReturn(a: Agent)
	a.target = nil
	a.hum.WalkSpeed = a.species.runSpeed
	a.hum:MoveTo(a.home)
	setState(a, "Return")
end

local function think(a: Agent, now: number)
	local def = a.species
	local pos = a.root.Position
	if a.state == "Idle" or a.state == "Wander" then
		-- Aggressive/territorial pick targets by radius; defensive/passive wait to be hit.
		if def.aggression == "Aggressive" or def.aggression == "Territorial" then
			local center = if def.aggression == "Territorial" then a.home else pos
			for _, p in Players:GetPlayers() do
				local _, _, root = Character.getAlive(p)
				if root and (root.Position - center).Magnitude <= def.aggroRadius then
					a.target = p
					setState(a, "Chase")
					return
				end
			end
		end
		if now >= a.nextWander then
			local ang = rng:NextNumber(0, math.pi * 2)
			local r = rng:NextNumber(def.wanderRadius * 0.3, def.wanderRadius)
			local g = groundAt(a.home.X + math.cos(ang) * r, a.home.Z + math.sin(ang) * r, { folder })
			if g then
				a.hum.WalkSpeed = def.walkSpeed
				a.hum:MoveTo(g)
				setState(a, "Wander")
			end
			a.nextWander = now + rng:NextNumber(4, 9)
		end
	elseif a.state == "Chase" then
		local target = a.target
		local troot = rootOf(target)
		if not troot or flatDist(pos, a.home) > def.leashRadius then
			beginReturn(a)
			return
		end
		local d = flatDist(pos, troot.Position)
		if d <= def.attackRange and now - a.lastAttack >= def.attackCooldown then
			a.hum:MoveTo(pos)
			a.root.CFrame = CFrame.lookAt(pos, Vector3.new(troot.Position.X, pos.Y, troot.Position.Z))
			a.windupEnd = now + def.attackWindup
			a.model:SetAttribute("Telegraph", true)
			Net.fireAll("CombatEvent", { t = "telegraph", target = a.model, duration = def.attackWindup })
			setState(a, "Windup")
		else
			a.hum.WalkSpeed = def.runSpeed
			a.hum:MoveTo(troot.Position)
		end
	elseif a.state == "Windup" then
		if now >= a.windupEnd then
			a.model:SetAttribute("Telegraph", false)
			a.lastAttack = now
			local target = a.target
			local troot = rootOf(target)
			-- Dodgeable: the hit only lands if the player is still in reach when the windup ends.
			if target and troot and flatDist(pos, troot.Position) <= def.attackRange + 1.5 then
				Character.damage(target, def.attack, a.model)
			end
			setState(a, "Chase")
		end
	elseif a.state == "Return" then
		if flatDist(pos, a.home) < 6 then
			a.hp = def.hp
			a.model:SetAttribute("HP", a.hp)
			a.hum.WalkSpeed = def.walkSpeed
			setState(a, "Idle")
		else
			a.hum:MoveTo(a.home)
		end
	end
end

local function kill(a: Agent, killer: Player?)
	setState(a, "Dead")
	agents[a.id] = nil
	a.model:SetAttribute("HP", 0)
	a.hum:MoveTo(a.root.Position)
	Net.fireAll("CombatEvent", { t = "death", target = a.model })
	Creatures.Defeated:Fire(a, killer)
	local def, home = a.species, a.home
	task.delay(1.2, function()
		a.model:Destroy()
	end)
	task.delay(def.respawnSeconds, function()
		spawnAgent(def, home)
	end)
end

-- Combat entry point. Returns the damage actually applied.
function Creatures.applyDamage(a: Agent, amount: number, attacker: Player?): number
	if a.state == "Dead" or a.state == "Return" then
		return 0
	end
	local applied = math.min(a.hp, amount)
	a.hp -= applied
	a.model:SetAttribute("HP", a.hp)
	if a.hp <= 0 then
		kill(a, attacker)
		return applied
	end
	if attacker and a.species.aggression ~= "Passive" and (a.state == "Idle" or a.state == "Wander") then
		a.target = attacker
		setState(a, "Chase")
	end
	return applied
end

-- Living agents whose edge is within radius of pos.
function Creatures.query(pos: Vector3, radius: number): { Agent }
	local out = {}
	for _, a in agents do
		if a.state ~= "Dead" and (a.root.Position - pos).Magnitude - a.radius <= radius then
			table.insert(out, a)
		end
	end
	return out
end

function Creatures.init()
	local world = workspace:FindFirstChild("World")
	folder = Instance.new("Folder")
	folder.Name = "Creatures"
	folder.Parent = world or workspace
end

function Creatures.start()
	for _, sp in SpawnPools do
		local def = SpeciesDefs[sp.speciesId]
		if def then
			for i = 1, sp.count do
				local g = groundAt(sp.x + (i - 1) * 9, sp.z + (i - 1) * 5, { folder })
				if g then
					spawnAgent(def, g)
				end
			end
		end
	end
	while true do
		task.wait(TICK)
		local now = os.clock()
		for _, a in agents do
			if
				a.state == "Chase"
				or a.state == "Windup"
				or nearestPlayerDistance(a.root.Position) < SLEEP_RADIUS
			then
				local ok, err = pcall(think, a, now)
				if not ok then
					warn(`[Creatures] think error: {err}`)
				end
			end
		end
	end
end

return Creatures
