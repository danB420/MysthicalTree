--!strict
-- Minimal test runner (no dependency). DEV only: lives in ServerStorage.Tests.
-- Run from the Studio command bar during Run mode:
--   require(game.ServerStorage.Tests.TestRunner).runAll()

local TestRunner = {}

export type Expect = {
	equal: (any, any, string?) -> (),
	truthy: (any, string?) -> (),
}

local function makeExpect(): Expect
	return {
		equal = function(actual, expected, msg)
			if actual ~= expected then
				error(`{msg or "expected equal"}: got {actual}, expected {expected}`, 2)
			end
		end,
		truthy = function(value, msg)
			if not value then
				error(msg or "expected truthy", 2)
			end
		end,
	}
end

function TestRunner.runAll(): (number, number)
	local passed, failed = 0, 0
	for _, module in script.Parent:GetChildren() do
		if module:IsA("ModuleScript") and module.Name:match("%.spec$") then
			local cases = (require :: any)(module) :: { [string]: (Expect) -> () }
			for name, fn in cases do
				local ok, err = pcall(fn, makeExpect())
				if ok then
					passed += 1
				else
					failed += 1
					warn(`[FAIL] {module.Name} > {name}: {err}`)
				end
			end
		end
	end
	print(`[Tests] {passed} passed, {failed} failed`)
	return passed, failed
end

return TestRunner
