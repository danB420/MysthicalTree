--!strict
-- Pure damage math, shared so the client can preview. The server result is authoritative.

local Damage = {}

function Damage.mitigate(raw: number, defense: number, k: number): number
	return math.max(1, math.floor(raw * k / (k + math.max(0, defense)) + 0.5))
end

-- True when target lies within a horizontal arc (full width arcDegrees) around aimDir.
function Damage.inArc(origin: Vector3, aimDir: Vector3, target: Vector3, arcDegrees: number): boolean
	local to = Vector3.new(target.X - origin.X, 0, target.Z - origin.Z)
	if to.Magnitude < 1 then
		return true
	end
	local aim = Vector3.new(aimDir.X, 0, aimDir.Z)
	if aim.Magnitude < 1e-3 then
		return false
	end
	local cos = to.Unit:Dot(aim.Unit)
	return cos >= math.cos(math.rad(arcDegrees / 2))
end

return table.freeze(Damage)
