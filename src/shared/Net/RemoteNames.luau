--!strict
-- The single list of remotes. Server creates them; clients only look them up.

export type RemoteName = "RequestAttack" | "CombatEvent" | "StateSnapshot"

local RemoteNames: { RemoteName } = { "RequestAttack", "CombatEvent", "StateSnapshot" }

return table.freeze(RemoteNames)
