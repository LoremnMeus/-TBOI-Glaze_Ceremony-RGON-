-- Escaped Process V0.5 held effect: familiar protect / teleport / decoy / hide.
-- Installed onto Item_Escaped_Process; does not own pedestal escape logic.

local save = require("Qing_Remaster_scripts.core.savedata")
local enums = require("Qing_Remaster_scripts.core.enums")
local g = require("Qing_Remaster_scripts.core.globals")
local auxi = require("Qing_Remaster_scripts.auxiliary.functions")
local QF = require("Qing_Remaster_scripts.mimics.Craft_Qing_Familiars_holder")
local Familiar_Follower_Arbiter = require("Qing_Remaster_scripts.mimics.Familiar_Follower_Arbiter")
local Familiar_Control_Selector = require("Qing_Remaster_scripts.mimics.Familiar_Control_Selector")
local Ghost = require("Qing_Remaster_scripts.others.player_appearance_ghost")

local held = {}

local STATE = {
	READY = "READY",
	DECOY = "DECOY",
	DEPART = "DEPART",
	HIDDEN = "HIDDEN",
	APPEAR = "APPEAR",
}

local CONTROLLER = "escaped_process"
local USED_KEY = "Item_Escaped_Process_held_used"
local RT_KEY = "Item_Escaped_Process_held_rt"
local FOLLOW_KEY = "Item_Escaped_Process_held_follow"

-- [player_index] = { fam_hash = number, fam = EntityFamiliar }
local active_decoys = {}
local protect_same_frame = {} -- [player_index] = game_frame of last protect

local CFG = {
	decoy_frames = 105,
	invuln_frames = 30,
	min_escape_dist = 100,
	enemy_safe_dist = 60,
	sample_count = 24,
	player_ghost_frames = 14,
	depart_frames = 14,
	appear_frames = 8,
	decoy_pop_frames = 6,
}

local function emit(item, event_name, fields)
	if item and item.emit_probe then
		item.emit_probe(event_name, fields)
	end
end

local function player_index(player)
	if not player then return nil end
	local d = player:GetData()
	local idx = d and d.__Index
	if idx ~= nil then
		return tostring(idx)
	end
	return "tmp_" .. tostring(GetPtrHash(player))
end

local function room_key()
	local level = Game():GetLevel()
	local desc = level and level:GetCurrentRoomDesc()
	local stage = level and level:GetStage() or 0
	local stype = level and level:GetStageType() or 0
	local list = desc and desc.ListIndex or -1
	local dim = 0
	pcall(function()
		dim = level:GetDimension() or 0
	end)
	return string.format("%s:%s:%s:%s", tostring(stage), tostring(stype), tostring(list), tostring(dim))
end

local function used_map()
	local m = save.elses[USED_KEY]
	if type(m) ~= "table" then
		m = {}
		save.elses[USED_KEY] = m
	end
	return m
end

local function used_slot(pidx, rkey)
	return tostring(pidx) .. "|" .. tostring(rkey)
end

local function protection_available(player)
	local pidx = player_index(player)
	if not pidx then return false end
	local m = used_map()
	return m[used_slot(pidx, room_key())] ~= true
end

local function consume_protection(player)
	local pidx = player_index(player)
	if not pidx then return end
	used_map()[used_slot(pidx, room_key())] = true
end

local function clear_level_protection()
	save.elses[USED_KEY] = {}
end

local function living_fam(fam)
	return fam and fam.Exists and fam:Exists() and not fam:IsDead()
end

local function rt_of(fam, create)
	if not fam then return nil end
	local d = fam:GetData()
	local rt = d[RT_KEY]
	if not rt and create then
		rt = {
			state = STATE.READY,
			decoy_left = 0,
			depart_left = 0,
			appear_left = 0,
			decoy_pos = nil,
			pop_left = 0,
			ghosts = nil,
			depart_sprites = nil,
		}
		d[RT_KEY] = rt
	end
	return rt
end

local function claim_detach(fam, item)
	Familiar_Follower_Arbiter.claim(fam, item.own_key .. "held", {
		followers = true,
		delayed = true,
	})
end

local function maintain_detach(fam, item)
	Familiar_Follower_Arbiter.maintain(fam)
end

local function release_detach(fam, item)
	Familiar_Follower_Arbiter.release(fam, item.own_key .. "held")
end

local function set_visible(fam, visible)
	fam.Visible = visible == true
	if visible then
		fam.EntityCollisionClass = EntityCollisionClass.ENTCOLL_NONE
		fam.GridCollisionClass = EntityGridCollisionClass.GRIDCOLL_NONE
	else
		fam.EntityCollisionClass = EntityCollisionClass.ENTCOLL_NONE
		fam.GridCollisionClass = EntityGridCollisionClass.GRIDCOLL_NONE
	end
end

local function clear_decoy_registry(player)
	local pidx = player_index(player)
	if pidx then
		active_decoys[pidx] = nil
	end
end

local function register_decoy(player, fam)
	local pidx = player_index(player)
	if not pidx or not living_fam(fam) then return end
	active_decoys[pidx] = {
		fam_hash = GetPtrHash(fam),
		fam = fam,
	}
end

local function get_active_decoy(player)
	local pidx = player_index(player)
	if not pidx then return nil end
	local row = active_decoys[pidx]
	if not row then return nil end
	local fam = row.fam
	if not living_fam(fam) or GetPtrHash(fam) ~= row.fam_hash then
		active_decoys[pidx] = nil
		return nil
	end
	local rt = rt_of(fam, false)
	if not rt or rt.state ~= STATE.DECOY then
		active_decoys[pidx] = nil
		return nil
	end
	return fam
end

local function destroy_ghosts(rt)
	if not rt or type(rt.ghosts) ~= "table" then return end
	for i = 1, #rt.ghosts do
		local gh = rt.ghosts[i]
		if gh and Ghost.destroy then
			pcall(Ghost.destroy, gh)
		elseif gh and gh.Exists and gh:Exists() then
			gh:Remove()
		end
	end
	rt.ghosts = nil
end

local function spawn_player_escape_ghosts(item, player, origin)
	local appearance = Ghost.capture(player)
	if not appearance then return nil end
	local runtime = Ghost.begin_live_pose_capture(player, appearance)
	local pose = Ghost.capture_live_pose(player, runtime)
	local ghosts = {}
	local dirs = {
		Vector(1, -0.35),
		Vector(-1, -0.25),
		Vector(0.35, 1),
		Vector(-0.55, 0.85),
	}
	for i = 1, 4 do
		local tint = Color(0.75, 1.0, 0.95, 0.55, 0.05, 0.12, 0.08)
		local gh = Ghost.spawn(origin, appearance, {
			owner_key = item.own_key .. "held_ghost",
			tint = tint,
		})
		if gh then
			if pose then
				Ghost.apply_recorded_pose(gh, pose)
			end
			local d = gh:GetData()
			d[item.own_key .. "held_ghost"] = {
				vel = dirs[i]:Normalized() * (3.2 + i * 0.35),
				life = CFG.player_ghost_frames,
				max = CFG.player_ghost_frames,
			}
			ghosts[#ghosts + 1] = gh
		end
	end
	return ghosts
end

local function tick_player_ghosts(rt)
	if not rt or type(rt.ghosts) ~= "table" then return end
	for i = #rt.ghosts, 1, -1 do
		local gh = rt.ghosts[i]
		if not gh or not gh.Exists or not gh:Exists() then
			table.remove(rt.ghosts, i)
		else
			local d = gh:GetData()
			local info = nil
			for k, v in pairs(d) do
				if type(k) == "string" and k:find("held_ghost", 1, true) and type(v) == "table" then
					info = v
					break
				end
			end
			if not info then
				Ghost.destroy(gh)
				table.remove(rt.ghosts, i)
			else
				info.life = (info.life or 0) - 1
				gh.Velocity = info.vel or Vector.Zero
				if info.vel then
					info.vel = info.vel * 0.92
				end
				local t = math.max(0, info.life) / math.max(1, info.max or CFG.player_ghost_frames)
				Ghost.set_tint(gh, Color(0.75, 1.0, 0.95, 0.55 * t, 0.05, 0.12, 0.08))
				local s = gh:GetSprite()
				if s then
					local sc = 0.85 + 0.25 * t
					s.Scale = Vector(sc, sc)
				end
				if info.life <= 0 then
					Ghost.destroy(gh)
					table.remove(rt.ghosts, i)
				end
			end
		end
	end
	if #rt.ghosts == 0 then
		rt.ghosts = nil
	end
end

local function can_stand_at(room, pos, player)
	if not room:IsPositionInRoom(pos, 0) then
		return false
	end
	local flying = player and player.CanFly
	local coll = room:GetGridCollisionAtPos(pos)
	if flying then
		-- Hard walls only; WALL_EXCEPT_PLAYER is player-passable (open doors).
		return coll ~= GridCollisionClass.COLLISION_WALL
	end
	return coll == GridCollisionClass.COLLISION_NONE
		or coll == GridCollisionClass.COLLISION_WALL_EXCEPT_PLAYER
end

local function is_dangerous_landing(room, pos, fires)
	local idx = room:GetGridIndex(pos)
	local grid = room:GetGridEntity(idx)
	if grid then
		local gtype = grid:GetType()
		-- Spikes hurt without needing blocking collision.
		if gtype == GridEntityType.GRID_SPIKES
			or gtype == GridEntityType.GRID_SPIKES_ONOFF
		then
			return true
		end
		if (gtype == GridEntityType.GRID_POOP or gtype == GridEntityType.GRID_TNT)
			and grid.CollisionClass ~= GridCollisionClass.COLLISION_NONE
		then
			return true
		end
	end
	fires = fires or {}
	for i = 1, #fires do
		local fire = fires[i]
		if fire and fire:Exists() and not fire:IsDead() then
			local r = (fire.Size or 12) + 12
			if (fire.Position - pos):Length() < r then
				return true
			end
		end
	end
	return false
end

-- extra_dist: preferred soft padding beyond hard radii.
-- hard overlap always uses player.Size + enemy.Size; extra_dist may be 0 in fallback.
local function enemy_clearance(pos, extra_dist, enemies, player)
	enemies = enemies or {}
	extra_dist = tonumber(extra_dist) or 0
	local player_r = (player and player.Size) or 12
	for _, e in pairs(enemies) do
		if e and e:Exists() and e:IsVulnerableEnemy() then
			local r = player_r + (e.Size or 0) + extra_dist
			if (e.Position - pos):Length() < r then
				return false
			end
		end
	end
	return true
end

local function pick_escape_position(item, player, origin)
	local room = Game():GetRoom()
	local rng = player:GetCollectibleRNG(item.entity)
	local flying = player and player.CanFly == true
	local start_idx = room:GetGridIndex(origin)
	local fires = Isaac.FindByType(EntityType.ENTITY_FIREPLACE, -1, -1, false, false)
	local enemies = auxi.getenemies and auxi.getenemies() or {}
	local meta = {
		can_fly = flying,
		start_grid = start_idx,
		reachable_n = nil,
		landing_n = 0,
		final_grid = nil,
		fallback = false,
	}

	local reachable_set = nil
	local reachable_list = nil
	if not flying then
		reachable_list = auxi.check_path_from({ [start_idx] = true }, {
			pass_check = function(r, index)
				return auxi.can_traverse_ground_grid(r, index)
			end,
		})
		reachable_set = {}
		for i = 1, #reachable_list do
			reachable_set[reachable_list[i]] = true
		end
		meta.reachable_n = #reachable_list
	else
		meta.reachable_n = -1
	end

	local function landing_ok(pos, require_reachable)
		if not pos then return false end
		if not can_stand_at(room, pos, player) then return false end
		if is_dangerous_landing(room, pos, fires) then return false end
		if require_reachable and reachable_set then
			local idx = room:GetGridIndex(pos)
			if not reachable_set[idx] then
				return false
			end
		end
		return true
	end

	local function collect_candidates(min_dist, enemy_extra)
		local best = {}
		if flying then
			for _ = 1, CFG.sample_count do
				local cand = room:GetRandomPosition(20)
				local free = room:FindFreeTilePosition(cand, 40)
				if free then
					cand = free
				end
				if landing_ok(cand, false)
					and (cand - origin):Length() >= min_dist
					and enemy_clearance(cand, enemy_extra, enemies, player)
				then
					best[#best + 1] = cand
				end
			end
			return best
		end

		for i = 1, #reachable_list do
			local idx = reachable_list[i]
			local pos = room:GetGridPosition(idx)
			if landing_ok(pos, true)
				and (pos - origin):Length() >= min_dist
				and enemy_clearance(pos, enemy_extra, enemies, player)
			then
				best[#best + 1] = pos
			end
		end
		return best
	end

	local dist = CFG.min_escape_dist
	local enemy_extra = CFG.enemy_safe_dist
	for pass = 1, 3 do
		local best = collect_candidates(dist, enemy_extra)
		meta.landing_n = #best
		if #best > 0 then
			local pick = best[(rng:RandomInt(#best)) + 1]
			meta.final_grid = room:GetGridIndex(pick)
			return pick, "ok", pass, meta
		end
		dist = dist * 0.55
		enemy_extra = enemy_extra * 0.55
	end

	-- Fallback: keep reachability/landing legality; only hard enemy radii (extra=0).
	local best = {}
	if flying then
		for _ = 1, CFG.sample_count do
			local cand = room:GetRandomPosition(16)
			local free = room:FindFreeTilePosition(cand, 40)
			if free
				and landing_ok(free, false)
				and enemy_clearance(free, 0, enemies, player)
			then
				best[#best + 1] = free
			end
		end
	elseif reachable_list then
		for i = 1, #reachable_list do
			local pos = room:GetGridPosition(reachable_list[i])
			if landing_ok(pos, true)
				and enemy_clearance(pos, 0, enemies, player)
			then
				best[#best + 1] = pos
			end
		end
	end
	meta.landing_n = #best
	if #best > 0 then
		local pick = best[(rng:RandomInt(#best)) + 1]
		meta.final_grid = room:GetGridIndex(pick)
		meta.fallback = true
		return pick, "fallback_stand", 4, meta
	end
	meta.fallback = true
	return nil, "stay", 5, meta
end

local function list_player_familiars(item, player)
	local out = {}
	local tgs = auxi.getothers(nil, EntityType.ENTITY_FAMILIAR, item.familiar)
	for _, fam in pairs(tgs) do
		if living_fam(fam) then
			local owner = auxi.check_spawner_player(fam)
			if owner and auxi.check_for_the_same(owner, player) then
				out[#out + 1] = fam
			end
		end
	end
	return out
end

local function pick_protect_familiar(item, player)
	local fams = list_player_familiars(item, player)
	for i = 1, #fams do
		local rt = rt_of(fams[i], true)
		if rt.state == STATE.READY then
			return fams[i], rt
		end
	end
	return nil, nil
end

local function enter_decoy(item, fam, rt, player, origin)
	rt.state = STATE.DECOY
	rt.decoy_left = CFG.decoy_frames
	rt.decoy_pos = Vector(origin.X, origin.Y)
	rt.pop_left = CFG.decoy_pop_frames
	rt.depart_left = 0
	claim_detach(fam, item)
	fam.Position = rt.decoy_pos
	fam.Velocity = Vector.Zero
	set_visible(fam, true)
	register_decoy(player, fam)
	Familiar_Control_Selector.invalidate(fam)
	emit(item, "DECOY_BEGIN", {
		player_index = player_index(player),
		room = room_key(),
		frames = CFG.decoy_frames,
	})
	emit(item, "FAMILIAR_STATE_CHANGE", {
		state = STATE.DECOY,
		player_index = player_index(player),
	})
end

local function enter_depart(item, fam, rt, player)
	clear_decoy_registry(player)
	rt.state = STATE.DEPART
	rt.decoy_left = 0
	rt.depart_left = CFG.depart_frames
	rt.decoy_pos = Vector(fam.Position.X, fam.Position.Y)
	claim_detach(fam, item)
	set_visible(fam, true)
	Familiar_Control_Selector.invalidate(fam)
	emit(item, "DECOY_END", {
		player_index = player_index(player),
		reason = "depart",
	})
	emit(item, "FAMILIAR_STATE_CHANGE", {
		state = STATE.DEPART,
		player_index = player_index(player),
	})
end

local function enter_hidden(item, fam, rt, player, reason)
	clear_decoy_registry(player)
	destroy_ghosts(rt)
	rt.state = STATE.HIDDEN
	rt.decoy_left = 0
	rt.depart_left = 0
	rt.appear_left = 0
	rt.decoy_pos = nil
	claim_detach(fam, item)
	fam.Velocity = Vector.Zero
	set_visible(fam, false)
	Familiar_Control_Selector.invalidate(fam)
	emit(item, "FAMILIAR_STATE_CHANGE", {
		state = STATE.HIDDEN,
		player_index = player_index(player),
		reason = reason,
	})
end

local function enter_appear(item, fam, rt, player)
	rt.state = STATE.APPEAR
	rt.appear_left = CFG.appear_frames
	rt.decoy_left = 0
	rt.depart_left = 0
	claim_detach(fam, item)
	if player then
		fam.Position = player.Position + Vector(24, -8)
	end
	fam.Velocity = Vector.Zero
	set_visible(fam, true)
	Familiar_Control_Selector.invalidate(fam)
	emit(item, "FAMILIAR_STATE_CHANGE", {
		state = STATE.APPEAR,
		player_index = player_index(player),
	})
end

local function enter_ready(item, fam, rt, player)
	clear_decoy_registry(player)
	destroy_ghosts(rt)
	rt.state = STATE.READY
	rt.decoy_left = 0
	rt.depart_left = 0
	rt.appear_left = 0
	rt.decoy_pos = nil
	rt.pop_left = 0
	release_detach(fam, item)
	set_visible(fam, true)
	fam:GetData()[FOLLOW_KEY] = nil
	Familiar_Control_Selector.invalidate(fam)
	emit(item, "FAMILIAR_STATE_CHANGE", {
		state = STATE.READY,
		player_index = player_index(player),
	})
end

local function sync_visibility_for_room(item, fam, player)
	local rt = rt_of(fam, true)
	if rt.state == STATE.DECOY or rt.state == STATE.DEPART or rt.state == STATE.APPEAR then
		return
	end
	if protection_available(player) then
		if rt.state == STATE.HIDDEN then
			enter_appear(item, fam, rt, player)
		elseif rt.state ~= STATE.READY then
			enter_ready(item, fam, rt, player)
		end
	else
		if rt.state ~= STATE.HIDDEN then
			enter_hidden(item, fam, rt, player, "no_quota")
		end
	end
end

local function trigger_protect(item, player, amt, flag, source)
	if not g.is_gameplay_world_active or not g.is_gameplay_world_active() then
		emit(item, "PROTECT_SKIP", { reason = "no_world" })
		return false
	end
	if not player or not auxi.has_have_coll(player, item.entity) then
		return false
	end
	if not auxi.is_damage_from_enemy(player, amt, flag, source, nil) then
		emit(item, "PROTECT_SKIP", { reason = "not_enemy_damage" })
		return false
	end
	if not protection_available(player) then
		emit(item, "PROTECT_SKIP", { reason = "no_quota", room = room_key() })
		return false
	end

	local pidx = player_index(player)
	local frame = Game():GetFrameCount()
	if pidx and protect_same_frame[pidx] == frame then
		emit(item, "PROTECT_SKIP", { reason = "same_frame" })
		return false
	end

	local fam, rt = pick_protect_familiar(item, player)
	if not fam or not rt then
		emit(item, "PROTECT_SKIP", { reason = "no_ready_familiar" })
		return false
	end

	protect_same_frame[pidx] = frame
	consume_protection(player)

	local origin = Vector(player.Position.X, player.Position.Y)
	local ghosts = spawn_player_escape_ghosts(item, player, origin)
	rt.ghosts = ghosts

	local dest, kind, pass, meta = pick_escape_position(item, player, origin)
	meta = meta or {}
	if dest then
		player.Position = dest
		player.Velocity = Vector.Zero
		emit(item, "TELEPORT_SELECTED", {
			kind = kind,
			pass = pass,
			from_x = origin.X,
			from_y = origin.Y,
			to_x = dest.X,
			to_y = dest.Y,
			can_fly = meta.can_fly,
			start_grid = meta.start_grid,
			reachable_n = meta.reachable_n,
			landing_n = meta.landing_n,
			final_grid = meta.final_grid,
			fallback = meta.fallback == true,
		})
	else
		emit(item, "TELEPORT_FALLBACK", {
			reason = "stay",
			can_fly = meta.can_fly,
			start_grid = meta.start_grid,
			reachable_n = meta.reachable_n,
			landing_n = meta.landing_n,
			fallback = true,
		})
	end

	player:SetMinDamageCooldown(CFG.invuln_frames)
	enter_decoy(item, fam, rt, player, origin)

	-- Hide sibling familiars after decoy finishes; for now mark others HIDDEN once decoy ends.
	-- Multi-copy: only one decoy; others go HIDDEN immediately (quota spent).
	local siblings = list_player_familiars(item, player)
	for i = 1, #siblings do
		local other = siblings[i]
		if GetPtrHash(other) ~= GetPtrHash(fam) then
			local ort = rt_of(other, true)
			enter_hidden(item, other, ort, player, "quota_spent")
		end
	end

	emit(item, "PROTECT_TRIGGER", {
		player_index = pidx,
		room = room_key(),
		amt = amt,
		flag = flag,
		teleport = dest ~= nil,
	})
	return true
end

local function tick_depart_visual(fam, rt)
	local t = math.max(0, rt.depart_left) / math.max(1, CFG.depart_frames)
	local s = fam:GetSprite()
	if s then
		local sc = 0.35 + 0.65 * t
		s.Scale = Vector(sc, sc)
		s.Color = Color(1, 1, 1, t, 0.1, 0.2, 0.15)
	end
end

local function tick_appear_visual(fam, rt)
	local t = 1 - (math.max(0, rt.appear_left) / math.max(1, CFG.appear_frames))
	local s = fam:GetSprite()
	if s then
		local sc = 0.7 + 0.3 * t
		s.Scale = Vector(sc, sc)
		s.Color = Color(1, 1, 1, 0.35 + 0.65 * t, 0, 0, 0)
	end
end

local function tick_decoy_visual(fam, rt)
	local s = fam:GetSprite()
	if not s then return end
	if (rt.pop_left or 0) > 0 then
		local t = rt.pop_left / math.max(1, CFG.decoy_pop_frames)
		local sc = 1.0 + 0.35 * t
		s.Scale = Vector(sc, sc)
		s.Color = Color(1.1, 1.15, 1.05, 1, 0.05, 0.08, 0.02)
	else
		local breath = 1.0 + 0.04 * math.sin(Game():GetFrameCount() * 0.18)
		s.Scale = Vector(breath, breath)
		s.Color = Color(1, 1, 1, 1, 0, 0, 0)
	end
end

local BASE_ANIM = "Float"

local function ensure_float_anim(fam)
	local s = fam and fam:GetSprite()
	if not s then return end
	if not s:IsPlaying(BASE_ANIM) then
		-- Continue from current pose when possible; avoid forced restart height pops.
		s:Play(BASE_ANIM, false)
	end
end

local function reset_sprite_presentation(fam)
	local s = fam and fam:GetSprite()
	if not s then return end
	s.Scale = Vector(1, 1)
	s.Color = Color(1, 1, 1, 1, 0, 0, 0)
	ensure_float_anim(fam)
end

function held.install(item)
	item.familiar = enums.Familiars.Escaped_Process
	item.HELD_CONTROLLER = CONTROLLER
	item.HELD_STATE = STATE
	item.held_cfg = CFG

	function item.emit_probe(event_name, fields)
		-- wired from pedestal module's plog via install hook below
		if item._held_probe_bridge then
			item._held_probe_bridge(event_name, fields)
		end
	end

	Familiar_Control_Selector.register(CONTROLLER, 40, function(fam)
		if not fam or fam.Variant ~= item.familiar then
			return false
		end
		local rt = rt_of(fam, false)
		if not rt then return false end
		return rt.state == STATE.DECOY
			or rt.state == STATE.DEPART
			or rt.state == STATE.HIDDEN
			or rt.state == STATE.APPEAR
	end)

	table.insert(item.ToCall, #item.ToCall + 1, {
		CallBack = ModCallbacks.MC_EVALUATE_CACHE,
		params = nil,
		Function = function(_, player, cacheFlag)
			if cacheFlag ~= CacheFlag.CACHE_FAMILIARS then return end
			local cnt = player:GetCollectibleNum(item.entity)
				+ player:GetEffects():GetCollectibleEffectNum(item.entity)
			player:CheckFamiliar(
				item.familiar,
				cnt,
				player:GetCollectibleRNG(item.entity),
				Isaac.GetItemConfig():GetCollectible(item.entity)
			)
		end,
	})

	table.insert(item.ToCall, #item.ToCall + 1, {
		CallBack = ModCallbacks.MC_FAMILIAR_INIT,
		params = item.familiar,
		Function = function(_, fam)
			local rt = rt_of(fam, true)
			local player = auxi.check_spawner_player(fam)
			reset_sprite_presentation(fam)
			fam.EntityCollisionClass = EntityCollisionClass.ENTCOLL_NONE
			fam.GridCollisionClass = EntityGridCollisionClass.GRIDCOLL_NONE
			if player and protection_available(player) then
				enter_ready(item, fam, rt, player)
			else
				enter_hidden(item, fam, rt, player, "init_no_quota")
			end
		end,
	})

	table.insert(item.ToCall, #item.ToCall + 1, {
		CallBack = ModCallbacks.MC_FAMILIAR_UPDATE,
		params = item.familiar,
		Function = function(_, fam)
			local player = auxi.check_spawner_player(fam)
			local rt = rt_of(fam, true)
			tick_player_ghosts(rt)

			if not Familiar_Control_Selector.is_owner(fam, CONTROLLER) then
				if rt.state == STATE.READY then
					local d = fam:GetData()
					if not d[FOLLOW_KEY] then
						if QF.should_player_follow(fam) then
							fam:AddToFollowers()
						end
						d[FOLLOW_KEY] = true
					end
					if QF.should_player_follow(fam) then
						fam:FollowParent()
					end
					reset_sprite_presentation(fam)
				end
				return
			end

			maintain_detach(fam, item)
			fam.Velocity = Vector.Zero

			if rt.state == STATE.DECOY then
				if rt.decoy_pos then
					fam.Position = rt.decoy_pos
				end
				if (rt.pop_left or 0) > 0 then
					rt.pop_left = rt.pop_left - 1
				end
				ensure_float_anim(fam)
				tick_decoy_visual(fam, rt)
				rt.decoy_left = (rt.decoy_left or 0) - 1
				local room = Game():GetRoom()
				if rt.decoy_left <= 0 or room:IsClear() then
					enter_depart(item, fam, rt, player)
				end
			elseif rt.state == STATE.DEPART then
				if rt.decoy_pos then
					fam.Position = rt.decoy_pos
				end
				ensure_float_anim(fam)
				rt.depart_left = (rt.depart_left or 0) - 1
				tick_depart_visual(fam, rt)
				if rt.depart_left <= 0 then
					enter_hidden(item, fam, rt, player, "depart_done")
				end
			elseif rt.state == STATE.HIDDEN then
				set_visible(fam, false)
				if player then
					fam.Position = player.Position
				end
			elseif rt.state == STATE.APPEAR then
				ensure_float_anim(fam)
				rt.appear_left = (rt.appear_left or 0) - 1
				tick_appear_visual(fam, rt)
				if rt.appear_left <= 0 then
					enter_ready(item, fam, rt, player)
				end
			end
		end,
	})

	table.insert(item.pre_ToCall, #item.pre_ToCall + 1, {
		CallBack = ModCallbacks.MC_ENTITY_TAKE_DMG,
		params = EntityType.ENTITY_PLAYER,
		Function = function(_, ent, amt, flag, source, _cooldown)
			local player = ent:ToPlayer()
			if not player then return end
			if trigger_protect(item, player, amt, flag, source) then
				return false
			end
		end,
	})

	table.insert(item.ToCall, #item.ToCall + 1, {
		CallBack = ModCallbacks.MC_NPC_PICK_TARGET,
		params = nil,
		Function = function(_, _npc, currentTarget)
			if not currentTarget then return end
			local player = currentTarget:ToPlayer()
			if not player then return end
			local decoy = get_active_decoy(player)
			if decoy then
				return decoy
			end
		end,
	})

	table.insert(item.ToCall, #item.ToCall + 1, {
		CallBack = ModCallbacks.MC_POST_NEW_ROOM,
		params = nil,
		Function = function(_)
			active_decoys = {}
			protect_same_frame = {}
			if not auxi.have_player_has_collectible or not auxi.have_player_has_collectible(item.entity) then
				return
			end
			local tgs = auxi.getothers(nil, EntityType.ENTITY_FAMILIAR, item.familiar)
			for _, fam in pairs(tgs) do
				if living_fam(fam) then
					local player = auxi.check_spawner_player(fam)
					local rt = rt_of(fam, true)
					if rt.state == STATE.DECOY or rt.state == STATE.DEPART or rt.state == STATE.APPEAR then
						-- Leaving mid-decoy: drop bait, sync to room quota.
						destroy_ghosts(rt)
						rt.state = STATE.HIDDEN
						rt.decoy_left = 0
						rt.depart_left = 0
						rt.appear_left = 0
						rt.decoy_pos = nil
					end
					if player then
						sync_visibility_for_room(item, fam, player)
					end
				end
			end
			emit(item, "PROTECTION_REFRESH", { room = room_key() })
		end,
	})

	table.insert(item.myToCall, #item.myToCall + 1, {
		CallBack = enums.Callbacks.PRE_NEW_LEVEL,
		params = nil,
		Function = function(_)
			clear_level_protection()
			active_decoys = {}
		end,
	})

	table.insert(item.myToCall, #item.myToCall + 1, {
		CallBack = enums.Callbacks.PRE_GAME_STARTED,
		params = nil,
		Function = function(_, continue)
			active_decoys = {}
			protect_same_frame = {}
			if not continue then
				clear_level_protection()
			end
		end,
	})

	-- ---- Debug API ----
	function item.held_debug_snapshot(player)
		player = player or Isaac.GetPlayer(0)
		local fams = list_player_familiars(item, player)
		local states = {}
		for i = 1, #fams do
			local rt = rt_of(fams[i], false)
			states[#states + 1] = {
				state = rt and rt.state or "?",
				visible = fams[i].Visible,
				decoy_left = rt and rt.decoy_left or 0,
				hash = GetPtrHash(fams[i]),
			}
		end
		return {
			room = room_key(),
			player_index = player_index(player),
			quota_available = protection_available(player),
			familiar_count = #fams,
			states = states,
			cfg = {
				decoy_frames = CFG.decoy_frames,
				invuln_frames = CFG.invuln_frames,
				min_escape_dist = CFG.min_escape_dist,
				enemy_safe_dist = CFG.enemy_safe_dist,
				sample_count = CFG.sample_count,
			},
			active_decoy = get_active_decoy(player) ~= nil,
		}
	end

	function item.held_debug_status_text()
		local snap = item.held_debug_snapshot()
		local lines = {}
		lines[#lines + 1] = string.format(
			"Held | room=%s | quota=%s | familiars=%s | decoy=%s",
			tostring(snap.room),
			snap.quota_available and "YES" or "NO",
			tostring(snap.familiar_count),
			snap.active_decoy and "ON" or "off"
		)
		for i = 1, #snap.states do
			local st = snap.states[i]
			lines[#lines + 1] = string.format(
				"  [%s] %s vis=%s decoy_left=%s",
				tostring(st.hash),
				tostring(st.state),
				tostring(st.visible),
				tostring(st.decoy_left)
			)
		end
		lines[#lines + 1] = string.format(
			"cfg decoy=%sf invuln=%sf minDist=%s enemy=%s samples=%s",
			tostring(CFG.decoy_frames),
			tostring(CFG.invuln_frames),
			tostring(CFG.min_escape_dist),
			tostring(CFG.enemy_safe_dist),
			tostring(CFG.sample_count)
		)
		return table.concat(lines, "\n")
	end

	function item.held_debug_restore_quota(player)
		player = player or Isaac.GetPlayer(0)
		local pidx = player_index(player)
		if pidx then
			used_map()[used_slot(pidx, room_key())] = nil
		end
		local fams = list_player_familiars(item, player)
		for i = 1, #fams do
			sync_visibility_for_room(item, fams[i], player)
		end
		emit(item, "PROTECTION_REFRESH", { reason = "debug_restore", room = room_key() })
		return "quota restored"
	end

	function item.held_debug_end_decoy(player)
		player = player or Isaac.GetPlayer(0)
		local fams = list_player_familiars(item, player)
		for i = 1, #fams do
			local rt = rt_of(fams[i], false)
			if rt and rt.state == STATE.DECOY then
				enter_depart(item, fams[i], rt, player)
			end
		end
		return "decoy ended"
	end

	function item.held_debug_force_protect(player)
		player = player or Isaac.GetPlayer(0)
		-- nil source matches auxi.is_damage_from_enemy combat-damage semantics.
		local ok = trigger_protect(item, player, 1, 0, nil)
		return ok and "protect triggered" or "protect skipped"
	end

	function item.held_debug_force_vfx(player)
		player = player or Isaac.GetPlayer(0)
		local origin = Vector(player.Position.X, player.Position.Y)
		local ghosts = spawn_player_escape_ghosts(item, player, origin)
		local fams = list_player_familiars(item, player)
		if fams[1] then
			local rt = rt_of(fams[1], true)
			rt.ghosts = ghosts
		end
		return "vfx spawned"
	end

	function item.held_debug_set_cfg(key, value)
		if CFG[key] == nil then
			return "unknown key"
		end
		local n = tonumber(value)
		if not n then return "bad value" end
		CFG[key] = n
		return key .. "=" .. tostring(n)
	end

	function item.held_debug_reset_cfg()
		CFG.decoy_frames = 105
		CFG.invuln_frames = 30
		CFG.min_escape_dist = 100
		CFG.enemy_safe_dist = 60
		CFG.sample_count = 24
		CFG.player_ghost_frames = 14
		CFG.depart_frames = 14
		CFG.appear_frames = 8
		CFG.decoy_pop_frames = 6
		return "held cfg reset"
	end
end

return held
