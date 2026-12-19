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

-- Soul Strands (the Hatchery): presses needed to crack a ready seed open, by rarity (dan 2026-12-19).
SoulSeeds.CrackPresses = table.freeze({
	Common = 2,
	Uncommon = 3,
	Rare = 4,
	Epic = 5,
	Legendary = 6,
	Mythic = 7,
	Secret = 8,
}) :: { [string]: number }
SoulSeeds.StrandReachStuds = 12
SoulSeeds.CrackMinIntervalSeconds = 0.12 -- fastest accepted press rate

return table.freeze(SoulSeeds)
