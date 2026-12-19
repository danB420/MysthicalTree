--!strict
-- Procedural locomotion for segmented creature meshes (no skeleton).
-- A creature model is a "body" part with Motor6D joints to its moving segments (built by tools/worldgen/CreatureRig).
-- Body space: forward +X, up +Y, right +Z. Each style returns joint transforms plus a body offset (bob/pitch)
-- that the mover applies on top of the creature's root CFrame. Pure functions of (state, t): no instances touched here.

local CreatureMotion = {}

export type Pose = {
	joints: { [string]: CFrame },
	body: CFrame, -- offset applied to the body relative to its root
	travel: number, -- 0..1 share of forward speed to apply this frame (frog only moves while airborne)
}

local rad = math.rad
local sin = math.sin
local cos = math.cos
local TAU = 2 * math.pi

local function wings(angle: number): { [string]: CFrame }
	-- wings hang down from the shoulder; positive angle swings both outward/up (mirrored)
	return {
		leftwing = CFrame.Angles(-angle, 0, 0),
		rightwing = CFrame.Angles(angle, 0, 0),
	}
end

-- Owl: "Perch" (idle, head turns), "Fly" (flapping), "Glide" (wings held out), "Land" (braking flaps, body upright).
-- Never hops: on the ground it stands; it only travels in the air.
function CreatureMotion.owl(state: string, t: number): Pose
	local j: { [string]: CFrame }
	local body = CFrame.identity
	if state == "Fly" then
		local s = sin(t * TAU * 2.6)
		j = wings(rad(65 + 50 * s))
		-- flapping lifts the body on the downstroke
		body = CFrame.new(0, -0.25 * s, 0) * CFrame.Angles(0, 0, rad(-55))
		j.tail = CFrame.Angles(0, 0, rad(25 + 6 * s))
		j.head = CFrame.Angles(0, 0, rad(40))
	elseif state == "Glide" then
		local s = sin(t * TAU * 0.4)
		j = wings(rad(88 + 4 * s))
		body = CFrame.Angles(rad(6 * s), 0, rad(-58))
		j.tail = CFrame.Angles(0, 0, rad(28))
		j.head = CFrame.Angles(0, 0, rad(42))
	elseif state == "Land" then
		local s = sin(t * TAU * 3.4)
		j = wings(rad(80 + 40 * s))
		body = CFrame.Angles(0, 0, rad(-15))
		j.tail = CFrame.Angles(0, 0, rad(-10))
		j.head = CFrame.Angles(0, 0, rad(10))
	else -- Perch
		local turn = sin(t * 0.7) * sin(t * 0.23)
		j = wings(rad(2 + 2 * sin(t * 1.3)))
		body = CFrame.new(0, 0.03 * sin(t * 1.3), 0)
		j.head = CFrame.Angles(0, rad(70 * math.clamp(turn * 2, -1, 1)), 0)
		j.tail = CFrame.Angles(0, 0, rad(2 * sin(t * 1.1)))
	end
	return { joints = j, body = body, travel = if state == "Perch" then 0 else 1 }
end

-- Frog: every move is a hop. "Idle" breathes; "Hop" cycles crouch -> leap (legs kick back) -> land.
CreatureMotion.FROG_HOP_PERIOD = 0.85
CreatureMotion.FROG_HOP_HEIGHT = 2.2
function CreatureMotion.frog(state: string, t: number): Pose
	if state ~= "Hop" then
		local b = sin(t * 2.2)
		return {
			joints = {
				hat = CFrame.Angles(0, 0, rad(1.5 * b)),
				frontlegs = CFrame.identity,
				backlegs = CFrame.identity,
			},
			body = CFrame.new(0, 0.03 * b, 0) * CFrame.Angles(0, 0, rad(1 * b)),
			travel = 0,
		}
	end
	local p = (t % CreatureMotion.FROG_HOP_PERIOD) / CreatureMotion.FROG_HOP_PERIOD
	local CROUCH, AIR_END = 0.22, 0.78
	local y, pitch, back, front, hat, travel = 0, 0, 0, 0, 0, 0
	if p < CROUCH then -- squash down, nose up a touch
		local k = sin(p / CROUCH * math.pi * 0.5)
		y, pitch, back, front, hat = -0.25 * k, 8 * k, 10 * k, -5 * k, -4 * k
	elseif p < AIR_END then -- airborne: parabola, hind legs kick back then tuck
		local a = (p - CROUCH) / (AIR_END - CROUCH)
		y = CreatureMotion.FROG_HOP_HEIGHT * 4 * a * (1 - a)
		pitch = 22 * (1 - a) - 14 * a
		back = -75 * sin(math.min(a * 1.6, 1) * math.pi * 0.5) * (1 - a * 0.6)
		front = 35 * sin(a * math.pi)
		hat = -14 * cos(a * math.pi)
		travel = 1
	else -- landing squash
		local k = sin((p - AIR_END) / (1 - AIR_END) * math.pi)
		y, pitch, back, front, hat = -0.2 * k, -6 * k, 0, -8 * k, 8 * k
	end
	return {
		joints = {
			hat = CFrame.Angles(0, 0, rad(hat)),
			frontlegs = CFrame.Angles(0, 0, rad(front)),
			backlegs = CFrame.Angles(0, 0, rad(back)),
		},
		body = CFrame.new(0, y, 0) * CFrame.Angles(0, 0, rad(pitch)),
		travel = travel,
	}
end

-- Applies a pose to a rigged model: joints by Motor6D name under the body; body offset via the root's C0-free path.
function CreatureMotion.apply(body: BasePart, pose: Pose)
	for name, cf in pose.joints do
		local m = body:FindFirstChild(name)
		if m and m:IsA("Motor6D") then
			m.Transform = cf
		end
	end
end

return CreatureMotion
