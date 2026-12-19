--!strict
-- The four classes (GDD §10). Every class gets its starter weapon at once.

export type ClassDef = { id: string, displayName: string, starterWeapon: string, blurb: string }

local Classes: { [string]: ClassDef } = {
	Warrior = {
		id = "Warrior",
		displayName = "Warrior",
		starterWeapon = "w_sword_starter",
		blurb = "Melee combos, heavy hits and blocking.",
	},
	Mage = {
		id = "Mage",
		displayName = "Mage",
		starterWeapon = "w_wand_starter",
		blurb = "Spells on cooldowns. No mana, ever.",
	},
	Ranger = {
		id = "Ranger",
		displayName = "Ranger",
		starterWeapon = "w_bow_starter",
		blurb = "Draw and loose. Unlimited arrows.",
	},
	Summoner = {
		id = "Summoner",
		displayName = "Summoner",
		starterWeapon = "w_skull_starter",
		blurb = "Mark targets; your companions fight.",
	},
}

for _, c in Classes do
	table.freeze(c)
end

return table.freeze(Classes)
