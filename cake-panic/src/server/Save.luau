--!strict
-- Saves progress to Roblox. In Studio this only works after the game is
-- published and "Enable Studio Access to API Services" is on.

local DataStoreService = game:GetService("DataStoreService")

local Save = {}

export type Data = { cash: number, branches: number, levels: { [string]: number } }

local store: DataStore?
pcall(function()
	store = DataStoreService:GetDataStore("CakePanic1")
end)

local function key(player: Player): string
	return "player_" .. player.UserId
end

-- Returns the saved data (nil for a new player) and whether loading worked.
-- If loading failed we must never save, or we would wipe their real progress.
function Save.load(player: Player): (Data?, boolean)
	if not store then
		return nil, false
	end
	for attempt = 1, 3 do
		local ok, result = pcall(function()
			return (store :: DataStore):GetAsync(key(player))
		end)
		if ok then
			return result :: Data?, true
		end
		if attempt < 3 then
			task.wait(1)
		end
	end
	return nil, false
end

function Save.save(player: Player, data: Data)
	if not store then
		return
	end
	local ok, problem = pcall(function()
		(store :: DataStore):SetAsync(key(player), data)
	end)
	if not ok then
		warn(`Could not save {player.Name}: {problem}`)
	end
end

return Save
