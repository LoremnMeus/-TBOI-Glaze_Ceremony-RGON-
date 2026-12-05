-- Spore fog sources: pedestal; pickup queue; full-charge active slot.
local config = require("Qing_Remaster_scripts.items.minimal_mushroom.config")
local fog_visual = require("Qing_Remaster_scripts.items.minimal_mushroom.fog_visual")

local M = {}

local last_sources = {}
local last_player_conc = {}
local last_in_fog = {}

function M.clear_all()
	last_sources = {}
	last_player_conc = {}
	last_in_fog = {}
	fog_visual.clear()
end

function M.count()
	return 0
end

function M.visual_count()
	return fog_visual.count()
end

function M.source_count()
	return #last_sources
end

function M.get_player_concentration(player)
	if not player then return 0 end
	local idx = player:GetData().__Index
	if idx == nil then return 0 end
	return last_player_conc[idx] or 0
end

function M.player_in_fog(player)
	if not player then return false end
	local idx = player:GetData().__Index
	if idx == nil then return false end
	return last_in_fog[idx] == true
end

local function slot_fully_charged(player, slot)
	if not player or slot == nil then return false end
	-- NeedsCharge == false means the bar is full (works with Battery double bar).
	if player.NeedsCharge and not player:NeedsCharge(slot) then
		return true
	end
	return false
end

-- True if this player holds Minimal Mushroom in any active slot that is full.
function M.player_is_full_charge_source(player, item_id)
	if not player or not item_id or item_id < 0 then return false end
	local max_slot = ActiveSlot.SLOT_POCKET2 or ActiveSlot.SLOT_POCKET
	for slot = ActiveSlot.SLOT_PRIMARY, max_slot do
		if player:GetActiveItem(slot) == item_id and slot_fully_charged(player, slot) then
			return true
		end
	end
	return false
end

-- Pickup animation: item left pedestal, not yet in an active slot.
function M.player_has_queued_mushroom(player, item_id)
	if not player or not item_id or item_id < 0 then return false end
	if not player.IsItemQueueEmpty or player:IsItemQueueEmpty() then
		return false
	end
	local queued = player.QueuedItem
	local info = queued and queued.Item
	if not info then return false end
	if info.Type == ItemType.ITEM_TRINKET then return false end
	return tonumber(info.ID) == item_id
end

function M.player_is_spore_source(player, item_id)
	return M.player_is_full_charge_source(player, item_id)
		or M.player_has_queued_mushroom(player, item_id)
end

function M.any_queued_mushroom(item_id)
	if not item_id or item_id < 0 then return false end
	for i = 0, Game():GetNumPlayers() - 1 do
		local player = Isaac.GetPlayer(i)
		if player and M.player_has_queued_mushroom(player, item_id) then
			return true
		end
	end
	return false
end

local function collect_sources(item_id)
	local sources = {}
	local pedestals = Isaac.FindByType(EntityType.ENTITY_PICKUP, PickupVariant.PICKUP_COLLECTIBLE, item_id)
	for _, ped in ipairs(pedestals) do
		if ped and ped:Exists() and ped.SubType == item_id then
			sources[#sources + 1] = {
				key = "ped:" .. tostring(GetPtrHash(ped)),
				position = ped.Position,
				radius = config.FOG.pedestal_radius,
				kind = "pedestal",
			}
		end
	end

	local seen_player = {}
	for i = 0, Game():GetNumPlayers() - 1 do
		local player = Isaac.GetPlayer(i)
		if player and player:Exists() and M.player_is_spore_source(player, item_id) then
			local idx = player:GetData().__Index or i
			local key = "pl:" .. tostring(idx)
			if not seen_player[key] then
				seen_player[key] = true
				local kind = "holder"
				if M.player_has_queued_mushroom(player, item_id)
					and not M.player_is_full_charge_source(player, item_id) then
					kind = "queue"
				end
				sources[#sources + 1] = {
					key = key,
					position = player.Position,
					radius = config.FOG.holder_radius,
					kind = kind,
					owner_index = idx,
				}
			end
		end
	end
	return sources
end

local function concentration_at(pos, sources)
	local c = 0
	for _, src in ipairs(sources) do
		local dist = pos:Distance(src.position)
		local strength = math.max(0, 1 - dist / src.radius)
		c = c + strength
	end
	return c
end

-- Update fog visuals; returns map of player_index -> true if in fog.
function M.update(item_id)
	local sources = collect_sources(item_id)
	last_sources = sources
	fog_visual.emit_from_sources(sources)
	fog_visual.update()

	last_player_conc = {}
	last_in_fog = {}
	local in_fog_keys = {}

	for i = 0, Game():GetNumPlayers() - 1 do
		local player = Isaac.GetPlayer(i)
		if player and player:Exists() and not player:IsDead() then
			local idx = player:GetData().__Index
			if idx ~= nil then
				local conc = concentration_at(player.Position, sources)
				last_player_conc[idx] = conc
				local in_fog = conc > 0
				last_in_fog[idx] = in_fog
				if in_fog then
					in_fog_keys[idx] = true
				end
			end
		end
	end
	return in_fog_keys
end

function M.render()
	fog_visual.render()
end

return M
