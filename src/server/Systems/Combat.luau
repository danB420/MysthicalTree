--!strict
-- Validates RequestAttack and resolves melee hits on server positions (Security_Threat_Review:
-- server computes damage, per-weapon cooldown, reach + arc check with latency allowance).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local CombatConfig = require(Shared.Config.Combat)
local Damage = require(Shared.Logic.Damage)
local Net = require(Shared.Net.Net)
local Character = require(script.Parent.Character)
local Creatures = require(script.Parent.Creatures)
local StatusEffects = require(script.Parent.StatusEffects)
local Weapons = require(script.Parent.Weapons)

-- Accept swings slightly early: client and server clocks jitter by a frame or two.
local COOLDOWN_TOLERANCE = 0.85

local Combat = {}

local swingState: { [Player]: { last: number, combo: number } } = {}

local function validate(aimDir: any): boolean
	return Net.isFiniteVector3(aimDir) and aimDir.Magnitude > 0.5 and aimDir.Magnitude < 1.5
end

local function onAttack(player: Player, aimDir: Vector3)
	local char, _, root = Character.getAlive(player)
	if not char or not root or StatusEffects.isStunned(player) then
		return
	end
	local weapon = Weapons.getEquipped(player)
	local now = os.clock()
	local st = swingState[player]
	if not st then
		st = { last = -math.huge, combo = 0 }
		swingState[player] = st
	end
	if now - st.last < weapon.swingCooldown * COOLDOWN_TOLERANCE then
		return
	end
	st.combo = if now - st.last <= weapon.comboWindow then st.combo % #weapon.comboMultipliers + 1 else 1
	st.last = now
	local mult = weapon.comboMultipliers[st.combo]

	Net.fireAll("CombatEvent", { t = "swing", target = char, combo = st.combo })

	local origin = root.Position
	local reach = weapon.range + CombatConfig.ReachAllowanceStuds
	local hits = {}
	for _, a in Creatures.query(origin, reach) do
		if Damage.inArc(origin, aimDir, a.root.Position, weapon.arcDegrees) then
			table.insert(hits, { a = a, d = (a.root.Position - origin).Magnitude })
		end
	end
	table.sort(hits, function(x, y)
		return x.d < y.d
	end)
	for i = 1, math.min(#hits, CombatConfig.MaxTargetsPerSwing) do
		local a = hits[i].a
		local dmg = Damage.mitigate(weapon.damage * mult, a.species.defense, CombatConfig.DefenseK)
		local applied = Creatures.applyDamage(a, dmg, player)
		if applied > 0 then
			Character.markCombat(player)
			Net.fireAll("CombatEvent", { t = "hit", target = a.model, amount = applied, combo = st.combo })
		end
	end
end

function Combat.init()
	Net.on("RequestAttack", validate, onAttack)
	Players.PlayerRemoving:Connect(function(player)
		swingState[player] = nil
	end)
end

return Combat
