--!strict
-- World clock and encounter timing. PROVISIONAL.

local World = {}

-- Day/night cycle phases in seconds (total 24 minutes).
World.DayNight = table.freeze({
	DaySeconds = 900,
	DuskSeconds = 120,
	NightSeconds = 360,
	DawnSeconds = 60,
})

World.SpawnProtectionSeconds = 1.0

return table.freeze(World)
