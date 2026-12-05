-- Active-use world-scale FX timeline (runtime only; never writes world_scale itself
-- except via population.begin_scale_advance when real_logic).
local auxi = require("Qing_Remaster_scripts.auxiliary.functions")
local config = require("Qing_Remaster_scripts.items.minimal_mushroom.config")
local scale_progress = require("Qing_Remaster_scripts.items.minimal_mushroom.scale_progress")
local fog_visual = require("Qing_Remaster_scripts.items.minimal_mushroom.fog_visual")
local population = require("Qing_Remaster_scripts.items.minimal_mushroom.population")
local transition_visual = require("Qing_Remaster_scripts.items.minimal_mushroom.transition_visual")

local M = {}

local state = nil
-- Debug probe (independent of timeline): { zoom, center, enabled }
local probe = nil

local function fx()
	return config.SCALE_FX or {}
end

local function smoothstep(t)
	if t <= 0 then return 0 end
	if t >= 1 then return 1 end
	return t * t * (3 - 2 * t)
end

local function player_by_index(idx)
	if idx == nil then return nil end
	for i = 0, Game():GetNumPlayers() - 1 do
		local p = Isaac.GetPlayer(i)
		if p and p:GetData().__Index == idx then
			return p
		end
	end
	return nil
end

local function eval_size(player)
	if not player then return end
	player:AddCacheFlags(CacheFlag.CACHE_SIZE)
	player:EvaluateItems()
	scale_progress.note_cache_eval()
end

local function shader_screen_metrics()
	local size = auxi.GetScreenSize()
	local mult = auxi.check_screen_multi(Vector(1, 1)) * 256
	local max_u = size.X / math.max(1e-4, mult.X)
	local max_v = size.Y / math.max(1e-4, mult.Y)
	return {
		size = size,
		mult = mult,
		max_u = max_u,
		max_v = max_v,
		px_uv = 1 / math.max(1e-4, (mult.X + mult.Y) * 0.5),
	}
end

local function world_to_shader_uv(world_pos)
	local screen = Isaac.WorldToScreen(world_pos)
	local m = shader_screen_metrics()
	local u = screen.X / m.mult.X
	local v = screen.Y / m.mult.Y
	if Game():GetRoom():IsMirrorWorld() then
		local sz = m.size.X
		while sz > 256 do sz = sz / 2 end
		u = (sz / 256) - u
	end
	return u, v, m
end

local function identity_params()
	return {
		P1 = { 1, 1, 1, 0 },
		P2 = { 0.5, 0.5, 0, 0 },
	}
end

local function params_from(zoom, center_world, fog_fill)
	zoom = tonumber(zoom) or 1
	if zoom < 0.05 then zoom = 0.05 end
	if math.abs(zoom - 1) < 0.001 and (tonumber(fog_fill) or 0) < 0.01 then
		return identity_params()
	end
	local pos = center_world or Vector(0, 0)
	local u, v, m = world_to_shader_uv(pos)
	return {
		P1 = { zoom, m.max_u, m.max_v, 1 },
		P2 = { u, v, tonumber(fog_fill) or 0, m.px_uv },
	}
end

local function phase_name(frame)
	local c = fx()
	local burst_end = c.burst_end or 12
	local shrink_end = c.shrink_end or 48
	local hold_end = c.hold_end or 66
	local pull_end = c.pull_end or 108
	local restore_end = c.restore_end or 144
	if frame < 0 then return "idle" end
	if frame < burst_end then return "burst"
	elseif frame < shrink_end then return "shrink"
	elseif frame < hold_end then return "hold"
	elseif frame < pull_end then return "pull"
	elseif frame < restore_end then return "restore"
	else return "done"
	end
end

-- Multiplicative zoom; shrink/hold keep screen size = s0; pull keeps relative size;
-- restore returns relative size to 1 with zoom already at 1.
local function compute_zoom_size(frame, s0, z_min)
	local c = fx()
	local burst_end = c.burst_end or 12
	local shrink_end = c.shrink_end or 48
	local hold_end = c.hold_end or 66
	local pull_end = c.pull_end or 108
	local restore_end = c.restore_end or 144
	local hold_size = s0 / math.max(0.05, z_min)

	local zoom = 1
	local size = s0
	local fog_fill = 0

	if frame <= burst_end then
		zoom = 1
		size = s0
		fog_fill = (frame / math.max(1, burst_end)) * 0.2
	elseif frame <= shrink_end then
		local t = (frame - burst_end) / math.max(1, shrink_end - burst_end)
		t = smoothstep(t)
		zoom = z_min ^ t
		if zoom < 0.05 then zoom = 0.05 end
		size = s0 / zoom
		-- Keep fog light so the shrunken room silhouette stays readable.
		fog_fill = 0.15 + t * 0.2
	elseif frame <= hold_end then
		zoom = z_min
		size = hold_size
		fog_fill = 0.25
	elseif frame <= pull_end then
		local t = (frame - hold_end) / math.max(1, pull_end - hold_end)
		if t < 0 then t = 0 end
		if t > 1 then t = 1 end
		t = smoothstep(t)
		zoom = z_min ^ (1 - t)
		if zoom < 0.05 then zoom = 0.05 end
		size = hold_size
		fog_fill = 0.25 * (1 - t)
	else
		local t = (frame - pull_end) / math.max(1, restore_end - pull_end)
		if t < 0 then t = 0 end
		if t > 1 then t = 1 end
		t = smoothstep(t)
		zoom = 1
		size = hold_size + (1 - hold_size) * t
		fog_fill = 0
	end
	return zoom, size, fog_fill
end

local function apply_frame_visuals(st)
	local zoom, size, fog_fill = compute_zoom_size(st.frame, st.s0, st.z_min)
	st.zoom = zoom
	st.size_target = size
	st.fog_fill = fog_fill
	scale_progress.set_fx_zoom(zoom)

	-- Fixed world anchor from use moment; only reproject for scroll/mirror.
	local player = player_by_index(st.player_index)
	if player and player:Exists() then
		local applied = scale_progress.set_transition_size_mul(player, size)
		st.size_applied = applied or size
		st.size_mul = st.size_applied
		eval_size(player)
		st.sprite_scale = player.SpriteScale.X
	else
		st.size_applied = size
		st.size_mul = size
	end

	local c = fx()
	transition_visual.update({
		frame = st.frame,
		zoom = zoom,
		z_min = st.z_min,
		center_world = st.center,
		burst_end = c.burst_end or 12,
		shrink_end = c.shrink_end or 48,
		hold_end = c.hold_end or 66,
		pull_end = c.pull_end or 108,
	})
end

local function emit_burst_wave(st, player)
	if not player then return end
	local c = fx()
	fog_visual.directional_burst(player.Position, {
		per_dir = c.burst_per_dir or 12,
	})
	st.burst_waves_done = (st.burst_waves_done or 0) + 1
end

local function finish_state(opts)
	opts = opts or {}
	if not state then return end
	local st = state
	state = nil
	scale_progress.set_fx_zoom(1)

	local player = player_by_index(st.player_index)
	if player then
		scale_progress.release_transition_control(player)
		eval_size(player)
	end

	population.set_ensure_locked(false)

	if not st.spawned and not opts.skip_spawn then
		if (st.real_logic and st.advanced) or st.presentation_only then
			local rng = st.rng
			if not rng and player and st.item_id then
				rng = player:GetCollectibleRNG(st.item_id)
			end
			if transition_visual.count_new() > 0 then
				transition_visual.handoff_new_units(rng)
			elseif st.real_logic and st.advanced then
				population.spawn_transition_population(rng, st.player_index, 1)
			end
			st.spawned = true
		end
	end
	transition_visual.clear()
end

function M.is_active()
	return state ~= nil
end

function M.has_probe()
	return probe ~= nil and probe.enabled
end

function M.should_keep_running()
	return M.is_active() or M.has_probe()
end

function M.get_zoom()
	if state then return state.zoom or 1 end
	if probe and probe.enabled then return probe.zoom or 1 end
	return 1
end

function M.get_size_mul()
	if not state then return nil end
	return state.size_mul
end

function M.debug_status()
	local game_frame = Game():GetFrameCount()
	local render_frame = Isaac.GetFrameCount and Isaac.GetFrameCount() or game_frame
	if not state and not (probe and probe.enabled) then
		return {
			active = false,
			probe = false,
			frame = 0,
			phase = "idle",
			zoom = 1,
			size_mul = 1,
			size_target = 1,
			size_applied = 1,
			product = 1,
			product_sprite = 1,
			sprite_scale = nil,
			s0 = nil,
			z_min = (fx().min_zoom or 0.15),
			exit_count = 0,
			grow_count = 0,
			real_logic = false,
			paused = false,
			game_frame = game_frame,
			render_frame = render_frame,
		}
	end
	if state then
		local zoom = state.zoom or 1
		local target = state.size_target or state.size_mul or 1
		local applied = state.size_applied or target
		local sprite = state.sprite_scale
		return {
			active = true,
			probe = false,
			frame = state.frame or 0,
			phase = phase_name(state.frame or 0),
			zoom = zoom,
			size_mul = applied,
			size_target = target,
			size_applied = applied,
			product = zoom * target,
			product_applied = zoom * applied,
			product_sprite = sprite and (zoom * sprite) or nil,
			sprite_scale = sprite,
			s0 = state.s0,
			z_min = state.z_min,
			hold_size = state.s0 and state.z_min and (state.s0 / math.max(0.05, state.z_min)) or nil,
			exit_count = state.exit_count or 0,
			grow_count = state.grow_count or 0,
			spawned = state.spawned and true or false,
			advanced = state.advanced and true or false,
			real_logic = state.real_logic and true or false,
			paused = state.debug_paused and true or false,
			world_scale = scale_progress.get_world_scale(),
			anchor_x = state.center and state.center.X or nil,
			anchor_y = state.center and state.center.Y or nil,
			vis_old = transition_visual.count_old(),
			vis_new = transition_visual.count_new(),
			native_micros = require("Qing_Remaster_scripts.items.minimal_mushroom.entity_ai").count(),
			game_frame = game_frame,
			render_frame = render_frame,
		}
	end
	return {
		active = false,
		probe = true,
		frame = 0,
		phase = "probe",
		zoom = probe.zoom or 1,
		size_mul = 1,
		size_target = 1,
		size_applied = 1,
		product = probe.zoom or 1,
		product_sprite = nil,
		sprite_scale = nil,
		s0 = nil,
		z_min = fx().min_zoom or 0.15,
		exit_count = 0,
		grow_count = 0,
		real_logic = false,
		paused = false,
		game_frame = game_frame,
		render_frame = render_frame,
	}
end

function M.force_release(opts)
	opts = opts or {}
	if probe and not opts.keep_probe then
		probe = nil
	end
	if state then
		finish_state(opts)
	end
	transition_visual.clear()
	population.set_ensure_locked(false)
	scale_progress.set_fx_zoom(1)
end

function M.render_visual_layer()
	transition_visual.render()
end

function M.debug_set_paused(paused)
	if not state then return false end
	state.debug_paused = paused and true or false
	return true
end

function M.debug_seek_frame(frame)
	frame = math.floor(tonumber(frame) or 0)
	local c = fx()
	local restore_end = c.restore_end or c.total_frames or 144
	if frame < 0 then frame = 0 end
	if frame > restore_end then frame = restore_end end
	if not state then return false end
	state.frame = frame
	state.debug_paused = true
	-- Re-run milestone flags conservatively for scrubbing visuals only.
	apply_frame_visuals(state)
	return true
end

-- real_logic=false → presentation / debug replay (no world_scale change).
function M.start(player, item_id, opts)
	opts = opts or {}
	if not player then return false end

	if state then
		finish_state({ skip_spawn = false })
	end

	local s0 = scale_progress.get_size_multiplier(player)
	if s0 < 0.05 then s0 = 0.05 end
	if s0 > 1 then s0 = 1 end

	local c = fx()
	local z_min = tonumber(c.min_zoom) or 0.15
	if z_min < 0.05 then z_min = 0.05 end
	if z_min > 1 then z_min = 1 end

	scale_progress.take_transition_control(player, s0)
	eval_size(player)

	local rng = player:GetCollectibleRNG(item_id)
	local owner = player:GetData().__Index
	local real_logic = not opts.presentation_only
	local advanced = false
	local new_scale = scale_progress.get_world_scale()

	transition_visual.clear()

	if real_logic then
		new_scale, advanced = population.begin_scale_advance(rng, owner)
	elseif scale_progress.get_world_scale() > 0 then
		population.set_ensure_locked(true)
	end

	local exit_count = 0
	local grow_count = 0
	-- Only tear down ecology when scale actually advances, or presentation replay.
	if (real_logic and advanced) or (opts.presentation_only and scale_progress.get_world_scale() > 0) then
		exit_count = transition_visual.takeover_old_units()
		local plans = population.plan_transition_population(rng, owner)
		grow_count = transition_visual.plan_new_units(plans)
		population.set_ensure_locked(true)
	end

	state = {
		player_index = owner,
		item_id = item_id,
		rng = rng,
		frame = 0,
		s0 = s0,
		z_min = z_min,
		zoom = 1,
		size_mul = s0,
		size_target = s0,
		size_applied = s0,
		fog_fill = 0,
		-- Fixed world-space lens anchor for the whole FX.
		center = Vector(player.Position.X, player.Position.Y),
		real_logic = real_logic and true or false,
		advanced = advanced and true or false,
		spawned = false,
		handoff_done = false,
		exit_count = exit_count,
		grow_count = grow_count,
		burst_waves_done = 0,
		new_scale = new_scale,
		presentation_only = opts.presentation_only and true or false,
		debug_paused = false,
	}

	-- First burst wave immediately.
	emit_burst_wave(state, player)
	apply_frame_visuals(state)
	return true
end

function M.update()
	if not state then return end
	local st = state
	if not st.debug_paused then
		st.frame = (st.frame or 0) + 1
	end

	local player = player_by_index(st.player_index)
	local c = fx()
	local burst_end = c.burst_end or 12
	local hold_end = c.hold_end or 66
	local pull_end = c.pull_end or 108
	local restore_end = c.restore_end or c.total_frames or 144
	local waves = math.max(1, c.burst_waves or 3)

	-- Staggered spore bursts across 0..burst_end.
	if not st.debug_paused and st.frame > 0 and st.frame <= burst_end then
		local interval = math.max(1, math.floor(burst_end / waves))
		local expect = math.min(waves, 1 + math.floor((st.frame - 1) / interval))
		while (st.burst_waves_done or 0) < expect do
			emit_burst_wave(st, player)
		end
	end

	-- At pull end: hand off new visuals to native NPCs; zoom returns to identity next.
	if st.frame == pull_end and not st.handoff_done then
		st.handoff_done = true
		if (st.real_logic and st.advanced) or st.presentation_only then
			local spawned = transition_visual.handoff_new_units(st.rng)
			st.grow_count = #spawned
			st.spawned = true
			population.set_ensure_locked(false)
			population.mark_seeded()
		else
			st.spawned = true
			population.set_ensure_locked(false)
		end
	end

	apply_frame_visuals(st)

	if not st.debug_paused and st.frame >= restore_end then
		finish_state({ skip_spawn = st.spawned })
	end
end

function M.set_probe_zoom(zoom, center_world)
	zoom = tonumber(zoom) or 1
	local floor = (fx().min_zoom or 0.15)
	if zoom < floor then zoom = floor end
	if zoom > 1.5 then zoom = 1.5 end
	local player = Isaac.GetPlayer(0)
	local center = center_world
	if not center and player then
		center = player.Position
	end
	probe = {
		enabled = true,
		zoom = zoom,
		center = center and Vector(center.X, center.Y) or Vector(0, 0),
	}
	scale_progress.set_fx_zoom(zoom)
end

function M.clear_probe()
	probe = nil
	if not state then
		scale_progress.set_fx_zoom(1)
	end
end

function M.get_shader_params()
	if auxi.shader_effect_idle and auxi.shader_effect_idle() then
		return identity_params()
	end
	if auxi.is_pause_menu_open and auxi.is_pause_menu_open() then
		return identity_params()
	end

	if state then
		return params_from(state.zoom, state.center, state.fog_fill)
	end
	if probe and probe.enabled then
		return params_from(probe.zoom, probe.center, 0.4)
	end
	return identity_params()
end

return M
