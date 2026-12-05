local config = require("Qing_Remaster_scripts.items.minimal_mushroom.config")
local scale_progress = require("Qing_Remaster_scripts.items.minimal_mushroom.scale_progress")
local spores = require("Qing_Remaster_scripts.items.minimal_mushroom.spores")
local entity_ai = require("Qing_Remaster_scripts.items.minimal_mushroom.entity_ai")
local population = require("Qing_Remaster_scripts.items.minimal_mushroom.population")
local scale_transition = require("Qing_Remaster_scripts.items.minimal_mushroom.scale_transition")
local transition_visual = require("Qing_Remaster_scripts.items.minimal_mushroom.transition_visual")

local M = {}

local cache_evals_sec = 0
local cache_evals_acc = 0
local cache_evals_frame = 0
local ai_rng = nil
local ai_rng_room = nil

local function any_holder(item_id)
	for i = 0, Game():GetNumPlayers() - 1 do
		local p = Isaac.GetPlayer(i)
		if p and p:HasCollectible(item_id) then
			return p
		end
	end
	return nil
end

local function any_pedestal(item_id)
	local list = Isaac.FindByType(EntityType.ENTITY_PICKUP, PickupVariant.PICKUP_COLLECTIBLE, item_id)
	return list and #list > 0
end

local function eval_size(player)
	if not player then return end
	player:AddCacheFlags(CacheFlag.CACHE_SIZE)
	player:EvaluateItems()
	scale_progress.note_cache_eval()
	cache_evals_acc = cache_evals_acc + 1
end

local function player_by_index(idx)
	for i = 0, Game():GetNumPlayers() - 1 do
		local p = Isaac.GetPlayer(i)
		if p and p:GetData().__Index == idx then
			return p
		end
	end
	return nil
end

local function room_token()
	local level = Game():GetLevel()
	local desc = level:GetCurrentRoomDesc()
	if not desc then return "nil" end
	return tostring(level:GetStage()) .. ":" .. tostring(desc.ListIndex)
end

local function get_ai_rng()
	local token = room_token()
	if not ai_rng or ai_rng_room ~= token then
		ai_rng = population.make_rng()
		ai_rng_room = token
	end
	return ai_rng
end

function M.should_run(item_id)
	return scale_progress.get_world_scale() > 0
		or any_holder(item_id) ~= nil
		or any_pedestal(item_id)
		or spores.any_queued_mushroom(item_id)
		or entity_ai.count() > 0
		or spores.visual_count() > 0
		or scale_progress.has_player_restore()
		or scale_progress.any_player_shrunk()
		or scale_transition.should_keep_running()
		or transition_visual.has_any()
end

function M.on_new_room(item_id)
	-- Drop presentation; permanent world_scale already committed. Room ecology refills via ensure.
	scale_transition.force_release({ skip_spawn = true })
	spores.clear_all()
	population.on_new_room()
	ai_rng = nil
	ai_rng_room = nil
end

function M.on_rewind()
	scale_transition.force_release({ skip_spawn = true, keep_probe = false })
	scale_progress.clear_runtime()
	spores.clear_all()
	entity_ai.clear_registry_only()
	ai_rng = nil
	ai_rng_room = nil
	local n = entity_ai.rebind_room_entities()
	if n > 0 then
		population.mark_seeded()
		entity_ai.reconcile_to_world_scale(scale_progress.get_world_scale())
	end
	for i = 0, Game():GetNumPlayers() - 1 do
		local p = Isaac.GetPlayer(i)
		if p then eval_size(p) end
	end
end

function M.on_game_exit()
	scale_transition.force_release({ skip_spawn = true, keep_probe = false })
	spores.clear_all()
	entity_ai.clear_registry_only()
	scale_progress.clear_runtime()
	ai_rng = nil
	ai_rng_room = nil
end

function M.update(item_id)
	scale_progress.reset_frame_stats()

	local size_dirty = {}

	scale_transition.update()
	if scale_transition.is_active() then
		-- Transition owns size evals inside its update.
	end

	local in_fog_keys = spores.update(item_id)
	local exposure_dirty = scale_progress.update_exposure(in_fog_keys)
	for idx, _ in pairs(exposure_dirty) do
		local p = player_by_index(idx)
		if p then size_dirty[idx] = p end
	end

	local restore_dirty = scale_progress.update_player_restores()
	for idx, _ in pairs(restore_dirty) do
		local p = player_by_index(idx)
		if p then size_dirty[idx] = p end
	end

	for _, player in pairs(size_dirty) do
		eval_size(player)
	end

	cache_evals_frame = cache_evals_frame + 1
	if cache_evals_frame >= 30 then
		cache_evals_sec = cache_evals_acc
		cache_evals_acc = 0
		cache_evals_frame = 0
	end

	local world = scale_progress.get_world_scale()
	if world > 0 or entity_ai.count() > 0 then
		local rng = get_ai_rng()
		local holder = any_holder(item_id)
		local owner_index = holder and holder:GetData().__Index or nil
		if world > 0 then
			population.ensure_room_population(rng, owner_index, false)
		end
		entity_ai.update_all(rng)
	end
end

function M.render()
	spores.render()
end

-- HC-style: draw inside Qing_Minimal_Zoom GET_SHADER_PARAMS (read-only; no timeline).
function M.render_zoom_shader_layer()
	local auxi = require("Qing_Remaster_scripts.auxiliary.functions")
	if auxi.shader_effect_idle and auxi.shader_effect_idle() then
		return
	end
	if auxi.is_pause_menu_open and auxi.is_pause_menu_open() then
		return
	end
	if not scale_transition.is_active() and not transition_visual.has_any() then
		return
	end
	scale_transition.render_visual_layer()
end

function M.use_item(player, item_id)
	if not player then return end
	scale_transition.start(player, item_id, { presentation_only = false })
end

function M.get_shader_params()
	return scale_transition.get_shader_params()
end

function M.debug_status(item_id)
	local roles = entity_ai.count_by_role()
	local p0 = Isaac.GetPlayer(0)
	local mul = scale_progress.get_size_multiplier(p0)
	local enums = require("Qing_Remaster_scripts.core.enums")
	item_id = item_id or enums.Items.Minimal_Mushroom
	local fx = scale_transition.debug_status()
	return {
		world_scale = scale_progress.get_world_scale(),
		shrink = scale_progress.get_shrink_progress(p0),
		eff_shrink = scale_progress.get_effective_shrink_progress(p0),
		restore_t = scale_progress.get_restore_progress(p0),
		size_mul = mul,
		sprite_scale = p0 and p0.SpriteScale.X or 0,
		micros = entity_ai.count(),
		roles = roles,
		fog_sources = spores.source_count(),
		fog_puffs = spores.visual_count(),
		spore_effects = spores.count(),
		concentration = spores.get_player_concentration(p0),
		in_fog = spores.player_in_fog(p0),
		full_charge = p0 and item_id and spores.player_is_full_charge_source(p0, item_id) or false,
		queued = p0 and item_id and spores.player_has_queued_mushroom(p0, item_id) or false,
		cache_evals = scale_progress.frame_stats.cache_evals,
		cache_evals_sec = cache_evals_sec,
		colonies = entity_ai.count_species(config.SPECIES.COLONY),
		attaches = entity_ai.debug_attach_info(),
		fx_active = fx.active,
		fx_probe = fx.probe,
		fx_frame = fx.frame,
		fx_phase = fx.phase,
		fx_zoom = fx.zoom,
		fx_size = fx.size_mul,
		fx_size_target = fx.size_target,
		fx_size_applied = fx.size_applied,
		fx_product = fx.product,
		fx_product_applied = fx.product_applied,
		fx_product_sprite = fx.product_sprite,
		fx_s0 = fx.s0,
		fx_z_min = fx.z_min,
		fx_hold_size = fx.hold_size,
		fx_exit = fx.exit_count,
		fx_grow = fx.grow_count,
		fx_real = fx.real_logic,
		fx_advanced = fx.advanced,
		fx_paused = fx.paused,
		fx_anchor_x = fx.anchor_x,
		fx_anchor_y = fx.anchor_y,
		fx_vis_old = fx.vis_old,
		fx_vis_new = fx.vis_new,
		fx_native_micros = fx.native_micros,
		fx_game_frame = fx.game_frame,
		fx_render_frame = fx.render_frame,
	}
end

return M
