-- Deadwood of Stillrite / 安祭的枯木
-- Native pedestal + layered ANM2 twigs. Success → simulate_pickup(twig/fruit);
-- failure → normal Deadwood pickup + root residual at POST_PICKUP_COLLECTIBLE.

local save = require("Qing_Remaster_scripts.core.savedata")
local enums = require("Qing_Remaster_scripts.core.enums")
local auxi = require("Qing_Remaster_scripts.auxiliary.functions")
local consistance_holder = require("Qing_Remaster_scripts.others.Consistance_holder")
local collectible_holder = require("Qing_Remaster_scripts.callbacks.collectible_holder")
local option_index_holder = require("Qing_Remaster_scripts.others.Option_Index_holder")
local morph_txn = require("Qing_Remaster_scripts.others.Pickup_Morph_Transaction_holder")
local unique_holder = require("Qing_Remaster_scripts.others.Unique_holder")
local pedestal_restore = require("Qing_Remaster_scripts.auxiliary.pedestal_restore")
local topology = require("Qing_Remaster_scripts.items.deadwood.topology")

local item = {
	ToCall = {},
	myToCall = {},
	entity = enums.Items.Deadwood_of_Stillrite,
	own_key = "Item_Deadwood_of_Stillrite_",
	ANM2 = "gfx/mimics/Deadwood_of_Stillrite/deadwood.anm2",
	-- Native collectible head layer id in 005.100_collectible.anm2.
	HEAD_LAYER_ID = 1,
	-- Same icon layers as Zero Presence; keep body / shadow / altar.
	icon_layers = {"head", "sparkle", "itemshadow"},
	HOLD = {consistance = true, ignore_subtype = true},
	CONFIG = {
		MAX_TWIGS = topology.MAX_TWIGS,
		INITIAL_SUCCESS_CHANCE = 1.0,
		SUCCESS_CHANCE_DECAY = 0.05,
		-- Per-twig chance that a fruit grows when the tree is first generated.
		FRUIT_CHANCE = 0.10,
	},
	PENALTY = {
		speed = -0.15,
		tears = -0.40,
		damage = -0.75,
		range = -1.00,
		shotspeed = -0.15,
		luck = -1.00,
	},
	-- Weighted fruit pool (generation-time roll only).
	FRUIT_POOL = {
		{id = CollectibleType.COLLECTIBLE_APPLE, weigh = 90},
		{id = CollectibleType.COLLECTIBLE_ROTTEN_TOMATO, weigh = 10},
	},
	PHASE = {
		STANDING = "standing",
		EXHAUSTED = "exhausted",
		ROOT_ONLY = "root_only",
	},
}

-- Quality 0 custom Seija buff: exclude Reverie default handling.
auxi.add_to_seija(item.entity)

local sprites_by_ptr = {}
local root_sprite

local function debug_root()
	local root = save.ModConfigSettings
	local options = root and root.QingRemasterOptions
	return options and options.Debug
end

local function debug_boolean(key, default)
	local debug = debug_root()
	local value = debug and debug[key]
	if value == nil then return default end
	return value == true
end

function item.force_seija()
	return debug_boolean("DeadwoodForceSeijaEnhancement", false)
end

local function is_seija_buff(player)
	if item.force_seija() then
		return true
	end
	return auxi.should_do_Seija(player, true) == true
end

--- Seija: rematerialize each permanent held copy as a fresh full tree in the start room.
local function regrow_deadwood(player)
	if not player or not is_seija_buff(player) then
		return
	end
	local count = player:GetCollectibleNum(item.entity, true)
	if count <= 0 then
		return
	end

	local room = Game():GetRoom()
	local origin = room:GetCenterPos()
	local removed = 0

	for _ = 1, count do
		local before = player:GetCollectibleNum(item.entity, true)
		if before <= 0 then
			break
		end

		local pickup = pedestal_restore.spawn_owned_collectible(
			item.own_key,
			{
				collectible_id = item.entity,
				touched = true,
				charge = 0,
			},
			origin,
			player
		)
		if not pickup then
			break
		end

		player:RemoveCollectible(item.entity)
		local after = player:GetCollectibleNum(item.entity, true)
		if after >= before then
			pickup:Remove()
			break
		end
		removed = removed + 1
	end

	if removed > 0 then
		unique_holder.request_evaluate_items(player, CacheFlag.CACHE_ALL)
	end
end

local function game_frame()
	return Game():GetFrameCount()
end

local function twig_item_id()
	return enums.Items.Snapped_Twig
end

local function success_chance(remaining)
	local taken = item.CONFIG.MAX_TWIGS - remaining
	return item.CONFIG.INITIAL_SUCCESS_CHANCE - taken * item.CONFIG.SUCCESS_CHANCE_DECAY
end

local function roots_store()
	save.elses[item.own_key .. "roots"] = save.elses[item.own_key .. "roots"] or {}
	return save.elses[item.own_key .. "roots"]
end

local function current_room_key()
	local level = Game():GetLevel()
	local stage = level:GetStage()
	local desc = level:GetCurrentRoomDesc()
	return table.concat({
		tostring(stage),
		tostring(level:GetStageType()),
		tostring(Game():GetSeeds():GetStageSeed(stage)),
		tostring(desc.SafeGridIndex),
		tostring(desc.ListIndex),
		tostring(auxi.GetDimension(desc) or 0),
	}, ":")
end

local function roll_fruit_type(rng)
	local pool = item.FRUIT_POOL
	local total = 0
	for i = 1, #pool do
		total = total + (pool[i].weigh or 0)
	end
	if total <= 0 then
		return CollectibleType.COLLECTIBLE_APPLE
	end
	local roll = rng:RandomFloat() * total
	local acc = 0
	for i = 1, #pool do
		acc = acc + (pool[i].weigh or 0)
		if roll < acc then
			return pool[i].id
		end
	end
	return pool[#pool].id
end

--- Generate fruit_by_twig once at tree birth. Keys are string twig ids for save safety.
local function generate_fruits(rng, twig_mask)
	local result = {}
	if not rng then return result end
	for id = 1, topology.MAX_TWIGS do
		if topology.has_twig(twig_mask, id) then
			if rng:RandomFloat() < item.CONFIG.FRUIT_CHANCE then
				result[tostring(id)] = roll_fruit_type(rng)
			end
		end
	end
	return result
end

local function clone_fruit_map(src)
	local out = {}
	if type(src) ~= "table" then
		return out
	end
	for k, v in pairs(src) do
		local id = math.floor(tonumber(v) or 0)
		if id > 0 then
			out[tostring(k)] = id
		end
	end
	return out
end

local function default_state(pickup)
	local mask = topology.FULL_MASK
	local rng = pickup and pickup.GetDropRNG and pickup:GetDropRNG() or nil
	return {
		twig_mask = mask,
		phase = item.PHASE.STANDING,
		purchase_committed = false,
		fruit_by_twig = generate_fruits(rng, mask),
	}
end

local function bag_of(pickup)
	local data = pickup and pickup:GetData()
	if not data then return nil end
	data._Data = data._Data or {}
	return data._Data[item.own_key]
end

--- nil fruit_by_twig = legacy / uninitialized; {} = intentionally fruitless.
local function migrate_fruits_if_needed(pickup, bag)
	if type(bag) ~= "table" then return end
	if type(bag.fruit_by_twig) == "table" then return end
	local rng = pickup and pickup.GetDropRNG and pickup:GetDropRNG() or nil
	bag.fruit_by_twig = generate_fruits(rng, bag.twig_mask or topology.FULL_MASK)
	consistance_holder.try_hold_entity(pickup, item.own_key, item.HOLD)
end

local function ensure_state(pickup)
	if not pickup then return nil end
	local subtype = pickup.SubType or 0
	local data = pickup:GetData()
	data._Data = data._Data or {}

	if subtype == item.entity then
		if consistance_holder.try_check_entity(pickup, item.own_key, false, item.HOLD) then
			local bag = data._Data[item.own_key]
			if type(bag) == "table" and type(bag.twig_mask) == "number" then
				migrate_fruits_if_needed(pickup, bag)
				return bag
			end
		end
		local bag = default_state(pickup)
		data._Data[item.own_key] = bag
		consistance_holder.try_hold_entity(pickup, item.own_key, item.HOLD)
		return bag
	end

	-- Empty pedestal may keep ROOT_ONLY after the tree body is taken.
	if subtype == 0 then
		if consistance_holder.try_check_entity(pickup, item.own_key, false, item.HOLD) then
			local bag = data._Data[item.own_key]
			if type(bag) == "table" and bag.phase == item.PHASE.ROOT_ONLY then
				if type(bag.fruit_by_twig) ~= "table" then
					bag.fruit_by_twig = {}
				end
				return bag
			end
		end
	end
	return nil
end

local function persist_state(pickup)
	if not pickup then return end
	consistance_holder.try_hold_entity(pickup, item.own_key, item.HOLD)
end

local function get_layer(sprite, name_or_id)
	if not sprite or not sprite.GetLayer then return nil end
	local ok, layer = pcall(function()
		return sprite:GetLayer(name_or_id)
	end)
	if ok then return layer end
	return nil
end

local function set_layer_visible(sprite, name_or_id, visible)
	local layer = get_layer(sprite, name_or_id)
	if layer and layer.SetVisible then
		layer:SetVisible(visible == true)
	end
end

--- Zero Presence style: Color alpha + Visible, held for the pedestal lifetime.
local function set_icon_alpha(sprite, alpha)
	if not sprite then return end
	local a = math.max(0, math.min(1, tonumber(alpha) or 0))
	local color = Color(1, 1, 1, a, 0, 0, 0)
	for _, name in ipairs(item.icon_layers) do
		local layer = get_layer(sprite, name)
		if layer and layer.SetColor then
			layer:SetColor(color)
			if layer.SetVisible then
				layer:SetVisible(a > 0.01)
			end
		end
	end
end

local function should_hide_native_icon(pickup)
	if not pickup then return false end
	local subtype = pickup.SubType or 0
	if subtype == item.entity then
		return ensure_state(pickup) ~= nil
	end
	if subtype == 0 then
		local state = ensure_state(pickup)
		return state ~= nil and state.phase == item.PHASE.ROOT_ONLY
	end
	return false
end

local function maintain_icon_hide(pickup)
	if should_hide_native_icon(pickup) then
		set_icon_alpha(pickup:GetSprite(), 0)
	end
end

local function apply_tree_visibility(sprite, state)
	if not sprite or not state then return end
	local phase = state.phase
	local show_body = phase == item.PHASE.STANDING or phase == item.PHASE.EXHAUSTED
	set_layer_visible(sprite, "root", true)
	set_layer_visible(sprite, "body", show_body)
	local mask = state.twig_mask or 0
	local fruits = state.fruit_by_twig or {}
	for id = 1, topology.MAX_TWIGS do
		local show_twig = show_body and topology.has_twig(mask, id)
		local show_fruit = show_twig and fruits[tostring(id)] ~= nil
		set_layer_visible(sprite, string.format("twig_%02d", id), show_twig)
		set_layer_visible(sprite, string.format("fruit_%02d", id), show_fruit)
	end
end

local function tree_sprite_for(pickup)
	local ptr = GetPtrHash(pickup)
	local sp = sprites_by_ptr[ptr]
	if sp then return sp end
	sp = Sprite()
	sp:Load(item.ANM2, true)
	sp:Play("Idle", true)
	sp:SetFrame(0)
	sprites_by_ptr[ptr] = sp
	return sp
end

local function get_root_sprite()
	if root_sprite then return root_sprite end
	root_sprite = Sprite()
	root_sprite:Load(item.ANM2, true)
	root_sprite:Play("Idle", true)
	root_sprite:SetFrame(0)
	set_layer_visible(root_sprite, "root", true)
	set_layer_visible(root_sprite, "body", false)
	for id = 1, topology.MAX_TWIGS do
		set_layer_visible(root_sprite, string.format("twig_%02d", id), false)
		set_layer_visible(root_sprite, string.format("fruit_%02d", id), false)
	end
	return root_sprite
end

--- Align Deadwood pivot (32,48) to native head-layer icon center.
local function head_local_anchor(pickup)
	local sprite = pickup and pickup:GetSprite()
	if not sprite or not sprite.GetLayerFrameData then
		return Vector.Zero
	end
	local ok, frame = pcall(function()
		return sprite:GetLayerFrameData(item.HEAD_LAYER_ID)
	end)
	if not ok or not frame then
		return Vector.Zero
	end
	local frame_pos = (frame.GetPos and frame:GetPos()) or Vector.Zero
	local pivot = (frame.GetPivot and frame:GetPivot()) or Vector(16, 32)
	local w = (frame.GetWidth and frame:GetWidth()) or 32
	local h = (frame.GetHeight and frame:GetHeight()) or 32
	local scale = (frame.GetScale and frame:GetScale()) or Vector(1, 1)
	local sx = scale.X or 1
	local sy = scale.Y or 1
	-- ANM2 editor uses percent (100); baked RGON values are usually unit scale.
	if math.abs(sx) > 8 then sx = sx / 100 end
	if math.abs(sy) > 8 then sy = sy / 100 end
	local icon_center = Vector(w * 0.5, h * 0.5)
	local off = icon_center - pivot
	local local_anchor = frame_pos + Vector(off.X * sx, off.Y * sy)
	if sprite.FlipX then
		local_anchor = Vector(-local_anchor.X, local_anchor.Y)
	end
	return local_anchor
end

local function tree_render_pos(pickup, callback_offset, local_anchor)
	return Isaac.WorldToRenderPosition(
		pickup.Position + (pickup.PositionOffset or Vector.Zero)
	)
		+ (callback_offset or Vector.Zero)
		+ (pickup.SpriteOffset or Vector.Zero)
		+ (local_anchor or head_local_anchor(pickup))
end

local function render_tree_at(pickup, offset, state)
	local sp = tree_sprite_for(pickup)
	apply_tree_visibility(sp, state)
	sp:Render(tree_render_pos(pickup, offset))
end

local function render_root_only_at(pickup, offset, local_anchor)
	local sp = get_root_sprite()
	sp:Render(tree_render_pos(pickup, offset, local_anchor))
end

local function has_orphan_root(generation_id, room_key)
	if generation_id == nil then return false end
	local list = roots_store()[room_key or current_room_key()]
	if not list then return false end
	for i = 1, #list do
		local row = list[i]
		if row and row.generation_id == generation_id then
			return true
		end
	end
	return false
end

local function add_orphan_root(pending)
	if not pending then return false end
	local key = pending.room_key or current_room_key()
	if pending.generation_id ~= nil and has_orphan_root(pending.generation_id, key) then
		return false
	end
	local store = roots_store()
	store[key] = store[key] or {}
	local list = store[key]
	list[#list + 1] = {
		generation_id = pending.generation_id,
		x = pending.x,
		y = pending.y,
		local_ax = pending.local_ax or 0,
		local_ay = pending.local_ay or 0,
	}
	return true
end

local function attach_root_only_to_pedestal(pickup, pending)
	if not pickup or not pickup.Exists or not pickup:Exists() then
		return false
	end
	local data = pickup:GetData()
	data._Data = data._Data or {}
	data._Data[item.own_key] = {
		twig_mask = 0,
		phase = item.PHASE.ROOT_ONLY,
		purchase_committed = true,
		fruit_by_twig = {},
		generation_id = pending and pending.generation_id,
		local_ax = pending and pending.local_ax,
		local_ay = pending and pending.local_ay,
	}
	consistance_holder.try_hold_entity(pickup, item.own_key, item.HOLD)
	return true
end

local function snapshot_pending_root(pickup)
	local gen = unique_holder.resolve_generation(pickup)
	local anchor = head_local_anchor(pickup)
	return {
		generation_id = gen and gen.id or nil,
		room_key = current_room_key(),
		x = pickup.Position.X,
		y = pickup.Position.Y,
		local_ax = anchor.X,
		local_ay = anchor.Y,
		frame = game_frame(),
	}
end

local function settle_root_from_pending(player, source_context, allow_untrusted)
	local d = player and player:GetData()
	if not d then return false end
	local pending = d[item.own_key .. "pending_root"]
	if type(pending) ~= "table" then
		return false
	end

	local source = collectible_holder.get_acquisition_source(source_context)
	if source then
		if pending.generation_id ~= nil
			and source.generation_id ~= nil
			and pending.generation_id ~= source.generation_id
		then
			return false
		end
	elseif not allow_untrusted then
		return false
	end

	-- Consume before side effects so retries stay idempotent.
	d[item.own_key .. "pending_root"] = nil

	local live = collectible_holder.get_live_source_pedestal(source_context)
	if live and live.Exists and live:Exists() then
		local pickup = live.ToPickup and live:ToPickup() or live
		if pickup and (pickup.SubType or 0) == 0 then
			if attach_root_only_to_pedestal(pickup, pending) then
				return true
			end
		end
	end

	add_orphan_root(pending)
	return true
end

local function pick_available_twig(state, rng)
	local avail = topology.get_available_twigs(state.twig_mask)
	if #avail == 0 then return nil end
	local idx = rng:RandomInt(#avail) + 1
	return avail[idx]
end

local function reward_for_twig(state, twig_id)
	local fruits = state.fruit_by_twig or {}
	local fruit_id = fruits[tostring(twig_id)]
	if fruit_id then
		return fruit_id
	end
	return twig_item_id()
end

local function commit_purchase_once(pickup, player, state)
	if state.purchase_committed then
		return true
	end
	local price = pickup.Price or 0
	if price ~= 0 and price ~= PickupPrice.PRICE_FREE then
		if not auxi.can_afford_pickup(player, pickup) then
			return false
		end
		auxi.buy_a_pickup(pickup, player, {NoAnim = true, no_remove = true})
		pickup.Price = 0
	end
	if (pickup.OptionsPickupIndex or 0) ~= 0 then
		option_index_holder.commit_selection(pickup, player, {
			remove_siblings = true,
			skip_will_collect = true,
		})
	end
	state.purchase_committed = true
	persist_state(pickup)
	return true
end

local function handoff_native_deadwood_pickup(pickup, player)
	-- Allow native Deadwood pickup; root settles on POST_PICKUP_COLLECTIBLE.
	player:GetData()[item.own_key .. "pending_root"] = snapshot_pending_root(pickup)
	-- Restore icon before the engine copies the pickup sprite into the hold anim.
	set_icon_alpha(pickup:GetSprite(), 1)
	return nil
end

local function try_fold(pickup, player)
	local state = ensure_state(pickup)
	if not state then
		return true
	end

	-- Twigs exhausted: next interact picks up the Deadwood itself (all-stats-down).
	if state.phase == item.PHASE.EXHAUSTED then
		return handoff_native_deadwood_pickup(pickup, player)
	end

	if state.phase ~= item.PHASE.STANDING then
		return true
	end

	local remaining = topology.count_twigs(state.twig_mask)
	if remaining <= 0 then
		-- Anomalous STANDING with no twigs: become EXHAUSTED and keep the trunk.
		state.phase = item.PHASE.EXHAUSTED
		persist_state(pickup)
		return true
	end

	local rng = player:GetCollectibleRNG(item.entity)
	local chance = success_chance(remaining)
	if rng:RandomFloat() >= chance then
		return handoff_native_deadwood_pickup(pickup, player)
	end

	if not commit_purchase_once(pickup, player, state) then
		return true
	end

	local twig_id = pick_available_twig(state, rng)
	if not twig_id then
		-- Still have twigs but no legal tip: do not clear the tree.
		return true
	end

	state.fruit_by_twig = state.fruit_by_twig or {}
	local key = tostring(twig_id)
	local reward = reward_for_twig(state, twig_id)
	state.twig_mask = topology.remove_twig(state.twig_mask, twig_id)
	state.fruit_by_twig[key] = nil
	remaining = topology.count_twigs(state.twig_mask)
	if remaining <= 0 then
		state.phase = item.PHASE.EXHAUSTED
	end
	persist_state(pickup)

	collectible_holder.simulate_pickup(player, reward, {
		touched = false,
		first_time = true,
		pickup = pickup,
	})

	return true
end

table.insert(item.ToCall, #item.ToCall + 1, {
	CallBack = ModCallbacks.MC_POST_PICKUP_INIT,
	params = PickupVariant.PICKUP_COLLECTIBLE,
	Function = function(_, pickup)
		if pickup.SubType ~= item.entity then return end
		ensure_state(pickup)
		maintain_icon_hide(pickup)
	end,
})

table.insert(item.ToCall, #item.ToCall + 1, {
	CallBack = ModCallbacks.MC_POST_PICKUP_UPDATE,
	params = PickupVariant.PICKUP_COLLECTIBLE,
	Function = function(_, pickup)
		if pickup.SubType == item.entity or pickup.SubType == 0 then
			maintain_icon_hide(pickup)
		end
	end,
})

table.insert(item.ToCall, #item.ToCall + 1, {
	CallBack = ModCallbacks.MC_POST_PICKUP_RENDER,
	params = PickupVariant.PICKUP_COLLECTIBLE,
	Function = function(_, pickup, offset)
		maintain_icon_hide(pickup)
		if pickup.SubType == item.entity then
			local state = ensure_state(pickup)
			if state then
				render_tree_at(pickup, offset, state)
			end
		elseif pickup.SubType == 0 then
			local state = ensure_state(pickup)
			if state and state.phase == item.PHASE.ROOT_ONLY then
				local anchor = nil
				if type(state.local_ax) == "number" and type(state.local_ay) == "number" then
					-- Prefer live head frame when Empty still exposes it; else frozen snapshot.
					local live = head_local_anchor(pickup)
					if live.X ~= 0 or live.Y ~= 0 then
						anchor = live
					else
						anchor = Vector(state.local_ax, state.local_ay)
					end
				end
				render_root_only_at(pickup, offset, anchor)
			end
		end
	end,
})

table.insert(item.ToCall, #item.ToCall + 1, {
	CallBack = ModCallbacks.MC_PRE_PICKUP_COLLISION,
	params = PickupVariant.PICKUP_COLLECTIBLE,
	priority = -80,
	Function = function(_, pickup, collider)
		if not pickup or pickup.SubType ~= item.entity then return end
		local player = collider and collider.ToPlayer and collider:ToPlayer()
		if not player then return end
		if not auxi.will_pick_up(player, pickup) then return end
		local state = ensure_state(pickup)
		if not state then
			return true
		end
		if state.phase ~= item.PHASE.STANDING and state.phase ~= item.PHASE.EXHAUSTED then
			return true
		end
		return try_fold(pickup, player)
	end,
})

table.insert(item.myToCall, #item.myToCall + 1, {
	CallBack = enums.Callbacks.POST_PICKUP_COLLECTIBLE,
	params = item.entity,
	Function = function(_, player, _id, _touched, _ent, source_context)
		settle_root_from_pending(player, source_context, false)
	end,
})

table.insert(item.myToCall, #item.myToCall + 1, {
	CallBack = enums.Callbacks.POST_GAIN_COLLECTIBLE,
	params = item.entity,
	Function = function(_, player, _id, _cnt, _touched, _prev, _from_direct, gain_context)
		-- Idempotent fallback if queue event missed; same generation matching.
		settle_root_from_pending(player, gain_context, false)
		player:AddCacheFlags(CacheFlag.CACHE_ALL)
		player:GetData().should_evaluate_on_update_once = true
	end,
})

table.insert(item.ToCall, #item.ToCall + 1, {
	CallBack = ModCallbacks.MC_EVALUATE_CACHE,
	params = nil,
	Function = function(_, player, cacheFlag)
		local n = player:GetCollectibleNum(item.entity)
		if n <= 0 then return end
		local p = item.PENALTY
		if cacheFlag == CacheFlag.CACHE_SPEED then
			player.MoveSpeed = player.MoveSpeed + p.speed * n
		end
		if cacheFlag == CacheFlag.CACHE_FIREDELAY then
			player.MaxFireDelay = auxi.TearsUp(
				player.MaxFireDelay,
				auxi.get_mxdelay_multiplier(player) * p.tears * n
			)
		end
		if cacheFlag == CacheFlag.CACHE_DAMAGE then
			player.Damage = player.Damage + auxi.get_damage_multiplier(player) * p.damage * n
		end
		if cacheFlag == CacheFlag.CACHE_RANGE then
			player.TearRange = player.TearRange + p.range * 40 * n
		end
		if cacheFlag == CacheFlag.CACHE_SHOTSPEED then
			player.ShotSpeed = player.ShotSpeed + p.shotspeed * n
		end
		if cacheFlag == CacheFlag.CACHE_LUCK then
			player.Luck = player.Luck + p.luck * n
		end
	end,
})

-- RGON: Continue sets PostLevelInitFinished=false; only rematerialize on real floor entry.
table.insert(item.ToCall, #item.ToCall + 1, {
	CallBack = ModCallbacks.MC_POST_PLAYER_NEW_LEVEL,
	params = nil,
	Function = function(_, player, _from_player_update, post_level_init_finished)
		if post_level_init_finished == false then
			return
		end
		regrow_deadwood(player)
	end,
})

-- Orphan roots only: shop / devil pedestals removed with the collectible.
table.insert(item.ToCall, #item.ToCall + 1, {
	CallBack = ModCallbacks.MC_POST_RENDER,
	params = nil,
	Function = function()
		local list = roots_store()[current_room_key()]
		if not list or #list == 0 then return end
		local sp = get_root_sprite()
		for i = 1, #list do
			local row = list[i]
			if row and row.x and row.y then
				local pos = Isaac.WorldToRenderPosition(Vector(row.x, row.y))
					+ Vector(row.local_ax or 0, row.local_ay or 0)
				sp:Render(pos)
			end
		end
	end,
})

table.insert(item.myToCall, #item.myToCall + 1, {
	CallBack = enums.Callbacks.PRE_GAME_STARTED,
	params = nil,
	Function = function(_, continue)
		if not continue then
			save.elses[item.own_key .. "roots"] = {}
		end
		save.elses[item.own_key .. "roots"] = save.elses[item.own_key .. "roots"] or {}
		sprites_by_ptr = {}
		root_sprite = nil
	end,
})

table.insert(item.myToCall, #item.myToCall + 1, {
	CallBack = enums.Callbacks.POST_REWIND,
	params = nil,
	Function = function()
		sprites_by_ptr = {}
		root_sprite = nil
	end,
})

table.insert(item.ToCall, #item.ToCall + 1, {
	CallBack = ModCallbacks.MC_POST_NEW_ROOM,
	params = nil,
	Function = function()
		sprites_by_ptr = {}
	end,
})

morph_txn.register(item.own_key, {
	priority = -50,
	match_pre = function(pickup)
		return pickup
			and pickup.Variant == PickupVariant.PICKUP_COLLECTIBLE
			and pickup.SubType == item.entity
	end,
	capture = function(pickup)
		local bag = bag_of(pickup) or ensure_state(pickup)
		return {
			twig_mask = bag and bag.twig_mask,
			phase = bag and bag.phase,
			purchase_committed = bag and bag.purchase_committed == true,
			fruit_by_twig = clone_fruit_map(bag and bag.fruit_by_twig),
		}
	end,
	on_post = function(txn)
		local after = txn.after or {}
		if not txn.target then
			return
		end
		local pickup = txn.target
		if after.subtype ~= item.entity then
			-- Replaced away: restore native icon layers for the new collectible.
			set_icon_alpha(pickup:GetSprite(), 1)
			return
		end
		local data = pickup:GetData()
		data._Data = data._Data or {}
		local before = txn.before or {}
		local snap = txn.source_snapshot
		if before.subtype == item.entity and snap and type(snap.twig_mask) == "number" then
			local fruits = clone_fruit_map(snap.fruit_by_twig)
			-- Legacy morph snapshots without fruits: one-time generate for remaining twigs.
			if type(snap.fruit_by_twig) ~= "table" then
				local rng = pickup.GetDropRNG and pickup:GetDropRNG() or nil
				fruits = generate_fruits(rng, snap.twig_mask)
			end
			data._Data[item.own_key] = {
				twig_mask = snap.twig_mask,
				phase = snap.phase or item.PHASE.STANDING,
				purchase_committed = snap.purchase_committed == true,
				fruit_by_twig = fruits,
			}
		else
			data._Data[item.own_key] = default_state(pickup)
		end
		consistance_holder.try_hold_entity(pickup, item.own_key, item.HOLD)
		set_icon_alpha(pickup:GetSprite(), 0)
	end,
})

-- Read-only live pedestal EID: never call ensure_state / migrate / RNG here.
local function peek_standing_bag(pickup)
	if not pickup then return nil end
	if pickup.Type ~= EntityType.ENTITY_PICKUP then return nil end
	if pickup.Variant ~= PickupVariant.PICKUP_COLLECTIBLE then return nil end
	if pickup.SubType ~= item.entity then return nil end
	local bag = bag_of(pickup)
	if type(bag) ~= "table" then return nil end
	if bag.phase ~= item.PHASE.STANDING then return nil end
	if type(bag.twig_mask) ~= "number" then return nil end
	if type(bag.fruit_by_twig) ~= "table" then return nil end
	return bag
end

local function eid_live_pedestal(desc)
	if not desc or desc.ObjType ~= 5 or desc.ObjVariant ~= 100 then
		return nil
	end
	if desc.ObjSubType ~= item.entity then
		return nil
	end
	if EID and EID.InsideItemReminder then
		return nil
	end
	local ent = desc.Entity
	if not ent or not auxi.check_all_exists(ent) then
		return nil
	end
	local pickup = ent:ToPickup()
	if not pickup then
		return nil
	end
	return peek_standing_bag(pickup)
end

-- Consistance / JSON may revive collectible ids as floats; EID's GetCollectible
-- rejects non-integers ("number has no integer representation").
local function eid_collectible_markup(id)
	local n = math.floor(tonumber(id) or 0)
	if n <= 0 then
		return nil
	end
	return "{{Collectible" .. string.format("%d", n) .. "}}"
end

local function eid_reward_icons(bag)
	local twig_id = math.floor(tonumber(twig_item_id()) or 0)
	local twigs = {}
	local fruits = {}
	for id = 1, topology.MAX_TWIGS do
		if topology.has_twig(bag.twig_mask, id) then
			local reward = math.floor(tonumber(bag.fruit_by_twig[tostring(id)]) or twig_id)
			if reward <= 0 then
				reward = twig_id
			end
			if reward == twig_id then
				twigs[#twigs + 1] = reward
			else
				fruits[#fruits + 1] = reward
			end
		end
	end
	local icons = {}
	for i = 1, #twigs do
		local markup = eid_collectible_markup(twigs[i])
		if markup then
			icons[#icons + 1] = markup
		end
	end
	for i = 1, #fruits do
		local markup = eid_collectible_markup(fruits[i])
		if markup then
			icons[#icons + 1] = markup
		end
	end
	return icons
end

function item.register_eid()
	if item._eid or not EID or not EID.addDescriptionModifier then
		return
	end
	item._eid = true

	EID:addDescriptionModifier("qing_deadwood_harvest", function(desc)
		return eid_live_pedestal(desc) ~= nil
	end, function(desc)
		local bag = eid_live_pedestal(desc)
		if not bag then
			return desc
		end
		local remaining = topology.count_twigs(bag.twig_mask)
		local pct = math.floor(success_chance(remaining) * 100 + 0.5)
		local icons = eid_reward_icons(bag)
		-- Icons must stay on the same bullet as the label, separated by spaces.
		-- A lone `#...#{{CollectibleA}}{{CollectibleB}}...` line is one ASCII "word";
		-- EID then strips every "Collectible" and tonumber()s the concatenated digits,
		-- which overflows integer range ("no integer representation").
		local lang = auxi.get_EID_language()
		local lines
		if lang == "zh_cn" then
			lines = {
				"#当前采摘成功率：" .. tostring(pct) .. "%",
				"#剩余奖励：" .. table.concat(icons, " "),
			}
		else
			lines = {
				"#Harvest chance: " .. tostring(pct) .. "%",
				"#Remaining rewards: " .. table.concat(icons, " "),
			}
		end
		EID:appendToDescription(desc, table.concat(lines))
		return desc
	end)
end

item.register_eid()

return item
