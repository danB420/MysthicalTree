--!strict
-- Client-side light budget: only the nearest glow lights near the camera stay enabled.
-- The world has ~800 PointLights; enabling them all is costly on mobile.

local MAX_ACTIVE = 48
local RADIUS = 200
local INTERVAL = 0.5

local LightCulling = {}

local lights: { [PointLight]: true } = {}

local function track(d: Instance)
	if d:IsA("PointLight") then
		lights[d] = true
		d.Enabled = false
	end
end

function LightCulling.start()
	local world = workspace:WaitForChild("World", 30)
	if not world then
		return
	end
	for _, d in world:GetDescendants() do
		track(d)
	end
	world.DescendantAdded:Connect(track)
	world.DescendantRemoving:Connect(function(d)
		if d:IsA("PointLight") then
			lights[d] = nil
		end
	end)
	while true do
		local camPos = workspace.CurrentCamera.CFrame.Position
		local near: { { l: PointLight, d: number } } = {}
		for l in lights do
			local parent = l.Parent
			local pos: Vector3? = if parent and parent:IsA("BasePart")
				then parent.Position
				elseif parent and parent:IsA("Attachment") then parent.WorldPosition
				else nil
			if pos then
				local d = (pos - camPos).Magnitude
				if d < RADIUS then
					table.insert(near, { l = l, d = d })
				elseif l.Enabled then
					l.Enabled = false
				end
			end
		end
		table.sort(near, function(a, b)
			return a.d < b.d
		end)
		for i, e in near do
			local on = i <= MAX_ACTIVE
			if e.l.Enabled ~= on then
				e.l.Enabled = on
			end
		end
		task.wait(INTERVAL)
	end
end

return LightCulling
