--!strict
-- Creature species definitions (encounter side). Values PROVISIONAL.

export type Aggression = "Aggressive" | "Territorial" | "Defensive" | "Passive"

export type SpeciesDef = {
	id: string,
	displayName: string,
	biome: string,
	aggression: Aggression,
	hp: number,
	attack: number,
	defense: number,
	attackCooldown: number, -- seconds
	attackWindup: number, -- telegraph before the hit lands
	attackRange: number, -- studs
	walkSpeed: number,
	runSpeed: number,
	aggroRadius: number, -- Aggressive/Territorial only
	leashRadius: number, -- gives up and returns home beyond this
	wanderRadius: number,
	respawnSeconds: number,
	modelName: string, -- ServerStorage.Creatures.<modelName>
	heightStuds: number,
	facingYawDegrees: number, -- rotates the mesh so its head faces the move direction
}

local Species: { [string]: SpeciesDef } = {
	ef_star_deer = table.freeze({
		id = "ef_star_deer",
		displayName = "Star Deer",
		biome = "EnchantedForest",
		aggression = "Defensive",
		hp = 140,
		attack = 9,
		defense = 5,
		attackCooldown = 1.8,
		attackWindup = 0.55,
		attackRange = 7,
		walkSpeed = 8,
		runSpeed = 17,
		aggroRadius = 0,
		leashRadius = 90,
		wanderRadius = 28,
		respawnSeconds = 20,
		modelName = "StarDeer",
		heightStuds = 8,
		facingYawDegrees = 0,
	}),
	ef_gigantic_rabbit = table.freeze({
		id = "ef_gigantic_rabbit",
		displayName = "Gigantic Rabbit",
		biome = "EnchantedForest",
		aggression = "Defensive",
		hp = 220,
		attack = 13,
		defense = 8,
		attackCooldown = 2.4,
		attackWindup = 0.75, -- rears up, then stomps (ability TBD by owner)
		attackRange = 8,
		walkSpeed = 10,
		runSpeed = 20,
		aggroRadius = 0,
		leashRadius = 90,
		wanderRadius = 30,
		respawnSeconds = 25,
		modelName = "GiganticRabbit",
		heightStuds = 10,
		facingYawDegrees = 0,
	}),
}

return table.freeze(Species)
