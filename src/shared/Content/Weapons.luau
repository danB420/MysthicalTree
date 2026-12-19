--!strict
-- Weapon definitions. Stable ids; display names are never keys.

export type WeaponDef = {
	id: string,
	displayName: string,
	class: "Warrior" | "Mage" | "Ranger" | "Summoner",
	weaponType: string,
	rarity: string,
	damage: number, -- per basic hit
	swingCooldown: number, -- seconds between swings
	comboWindow: number, -- seconds after a swing in which the next swing continues the combo
	comboMultipliers: { number }, -- per combo step
	range: number, -- studs from the root to the target's edge
	arcDegrees: number, -- full swing arc in front of the aim direction
	placeholder: boolean,
}

local Weapons: { [string]: WeaponDef } = {
	w_sword_starter = table.freeze({
		id = "w_sword_starter",
		displayName = "Apprentice Sword",
		class = "Warrior",
		weaponType = "sword",
		rarity = "Common",
		damage = 18,
		swingCooldown = 0.45,
		comboWindow = 1.0,
		comboMultipliers = table.freeze({ 1, 1, 1.6 }),
		range = 8,
		arcDegrees = 110,
		placeholder = true, -- model, animation and VFX are placeholders
	}),
}

return table.freeze(Weapons)
