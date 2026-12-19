--!strict
-- Player combat values (M1). PROVISIONAL: Claude tunes these through playtests.

local Combat = {}

Combat.PlayerBaseHP = 100
Combat.OutOfCombatRegenPerSecond = 0.05 -- fraction of max HP per second once out of combat
Combat.RegenTickSeconds = 0.5

-- Reach checks run on server positions. Allowance absorbs latency and hitbox size.
Combat.ReachAllowanceStuds = 3
Combat.MaxTargetsPerSwing = 3

-- Defense mitigation: damage * K / (K + defense)
Combat.DefenseK = 100

return table.freeze(Combat)
