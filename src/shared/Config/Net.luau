--!strict
-- Remote rate limits (token bucket). Not balance; security tuning.

local Net = {}

Net.DefaultRate = table.freeze({ PerSecond = 5, Burst = 10 })
Net.ViolationsBeforeKick = 50

return table.freeze(Net)
