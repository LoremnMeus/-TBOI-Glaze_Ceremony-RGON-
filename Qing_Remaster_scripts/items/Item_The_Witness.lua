-- The Witness / 见证者
-- Auto-combat familiar: fixed start → approach → area stroke → dash.

local enums = require("Qing_Remaster_scripts.core.enums")
local auxi = require("Qing_Remaster_scripts.auxiliary.functions")
local QF = require("Qing_Remaster_scripts.mimics.Craft_Qing_Familiars_holder")
local Familiar_Follower_Arbiter = require("Qing_Remaster_scripts.mimics.Familiar_Follower_Arbiter")
local Familiar_Control_Selector = require("Qing_Remaster_scripts.mimics.Familiar_Control_Selector")
local geometry = require("Qing_Remaster_scripts.items.witness.geometry")
local planner = require("Qing_Remaster_scripts.items.witness.planner")
local renderer = require("Qing_Remaster_scripts.items.witness.renderer")
local palette = require("Qing_Remaster_scripts.items.witness.palette")
local squad = require("Qing_Remaster_scripts.items.witness.squad")
local Nil_holder = require("Qing_Remaster_scripts.others.Nil_holder")

local item = {
	ToCall = {},
	myToCall = {},
	post_ToCall = {},
	entity = enums.Items.The_Witness,
	familiar = enums.Familiars.The_Witness,
	own_key = "Item_The_Witness_",
	CONTROLLER = "the_witness",
	PATH_NIL_MODE = "witness_path",

	BASE_DAMAGE = 7,
	BFFS_DAMAGE_MULT = 1.5,
	HIT_INTERVAL = 4,
	ATTACK_RADIUS = 24,
	REVEAL_BASE_SPEED = 40,
	REVEAL_MIN_FRAMES = 6,
	REVEAL_MAX_FRAMES = 14,
	APPROACH_SPEED = 28,
	ATTACK_SPEED = 22,
	ATTACK_END_SLOW = 32,
	PATH_DEPTH_OFFSET = -1000,
	HOLD_FRAMES = 3,
	COOLDOWN_FRAMES = 30,
	FINISH_HOLD_FRAMES = 8,
	FINISH_FADE_FRAMES = 8,
	FOLLOW_ACCEL = 0.18,
	FOLLOW_MAX = 10,
	APPROACH_ACCEL = 0.40,
	START_ARRIVE_RADIUS = 1.0,
	START_DISPLACE_RADIUS = 8.0,
	START_RETRY_MAX = 2,
	VISUAL_PREDICT_FACTOR = 0.5,
	VISUAL_S_PAD = 8,
}

local STATE = {
	IDLE = "IDLE",
	APPROACH = "APPROACH",
	PLAN = "PLAN",
	READY = "READY",
	REVEAL = "REVEAL",
	HOLD = "HOLD",
	ATTACK = "ATTACK",
	COOLDOWN = "COOLDOWN",
}

local last_plan_diag = nil
local debug_stats = {
	max_plan_ms = 0,
	plan_calls = 0,
	plan_state_frames = 0,
	hit_events = 0,
	velocity_max = 0,
	render_ms = 0,
	render_build_ms = 0,
	render_draw_ms = 0,
	primitive_count = 0,
	path_length = 0,
	sprite_draw_calls = 0,
	outline_rebuilds = 0,
}

local function living(ent)
	return ent and ent.Exists and ent:Exists() and not ent:IsDead()
end

local function combat_targets()
	return auxi.getenemies()
end

local function room_wants_combat()
	local targets = combat_targets()
	return #targets > 0, #targets, targets
end

local function can_drive(ent)
	if not living(ent) then return false end
	if Familiar_Control_Selector.is_owner(ent, Familiar_Control_Selector.BLUEPRINT) then
		return false
	end
	return true
end

local function rt_of(ent, create)
	if not ent then return nil end
	local d = ent:GetData()
	local rt = d[item.own_key .. "rt"]
	if not rt and create then
		rt = {
			state = STATE.IDLE,
			path = nil,
			fixed_start = nil,
			backup_path = nil,
			used_backup = false,
			arrived = false,
			reveal = 0,
			reveal_prev = 0,
			completed = 0,
			completed_prev = 0,
			travel = 0,
			hold_t = 0,
			cool_t = 0,
			finish_t = 0,
			path_alpha = 1,
			target_count = 0,
			start_retries = 0,
			start_changes = 0,
			hits_landed = 0,
			plan_calls = 0,
			plan_state_frames = 0,
			lock_to_attack = 0,
			color_id = nil,
			palette_applied = nil,
		}
		d[item.own_key .. "rt"] = rt
	end
	return rt
end

local function apply_palette_sprite(ent, color_id)
	if not living(ent) then return end
	color_id = color_id or squad.get_member_index(ent)
	local rt = rt_of(ent, true)
	rt.color_id = color_id
	rt.member_index = color_id
	if rt.palette_applied == color_id then return end
	local tex = palette.texture(color_id)
	local sp = ent:GetSprite()
	if sp and sp.ReplaceSpritesheet then
		sp:ReplaceSpritesheet(0, tex)
		sp:LoadGraphics()
	end
	rt.palette_applied = color_id
end

local last_roster_frame = -1
local function refresh_witness_roster()
	local frame = Game():GetFrameCount()
	if last_roster_frame == frame then return end
	last_roster_frame = frame
	squad.refresh_roster(item.familiar, function(ent, index)
		apply_palette_sprite(ent, index)
	end)
end

local function release_path_proxy(rt)
	if not rt then return end
	local proxy = rt.path_proxy
	rt.path_proxy = nil
	if proxy and proxy.Exists and proxy:Exists() then
		proxy:Remove()
	end
end

local function clear_runtime(rt, ent)
	if not rt then return end
	release_path_proxy(rt)
	if ent then
		if squad.member_leave then
			squad.member_leave(ent)
		else
			squad.release_path(ent)
		end
	end
	rt.state = STATE.IDLE
	rt.path = nil
	rt.fixed_start = nil
	rt.backup_path = nil
	rt.used_backup = false
	rt.arrived = false
	rt.reveal = 0
	rt.reveal_prev = 0
	rt.completed = 0
	rt.completed_prev = 0
	rt.reveal_speed = nil
	rt.travel = 0
	rt.hold_t = 0
	rt.cool_t = 0
	rt.finish_t = 0
	rt.path_alpha = 1
	rt.target_count = 0
	rt.logic_isaac_frame = nil
	rt.awaiting_arrival = false
	rt.start_retries = 0
	rt.exclude_starts = nil
	rt.start_changes = 0
	rt.hits_landed = 0
	rt.plan_calls = 0
	rt.plan_state_frames = 0
	rt.lock_frame = nil
	rt.lock_to_attack = 0
end

local function path_draw_active(rt)
	return rt and rt.path and (
		rt.state == STATE.REVEAL
		or rt.state == STATE.HOLD
		or rt.state == STATE.ATTACK
		or rt.state == STATE.COOLDOWN
	)
end

local function ensure_path_proxy(owner, rt)
	if not path_draw_active(rt) then
		release_path_proxy(rt)
		return nil
	end
	local proxy = rt.path_proxy
	if not (proxy and proxy.Exists and proxy:Exists()) then
		local pos = (rt.path.nodes and rt.path.nodes[1]) or owner.Position
		local player = auxi.check_spawner_player(owner) or Game():GetPlayer(0)
		proxy = auxi.fire_nil(pos, Vector.Zero, {
			cooldown = 999999,
			player = player,
		})
		if not proxy then return nil end
		local d = proxy:GetData()
		d.nil_mode = item.PATH_NIL_MODE
		d.skip_nil_distance_cull = true
		d[item.own_key .. "owner"] = owner
		proxy.SortingLayer = (SortingLayer and SortingLayer.SORTING_NORMAL) or 2
		proxy.DepthOffset = item.PATH_DEPTH_OFFSET
		proxy.Visible = true
		local sp = proxy:GetSprite()
		if sp then
			sp.Color = Color(1, 1, 1, 0)
		end
		rt.path_proxy = proxy
	end

	local d = proxy:GetData()
	d[item.own_key .. "owner"] = owner
	d.removecd = 999999
	d.skip_nil_distance_cull = true
	proxy.SortingLayer = (SortingLayer and SortingLayer.SORTING_NORMAL) or 2
	proxy.DepthOffset = item.PATH_DEPTH_OFFSET
	-- Keep the sorter near the start of the stroke; DepthOffset carries layering.
	if rt.path.nodes and rt.path.nodes[1] then
		proxy.Position = Vector(rt.path.nodes[1].X, rt.path.nodes[1].Y)
	end
	proxy.Velocity = Vector.Zero
	local sp = proxy:GetSprite()
	if sp then
		sp.Color = Color(1, 1, 1, 0)
	end
	return proxy
end

--- Scenario C visual sample of the owner familiar (render-only; never writes combat arc).
local function familiar_visual_pos(owner, rt)
	local interp = 0
	if rt and rt.logic_isaac_frame then
		interp = math.max(0, math.min(1, (Isaac.GetFrameCount() - rt.logic_isaac_frame) / 2))
	end
	local factor = item.VISUAL_PREDICT_FACTOR or 0.5
	return owner.Position
		+ owner.Velocity * interp * factor
		+ (owner.PositionOffset or Vector.Zero)
end

local function visual_completed_for_render(owner, rt)
	local path = rt.path
	if not path then return 0 end
	local total = path.total_length or 0
	if rt.state == STATE.HOLD or rt.state == STATE.REVEAL then
		return 0
	end
	if rt.state == STATE.COOLDOWN then
		return total
	end
	if rt.state ~= STATE.ATTACK then
		return rt.completed or 0
	end
	local logic_s = rt.completed or 0
	local cmd_s = rt.travel or logic_s
	local visual_pos = familiar_visual_pos(owner, rt)
	-- Keep projection on the active travel window; do not jump to unused foldbacks.
	local pad = item.VISUAL_S_PAD or 8
	local lo = math.max(0, math.min(logic_s, cmd_s) - pad)
	local hi = math.min(total, math.max(logic_s, cmd_s) + pad)
	return geometry.closest_s(path, visual_pos, lo, hi, 2)
end

local function in_attack_cycle(rt)
	return rt and (
		rt.state == STATE.APPROACH
		or rt.state == STATE.PLAN
		or rt.state == STATE.READY
		or rt.state == STATE.REVEAL
		or rt.state == STATE.HOLD
		or rt.state == STATE.ATTACK
		or (rt.state == STATE.COOLDOWN and rt.path ~= nil)
	)
end

local function is_busy(rt)
	return rt and (
		rt.state == STATE.APPROACH
		or rt.state == STATE.PLAN
		or rt.state == STATE.READY
		or rt.state == STATE.REVEAL
		or rt.state == STATE.HOLD
		or rt.state == STATE.ATTACK
	)
end

local function mark_logic_frame(rt)
	rt.logic_isaac_frame = Isaac.GetFrameCount()
end

local function set_arc_field(rt, name, value)
	rt[name .. "_prev"] = rt[name] or value
	rt[name] = value
end

local function visual_arc(rt, name)
	local cur = rt[name] or 0
	local prev = rt[name .. "_prev"]
	if prev == nil then
		return cur
	end
	local t0 = rt.logic_isaac_frame or Isaac.GetFrameCount()
	local t = math.max(0, math.min(1, (Isaac.GetFrameCount() - t0) / 2))
	return prev + (cur - prev) * t
end

local function reveal_speed_for(path)
	local total = math.max(1, path.total_length or 1)
	local duration = math.max(
		item.REVEAL_MIN_FRAMES,
		math.min(item.REVEAL_MAX_FRAMES, total / item.REVEAL_BASE_SPEED)
	)
	return total / duration
end

local function move_toward(ent, goal, accel, max_spd, spd_base, spd_per_dist)
	local to = goal - ent.Position
	local dist = to:Length()
	if dist < 0.5 then
		ent.Velocity = ent.Velocity * 0.85
		return dist
	end
	local base = spd_base or 2.2
	local per = spd_per_dist or 0.08
	local desired = to:Resized(math.min(max_spd, base + dist * per))
	ent.Velocity = ent.Velocity * (1 - accel) + desired * accel
	return dist
end

local function approach_point(ent, goal)
	local delta = goal - ent.Position
	local dist = delta:Length()
	if dist < item.START_ARRIVE_RADIUS * 0.35 then
		ent.Velocity = Vector.Zero
		return dist
	end
	local speed = math.min(item.APPROACH_SPEED, dist * 0.45)
	local desired = delta:Resized(speed)
	local accel = item.APPROACH_ACCEL
	local velocity = ent.Velocity * (1 - accel) + desired * accel
	if velocity:Length() > dist then
		velocity = velocity:Resized(dist)
	end
	ent.Velocity = velocity
	return dist
end

local function follow_player(ent, player)
	if not can_drive(ent) then return end
	if not player or not living(player) then
		ent.Velocity = ent.Velocity * 0.8
		return
	end
	if QF.should_player_follow and not QF.should_player_follow(ent) then
		ent.Velocity = ent.Velocity * 0.85
		return
	end
	Familiar_Follower_Arbiter.release(ent, item.CONTROLLER)
	local offset = squad.formation_offset(ent, player)
	move_toward(ent, player.Position + offset, item.FOLLOW_ACCEL, item.FOLLOW_MAX, 2.0, 0.1)
end

local function mark_arrived(ent, rt)
	ent.Velocity = Vector.Zero
	rt.arrived = true
end

--- Keep still at fixed start after arrival, unless externally displaced.
local function hold_at_start(ent, rt)
	if not rt.fixed_start then
		ent.Velocity = Vector.Zero
		return
	end
	local dist = (rt.fixed_start - ent.Position):Length()
	if dist <= item.START_ARRIVE_RADIUS then
		ent.Velocity = Vector.Zero
		rt.arrived = true
		return
	end
	if rt.arrived and dist <= item.START_DISPLACE_RADIUS then
		-- Soft drift: stop only, do not re-approach for tiny errors.
		ent.Velocity = Vector.Zero
		return
	end
	-- Significant displacement: recover toward fixed start without replanning.
	rt.arrived = false
	local d = approach_point(ent, rt.fixed_start)
	if d <= item.START_ARRIVE_RADIUS then
		mark_arrived(ent, rt)
	end
end

local function member_role(ent, rt)
	local role = squad.get_role and squad.get_role(ent)
	if role then return role end
	return (rt and rt.role) or "primary"
end

local function plan_opts(ent, rt, targets, mode)
	local player = auxi.check_spawner_player(ent) or Game():GetPlayer(0)
	local rng = player and player.GetCollectibleRNG and player:GetCollectibleRNG(item.entity) or nil
	local role = member_role(ent, rt)
	return {
		enemy_list = targets,
		exclude_starts = rt.exclude_starts,
		fixed_start = rt.fixed_start,
		backup_path = rt.backup_path,
		rng = rng,
		avoid_nodes = squad.avoid_nodes_for(ent),
		mode = mode or "full",
		role = role,
		team_heatmap = squad.get_team_heatmap and squad.get_team_heatmap() or nil,
		residual_cover = squad.team_heat_excluding and squad.team_heat_excluding(ent) or nil,
	}
end

local function path_acceptable(ent, rt, cover, raw_heat)
	local role = member_role(ent, rt)
	if planner.path_ok then
		return planner.path_ok(role, cover or 0, raw_heat or 0)
	end
	if role == "support" then
		return (cover or 0) > 0 or (raw_heat or 0) >= 0.35
	end
	return (cover or 0) > 0
end

local function note_path_heat(ent, rt, path)
	if not path then return end
	rt.role = member_role(ent, rt)
	rt.raw_heat = path.raw_heat or path.heat_score or 0
	rt.residual_heat = path.residual_heat or path.heat_score or 0
	if squad.register_path_heat then
		squad.register_path_heat(ent, path.heat_sids, rt.residual_heat)
	end
end

--- One shared heatmap refresh before the first formal plan of this cycle.
local function refresh_team_heat_before_plan(targets)
	local c = squad.get_cycle and squad.get_cycle() or nil
	if not c or c.heat_plan_refreshed then
		return
	end
	c.heat_plan_refreshed = true
	if not planner.build_shared_heatmap then
		return
	end
	local hm = planner.build_shared_heatmap(Game():GetRoom(), targets or {})
	if squad.set_team_heatmap then
		squad.set_team_heatmap(hm)
	end
	-- Drop stale sample ids before re-registering against the new shared frame.
	for _, m in ipairs(c.members or {}) do
		m.heat_sids = nil
		m.residual_heat = 0
	end
	if c.team_heat_cover then
		c.team_heat_cover = {}
		c.team_heat_coverage = 0
	end
	for _, m in ipairs(c.members or {}) do
		if living(m.ent) then
			local rt = rt_of(m.ent, false)
			local path = rt and (rt.backup_path or rt.path)
			if path and path.grid_nodes then
				local cover, _, raw, resid, sids = planner.eval_backup(path, {
					enemy_list = m.enemies or targets,
					avoid_nodes = squad.avoid_nodes_for(m.ent),
					role = m.role or "primary",
					team_heatmap = hm,
					residual_cover = squad.team_heat_excluding and squad.team_heat_excluding(m.ent) or nil,
				})
				path.covered_count = cover
				path.raw_heat = raw
				path.residual_heat = resid
				path.heat_sids = sids
				path.heat_score = raw
				if rt then
					rt.raw_heat = raw
					rt.residual_heat = resid
				end
				if squad.register_path_heat then
					squad.register_path_heat(m.ent, sids, resid)
				end
			end
		end
	end
end

local function arm_approach(ent, rt, start_pos, backup, targets)
	if not backup or not backup.grid_nodes then return false end
	if not squad.claim_path(ent, backup.grid_nodes) then
		return false
	end
	rt.fixed_start = Vector(start_pos.X, start_pos.Y)
	rt.backup_path = backup
	rt.used_backup = false
	rt.arrived = false
	rt.path = nil
	rt.path_alpha = 0
	rt.reveal = 0
	rt.completed = 0
	rt.hits_landed = 0
	rt.plan_calls = 0
	rt.plan_state_frames = 0
	rt.awaiting_arrival = false
	rt.lock_frame = nil
	rt.lock_to_attack = 0
	rt.target_count = targets and #targets or 0
	rt.start_changes = (rt.start_changes or 0) + 1
	rt.color_id = squad.get_member_index(ent)
	rt.member_index = rt.color_id
	rt.state = STATE.APPROACH
	Familiar_Follower_Arbiter.claim(ent, item.CONTROLLER, { followers = true, delayed = true })
	squad.mark_participating(ent, true)
	return true
end

--- Build a skeleton path and claim cells immediately (before other members plan).
local function prepare_skeleton(ent, rt, targets)
	if not targets or #targets == 0 then
		return false
	end
	squad.release_path(ent)
	apply_palette_sprite(ent, squad.get_member_index(ent))
	rt.role = member_role(ent, rt)
	local opts = plan_opts(ent, rt, targets, "skeleton")
	opts.fixed_start = nil
	opts.backup_path = nil
	local start_pos, backup, diag = planner.select_start(ent.Position, opts)
	last_plan_diag = diag
	if not start_pos or not backup or not backup.nodes or #backup.nodes < 2 then
		return false
	end
	if not path_acceptable(ent, rt, backup.covered_count, backup.raw_heat or backup.heat_score) then
		return false
	end
	if not squad.claim_path(ent, backup.grid_nodes) then
		return false
	end
	rt.fixed_start = Vector(start_pos.X, start_pos.Y)
	rt.backup_path = backup
	note_path_heat(ent, rt, backup)
	squad.mark_participating(ent, true)
	return true
end

local function grow_claimed_path(ent, rt, targets)
	if not rt.backup_path or not rt.fixed_start then return false end
	local opts = plan_opts(ent, rt, targets, "grow")
	local path, diag = planner.plan(ent.Position, opts)
	last_plan_diag = diag
	if path and path.nodes and #path.nodes >= 2
		and path_acceptable(ent, rt, path.covered_count, path.raw_heat or path.heat_score)
	then
		if squad.claim_path(ent, path.grid_nodes) then
			rt.backup_path = path
			note_path_heat(ent, rt, path)
			return true
		end
		-- Keep previous claimed backup on conflict.
		return false
	end
	return false
end

local function begin_cycle(ent, rt, targets)
	if not prepare_skeleton(ent, rt, targets) then
		clear_runtime(rt, ent)
		rt.state = STATE.COOLDOWN
		rt.cool_t = item.COOLDOWN_FRAMES
		return false
	end
	grow_claimed_path(ent, rt, targets)
	return arm_approach(ent, rt, rt.fixed_start, rt.backup_path, targets)
end

local function squad_round_blocked()
	if squad.cycle_open() then
		return true
	end
	for _, ent in ipairs(squad.collect_familiars(item.familiar)) do
		local rt = rt_of(ent, false)
		if rt then
			if is_busy(rt) then return true end
			if rt.state == STATE.COOLDOWN then return true end
			if (rt.cool_t or 0) > 0 then return true end
		end
	end
	return false
end

--- Open one room cycle: partition → all skeletons+claims → round-robin grow → approach.
local function begin_squad_round(seed_ent, seed_rt, all_targets)
	if squad_round_blocked() then
		return false
	end

	refresh_witness_roster()

	local members = {}
	for _, ent in ipairs(squad.collect_familiars(item.familiar)) do
		if can_drive(ent) then
			local rt = rt_of(ent, true)
			if rt.state == STATE.IDLE and (rt.cool_t or 0) <= 0 then
				members[#members + 1] = ent
			end
		end
	end
	if #members == 0 and seed_ent then
		local srt = rt_of(seed_ent, true)
		if srt.state == STATE.IDLE and (srt.cool_t or 0) <= 0 then
			members[1] = seed_ent
		end
	end
	if #members == 0 then return false end

	local cycle = squad.begin_cycle(members, all_targets or {})
	local prepared = {}

	-- Shared team heatmap so residual scoring uses one sample coordinate system.
	if planner.build_shared_heatmap then
		local team_hm = planner.build_shared_heatmap(Game():GetRoom(), all_targets or {})
		if squad.set_team_heatmap then
			squad.set_team_heatmap(team_hm)
		end
	end

	local function try_prepare(m)
		local ent = m.ent
		local rt = rt_of(ent, true)
		rt.start_retries = 0
		rt.exclude_starts = nil
		rt.start_changes = 0
		rt.role = m.role or "primary"
		apply_palette_sprite(ent, m.index)
		if m.enemies and #m.enemies > 0 and prepare_skeleton(ent, rt, m.enemies) then
			prepared[#prepared + 1] = { ent = ent, rt = rt, enemies = m.enemies, role = rt.role }
			return true
		end
		clear_runtime(rt, ent)
		rt.cool_t = item.COOLDOWN_FRAMES
		return false
	end

	-- 1) Primary skeletons first (claim + register heat), then support residual routes.
	for _, m in ipairs(cycle.members) do
		if m.role == "primary" then
			try_prepare(m)
		end
	end
	for _, m in ipairs(cycle.members) do
		if m.role ~= "primary" then
			try_prepare(m)
		end
	end

	-- 2) Round-robin heat growth into free cells only (residual for support).
	for _ = 1, 2 do
		for _, prep in ipairs(prepared) do
			grow_claimed_path(prep.ent, prep.rt, prep.enemies)
		end
	end

	-- 3) Approach locked starts together.
	local any = false
	for _, prep in ipairs(prepared) do
		if prep.rt.backup_path and prep.rt.fixed_start then
			if arm_approach(prep.ent, prep.rt, prep.rt.fixed_start, prep.rt.backup_path, prep.enemies) then
				any = true
			else
				clear_runtime(prep.rt, prep.ent)
				prep.rt.cool_t = item.COOLDOWN_FRAMES
			end
		end
	end
	if not any then
		-- No successful participant: close cycle so the next frame can replan.
		if squad.finish_cycle then
			squad.finish_cycle()
		end
		squad.clear()
	end
	return any
end

local function fail_or_reselect_start(ent, rt, targets, reason)
	-- Support routes sit out instead of thrashing start points when residual heat is gone.
	if member_role(ent, rt) == "support" then
		clear_runtime(rt, ent)
		rt.cool_t = item.COOLDOWN_FRAMES
		Familiar_Follower_Arbiter.release(ent, item.CONTROLLER)
		if squad.reevaluate then squad.reevaluate() end
		return false
	end
	-- Backup validity is decided by planner/eval_backup before this call.
	-- Never keep spinning in PLAN just because an old backup_path reference still exists.
	rt.backup_path = nil
	rt.start_retries = (rt.start_retries or 0) + 1
	rt.exclude_starts = rt.exclude_starts or {}
	if rt.fixed_start then
		local room = Game():GetRoom()
		local idx = room:GetGridIndex(rt.fixed_start)
		if idx then
			rt.exclude_starts[idx] = true
		end
	end
	if (rt.start_retries or 0) <= item.START_RETRY_MAX then
		return begin_cycle(ent, rt, targets)
	end
	rt.state = STATE.COOLDOWN
	rt.cool_t = item.COOLDOWN_FRAMES
	rt.path = nil
	rt.backup_path = nil
	rt.fixed_start = nil
	rt.arrived = false
	return false
end

local function lock_path_ready(ent, rt, path)
	if not path or not path.grid_nodes then return false end
	local role = member_role(ent, rt)
	local assigned = squad.assigned_enemies(ent) or combat_targets()
	local cover, _, raw, resid, sids = planner.eval_backup(path, {
		enemy_list = assigned,
		avoid_nodes = squad.avoid_nodes_for(ent),
		role = role,
		team_heatmap = squad.get_team_heatmap and squad.get_team_heatmap() or nil,
		residual_cover = squad.team_heat_excluding and squad.team_heat_excluding(ent) or nil,
	})
	-- Accept by enemy cover or raw heat; residual must not veto a legal attack path.
	if not path_acceptable(ent, rt, cover, raw) then
		return false
	end
	if not squad.lock_actual_path(ent, path.grid_nodes) then
		return false
	end
	path.covered_count = cover
	path.raw_heat = raw
	path.residual_heat = resid
	path.heat_sids = sids
	path.heat_score = raw
	rt.path = path
	rt.role = role
	rt.raw_heat = raw or 0
	rt.residual_heat = resid or path.residual_heat or 0
	note_path_heat(ent, rt, path)
	rt.reveal = 0
	rt.reveal_prev = 0
	rt.completed = 0
	rt.completed_prev = 0
	rt.reveal_speed = reveal_speed_for(path)
	rt.travel = 0
	rt.hold_t = 0
	rt.finish_t = 0
	rt.path_alpha = 0
	rt.hits_landed = 0
	rt.awaiting_arrival = false
	rt.lock_frame = Game():GetFrameCount()
	rt.lock_to_attack = 0
	mark_arrived(ent, rt)
	rt.state = STATE.READY
	mark_logic_frame(rt)
	release_path_proxy(rt)
	squad.mark_participating(ent, true)
	squad.mark_ready(ent)
	return true
end

local function apply_shared_reveal_speeds()
	local c = squad.get_cycle()
	if not c or not c.members then return end
	local max_frames = item.REVEAL_MIN_FRAMES
	for _, m in ipairs(c.members) do
		local rt = living(m.ent) and rt_of(m.ent, false)
		if rt and rt.path then
			local total = math.max(1, rt.path.total_length or 1)
			local duration = math.max(
				item.REVEAL_MIN_FRAMES,
				math.min(item.REVEAL_MAX_FRAMES, total / item.REVEAL_BASE_SPEED)
			)
			if duration > max_frames then max_frames = duration end
		end
	end
	for _, m in ipairs(c.members) do
		local rt = living(m.ent) and rt_of(m.ent, false)
		if rt and rt.path then
			rt.reveal_speed = (rt.path.total_length or 1) / max_frames
		end
	end
end

local function enter_reveal(ent, rt)
	if not rt.path then return false end
	apply_shared_reveal_speeds()
	rt.reveal = 0
	rt.reveal_prev = 0
	rt.completed = 0
	rt.completed_prev = 0
	rt.path_alpha = 1
	rt.state = STATE.REVEAL
	mark_logic_frame(rt)
	ensure_path_proxy(ent, rt)
	return true
end

local function apply_hits(ent, rt, player, s0, s1)
	if not rt.path then return end
	local radius = item.ATTACK_RADIUS
	local dmg = item.BASE_DAMAGE
	if player and player:HasCollectible(CollectibleType.COLLECTIBLE_BFFS) then
		dmg = dmg * item.BFFS_DAMAGE_MULT
	end
	local ref = EntityRef(ent)
	local now = Game():GetFrameCount()
	local hit_key = item.own_key .. "next_hit_frame"
	local pts = nil
	if (s1 or 0) > (s0 or 0) + 0.05 then
		pts = geometry.sample_range(rt.path, s0, s1, 8)
	end
	for _, enemy in ipairs(combat_targets()) do
		if living(enemy) and enemy.IsVulnerableEnemy and enemy:IsVulnerableEnemy() then
			local er = math.max(8, enemy.Size or 8)
			local reach = radius + er
			local hit = (enemy.Position - ent.Position):Length() <= reach
			if not hit and pts then
				if #pts <= 1 then
					local p = pts[1] or ent.Position
					hit = (enemy.Position - p):Length() <= reach
				else
					for i = 1, #pts - 1 do
						if geometry.point_segment_dist(enemy.Position, pts[i], pts[i + 1]) <= reach then
							hit = true
							break
						end
					end
				end
			end
			if hit then
				local ed = enemy:GetData()
				if now >= (ed[hit_key] or 0) then
					ed[hit_key] = now + item.HIT_INTERVAL
					rt.hits_landed = (rt.hits_landed or 0) + 1
					debug_stats.hit_events = (debug_stats.hit_events or 0) + 1
					enemy:TakeDamage(dmg, 0, ref, 0)
				end
			end
		end
	end
end

local function tick_familiar(ent)
	local player = auxi.check_spawner_player(ent) or Game():GetPlayer(0)
	local rt = rt_of(ent, true)

	ent.GridCollisionClass = EntityGridCollisionClass.GRIDCOLL_NONE
	ent.EntityCollisionClass = EntityCollisionClass.ENTCOLL_NONE

	if Game():GetRoom():GetFrameCount() <= 0 then
		ent.Velocity = Vector.Zero
		return
	end

	if is_busy(rt) then
		Familiar_Follower_Arbiter.claim(ent, item.CONTROLLER, { followers = true, delayed = true })
		Familiar_Follower_Arbiter.maintain(ent)
	end

	local wants, target_n, targets = room_wants_combat()
	rt.target_count = target_n or 0

	if not wants and not in_attack_cycle(rt) then
		if rt.path or rt.state ~= STATE.IDLE or rt.fixed_start then
			clear_runtime(rt, ent)
		end
		follow_player(ent, player)
		return
	end

	if not can_drive(ent) then
		return
	end

	if rt.state == STATE.IDLE then
		apply_palette_sprite(ent, squad.get_member_index(ent))
		if (rt.cool_t or 0) > 0 then
			rt.cool_t = rt.cool_t - 1
			follow_player(ent, player)
			return
		end
		if wants then
			begin_squad_round(ent, rt, targets)
		end
		if rt.state == STATE.IDLE then
			follow_player(ent, player)
		end
	end

	if rt.state == STATE.APPROACH then
		local assigned = squad.assigned_enemies(ent) or targets
		if not rt.fixed_start or not rt.backup_path then
			fail_or_reselect_start(ent, rt, assigned, "no_start")
			return
		end
		local dist = approach_point(ent, rt.fixed_start)
		if dist <= item.START_ARRIVE_RADIUS then
			mark_arrived(ent, rt)
			rt.state = STATE.PLAN
		end
		return
	end

	if rt.state == STATE.PLAN then
		-- Optimize from the locked start; backup keeps the attack alive on budget/miss.
		hold_at_start(ent, rt)
		rt.plan_state_frames = (rt.plan_state_frames or 0) + 1
		debug_stats.plan_state_frames = (debug_stats.plan_state_frames or 0) + 1
		if not rt.fixed_start then
			fail_or_reselect_start(ent, rt, targets, "no_start")
			return
		end
		-- Refresh shared heat once before formal planning so searches use the latest snapshot.
		refresh_team_heat_before_plan(combat_targets())
		local assigned = squad.assigned_enemies(ent) or targets
		rt.plan_calls = (rt.plan_calls or 0) + 1
		debug_stats.plan_calls = (debug_stats.plan_calls or 0) + 1
		local path, diag = planner.plan(ent.Position, plan_opts(ent, rt, assigned))
		last_plan_diag = diag
		local plan_ms = diag and (diag.plan_ms or diag.ms) or 0
		if plan_ms > (debug_stats.max_plan_ms or 0) then
			debug_stats.max_plan_ms = plan_ms
		end
		local reason = diag and diag.fail_reason or nil

		local avoid = squad.avoid_nodes_for(ent)
		local role = member_role(ent, rt)
		local eval_opts = {
			enemy_list = assigned,
			avoid_nodes = avoid,
			role = role,
			team_heatmap = squad.get_team_heatmap and squad.get_team_heatmap() or nil,
			residual_cover = squad.team_heat_excluding and squad.team_heat_excluding(ent) or nil,
		}
		if path and path.nodes and #path.nodes >= 2
			and path_acceptable(ent, rt, path.covered_count, path.raw_heat or path.heat_score)
		then
			local start = path.nodes[1]
			if start and rt.fixed_start and (start - rt.fixed_start):Length() > geometry.GRID * 0.6 then
				-- Start drifted: prefer backup from the locked start.
				if rt.backup_path and rt.backup_path.nodes then
					local cover, _, raw = planner.eval_backup(rt.backup_path, eval_opts)
					if path_acceptable(ent, rt, cover, raw) and lock_path_ready(ent, rt, rt.backup_path) then
						rt.used_backup = true
						return
					end
				end
				fail_or_reselect_start(ent, rt, assigned, "start_drift")
				return
			end
			if lock_path_ready(ent, rt, path) then
				rt.used_backup = path.used_backup == true or path.is_backup == true
				return
			end
			-- Claim conflict: try backup, else reselect / sit out.
			if rt.backup_path and lock_path_ready(ent, rt, rt.backup_path) then
				rt.used_backup = true
				return
			end
			fail_or_reselect_start(ent, rt, assigned, "claim_conflict")
			return
		end

		if rt.backup_path and rt.backup_path.nodes and #rt.backup_path.nodes >= 2 then
			local cover, _, raw = planner.eval_backup(rt.backup_path, eval_opts)
			if path_acceptable(ent, rt, cover, raw) and lock_path_ready(ent, rt, rt.backup_path) then
				rt.used_backup = true
				return
			end
			fail_or_reselect_start(ent, rt, assigned, "backup_invalid")
			return
		end

		fail_or_reselect_start(ent, rt, assigned, reason or "no_path")
		return
	end

	if rt.state == STATE.READY then
		hold_at_start(ent, rt)
		squad.mark_ready(ent)
		if squad.can_start_reveal(ent) then
			enter_reveal(ent, rt)
		elseif squad.get_cycle() and squad.get_cycle().sync_started then
			-- Locked out of this wave after sync timeout.
			clear_runtime(rt, ent)
			rt.cool_t = item.COOLDOWN_FRAMES
			Familiar_Follower_Arbiter.release(ent, item.CONTROLLER)
			if squad.reevaluate then squad.reevaluate() end
		end
		return
	end

	if rt.state == STATE.REVEAL then
		local path = rt.path
		if not path then
			release_path_proxy(rt)
			rt.state = STATE.COOLDOWN
			rt.cool_t = item.COOLDOWN_FRAMES
			return
		end
		ensure_path_proxy(ent, rt)
		hold_at_start(ent, rt)
		local speed = rt.reveal_speed or reveal_speed_for(path)
		rt.reveal_speed = speed
		set_arc_field(rt, "reveal", math.min(path.total_length, (rt.reveal or 0) + speed))
		set_arc_field(rt, "completed", 0)
		rt.path_alpha = 1
		mark_logic_frame(rt)
		if (rt.reveal or 0) >= path.total_length - 0.1 then
			rt.state = STATE.HOLD
			rt.hold_t = item.HOLD_FRAMES
			ent.Velocity = Vector.Zero
		end
		return
	end

	if rt.state == STATE.HOLD then
		ensure_path_proxy(ent, rt)
		hold_at_start(ent, rt)
		rt.hold_t = (rt.hold_t or 0) - 1
		if rt.hold_t <= 0 then
			squad.mark_hold_ready(ent)
			if squad.can_start_attack(ent) then
				if rt.lock_frame then
					rt.lock_to_attack = Game():GetFrameCount() - rt.lock_frame
				end
				rt.state = STATE.ATTACK
				rt.travel = 0
				rt.awaiting_arrival = false
				set_arc_field(rt, "completed", 0)
				set_arc_field(rt, "reveal", rt.path and rt.path.total_length or 0)
				rt.path_alpha = 1
				mark_logic_frame(rt)
				rt.hits_landed = 0
			elseif squad.get_cycle() and squad.get_cycle().attack_started then
				clear_runtime(rt, ent)
				rt.cool_t = item.COOLDOWN_FRAMES
				Familiar_Follower_Arbiter.release(ent, item.CONTROLLER)
				if squad.reevaluate then squad.reevaluate() end
			else
				ent.Velocity = Vector.Zero
			end
		end
		return
	end

	if rt.state == STATE.ATTACK then
		local path = rt.path
		if not path then
			release_path_proxy(rt)
			rt.state = STATE.COOLDOWN
			rt.cool_t = item.COOLDOWN_FRAMES
			return
		end
		ensure_path_proxy(ent, rt)
		local prev_completed = rt.completed or 0
		local end_pos = path.nodes[#path.nodes]
		local spd = item.ATTACK_SPEED
		local end_slow = item.ATTACK_END_SLOW or 32

		-- One closest_s per logic frame: actual progress is the only drive clock.
		local actual_now = geometry.closest_s(
			path,
			ent.Position,
			math.max(0, prev_completed - 6),
			math.min(path.total_length, math.max(prev_completed, rt.travel or 0) + spd + 8),
			3
		)
		local remain = path.total_length - actual_now
		if not rt.awaiting_arrival then
			if actual_now < 18 then
				spd = item.ATTACK_SPEED * (0.45 + 0.55 * (actual_now / 18))
			elseif remain < end_slow then
				spd = item.ATTACK_SPEED * math.max(0.28, remain / end_slow)
			end
		else
			spd = math.min(item.ATTACK_SPEED, 10)
		end

		local cmd = rt.travel or actual_now
		-- If the previous command target is still ahead of the body, do not keep racing forward.
		if cmd > actual_now + spd * 0.85 then
			cmd = actual_now
		end
		local next_s = math.min(path.total_length, math.max(actual_now, cmd) + spd)
		local target = geometry.position_at(path, next_s)
		local desired = target - ent.Position
		local max_v = spd + 2
		if desired:Length() > max_v then
			desired = desired:Normalized() * max_v
		end
		ent.Velocity = desired
		local vlen = desired:Length()
		if vlen > (debug_stats.velocity_max or 0) then
			debug_stats.velocity_max = vlen
		end
		rt.travel = next_s
		-- Cyan follows the real body immediately (no extra visual_arc lag in ATTACK).
		rt.completed_prev = actual_now
		rt.completed = actual_now
		rt.reveal = path.total_length
		rt.reveal_prev = path.total_length
		rt.path_alpha = 1
		mark_logic_frame(rt)
		apply_hits(ent, rt, player, prev_completed, actual_now)

		local path_done = actual_now >= path.total_length - 0.5 or next_s >= path.total_length - 0.05
		local arrived = (end_pos - ent.Position):Length() <= item.START_ARRIVE_RADIUS
		if path_done then
			rt.awaiting_arrival = true
			local to_end = end_pos - ent.Position
			local end_cap = math.min(item.FOLLOW_MAX or 10, 12)
			if to_end:Length() > end_cap then
				to_end = to_end:Normalized() * end_cap
			end
			ent.Velocity = to_end
			if arrived then
				ent.Velocity = Vector.Zero
				local prev_fin = rt.completed or 0
				rt.completed_prev = path.total_length
				rt.completed = path.total_length
				rt.reveal = path.total_length
				rt.reveal_prev = path.total_length
				apply_hits(ent, rt, player, prev_fin, path.total_length)
				rt.path_alpha = 1
				rt.finish_t = 0
				mark_logic_frame(rt)
				rt.state = STATE.COOLDOWN
				rt.cool_t = item.COOLDOWN_FRAMES
				rt.awaiting_arrival = false
			end
		end
		return
	end

	if rt.state == STATE.COOLDOWN then
		if rt.path then
			ensure_path_proxy(ent, rt)
			set_arc_field(rt, "reveal", rt.path.total_length)
			set_arc_field(rt, "completed", rt.path.total_length)
			rt.finish_t = (rt.finish_t or 0) + 1
			local hold = item.FINISH_HOLD_FRAMES
			local fade = item.FINISH_FADE_FRAMES
			if rt.finish_t <= hold then
				rt.path_alpha = 1
			elseif rt.finish_t <= hold + fade then
				local t = (rt.finish_t - hold) / fade
				rt.path_alpha = math.max(0, 1 - t)
			else
				rt.path = nil
				rt.reveal = 0
				rt.reveal_prev = 0
				rt.completed = 0
				rt.completed_prev = 0
				rt.travel = 0
				rt.path_alpha = 0
				release_path_proxy(rt)
			end
			mark_logic_frame(rt)
		else
			release_path_proxy(rt)
		end
		rt.cool_t = (rt.cool_t or 0) - 1
		ent.Velocity = ent.Velocity * 0.82
		if rt.cool_t <= 0 then
			Familiar_Follower_Arbiter.release(ent, item.CONTROLLER)
			rt.state = STATE.IDLE
			squad.mark_round_done(ent)
			-- Next round opens only when the whole squad cycle is finished.
			if not squad.cycle_open() then
				local again, _, tg = room_wants_combat()
				if again then
					begin_squad_round(ent, rt, tg)
				else
					clear_runtime(rt, ent)
					squad.clear()
				end
			else
				follow_player(ent, player)
			end
		end
		return
	end
end

table.insert(item.ToCall, #item.ToCall + 1, {
	CallBack = ModCallbacks.MC_EVALUATE_CACHE,
	params = nil,
	Function = function(_, player, cacheFlag)
		if cacheFlag == CacheFlag.CACHE_FAMILIARS then
			local cnt = player:GetCollectibleNum(item.entity)
			player:CheckFamiliar(
				item.familiar,
				cnt,
				player:GetCollectibleRNG(item.entity),
				Isaac.GetItemConfig():GetCollectible(item.entity)
			)
		end
	end,
})

table.insert(item.ToCall, #item.ToCall + 1, {
	CallBack = ModCallbacks.MC_FAMILIAR_INIT,
	params = item.familiar,
	Function = function(_, ent)
		ent.GridCollisionClass = EntityGridCollisionClass.GRIDCOLL_NONE
		ent.EntityCollisionClass = EntityCollisionClass.ENTCOLL_NONE
		clear_runtime(rt_of(ent, true), ent)
		refresh_witness_roster()
		local s = ent:GetSprite()
		if s and not s:IsPlaying("Idle") then
			s:Play("Idle", true)
		end
	end,
})

table.insert(item.ToCall, #item.ToCall + 1, {
	CallBack = ModCallbacks.MC_FAMILIAR_UPDATE,
	params = item.familiar,
	Function = function(_, ent)
		refresh_witness_roster()
		tick_familiar(ent)
	end,
})

table.insert(item.ToCall, #item.ToCall + 1, {
	CallBack = ModCallbacks.MC_POST_NEW_ROOM,
	params = nil,
	Function = function()
		squad.clear()
		for _, ent in ipairs(Isaac.FindByType(EntityType.ENTITY_FAMILIAR, item.familiar, -1, false, false)) do
			if living(ent) then
				Familiar_Follower_Arbiter.release(ent, item.CONTROLLER)
				clear_runtime(rt_of(ent, true), ent)
			end
		end
		refresh_witness_roster()
	end,
})

table.insert(item.ToCall, #item.ToCall + 1, {
	CallBack = ModCallbacks.MC_POST_ENTITY_REMOVE,
	params = EntityType.ENTITY_FAMILIAR,
	Function = function(_, ent)
		if not ent or ent.Variant ~= item.familiar then return end
		local rt = rt_of(ent, false)
		if rt then
			release_path_proxy(rt)
		end
		if squad.member_leave then
			squad.member_leave(ent)
		else
			squad.release_path(ent)
		end
		if squad.reevaluate then squad.reevaluate() end
	end,
})

Nil_holder.register(item.PATH_NIL_MODE, {
	detect = function(d)
		return d[item.own_key .. "owner"] ~= nil
	end,
	update = function(ent, d)
		local owner = d[item.own_key .. "owner"]
		if not living(owner) then
			ent:Remove()
			return
		end
		local rt = rt_of(owner, false)
		if not path_draw_active(rt) then
			if rt then rt.path_proxy = nil end
			ent:Remove()
			return
		end
		d.removecd = 999999
		ent.SortingLayer = (SortingLayer and SortingLayer.SORTING_NORMAL) or 2
		ent.DepthOffset = item.PATH_DEPTH_OFFSET
		if rt.path.nodes and rt.path.nodes[1] then
			ent.Position = Vector(rt.path.nodes[1].X, rt.path.nodes[1].Y)
		end
		ent.Velocity = Vector.Zero
		local sp = ent:GetSprite()
		if sp then
			sp.Color = Color(1, 1, 1, 0)
		end
	end,
	render = function(ent, d)
		local owner = d[item.own_key .. "owner"]
		if not living(owner) then return end
		local rt = rt_of(owner, false)
		if not path_draw_active(rt) then return end

		local reveal = visual_arc(rt, "reveal")
		local completed = 0
		local alpha = rt.path_alpha
		if alpha == nil then alpha = 1 end
		if rt.state == STATE.HOLD then
			reveal = rt.path.total_length
			completed = 0
			alpha = 1
		elseif rt.state == STATE.REVEAL then
			completed = 0
			alpha = 1
		elseif rt.state == STATE.ATTACK then
			reveal = rt.path.total_length
			completed = visual_completed_for_render(owner, rt)
			alpha = 1
		elseif rt.state == STATE.COOLDOWN then
			reveal = rt.path.total_length
			completed = rt.path.total_length
		end

		local t_render = Isaac.GetTime and Isaac.GetTime() or 0
		-- Room-fixed stroke: MeusNil only supplies draw timing / sorting, not Scenario B offset.
		renderer.draw_path(rt.path, reveal, completed, {
			alpha = alpha,
			color_id = rt.color_id or squad.get_color_id(owner),
		})
		local rs = renderer.last_stats
		if rs then
			debug_stats.render_build_ms = rs.build_ms or 0
			debug_stats.render_draw_ms = rs.draw_ms or 0
			debug_stats.primitive_count = rs.primitive_count or 0
			debug_stats.path_length = rs.path_length or 0
			debug_stats.sprite_draw_calls = rs.sprite_draw_calls or 0
			debug_stats.outline_rebuilds = rs.outline_rebuilds or 0
		end
		if Isaac.GetTime then
			debug_stats.render_ms = Isaac.GetTime() - t_render
		end
	end,
	remove = function(ent, d)
		local owner = d[item.own_key .. "owner"]
		if living(owner) then
			local rt = rt_of(owner, false)
			if rt and rt.path_proxy == ent then
				rt.path_proxy = nil
			end
		end
	end,
})

auxi.add_EID_item_synic(item.entity, {
	zh_cn = {
		[CollectibleType.COLLECTIBLE_BFFS] = { desc = "见证者的伤害提升至10.5" },
	},
	en_us = {
		[CollectibleType.COLLECTIBLE_BFFS] = { desc = "The Witness deals 10.5 damage" },
	},
}, true)

QF.register_mod_familiar({
	collectible = item.entity,
	variant = item.familiar,
	key = "the_witness",
	zh = "见证者",
	en = "The Witness",
	movement = "free",
	control_mode = "move_only",
	custom_move = true,
	is_leaving_formation = function(_, fam)
		local rt = fam and rt_of(fam, false)
		return is_busy(rt) == true
	end,
})

function item.debug_status_text()
	local lines = {}
	local wants, target_n = room_wants_combat()
	local diag = last_plan_diag or planner.get_last_diag()
	lines[#lines + 1] = string.format(
		"targets=%s wants=%s",
		tostring(target_n),
		tostring(wants)
	)
	lines[#lines + 1] = string.format(
		"plan_ms=%s max_plan_ms=%s heat_ms=%s grid_ms=%s edge_ms=%s search_ms=%s ops=%s budget=%s fail=%s backup=%s",
		tostring(diag and (diag.plan_ms or diag.ms)),
		tostring(debug_stats.max_plan_ms),
		tostring(diag and diag.heat_ms),
		tostring(diag and diag.grid_ms),
		tostring(diag and diag.edge_ms),
		tostring(diag and diag.search_ms),
		tostring(diag and (diag.ops or diag.cand_evals)),
		tostring(diag and diag.budget_hit),
		tostring(diag and diag.fail_reason),
		tostring(diag and diag.used_backup)
	)
	local dbg = squad.debug_cycle and squad.debug_cycle() or squad.occupancy_stats()
	lines[#lines + 1] = string.format(
		"plan_calls=%s plan_frames=%s hit_events=%s vel_max=%.1f render_ms=%s build_ms=%s draw_ms=%s prims=%s draws=%s rebuilds=%s plen=%.0f",
		tostring(debug_stats.plan_calls),
		tostring(debug_stats.plan_state_frames),
		tostring(debug_stats.hit_events),
		debug_stats.velocity_max or 0,
		tostring(debug_stats.render_ms),
		tostring(debug_stats.render_build_ms),
		tostring(debug_stats.render_draw_ms),
		tostring(debug_stats.primitive_count),
		tostring(debug_stats.sprite_draw_calls),
		tostring(debug_stats.outline_rebuilds),
		debug_stats.path_length or 0
	)
	lines[#lines + 1] = string.format(
		"roster=%s cycle_id=%s participants=%s skipped=%s claim_conflicts=%s occupied_cells=%s shared_cells=%s team_heat_coverage=%s",
		tostring(squad.roster_count()),
		tostring(dbg.cycle_id),
		tostring(dbg.participants),
		tostring(dbg.skipped),
		tostring(dbg.claim_conflicts),
		tostring(dbg.occupied_cells),
		tostring(dbg.shared_cells),
		tostring(dbg.team_heat_coverage)
	)
	lines[#lines + 1] = string.format(
		"cover=%s/%s heat=%.2f skel=%s len=%s patch=%s xform=%s fallback=%s",
		tostring(diag and diag.cover),
		tostring(diag and diag.enemies),
		(diag and diag.heat) or 0,
		tostring(diag and diag.skeleton_len),
		tostring(diag and diag.length),
		tostring(diag and diag.patched),
		tostring(diag and diag.transforms),
		tostring(diag and diag.obstacle_fallback)
	)
	lines[#lines + 1] = string.format(
		"pred_dx=%.1f pred_dy=%.1f pred_clamped=%s support_seed_heat=%.2f support_rebuild=%s support_fail=%s",
		(diag and diag.pred_dx) or 0,
		(diag and diag.pred_dy) or 0,
		tostring(diag and diag.pred_clamped),
		(diag and diag.support_seed_heat) or 0,
		tostring(diag and diag.support_rebuild),
		tostring(diag and diag.support_fail)
	)
	local n = 0
	for _, ent in ipairs(Isaac.FindByType(EntityType.ENTITY_FAMILIAR, item.familiar, -1, false, false)) do
		if living(ent) then
			n = n + 1
			local rt = rt_of(ent, false)
			if rt then
				local role = member_role(ent, rt)
				local residual = rt.residual_heat
					or (rt.path and rt.path.residual_heat)
					or 0
				local raw = rt.raw_heat
					or (rt.path and (rt.path.raw_heat or rt.path.heat_score))
					or 0
				lines[#lines + 1] = string.format(
					"#%d member_index=%s color=%s role=%s raw_heat=%.2f residual_heat=%.2f state=%s arrived=%s startChg=%d usedBackup=%s cover=%s heat=%.2f len=%.0f hits=%d planCalls=%d planFrames=%d",
					n,
					tostring(rt.member_index or squad.get_member_index(ent)),
					tostring(rt.color_id or squad.get_color_id(ent)),
					tostring(role),
					raw,
					residual,
					tostring(rt.state),
					tostring(rt.arrived == true),
					rt.start_changes or 0,
					tostring(rt.used_backup == true),
					tostring(rt.path and rt.path.covered_count),
					(rt.path and rt.path.heat_score) or 0,
					(rt.path and rt.path.total_length) or 0,
					rt.hits_landed or 0,
					rt.plan_calls or 0,
					rt.plan_state_frames or 0
				)
			end
		end
	end
	if n == 0 then
		lines[#lines + 1] = "no Witness familiars in room"
	end
	return table.concat(lines, "\n")
end

function item.debug_force_replan()
	local wants, _, targets = room_wants_combat()
	squad.clear()
	local seed = nil
	for _, ent in ipairs(Isaac.FindByType(EntityType.ENTITY_FAMILIAR, item.familiar, -1, false, false)) do
		if living(ent) then
			Familiar_Follower_Arbiter.release(ent, item.CONTROLLER)
			clear_runtime(rt_of(ent, true), ent)
			if not seed then seed = ent end
		end
	end
	refresh_witness_roster()
	if wants and seed then
		begin_squad_round(seed, rt_of(seed, true), targets)
	end
end

return item
