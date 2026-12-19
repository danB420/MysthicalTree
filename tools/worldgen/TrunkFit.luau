--!strict
-- Precise trunk colliders (D036: leaves never collide, trunks do).
-- profile(): ray-casts the tree mesh (EditableMesh:RaycastLocal) OUTWARD from inside the trunk in
-- SLICES horizontal slices from the ground line to the trunk top. Rays starting inside the trunk meet
-- the bark first, whatever leaves, plants or roots lie further out. Each slice's bark points are fitted
-- with an oriented ellipse (PCA): round trunks get one cylinder, leaning or split trunks get a row of
-- cylinders along the long axis. The result is stored on the PropLibrary model as JSON attribute
-- "TrunkProfile" (mesh units), so world builds never re-read the mesh.
-- apply(): builds those cylinders on a placed tree from its mesh part's real CFrame and size, so
-- scale, Stretch and rotation are all respected.

local AssetService = game:GetService("AssetService")
local HttpService = game:GetService("HttpService")

local SLICES = 8
local RAYS = 24
local PERCENTILE = 0.6 -- of bark extents: hugs the trunk; small bark bumps stay a hair outside
local SEARCH_R = 3 -- x TrunkRadius: longest ray; no trunk is wider than this
local ROUND = 1.3 -- major/minor ratio up to which a slice is one cylinder

local TrunkFit = {}

-- Mesh units. c = centre, u = major-axis unit vector (XZ), a/b = major/minor half extents.
export type Slice = {
	y0: number,
	y1: number,
	cx: number,
	cz: number,
	ux: number,
	uz: number,
	a: number,
	b: number,
}
export type Profile = { v: number, msx: number, msy: number, slices: { Slice } }

local function mainMesh(model: Instance): MeshPart?
	local best: MeshPart? = nil
	for _, d in model:GetDescendants() do
		if
			d:IsA("MeshPart")
			and d.Name ~= "TrunkMesh"
			and (not best or d.Size.Magnitude > best.Size.Magnitude)
		then
			best = d
		end
	end
	return best
end
TrunkFit.mainMesh = mainMesh

local function percentile(values: { number }, p: number): number
	table.sort(values)
	return values[math.clamp(math.floor(#values * p), 1, #values)]
end

function TrunkFit.profile(libModel: Model): Profile?
	local mp = mainMesh(libModel)
	if not mp then
		return nil
	end
	local nh = (libModel:GetAttribute("NominalHeight") :: number?) or 40
	local tr = (libModel:GetAttribute("TrunkRadius") :: number?) or 2.5
	local th = (libModel:GetAttribute("TrunkHeight") :: number?) or 20
	local sinkFrac = (libModel:GetAttribute("Sink") :: number?) or 0
	local em = AssetService:CreateEditableMeshAsync(Content.fromUri(mp.MeshId))
	local ms = mp.MeshSize
	local k = nh / ms.Y -- mesh units -> studs at nominal height
	local maxLen = tr * SEARCH_R * 2 / k
	local trM = tr / k
	local slices: { Slice } = {}
	local topY = math.min(th, nh * 0.9)
	local groundY = sinkFrac * nh
	local c = Vector2.zero -- starts on the mesh axis just under the crown, then follows the trunk down
	for i = SLICES, 1, -1 do
		local y0 = groundY + (topY - groundY) * (i - 1) / SLICES
		local y1 = groundY + (topY - groundY) * i / SLICES
		local my = ((y0 + y1) / 2 / nh - 0.5) * ms.Y
		local hits: { Vector2 } = {}
		for _ = 1, 5 do -- re-centre until the start point sits inside the trunk
			hits = {}
			for r = 0, RAYS - 1 do
				local ang = r / RAYS * math.pi * 2
				local _, hit = em:RaycastLocal(
					Vector3.new(c.X, my, c.Y),
					Vector3.new(math.cos(ang), 0, math.sin(ang)) * maxLen
				)
				if hit then
					table.insert(hits, Vector2.new(hit.X, hit.Z))
				end
			end
			if #hits == 0 then
				break
			end
			local sum = Vector2.zero
			for _, h in hits do
				sum += h
			end
			local nc = sum / #hits
			local moved = (nc - c).Magnitude
			c = nc
			if #hits >= RAYS * 0.75 and moved * k < 0.2 then
				break
			end
		end
		local u, a, b = Vector2.xAxis, trM, trM
		if #hits >= RAYS * 0.5 then
			-- PCA of the bark points
			local sxx, szz, sxz = 0, 0, 0
			for _, h in hits do
				local d = h - c
				sxx += d.X * d.X
				szz += d.Y * d.Y
				sxz += d.X * d.Y
			end
			local theta = 0.5 * math.atan2(2 * sxz, sxx - szz)
			u = Vector2.new(math.cos(theta), math.sin(theta))
			local v = Vector2.new(-u.Y, u.X)
			local pu, pv = {}, {}
			for _, h in hits do
				local d = h - c
				table.insert(pu, math.abs(d:Dot(u)))
				table.insert(pv, math.abs(d:Dot(v)))
			end
			a = math.clamp(percentile(pu, PERCENTILE), trM * 0.4, trM * SEARCH_R)
			b = math.clamp(percentile(pv, PERCENTILE), trM * 0.4, a)
		end
		slices[i] = {
			y0 = (y0 / nh - 0.5) * ms.Y,
			y1 = (y1 / nh - 0.5) * ms.Y,
			cx = c.X,
			cz = c.Y,
			ux = u.X,
			uz = u.Y,
			a = a,
			b = b,
		}
	end
	em:Destroy()
	local profile: Profile = { v = 2, msx = ms.X, msy = ms.Y, slices = slices }
	libModel:SetAttribute("TrunkProfile", HttpService:JSONEncode(profile))
	return profile
end

local function cylinder(name: string, centre: Vector3, height: number, radius: number, into: Instance)
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(height, radius * 2, radius * 2)
	p.CFrame = CFrame.new(centre) * CFrame.Angles(0, 0, math.rad(90))
	p.Anchored = true
	p.CanCollide = true
	p.CanQuery = true
	p.CanTouch = false
	p.Transparency = 1
	p.CastShadow = false
	p.Parent = into
end

-- Builds the colliders under folder `into` for a placed tree model.
function TrunkFit.apply(tree: Model, profileJson: string, into: Instance)
	local mp = mainMesh(tree)
	if not mp then
		return
	end
	local prof = HttpService:JSONDecode(profileJson) :: Profile
	if prof.v ~= 2 then
		return
	end
	local fh = mp.Size.X / prof.msx -- horizontal mesh-unit -> stud factor (includes Stretch)
	local fv = mp.Size.Y / prof.msy
	for i, sl in prof.slices do
		local h = (sl.y1 - sl.y0) * fv + 0.4 -- slight overlap between slices: no seams
		local midY = (sl.y0 + sl.y1) / 2 * fv
		local a, b = sl.a * fh, sl.b * fh
		local centres: { Vector2 } = {}
		if a <= b * ROUND then
			b = (a + b) / 2
			table.insert(centres, Vector2.zero)
		else
			local n = math.ceil(a / b)
			for j = 0, n - 1 do
				local t = if n == 1 then 0 else -1 + 2 * j / (n - 1)
				table.insert(centres, Vector2.new(sl.ux, sl.uz) * (t * (a - b)))
			end
		end
		for j, off in centres do
			local local3 = Vector3.new(sl.cx * fh + off.X, midY, sl.cz * fh + off.Y)
			cylinder(`TrunkFit{i}_{j}`, mp.CFrame:PointToWorldSpace(local3), h, b, into)
		end
	end
end

-- Cuts the tree mesh down to its trunk, roots and base rocks (every face below the profile's top slice and
-- within RADIUS x the slice's half-width of the trunk centre), builds a MeshPart with precise collision,
-- publishes it (EditableMesh content does not save in a place) and stores it as libModel.TrunkMesh.
local RADIUS = 3.2
function TrunkFit.buildMesh(libModel: Model): number?
	local mp = mainMesh(libModel)
	local json = libModel:GetAttribute("TrunkProfile") :: string?
	if not mp or not json then
		return nil
	end
	local prof = HttpService:JSONDecode(json) :: Profile
	local em = AssetService:CreateEditableMeshAsync(Content.fromUri(mp.MeshId))
	local topY = prof.slices[#prof.slices].y1
	local function sliceAt(y: number): Slice
		for _, sl in prof.slices do
			if y <= sl.y1 then
				return sl
			end
		end
		return prof.slices[#prof.slices]
	end
	for _, f in em:GetFaces() do
		for _, v in em:GetFaceVertices(f) do
			local p = em:GetPosition(v)
			local sl = sliceAt(p.Y)
			if p.Y > topY or Vector2.new(p.X - sl.cx, p.Z - sl.cz).Magnitude > sl.a * RADIUS then
				em:RemoveFace(f)
				break
			end
		end
	end
	em:RemoveUnused()
	local part = AssetService:CreateMeshPartAsync(
		Content.fromObject(em),
		{ CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition }
	)
	em:Destroy()
	part.Name = "TrunkMesh"
	local result, id = AssetService:CreateAssetAsync(
		part,
		Enum.AssetType.Model,
		{ Name = `MT_TrunkCol_{libModel.Name}`, Description = "Mystical Tree trunk collision" }
	)
	if result ~= Enum.CreateAssetResult.Success then
		return nil
	end
	local col =
		game:GetService("InsertService"):LoadAsset(id):FindFirstChildWhichIsA("MeshPart", true) :: MeshPart
	local old = libModel:FindFirstChild("TrunkMesh")
	if old then
		old:Destroy()
	end
	col.Name = "TrunkMesh"
	col.Transparency = 1
	col.CanCollide = false
	col.CanQuery = false
	col.CanTouch = false
	col.Anchored = true
	col.CastShadow = false
	col:SetAttribute("AssetId", id)
	col.Parent = libModel
	return id
end

return TrunkFit
