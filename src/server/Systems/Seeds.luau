--!strict
-- Soul Seeds and the Hatchery (GDD §6/§7, Data_Schema_v1 §3).
--   Defeated --final blow--> Dropped (owner-only, expires) --ClaimSeed--> Carried (max 3) or Reserved (the 4th)
--   Carried --bank at the Seed Vault--> Banked (saved) --place at the Hatchery--> HatchSlot (rarity rolled now)
--   HatchSlot (done) --collect--> CreatureRecord (saved, once)
-- Hatchery slots are keyed "1".."5" (string keys: a saved array with holes would be truncated).
-- Death or disconnect destroys every unbanked seed. Every transition is one synchronous step on the profile.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local SeedConfig = require(Shared.Config.SoulSeeds)
local RarityConfig = require(Shared.Config.Rarity)
local CreatureConfig = require(Shared.Config.Creature)
local SpeciesDefs = require(Shared.Content.Species)
local Odds = require(Shared.Logic.Odds)
local Net = require(Shared.Net.Net)
local Character = require(script.Parent.Character)
local Creatures = require(script.Parent.Creatures)
local PlayerData = require(script.Parent.PlayerData)
local Sync = require(script.Parent.Sync)

local STATION_REACH = 22 -- studs from a Home Tree station to use it
local CLAIM_ALLOWANCE = 4
local MUTATIONS = { "Fire", "Ice", "Poison", "Electric" }
local LEDGER_MAX = 200

type Seed = { id: string, speciesId: string }
type Drop = { id: string, owner: Player, speciesId: string, pos: Vector3, expires: number }

local Seeds = {}

local drops: { [string]: Drop } = {}
local carried: { [Player]: { Seed } } = {}
local reserved: { [Player]: Seed? } = {}
local stations: { vault: BasePart?, hatchery: BasePart? } = { vault = nil, hatchery = nil }
local rng = Random.new()
local eventMultiplier = 1

local function newId(): string
	return HttpService:GenerateGUID(false):gsub("-", ""):sub(1, 16)
end

local function event(player: Player, ev: { [string]: any })
	Net.fireClient("SeedEvent", player, ev)
end

local function carriedOf(player: Player): { Seed }
	local list = carried[player]
	if not list then
		list = {}
		carried[player] = list
	end
	return list
end

local function near(player: Player, station: BasePart?): boolean
	local _, _, root = Character.getAlive(player)
	return station ~= nil and root ~= nil and (root.Position - station.Position).Magnitude <= STATION_REACH
end

local function ledger(data: any, entry: string): boolean
	local recent = data.ledger.recent
	if table.find(recent, entry) then
		return false
	end
	table.insert(recent, entry)
	while #recent > LEDGER_MAX do
		table.remove(recent, 1)
	end
	return true
end

local function promoteReserved(player: Player)
	local r = reserved[player]
	local list = carriedOf(player)
	if r and #list < SeedConfig.CarryCapacity then
		table.insert(list, r)
		reserved[player] = nil
	end
end

-- Drops ------------------------------------------------------------------------------------------------

local function onDefeated(a: Creatures.Agent, killer: Player?)
	if not killer or killer.Parent ~= Players then
		return
	end
	local id = newId()
	local pos = a.root.Position
	drops[id] = {
		id = id,
		owner = killer,
		speciesId = a.species.id,
		pos = pos,
		expires = os.clock() + SeedConfig.DropLifetimeSeconds,
	}
	event(killer, {
		t = "drop",
		id = id,
		pos = pos,
		speciesId = a.species.id,
		name = a.species.displayName,
		lifetime = SeedConfig.DropLifetimeSeconds,
	})
end

local function claim(player: Player, dropId: string)
	local d = drops[dropId]
	if not d or d.owner ~= player or os.clock() > d.expires then
		return
	end
	local _, _, root = Character.getAlive(player)
	if not root or (root.Position - d.pos).Magnitude > SeedConfig.ClaimDistanceStuds + CLAIM_ALLOWANCE then
		return
	end
	local list = carriedOf(player)
	local seed = { id = d.id, speciesId = d.speciesId }
	if #list < SeedConfig.CarryCapacity then
		table.insert(list, seed)
	elseif reserved[player] == nil then
		reserved[player] = seed -- the reserved 4th seed: becomes carried once a slot frees (D027)
	else
		event(player, { t = "full" })
		return
	end
	drops[dropId] = nil
	event(player, { t = "claimed", id = dropId })
	Sync.push(player)
end

local function destroyUnbanked(player: Player, why: string)
	local lost = #carriedOf(player) + (if reserved[player] then 1 else 0)
	carried[player] = {}
	reserved[player] = nil
	for id, d in drops do
		if d.owner == player then
			drops[id] = nil
		end
	end
	if player.Parent == Players then
		event(player, { t = "lost", count = lost, why = why })
		Sync.push(player)
	end
end

-- Home Tree actions -------------------------------------------------------------------------------------

local function rollRarity(speciesId: string): string
	local def = SpeciesDefs[speciesId]
	local odds = RarityConfig.BiomeHatchOdds[def and def.biome or "EnchantedForest"]
		or RarityConfig.BiomeHatchOdds.EnchantedForest
	return Odds.roll(odds, RarityConfig.Tiers :: any, rng)
end

local function bank(player: Player, data: any)
	if not near(player, stations.vault) then
		return
	end
	local list = carriedOf(player)
	if #list == 0 then
		return
	end
	for _, s in list do
		data.seeds.banked[s.id] =
			{ id = s.id, speciesId = s.speciesId, source = "drop", createdAt = os.time() }
	end
	carried[player] = {}
	promoteReserved(player)
	event(player, { t = "banked" })
end

local function withdraw(player: Player, data: any, seedId: string)
	local rec = data.seeds.banked[seedId]
	local list = carriedOf(player)
	if not rec or not near(player, stations.vault) or #list >= SeedConfig.CarryCapacity then
		return
	end
	data.seeds.banked[seedId] = nil
	table.insert(list, { id = rec.id, speciesId = rec.speciesId })
end

local function hatch(player: Player, data: any, seedId: string)
	if not near(player, stations.hatchery) then
		return
	end
	local slots = data.hatchery.slots
	local free
	for i = 1, SeedConfig.HatcherySlots do
		if slots[tostring(i)] == nil then
			free = tostring(i)
			break
		end
	end
	if not free then
		return
	end
	local speciesId
	local rec = data.seeds.banked[seedId]
	if rec then
		data.seeds.banked[seedId] = nil
		speciesId = rec.speciesId
	else
		local list = carriedOf(player)
		for i, s in list do
			if s.id == seedId then
				table.remove(list, i)
				speciesId = s.speciesId
				break
			end
		end
		promoteReserved(player)
	end
	if not speciesId then
		return
	end
	-- Rarity is rolled when hatching starts, never at defeat (GDD §6). Revealed on collect.
	local rarity = rollRarity(speciesId)
	local now = os.time()
	slots[free] = {
		seedId = seedId,
		speciesId = speciesId,
		startedAt = now,
		updatedAt = now,
		progress = 0,
		required = SeedConfig.HatchSeconds[rarity] or 60,
		done = false,
		r = table.find(RarityConfig.Tiers, rarity) or 1,
	}
end

local function collect(player: Player, data: any, index: number)
	local slots = data.hatchery.slots
	local key = tostring(index)
	local slot = slots[key]
	if not slot or not slot.done or not near(player, stations.hatchery) then
		return
	end
	if not ledger(data, `hatch:{slot.seedId}`) then
		slots[key] = nil -- already collected once: never twice
		return
	end
	local tierName = RarityConfig.Tiers[slot.r] or "Common"
	local range = CreatureConfig.RarityStatMultiplier[tierName] or { 1, 1.5 }
	local mutation = 0
	if rng:NextNumber() * 100 < RarityConfig.MutationChancePercent then
		mutation = rng:NextInteger(1, #MUTATIONS)
	end
	local id = newId()
	data.creatures[id] = {
		s = slot.speciesId,
		r = slot.r,
		m = mutation,
		l = 1,
		x = 0,
		g = math.floor(rng:NextNumber(range[1], range[2]) * 100 + 0.5) / 100,
		t = os.time(),
		o = "hatch",
	}
	slots[key] = nil
	local def = SpeciesDefs[slot.speciesId]
	event(player, {
		t = "hatched",
		id = id,
		speciesId = slot.speciesId,
		name = def and def.displayName or slot.speciesId,
		rarity = tierName,
		mutation = MUTATIONS[mutation],
		mult = data.creatures[id].g,
	})
	local announceFrom = table.find(RarityConfig.Tiers, RarityConfig.ServerAnnounceFrom) or 99
	if slot.r >= announceFrom then
		for _, p in Players:GetPlayers() do
			event(p, {
				t = "announce",
				player = player.DisplayName,
				rarity = tierName,
				name = def and def.displayName,
			})
		end
	end
end

local function onHomeAction(player: Player, action: string, arg: any)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	if action == "bank" then
		bank(player, data)
	elseif action == "withdraw" and type(arg) == "string" then
		withdraw(player, data, arg)
	elseif action == "hatch" and type(arg) == "string" then
		hatch(player, data, arg)
	elseif action == "collect" and type(arg) == "number" then
		collect(player, data, math.floor(arg))
	elseif action == "release" and type(arg) == "string" then
		data.creatures[arg] = nil -- deliberate release is the only way to lose a creature (GDD §7)
	end
	Sync.push(player)
end

-- Hatch progress: wall-clock seconds (keeps running while offline) times the x5 event multiplier.
local function tickHatchery(player: Player, data: any)
	local now = os.time()
	local changed = false
	for i = 1, SeedConfig.HatcherySlots do
		local slot = data.hatchery.slots[tostring(i)]
		if slot and not slot.done then
			local dt = math.max(0, now - (slot.updatedAt or now))
			slot.updatedAt = now
			slot.progress += dt * eventMultiplier
			if slot.progress >= slot.required then
				slot.done = true
				changed = true
				event(player, { t = "ready", slot = i })
			end
		end
	end
	if changed then
		Sync.push(player)
	end
end

-- Stations ---------------------------------------------------------------------------------------------

local function station(name: string, pos: Vector3, color: Color3, prompt: string, panel: string): BasePart
	local world = Workspace:FindFirstChild("World")
	local hub = world and world:FindFirstChild("HomeTreeHub")
	local folder = (hub or Workspace):FindFirstChild("HomeStations")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "HomeStations"
		folder.Parent = hub or Workspace
	end
	local existing = folder:FindFirstChild(name)
	if existing then
		existing:Destroy() -- rebuilt each server start so prompts are always connected
	end
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	local hit = Workspace:Raycast(pos + Vector3.new(0, 200, 0), Vector3.new(0, -400, 0), params)
	local ground = if hit then hit.Position else pos
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = Vector3.new(5, 7, 7) -- cylinder: X is the height
	p.Shape = Enum.PartType.Cylinder
	p.CFrame = CFrame.new(ground + Vector3.new(0, 2.5, 0)) * CFrame.Angles(0, 0, math.rad(90))
	p.Color = color
	p.Material = Enum.Material.Rock
	p:SetAttribute("PLACEHOLDER", true)
	local glow = Instance.new("PointLight")
	glow.Color = color
	glow.Range = 16
	glow.Brightness = 1
	glow.Parent = p
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = prompt
	pp.ObjectText = name
	pp.MaxActivationDistance = 14
	pp.RequiresLineOfSight = false
	pp.Parent = p
	pp.Triggered:Connect(function(player)
		Sync.push(player)
		event(player, { t = "open", panel = panel })
	end)
	local label = Instance.new("BillboardGui")
	label.Size = UDim2.fromOffset(160, 30)
	label.StudsOffsetWorldSpace = Vector3.new(0, 5, 0)
	label.MaxDistance = 80
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.Font = Enum.Font.GothamBold
	text.TextScaled = true
	text.TextColor3 = Color3.new(1, 1, 1)
	text.TextStrokeTransparency = 0.4
	text.Text = name
	text.Parent = label
	label.Parent = p
	p.Parent = folder
	return p
end

function Seeds.setEventMultiplier(m: number)
	eventMultiplier = m
end

function Seeds.init()
	Net.on("ClaimSeed", function(id)
		return type(id) == "string" and #id <= 32
	end, claim)
	Net.on("HomeAction", function(action, arg)
		return type(action) == "string"
			and #action <= 16
			and (
				arg == nil
				or (type(arg) == "string" and #arg <= 32)
				or (type(arg) == "number" and arg == arg)
			)
	end, onHomeAction)
	Sync.register("seeds", function(player)
		local data = PlayerData.get(player)
		if not data then
			return nil
		end
		local now = os.time()
		local banked = {}
		for _, rec in data.seeds.banked do
			table.insert(banked, { id = rec.id, speciesId = rec.speciesId })
		end
		local slots = {}
		for i = 1, SeedConfig.HatcherySlots do
			local s = data.hatchery.slots[tostring(i)]
			if s then
				local left = if s.done
					then 0
					else math.max(0, (s.required - s.progress) / eventMultiplier - (now - s.updatedAt))
				slots[i] = { speciesId = s.speciesId, done = s.done, left = left, required = s.required }
			else
				slots[i] = false
			end
		end
		local creatures = {}
		for id, c in data.creatures do
			table.insert(creatures, { id = id, s = c.s, r = c.r, m = c.m, l = c.l, g = c.g, t = c.t })
		end
		return {
			carried = carriedOf(player),
			reserved = reserved[player] or false,
			banked = banked,
			slots = slots,
			creatures = creatures,
			capacity = SeedConfig.CarryCapacity,
			odds = RarityConfig.BiomeHatchOdds.EnchantedForest,
			tiers = RarityConfig.Tiers,
			eventMultiplier = eventMultiplier,
		}
	end)
end

function Seeds.start()
	stations.vault =
		station("Seed Vault", Vector3.new(160, 0, -24), Color3.fromRGB(120, 200, 255), "Open", "vault")
	stations.hatchery =
		station("Hatchery", Vector3.new(160, 0, 24), Color3.fromRGB(255, 190, 110), "Open", "hatchery")
	Creatures.Defeated:Connect(onDefeated)
	Players.PlayerRemoving:Connect(function(player)
		destroyUnbanked(player, "left")
		carried[player] = nil
		reserved[player] = nil
	end)
	local function hookDeath(player: Player)
		player.CharacterAdded:Connect(function(char)
			local hum = char:WaitForChild("Humanoid") :: Humanoid
			hum.Died:Once(function()
				destroyUnbanked(player, "died")
			end)
		end)
	end
	Players.PlayerAdded:Connect(hookDeath)
	for _, p in Players:GetPlayers() do
		hookDeath(p)
	end
	PlayerData.Loaded:Connect(function(player, data)
		-- offline time counts toward hatching
		local now = os.time()
		for _, s in data.hatchery.slots do
			if s and not s.updatedAt then
				s.updatedAt = now
			end
		end
	end)
	while true do
		task.wait(1)
		local nowClock = os.clock()
		for id, d in drops do
			if nowClock > d.expires then
				drops[id] = nil
				if d.owner.Parent == Players then
					event(d.owner, { t = "expired", id = id })
				end
			end
		end
		for _, player in Players:GetPlayers() do
			local data = PlayerData.get(player)
			if data then
				tickHatchery(player, data)
			end
		end
	end
end

return Seeds
