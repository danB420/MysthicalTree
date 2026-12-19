--!strict
-- Enchanted Forest training spawns (fixed points). Later milestones replace this with real pools.

export type SpawnPoint = { speciesId: string, x: number, z: number, count: number }

local SpawnPools: { SpawnPoint } = {
	{ speciesId = "ef_star_deer", x = 560, z = -20, count = 3 }, -- herd
	{ speciesId = "ef_star_deer", x = 740, z = -200, count = 3 }, -- herd
	{ speciesId = "ef_star_deer", x = 1100, z = 70, count = 1 },
	{ speciesId = "ef_star_deer", x = 1220, z = -60, count = 1 },
	{ speciesId = "ef_gigantic_rabbit", x = 640, z = 60, count = 1 },
	{ speciesId = "ef_gigantic_rabbit", x = 900, z = -120, count = 2 },
	{ speciesId = "ef_witch_frog", x = 605, z = -30, count = 2 },
	{ speciesId = "ef_witch_frog", x = 820, z = 40, count = 3 },
	{ speciesId = "ef_golden_barn_owl", x = 650, z = -90, count = 1 }, -- rare
}

return table.freeze(SpawnPools)
