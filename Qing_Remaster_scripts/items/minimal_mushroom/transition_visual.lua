-- Post-shader independent micro visuals for scale FX (no native NPC inflate).
local auxi = require("Qing_Remaster_scripts.auxiliary.functions")
local config = require("Qing_Remaster_scripts.items.minimal_mushroom.config")
local entity_ai = require("Qing_Remaster_scripts.items.minimal_mushroom.entity_ai")

local M = {}

local old_vis = {}
local new_vis = {}
local shared_anm2 = nil

local function smoothstep(t)
	if t <= 0 then return 0 end
	if t >= 1 then return 1 end
	return t * t * (3 - 2 * t)
end

local function make_sprite(anim_name, frame)
	local spr = Sprite()
	spr:Load(config.MICRO_ANM2 or "gfx/mimics/Minimal_Mushroom/minimal_micro.anm2", true)
	local anim = anim_name or "Idle"
	spr:Play(anim, true)
	if frame and frame > 0 and spr.SetFrame then
		spr:SetFrame(anim, math.floor(frame))
	end
	return spr
end

local function capture_parts(ent, data)
	local parts = {}
	if not data or not data.parts then return parts end
	local px, py = ent.Position.X, ent.Position.Y
	for _, p in ipairs(data.parts) do
		if p and p:Exists() then
			local ps = p:GetSprite()
			local anim = (ps and ps.GetAnimation and ps:GetAnimation()) or "Idle"
			local frame = (ps and ps.GetFrame and ps:GetFrame()) or 0
			parts[#parts + 1] = {
				ox = p.Position.X - px,
				oy = p.Position.Y - py,
				scale = (ps and ps.Scale and ps.Scale.X) or 0.45,
				anim = anim,
				frame = frame,
				rot = (ps and ps.Rotation) or 0,
				sprite = make_sprite(anim, frame),
			}
		end
	end
	return parts
end

local function snapshot_entity(ent)
	if not ent or not ent:Exists() then return nil end
	local data = ent:GetData()[config.DATA_KEY] or {}
	local spr = ent:GetSprite()
	local anim = (spr.GetAnimation and spr:GetAnimation()) or (config.SPECIES_ANIM[data.species or ent.SubType] or "Idle")
	local frame = (spr.GetFrame and spr:GetFrame()) or 0
	local col = spr.Color
	local vis = {
		kind = "old",
		species = data.species or ent.SubType,
		wx = ent.Position.X,
		wy = ent.Position.Y,
		vx = ent.Velocity.X,
		vy = ent.Velocity.Y,
		base_scale = data.visual_scale or ent.SpriteScale.X or 1,
		screen_scale = data.visual_scale or ent.SpriteScale.X or 1,
		grow = 1,
		alpha = 1,
		rot = spr.Rotation or 0,
		anim = anim,
		frame = frame,
		color = col and { col.R, col.G, col.B, col.A } or { 1, 1, 1, 1 },
		parts = capture_parts(ent, data),
		sprite = make_sprite(anim, frame),
		pull_ready = false,
		alive = true,
	}
	return vis
end

function M.clear()
	old_vis = {}
	new_vis = {}
end

function M.count_old()
	local n = 0
	for _, v in ipairs(old_vis) do
		if v.alive then n = n + 1 end
	end
	return n
end

function M.count_new()
	return #new_vis
end

function M.has_any()
	return M.count_old() > 0 or #new_vis > 0
end

-- Capture current micros as visuals and permanently remove natives (no death FX).
function M.takeover_old_units()
	local list = entity_ai.list()
	local captured = {}
	for _, ent in ipairs(list) do
		local data = ent:GetData()[config.DATA_KEY]
		if data and data.role ~= "exit" and not data.exiting then
			local vis = snapshot_entity(ent)
			if vis then
				captured[#captured + 1] = vis
				entity_ai.exit_without_death(ent)
			end
		end
	end
	old_vis = captured
	return #captured
end

function M.plan_new_units(plans)
	new_vis = {}
	for _, plan in ipairs(plans or {}) do
		local anim = config.SPECIES_ANIM[plan.species] or "Idle"
		new_vis[#new_vis + 1] = {
			kind = "new",
			species = plan.species,
			wx = plan.pos.X,
			wy = plan.pos.Y,
			final_scale = plan.final_scale or 1,
			owner_index = plan.owner_index,
			alpha = 0,
			rot = 0,
			anim = anim,
			sprite = make_sprite(anim, 0),
			parts = {},
		}
	end
	return #new_vis
end

local function world_ui(wx, wy)
	return auxi.world_to_ui_screen(Vector(wx, wy))
end

local function zoomed_screen(wx, wy, center_world, zoom)
	local c = world_ui(center_world.X, center_world.Y)
	local p = world_ui(wx, wy)
	return Vector(
		c.X + (p.X - c.X) * zoom,
		c.Y + (p.Y - c.Y) * zoom
	)
end

local function screen_size()
	return auxi.GetScreenSize()
end

local function offscreen(pos, scale, pad)
	local sz = screen_size()
	local r = 40 * math.max(1, scale) + (pad or 8)
	return pos.X < -r or pos.Y < -r or pos.X > sz.X + r or pos.Y > sz.Y + r
end

local function union_offscreen(main_pos, main_scale, parts_draw)
	if not offscreen(main_pos, main_scale, 12) then return false end
	for _, pd in ipairs(parts_draw or {}) do
		if not offscreen(pd.pos, pd.scale, 12) then return false end
	end
	return true
end

-- Snapshot the independent screen pose actually shown at hold→pull (no z_min crush).
function M.begin_pull_snapshot(_center_world, _z_min)
	for _, vis in ipairs(old_vis) do
		if vis.alive then
			-- Prefer live draw_pos when present so the first pull frame matches hold.
			vis.pull_screen = vis.draw_pos or world_ui(vis.wx, vis.wy)
			vis.pull_scale = vis.draw_scale or vis.screen_scale or vis.base_scale or 1
			vis.pull_parts = {}
			if vis.draw_parts and #vis.draw_parts > 0 then
				for _, pd in ipairs(vis.draw_parts) do
					vis.pull_parts[#vis.pull_parts + 1] = {
						screen = pd.pos,
						scale = pd.scale or 0.45,
					}
				end
			else
				for _, part in ipairs(vis.parts or {}) do
					vis.pull_parts[#vis.pull_parts + 1] = {
						screen = world_ui(vis.wx + (part.ox or 0), vis.wy + (part.oy or 0)),
						scale = part.scale or 0.45,
					}
				end
			end
			vis.pull_ready = true
		end
	end
end

function M.update(ctx)
	ctx = ctx or {}
	local frame = ctx.frame or 0
	local zoom = ctx.zoom or 1
	local z_min = ctx.z_min or 0.15
	local center = ctx.center_world or Vector(0, 0)
	local hold_end = ctx.hold_end or 66
	local pull_end = ctx.pull_end or 108

	local function needs_pull_snapshot()
		for _, vis in ipairs(old_vis) do
			if vis.alive and not vis.pull_ready then
				return true
			end
		end
		return false
	end

	-- Drift old units in world space during early phases; keep takeover scale.
	if frame <= hold_end then
		for _, vis in ipairs(old_vis) do
			if vis.alive then
				vis.wx = vis.wx + (vis.vx or 0)
				vis.wy = vis.wy + (vis.vy or 0)
				vis.vx = (vis.vx or 0) * 0.985
				vis.vy = (vis.vy or 0) * 0.985
				vis.grow = 1
				vis.screen_scale = vis.base_scale or 1
				vis.alpha = 1
			end
		end
	end

	-- Pull: perspective expand from independent-screen snapshot.
	if frame > hold_end and frame <= pull_end then
		if needs_pull_snapshot() then
			M.begin_pull_snapshot(center, z_min)
		end
		local k = zoom / math.max(0.05, z_min)
		local c = world_ui(center.X, center.Y)
		local t = (frame - hold_end) / math.max(1, pull_end - hold_end)
		local fade_start = 0.72
		for _, vis in ipairs(old_vis) do
			if vis.alive and vis.pull_ready then
				local ps = vis.pull_screen or c
				vis.draw_pos = Vector(c.X + (ps.X - c.X) * k, c.Y + (ps.Y - c.Y) * k)
				vis.draw_scale = (vis.pull_scale or vis.screen_scale or 1) * k
				vis.draw_parts = {}
				for i, part in ipairs(vis.parts or {}) do
					local snap = vis.pull_parts and vis.pull_parts[i]
					local pp = snap and snap.screen or world_ui(vis.wx + (part.ox or 0), vis.wy + (part.oy or 0))
					local psc = (snap and snap.scale or part.scale or 0.45) * k
					vis.draw_parts[#vis.draw_parts + 1] = {
						pos = Vector(c.X + (pp.X - c.X) * k, c.Y + (pp.Y - c.Y) * k),
						scale = psc,
						sprite = part.sprite,
						rot = part.rot or 0,
					}
				end
				if t > fade_start then
					vis.alpha = math.max(0, 1 - (t - fade_start) / math.max(0.001, 1 - fade_start))
				else
					vis.alpha = 1
				end
				if union_offscreen(vis.draw_pos, vis.draw_scale, vis.draw_parts) then
					vis.alive = false
				elseif frame >= pull_end then
					vis.alive = false
				end
			elseif vis.alive then
				vis.alive = false
			end
		end
	elseif frame > pull_end then
		for _, vis in ipairs(old_vis) do
			vis.alive = false
		end
	else
		-- Pre-pull: independent visual space (no world Zoom on position or spacing).
		for _, vis in ipairs(old_vis) do
			if vis.alive then
				vis.draw_pos = world_ui(vis.wx, vis.wy)
				vis.draw_scale = vis.base_scale or vis.screen_scale or 1
				vis.draw_parts = {}
				for _, part in ipairs(vis.parts or {}) do
					vis.draw_parts[#vis.draw_parts + 1] = {
						pos = world_ui(vis.wx + (part.ox or 0), vis.wy + (part.oy or 0)),
						scale = part.scale or 0.45,
						sprite = part.sprite,
						rot = part.rot or 0,
					}
				end
			end
		end
		-- Snapshot after hold pose is written so pull frame 0 matches hold.
		if frame >= hold_end and (needs_pull_snapshot() or frame == hold_end) then
			M.begin_pull_snapshot(center, z_min)
		end
	end

	-- New units appear with camera pull (same zoom transform as world).
	if frame >= hold_end and frame <= pull_end then
		local t = (frame - hold_end) / math.max(1, pull_end - hold_end)
		local appear = smoothstep(math.min(1, t * 1.35))
		for _, vis in ipairs(new_vis) do
			vis.draw_pos = zoomed_screen(vis.wx, vis.wy, center, zoom)
			vis.draw_scale = (vis.final_scale or 1) * zoom
			vis.alpha = appear
		end
	elseif frame > pull_end then
		for _, vis in ipairs(new_vis) do
			vis.alpha = 0
		end
	else
		for _, vis in ipairs(new_vis) do
			vis.alpha = 0
		end
	end
end

local function draw_sprite(spr, pos, scale, rot, alpha, color)
	if not spr or not pos then return end
	if alpha and alpha < 0.01 then return end
	local a = alpha or 1
	local c = color or { 1, 1, 1, 1 }
	spr.Scale = Vector(scale or 1, scale or 1)
	spr.Rotation = rot or 0
	spr.Color = Color(c[1] or 1, c[2] or 1, c[3] or 1, a * (c[4] or 1))
	spr:Render(pos)
end

function M.render()
	for _, vis in ipairs(old_vis) do
		if vis.alive and vis.draw_pos then
			draw_sprite(vis.sprite, vis.draw_pos, vis.draw_scale, vis.rot, vis.alpha, vis.color)
			for _, pd in ipairs(vis.draw_parts or {}) do
				draw_sprite(pd.sprite, pd.pos, pd.scale, pd.rot, vis.alpha, vis.color)
			end
		end
	end
	for _, vis in ipairs(new_vis) do
		if (vis.alpha or 0) > 0.01 and vis.draw_pos then
			draw_sprite(vis.sprite, vis.draw_pos, vis.draw_scale, vis.rot, vis.alpha, { 1, 1, 1, 1 })
		end
	end
end

-- Materialize planned new units as native NPCs (identity with last visual frame).
function M.handoff_new_units(rng)
	local spawned = {}
	for _, vis in ipairs(new_vis) do
		local ent = entity_ai.spawn_species(vis.species, Vector(vis.wx, vis.wy), {
			role = "current",
			owner_index = vis.owner_index,
			init_scale = vis.final_scale or 1,
		}, rng)
		if ent then
			spawned[#spawned + 1] = ent
		end
	end
	new_vis = {}
	old_vis = {}
	return spawned
end

return M
