--!strict
-- M1 training spawns (fixed points in Enchanted Forest meadows). M2 replaces this with real pools.

export type SpawnPoint = { speciesId: string, x: number, z: number, count: number }

local SpawnPools: { SpawnPoint } = {
	{ speciesId = "ef_star_deer", x = 560, z = -20, count = 2 },
	{ speciesId = "ef_star_deer", x = 740, z = -200, count = 2 },
	{ speciesId = "ef_star_deer", x = 1100, z = 70, count = 1 },
	{ speciesId = "ef_star_deer", x = 1220, z = -60, count = 1 },
	{ speciesId = "ef_gigantic_rabbit", x = 640, z = 60, count = 1 },
	{ speciesId = "ef_gigantic_rabbit", x = 900, z = -120, count = 2 },
}

return table.freeze(SpawnPools)
