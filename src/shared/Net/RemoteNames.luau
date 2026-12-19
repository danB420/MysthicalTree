--!strict
-- The single list of remotes. Server creates them; clients only look them up.

export type RemoteName =
	"RequestAttack"
	| "CombatEvent"
	| "StateSnapshot"
	| "UseAbility"
	| "ChooseClass"
	| "AllocateStat"
	| "EquipWeapon"
	| "SeedEvent"
	| "ClaimSeed"
	| "HomeAction"
	| "DevCommand"

local RemoteNames: { RemoteName } = {
	"RequestAttack",
	"CombatEvent",
	"StateSnapshot",
	"UseAbility",
	"ChooseClass",
	"AllocateStat",
	"EquipWeapon",
	"SeedEvent",
	"ClaimSeed",
	"HomeAction",
	"DevCommand",
}

return table.freeze(RemoteNames)
