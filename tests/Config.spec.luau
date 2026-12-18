--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Validate = require(Shared.Config.Validate)
local Odds = require(Shared.Logic.Odds)
local Curves = require(Shared.Logic.Curves)

return {
	["shipped config has no errors"] = function(expect)
		local errors = Validate.collectErrors()
		expect.equal(#errors, 0, table.concat(errors, "; "))
	end,
	["Odds.check rejects totals off 100"] = function(expect)
		local ok = Odds.check({ A = 50, B = 49 }, 100)
		expect.equal(ok, false)
	end,
	["Odds.check rejects negative weights"] = function(expect)
		local ok = Odds.check({ A = 101, B = -1 }, 100)
		expect.equal(ok, false)
	end,
	["Odds.roll respects zero weights"] = function(expect)
		local rng = Random.new(42)
		for _ = 1, 1000 do
			expect.truthy(Odds.roll({ A = 100, B = 0 }, { "A", "B" }, rng) == "A")
		end
	end,
	["Odds.roll distribution is close to weights"] = function(expect)
		local rng = Random.new(7)
		local hits = 0
		for _ = 1, 20000 do
			if Odds.roll({ A = 25, B = 75 }, { "A", "B" }, rng) == "A" then
				hits += 1
			end
		end
		expect.truthy(math.abs(hits / 20000 - 0.25) < 0.02, `A rate {hits / 20000}`)
	end,
	["xp curve grows"] = function(expect)
		local c = { Base = 40, Exponent = 1.6 }
		expect.truthy(Curves.xpToNext(c, 10) > Curves.xpToNext(c, 9))
		expect.equal(Curves.xpToNext(c, 1), 40)
	end,
}
