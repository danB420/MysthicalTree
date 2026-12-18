--!strict
-- Soul Seed carry/drop and Hatchery values. Capacity rules are APPROVED (D005, D027); times are PROVISIONAL.

local SoulSeeds = {}

SoulSeeds.CarryCapacity = 3 -- APPROVED
SoulSeeds.ReservedSlots = 1 -- APPROVED: the reserved 4th seed (D027)
SoulSeeds.DropLifetimeSeconds = 120 -- unclaimed owner-only world drop expires
SoulSeeds.ClaimDistanceStuds = 14

SoulSeeds.HatcherySlots = 5 -- APPROVED

-- Normal-speed hatch duration per rarity, first biome (seconds).
SoulSeeds.HatchSeconds = table.freeze({
	Common = 60,
	Uncommon = 120,
	Rare = 240,
	Epic = 480,
	Legendary = 900,
	Mythic = 1500,
	Secret = 1800,
}) :: { [string]: number }

SoulSeeds.X5Event = table.freeze({
	SpeedMultiplier = 5, -- APPROVED
	DurationSeconds = 360,
	ScheduledIntervalSeconds = 7200,
	RandomChancePerHour = 0.15,
})

return table.freeze(SoulSeeds)
