local config = require("Qing_Remaster_scripts.items.minimal_mushroom.config")
local scale_progress = require("Qing_Remaster_scripts.items.minimal_mushroom.scale_progress")
local entity_ai = require("Qing_Remaster_scripts.items.minimal_mushroom.entity_ai")

local M = {}

local seeded = false
local room_token = nil
local ensure_locked = false

local function room_id()
	local level = Game():GetLevel()
	local desc = level:GetCurrentRoomDesc()
	if not desc then return nil end
	local dim = 0
	if level.GetDimension then
		dim = level:GetDimension() or 0
	end
	return level:GetStage() .. ":" .. level:GetStageType() .. ":" .. desc.ListIndex .. ":" .. dim
end

local function pick_species(scale, rng)
	local list = config.SCALE_SPECIES[scale]
	if not list or #list == 0 then return nil end
	return list[rng:RandomInt(#list) + 1]
end

local function spawn_count(rng, min_v, max_v)
	if max_v < min_v then max_v = min_v end
	return min_v + rng:RandomInt(max_v - min_v + 1)
end

local function random_room_pos(rng)
	local room = Game():GetRoom()
	local tl = room:GetTopLeftPos()
	local br = room:GetBottomRightPos()
	local pos = Vector(
		tl.X + 40 + rng:RandomFloat() * math.max(1, (br.X - tl.X - 80)),
		tl.Y + 40 + rng:RandomFloat() * math.max(1, (br.Y - tl.Y - 80))
	)
	return room:FindFreePickupSpawnPosition(pos, 0, true)
end

function M.make_rng()
	local seed = scale_progress.get_ecology_seed()
	local rng = RNG()
	local mix = seed
	local token = room_id()
	if token then
		for i = 1, #token do
			mix = (mix * 33 + string.byte(token, i)) % 2147483647
		end
	end
	mix = (mix + scale_progress.get_world_scale() * 7919) % 2147483647
	if mix <= 0 then mix = seed % 2147483647 + 1 end
	rng:SetSeed(mix, 35)
	return rng
end

-- Spawn current-tier units only (no next preview population).
function M.spawn_for_scale(scale, count, rng, owner_index, with_grow_in)
	local spawned = {}
	if not scale or scale <= 0 then return spawned end
	local from = config.TRANSITION.spawn_from or config.VISUAL.spawn_from or 0.05
	local to = config.VISUAL.normal or 1.0
	for _ = 1, count do
		local species = pick_species(scale, rng)
		if species then
			local opts = {
				role = "current",
				owner_index = owner_index,
				init_scale = with_grow_in and from or to,
			}
			if with_grow_in then
				opts.grow_from = from
				opts.grow_to = to
				opts.grow_frames = config.TRANSITION.frames
			end
			local ent = entity_ai.spawn_species(species, random_room_pos(rng), opts, rng)
			if ent then spawned[#spawned + 1] = ent end
		end
	end
	return spawned
end

local function refill_missing(rng, owner_index)
	local world = scale_progress.get_world_scale()
	if world <= 0 then return end
	local roles = entity_ai.count_by_role()
	if (roles.current or 0) <= 0 then
		local cur_n = spawn_count(rng, config.POPULATION.current_min, config.POPULATION.current_max)
		M.spawn_for_scale(world, cur_n, rng, owner_index, false)
	end
end

function M.set_ensure_locked(locked)
	ensure_locked = locked and true or false
end

function M.is_ensure_locked()
	return ensure_locked
end

function M.ensure_room_population(rng, owner_index, force)
	if ensure_locked and not force then
		return
	end
	local world = scale_progress.get_world_scale()
	if world <= 0 then
		seeded = true
		room_token = room_id()
		return
	end

	local token = room_id()
	if not force and seeded and room_token == token then
		return
	end
	room_token = token
	rng = rng or M.make_rng()

	if not force then
		local existing = entity_ai.count()
		if existing == 0 then
			existing = entity_ai.rebind_room_entities()
		end
		if existing > 0 then
			entity_ai.reconcile_to_world_scale(world)
			refill_missing(rng, owner_index)
			seeded = true
			return
		end
	end

	seeded = true
	if force then
		entity_ai.clear_all(true)
	end

	local cur_n = spawn_count(rng, config.POPULATION.current_min, config.POPULATION.current_max)
	M.spawn_for_scale(world, cur_n, rng, owner_index, false)
end

function M.on_new_room()
	seeded = false
	room_token = nil
	ensure_locked = false
	entity_ai.clear_registry_only()
end

function M.mark_seeded()
	seeded = true
	room_token = room_id()
end

-- Permanent world advance only; visual exit/spawn owned by scale_transition.
-- Returns new_scale, advanced(bool).
function M.begin_scale_advance(rng, owner_index)
	rng = rng or M.make_rng()
	local old_scale = scale_progress.get_world_scale()
	if old_scale >= config.MAX_SCALE then
		return old_scale, false
	end
	local new_scale = scale_progress.advance_world_scale()
	scale_progress.bump_ecology_seed()
	ensure_locked = true
	seeded = true
	room_token = room_id()
	return new_scale, true
end

function M.begin_exits_for_transition(exit_to_or_opts, exit_frames)
	local opts
	if type(exit_to_or_opts) == "table" then
		opts = exit_to_or_opts
	else
		opts = {
			exit_to = exit_to_or_opts,
			exit_frames = exit_frames,
		}
	end
	local count = 0
	for _, ent in ipairs(entity_ai.list()) do
		local data = ent:GetData()[config.DATA_KEY]
		if data and data.role ~= "exit" and not data.exiting then
			entity_ai.begin_exit(ent, data.visual_scale or ent.SpriteScale.X, opts)
			count = count + 1
		end
	end
	return count
end

-- Plan next-tier spawns without creating entities (for FX visual layer).
function M.plan_transition_population(rng, owner_index)
	rng = rng or M.make_rng()
	local world = scale_progress.get_world_scale()
	local plans = {}
	if world <= 0 then return plans end
	local to = config.VISUAL.normal or 1.0
	local cur_n = spawn_count(rng, config.POPULATION.current_min, config.POPULATION.current_max)
	for _ = 1, cur_n do
		local species = pick_species(world, rng)
		if species then
			plans[#plans + 1] = {
				species = species,
				pos = random_room_pos(rng),
				owner_index = owner_index,
				final_scale = to,
			}
		end
	end
	return plans
end

function M.spawn_transition_population(rng, owner_index, grow_frames)
	rng = rng or M.make_rng()
	local world = scale_progress.get_world_scale()
	if world <= 0 then
		ensure_locked = false
		return {}
	end
	local from = config.TRANSITION.spawn_from or 0.02
	local to = config.VISUAL.normal or 1.0
	local frames = grow_frames or config.TRANSITION.grow_frames or config.TRANSITION.frames
	local cur_n = spawn_count(rng, config.POPULATION.current_min, config.POPULATION.current_max)
	local spawned = {}
	for _ = 1, cur_n do
		local species = pick_species(world, rng)
		if species then
			local ent = entity_ai.spawn_species(species, random_room_pos(rng), {
				role = "current",
				owner_index = owner_index,
				init_scale = from,
				grow_from = from,
				grow_to = to,
				grow_frames = frames,
			}, rng)
			if ent then spawned[#spawned + 1] = ent end
		end
	end
	ensure_locked = false
	seeded = true
	room_token = room_id()
	return spawned
end

-- Compat: old one-shot path (debug / fallback).
function M.advance_scale_transition(rng, owner_index)
	rng = rng or M.make_rng()
	local new_scale, advanced = M.begin_scale_advance(rng, owner_index)
	if not advanced then
		return new_scale
	end
	local fx = config.SCALE_FX or {}
	M.begin_exits_for_transition({
		exit_frames = config.TRANSITION.exit_frames or config.TRANSITION.frames,
		exit_screen_from = fx.exit_screen_from or 1,
		exit_screen_to = fx.exit_screen_to or 4,
	})
	M.spawn_transition_population(rng, owner_index, config.TRANSITION.grow_frames)
	return new_scale
end

function M.debug_spawn_species(species, rng, owner_index)
	rng = rng or M.make_rng()
	return entity_ai.spawn_species(species, random_room_pos(rng), {
		role = "current",
		owner_index = owner_index,
		init_scale = config.VISUAL.normal or 1,
	}, rng)
end

function M.debug_clear()
	entity_ai.clear_all(true)
	seeded = false
end

return M
