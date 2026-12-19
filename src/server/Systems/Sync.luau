--!strict
-- Sends each player a snapshot of their own state (class, stats, weapons, seeds, hatchery, creatures).
-- Systems register a section; any change calls Sync.push(player). Clients only display it.

local Net = require(game:GetService("ReplicatedStorage").Shared.Net.Net)

local Sync = {}
local sections: { [string]: (Player) -> any } = {}
local pending: { [Player]: boolean } = {}

function Sync.register(name: string, fn: (Player) -> any)
	sections[name] = fn
end

-- Coalesces several pushes in one frame into one snapshot.
function Sync.push(player: Player)
	if pending[player] then
		return
	end
	pending[player] = true
	task.defer(function()
		pending[player] = nil
		if player.Parent == nil then
			return
		end
		local snap = {}
		for name, fn in sections do
			local ok, v = pcall(fn, player)
			if ok then
				snap[name] = v
			else
				warn(`[Sync] {name}: {v}`)
			end
		end
		Net.fireClient("StateSnapshot", player, snap)
	end)
end

return Sync
