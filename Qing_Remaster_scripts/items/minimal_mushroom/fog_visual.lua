-- Pure visual spore fog puffs (no Effect entities, no gameplay contact).
local config = require("Qing_Remaster_scripts.items.minimal_mushroom.config")

local M = {}

local puffs = {}
local emit_cd = {} -- source key -> frames
local visual_rng = nil
local shared_sprite = nil

local function rng()
	if not visual_rng then
		visual_rng = RNG()
		local seed = 1
		if Game and Game() and Game():GetSeeds() then
			seed = Game():GetSeeds():GetStartSeed()
		end
		-- Separate stream from gameplay CollectibleRNG.
		visual_rng:SetSeed((seed + 0xF06A11) % 2147483647, 41)
	end
	return visual_rng
end

local function frand(a, b)
	local r = rng()
	return a + (b - a) * r:RandomFloat()
end

local function get_sprite()
	if shared_sprite then return shared_sprite end
	local spr = Sprite()
	spr:Load(config.FOG_ANM2, true)
	spr:Play("Idle", true)
	shared_sprite = spr
	return spr
end

function M.clear()
	puffs = {}
	emit_cd = {}
end

function M.count()
	return #puffs
end

local function spawn_puff(pos, opts)
	opts = opts or {}
	local life_min = opts.life_min or config.FOG.puff_life_min
	local life_max = opts.life_max or config.FOG.puff_life_max
	local life = math.floor(frand(life_min, life_max) + 0.5)
	local ang = opts.ang
	if ang == nil then
		ang = frand(0, math.pi * 2)
	end
	local speed = opts.speed
	if speed == nil then
		speed = frand(config.FOG.drift_min, config.FOG.drift_max)
	end
	local drag = opts.drag or 0.985
	puffs[#puffs + 1] = {
		x = pos.X,
		y = pos.Y,
		vx = math.cos(ang) * speed,
		vy = math.sin(ang) * speed,
		age = 0,
		life = math.max(1, life),
		scale0 = opts.scale0 or frand(config.FOG.scale_min, config.FOG.scale_max),
		scale1 = opts.scale1 or frand(config.FOG.scale_end_min, config.FOG.scale_end_max),
		alpha_peak = opts.alpha_peak or frand(config.FOG.alpha_peak_min, config.FOG.alpha_peak_max),
		rot = frand(0, 360),
		rot_spd = frand(-1.5, 1.5),
		drag = drag,
	}
end

function M.emit_from_sources(sources)
	for _, src in ipairs(sources) do
		local key = src.key
		local left = emit_cd[key] or 0
		if left > 0 then
			emit_cd[key] = left - 1
		else
			emit_cd[key] = config.FOG.emit_interval_frames
			local jitter = Vector(frand(-6, 6), frand(-6, 6))
			spawn_puff(src.position + jitter)
		end
	end
end

function M.burst_at(pos, count)
	for _ = 1, (count or 8) do
		local jitter = Vector(frand(-10, 10), frand(-10, 10))
		spawn_puff(pos + jitter)
	end
end

-- Four-way high-speed spore spray for active-use FX.
function M.directional_burst(pos, opts)
	if not pos then return 0 end
	opts = opts or {}
	local fx = config.SCALE_FX or {}
	local per_dir = opts.per_dir or fx.burst_per_dir or 25
	local spread = math.rad(opts.spread_deg or fx.burst_spread_deg or 25)
	local speed_min = opts.speed_min or fx.burst_speed_min or 12
	local speed_max = opts.speed_max or fx.burst_speed_max or 22
	local life_min = opts.life_min or fx.burst_life_min or 20
	local life_max = opts.life_max or fx.burst_life_max or 40
	local alpha_min = opts.alpha_min or fx.burst_alpha_min or 0.2
	local alpha_max = opts.alpha_max or fx.burst_alpha_max or 0.4
	local scale_min = opts.scale_min or fx.burst_scale_min or 0.35
	local scale_max = opts.scale_max or fx.burst_scale_max or 0.65
	local scale_end_min = opts.scale_end_min or fx.burst_scale_end_min or 0.9
	local scale_end_max = opts.scale_end_max or fx.burst_scale_end_max or 1.4
	local bases = { 0, math.pi * 0.5, math.pi, math.pi * 1.5 }
	local spawned = 0
	for _, base in ipairs(bases) do
		for _ = 1, per_dir do
			local ang = base + frand(-spread, spread)
			local jitter = Vector(frand(-4, 4), frand(-4, 4))
			spawn_puff(pos + jitter, {
				ang = ang,
				speed = frand(speed_min, speed_max),
				life_min = life_min,
				life_max = life_max,
				alpha_peak = frand(alpha_min, alpha_max),
				scale0 = frand(scale_min, scale_max),
				scale1 = frand(scale_end_min, scale_end_max),
				drag = 0.94,
			})
			spawned = spawned + 1
		end
	end
	return spawned
end

function M.update()
	local alive = {}
	for _, p in ipairs(puffs) do
		p.age = p.age + 1
		p.x = p.x + p.vx
		p.y = p.y + p.vy
		local drag = p.drag or 0.985
		p.vx = p.vx * drag
		p.vy = p.vy * drag
		p.rot = p.rot + p.rot_spd
		if p.age < p.life then
			alive[#alive + 1] = p
		end
	end
	puffs = alive
end

function M.render()
	if #puffs == 0 then return end
	local spr = get_sprite()
	for _, p in ipairs(puffs) do
		local t = p.age / p.life
		local scale = p.scale0 + (p.scale1 - p.scale0) * t
		local alpha
		if t < 0.2 then
			alpha = p.alpha_peak * (t / 0.2)
		else
			alpha = p.alpha_peak * (1 - (t - 0.2) / 0.8)
		end
		if alpha < 0.01 then
			-- skip
		else
			-- Scenario C-like free world draw: WorldToRenderPosition only (no callback offset).
			local pos = Isaac.WorldToRenderPosition(Vector(p.x, p.y))
			spr.Scale = Vector(scale, scale)
			spr.Rotation = p.rot
			spr.Color = Color(1, 1, 1, alpha)
			spr:Render(pos)
		end
	end
end

return M
