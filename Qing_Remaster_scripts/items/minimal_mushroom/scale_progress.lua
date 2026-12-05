local save = require("Qing_Remaster_scripts.core.savedata")
local config = require("Qing_Remaster_scripts.items.minimal_mushroom.config")

local M = {}

M.frame_stats = {
	in_fog = 0,
	cache_evals = 0,
}

-- Active-use restore only (module runtime; cleared on rewind).
-- player_index -> { from, elapsed, duration }
local player_restore = {}

-- Scale FX owns CACHE_SIZE while active: player_index -> size mul.
local transition_size = {}

-- Current fullscreen zoom (1 = identity). Used by exit visuals; runtime only.
local fx_zoom = 1

local function smoothstep(t)
	if t <= 0 then return 0 end
	if t >= 1 then return 1 end
	return t * t * (3 - 2 * t)
end

local function root()
	save.elses = save.elses or {}
	local r = save.elses[config.OWN_KEY .. "state"]
	if type(r) ~= "table" then
		r = {
			world_scale = 0,
			scale_schema = 5,
			exposure = {},
			out_fog = {},
			ecology_seed = nil,
		}
		save.elses[config.OWN_KEY .. "state"] = r
	end
	if type(r.exposure) ~= "table" then r.exposure = {} end
	if type(r.out_fog) ~= "table" then r.out_fog = {} end
	-- Migrate pre-V0.5 world_scale (0..4 spore-first) → (0 none, 1..5 tiers).
	if r.scale_schema ~= 5 then
		if type(r.world_scale) == "number" and r.world_scale > 0 then
			r.world_scale = math.min(config.MAX_SCALE, math.floor(r.world_scale) + 1)
		end
		-- Drop obsolete V0.4 fields.
		r.shrink = nil
		r.infect = nil
		r.scale_schema = 5
	end
	if type(r.world_scale) ~= "number" then r.world_scale = 0 end
	return r
end

function M.get_world_scale()
	return root().world_scale or 0
end

function M.set_world_scale(level)
	local r = root()
	level = math.floor(tonumber(level) or 0)
	if level < 0 then level = 0 end
	if level > config.MAX_SCALE then level = config.MAX_SCALE end
	r.world_scale = level
	return level
end

function M.advance_world_scale()
	local cur = M.get_world_scale()
	if cur >= config.MAX_SCALE then
		return cur
	end
	return M.set_world_scale(cur + 1)
end

local function player_key(player)
	if not player then return nil end
	local idx = player:GetData().__Index
	if idx == nil then return nil end
	return idx
end

local function get_exposure(key)
	return tonumber(root().exposure[key]) or 0
end

local function set_exposure(key, value)
	value = tonumber(value) or 0
	if value < 0 then value = 0 end
	if value > 1 then value = 1 end
	root().exposure[key] = value
	return value
end

-- Display shrink 0..1 from linear exposure (smoothstep).
function M.get_shrink_progress(player)
	local key = player_key(player)
	if not key then return 0 end
	return smoothstep(get_exposure(key))
end

function M.set_shrink_progress(player, value)
	local key = player_key(player)
	if not key then return 0 end
	-- Approximate inverse of smoothstep for debug setters.
	value = tonumber(value) or 0
	if value <= 0 then
		set_exposure(key, 0)
		return 0
	end
	if value >= 1 then
		set_exposure(key, 1)
		return 1
	end
	-- Binary search inverse smoothstep.
	local lo, hi = 0, 1
	for _ = 1, 20 do
		local mid = (lo + hi) * 0.5
		if smoothstep(mid) < value then lo = mid else hi = mid end
	end
	set_exposure(key, (lo + hi) * 0.5)
	return M.get_shrink_progress(player)
end

function M.reset_shrink_progress(player)
	return M.set_shrink_progress(player, 0)
end

local function shrink_to_mul(p)
	local min_m = config.PLAYER_SHRINK.min_size_mult or config.MIN_SIZE_MULT
	return 1 - p * (1 - min_m)
end

function M.get_effective_shrink_progress(player)
	local key = player_key(player)
	if not key then return 0 end
	if transition_size[key] ~= nil then
		local mul = tonumber(transition_size[key]) or 1
		local min_m = config.PLAYER_SHRINK.min_size_mult or config.MIN_SIZE_MULT
		if mul >= 1 then return 0 end
		if mul <= min_m then return 1 end
		return (1 - mul) / (1 - min_m)
	end
	local tr = player_restore[key]
	if tr then
		local t = tr.elapsed / math.max(1, tr.duration)
		if t < 0 then t = 0 end
		if t > 1 then t = 1 end
		return tr.from * (1 - smoothstep(t))
	end
	return M.get_shrink_progress(player)
end

-- Relative size multiplier (may exceed 1 during short scale FX compensation).
function M.get_size_multiplier(player)
	local key = player_key(player)
	if key and transition_size[key] ~= nil then
		return tonumber(transition_size[key]) or 1
	end
	return shrink_to_mul(M.get_effective_shrink_progress(player))
end

function M.set_fx_zoom(zoom)
	zoom = tonumber(zoom) or 1
	if zoom < 0.05 then zoom = 0.05 end
	fx_zoom = zoom
end

function M.get_fx_zoom()
	return fx_zoom
end

-- Max FX compensation derived from deepest allowed zoom (s0=1 → 1/z_min).
function M.max_transition_size_mul()
	local z = (config.SCALE_FX and config.SCALE_FX.min_zoom) or 0.15
	if z < 0.05 then z = 0.05 end
	return 1 / z
end

function M.set_transition_size_mul(player, mul)
	local key = player_key(player)
	if not key then return nil end
	local target = tonumber(mul) or 1
	local applied = target
	if applied < 0.05 then applied = 0.05 end
	local max_mul = M.max_transition_size_mul()
	if applied > max_mul then applied = max_mul end
	transition_size[key] = applied
	return applied, target
end

function M.clear_transition_size(player)
	local key = player_key(player)
	if not key then return end
	transition_size[key] = nil
end

function M.has_transition_size()
	return next(transition_size) ~= nil
end

-- Own player size for scale FX: clear fog exposure + cancel independent restore.
function M.take_transition_control(player, initial_mul)
	local key = player_key(player)
	if not key then return end
	player_restore[key] = nil
	set_exposure(key, 0)
	root().out_fog[key] = 0
	M.set_transition_size_mul(player, initial_mul or 1)
end

function M.release_transition_control(player)
	local key = player_key(player)
	if not key then return end
	transition_size[key] = nil
	set_exposure(key, 0)
	root().out_fog[key] = 0
	player_restore[key] = nil
end

-- Deprecated for micro sizing; kept for debug compatibility.
function M.get_room_dive_progress()
	return 0
end

function M.begin_player_restore(player)
	local key = player_key(player)
	if not key then return end
	-- Scale FX owns size when active; do not start a parallel restore.
	if transition_size[key] ~= nil then
		return
	end
	local from = M.get_effective_shrink_progress(player)
	set_exposure(key, 0)
	root().out_fog[key] = 0
	if from <= 0 then
		player_restore[key] = nil
		return
	end
	player_restore[key] = {
		from = from,
		elapsed = 0,
		duration = config.PLAYER_SHRINK.use_restore_frames or config.TRANSITION.frames,
	}
end

function M.has_player_restore()
	return next(player_restore) ~= nil or next(transition_size) ~= nil
end

function M.get_restore_progress(player)
	local key = player_key(player)
	if not key then return nil end
	local tr = player_restore[key]
	if not tr then return nil end
	return tr.elapsed / math.max(1, tr.duration)
end

function M.any_player_shrunk()
	local r = root()
	for _, v in pairs(r.exposure) do
		if (tonumber(v) or 0) > 0.001 then
			return true
		end
	end
	if next(player_restore) then return true end
	return false
end

function M.has_active_exposure()
	return M.any_player_shrunk()
end

-- in_fog_keys: map player_index -> true
function M.update_exposure(in_fog_keys)
	local dirty = {}
	local r = root()
	local cfg = config.PLAYER_SHRINK
	local shrink_frames = math.max(1, cfg.shrink_frames or 90)
	local restore_frames = math.max(1, cfg.restore_frames or 45)
	local linger = math.max(0, cfg.linger_frames or 15)
	local in_count = 0

	for i = 0, Game():GetNumPlayers() - 1 do
		local player = Isaac.GetPlayer(i)
		local key = player and player_key(player)
		if key then
			if player_restore[key] or transition_size[key] ~= nil then
				-- Active-use restore / scale FX owns size this frame.
			else
				local before = get_exposure(key)
				if in_fog_keys and in_fog_keys[key] then
					in_count = in_count + 1
					r.out_fog[key] = 0
					set_exposure(key, before + 1 / shrink_frames)
				else
					r.out_fog[key] = (tonumber(r.out_fog[key]) or 0) + 1
					if before > 0 and (r.out_fog[key] or 0) > linger then
						set_exposure(key, before - 1 / restore_frames)
					end
				end
				if math.abs(get_exposure(key) - before) > 1e-6 then
					dirty[key] = true
				end
			end
		end
	end

	M.frame_stats.in_fog = in_count
	return dirty
end

function M.update_player_restores()
	local dirty = {}
	for key, tr in pairs(player_restore) do
		tr.elapsed = tr.elapsed + 1
		dirty[key] = true
		if tr.elapsed >= tr.duration then
			player_restore[key] = nil
			set_exposure(key, 0)
			root().out_fog[key] = 0
		end
	end
	return dirty
end

function M.get_ecology_seed()
	local r = root()
	if type(r.ecology_seed) ~= "number" or r.ecology_seed <= 0 then
		r.ecology_seed = Game():GetSeeds():GetStartSeed()
	end
	return r.ecology_seed
end

function M.bump_ecology_seed()
	local r = root()
	local seed = M.get_ecology_seed()
	local rng = RNG()
	rng:SetSeed(seed, 35)
	r.ecology_seed = rng:Next()
	if r.ecology_seed <= 0 then
		r.ecology_seed = seed % 2147483647 + 1
	end
	return r.ecology_seed
end

function M.reset_frame_stats()
	M.frame_stats.in_fog = 0
	M.frame_stats.cache_evals = 0
end

function M.note_cache_eval()
	M.frame_stats.cache_evals = M.frame_stats.cache_evals + 1
end

function M.clear_runtime()
	player_restore = {}
	transition_size = {}
	fx_zoom = 1
	M.reset_frame_stats()
end

return M
