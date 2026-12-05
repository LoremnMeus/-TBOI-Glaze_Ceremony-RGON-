local enums = require("Qing_Remaster_scripts.core.enums")
local config = require("Qing_Remaster_scripts.items.minimal_mushroom.config")
local motion = require("Qing_Remaster_scripts.items.minimal_mushroom.motion")
local scale_progress = require("Qing_Remaster_scripts.items.minimal_mushroom.scale_progress")
local consistance_holder = require("Qing_Remaster_scripts.others.Consistance_holder")

local M = {}

local actives = {} -- GetPtrHash -> npc
local molecule_pairs = {} -- cleared each update_all

local function owner_player(ent)
	local data = ent:GetData()[config.DATA_KEY]
	if data and data.owner_index then
		for i = 0, Game():GetNumPlayers() - 1 do
			local p = Isaac.GetPlayer(i)
			if p and p:GetData().__Index == data.owner_index then
				return p
			end
		end
	end
	return Isaac.GetPlayer(0)
end

local function damage_amount(ent, special)
	local player = owner_player(ent)
	local base = player and player.Damage or 3.5
	local mul = special and config.CONTACT.special_mul or config.CONTACT.normal_mul
	return math.max(0.5, base * mul)
end

local function contact_ok(data, target, special_cd)
	data.hit_cd = data.hit_cd or {}
	local hash = GetPtrHash(target)
	local now = Game():GetFrameCount()
	local cd = special_cd or math.floor(config.CONTACT.cooldown * 30 + 0.5)
	local last = data.hit_cd[hash] or -9999
	if now - last < cd then return false end
	data.hit_cd[hash] = now
	return true
end

local function scaled_radius(base, data)
	return (base or config.CONTACT.base_radius) * math.max(0.2, data.visual_scale or 1)
end

local function combat_ready(data)
	if not data or data.role == "exit" then return false end
	return (data.visual_scale or 0) >= (config.CONTACT.combat_scale_min or 0.35)
end

local function hurt_enemies_near(ent, data, base_radius, special, cd)
	if not combat_ready(data) then return end
	local radius = scaled_radius(base_radius, data)
	local list = Isaac.FindInRadius(ent.Position, radius, EntityPartition.ENEMY)
	for _, e in ipairs(list) do
		if e and e:Exists() and not e:IsDead() and e:IsVulnerableEnemy()
			and not e:HasEntityFlags(EntityFlag.FLAG_FRIENDLY)
			and e.Type ~= EntityType.ENTITY_FIREPLACE
			and GetPtrHash(e) ~= GetPtrHash(ent) then
			if e.Type == 996 and e.Variant == enums.Entities.Minimal_Micro then
				-- peer micros: contact handled by specific AI (phage)
			else
				if contact_ok(data, e, cd) then
					e:TakeDamage(damage_amount(ent, special), 0, EntityRef(ent), 0)
				end
			end
		end
	end
end

local function is_micro(e)
	return e and e.Type == 996 and e.Variant == enums.Entities.Minimal_Micro
end

local function is_microbe_species(species)
	return config.MICROBE_SPECIES[species] == true
end

local function find_microbe(ent, range)
	local best, best_d2
	for _, other in pairs(actives) do
		if other and other:Exists() and not other:IsDead() and GetPtrHash(other) ~= GetPtrHash(ent) then
			local d = other:GetData()[config.DATA_KEY]
			if d and d.role ~= "exit" and not d.exiting and is_microbe_species(d.species) then
				local d2 = ent.Position:DistanceSquared(other.Position)
				if d2 <= (range * range) and (not best_d2 or d2 < best_d2) then
					best, best_d2 = other, d2
				end
			end
		end
	end
	return best
end

local function clear_parts(data)
	if not data or not data.parts then return end
	for _, p in ipairs(data.parts) do
		if p and p:Exists() then p:Remove() end
	end
	data.parts = {}
end

local function part_anim_for(species)
	if species == config.SPECIES.ATOM then
		return "electron"
	end
	if species == config.SPECIES.CHAIN_VIRUS then
		return "chain_node"
	end
	return "Idle"
end

local function ensure_parts(ent, data, count)
	data.parts = data.parts or {}
	local variant = enums.Entities.Minimal_Micro_Part
	local anim = part_anim_for(data.species)
	while #data.parts < count do
		local part = Isaac.Spawn(EntityType.ENTITY_EFFECT, variant, 0, ent.Position, Vector(0, 0), ent)
		if part then
			part:ClearEntityFlags(EntityFlag.FLAG_APPEAR)
			part:GetSprite():Play(anim, true)
			data.parts[#data.parts + 1] = part
		else
			break
		end
	end
	local alive = {}
	for _, p in ipairs(data.parts) do
		if p and p:Exists() then alive[#alive + 1] = p end
	end
	data.parts = alive
	return data.parts
end

local function sync_consistance(ent, data)
	local d = ent:GetData()
	d._Data = d._Data or {}
	d._Data[config.OWN_KEY] = {
		species = data.species,
		role = data.role,
		owner_index = data.owner_index,
		split_depth = data.split_depth or 0,
		splits_left = data.splits_left,
		orbit_phase = data.orbit_phase,
		exit_from = data.exit_from,
		exit_to = data.exit_to,
		exit_elapsed = data.exit_elapsed,
		exit_frames = data.exit_frames,
		grow_from = data.grow_from,
		grow_to = data.grow_to,
		grow_frames = data.grow_frames,
		grow_total = data.grow_total,
		split_cd = data.split_cd,
		attach_left = data.attach_left,
		host_kind = data.host_kind,
		detach_grace = data.detach_grace,
		approach_dx = data.approach_dx,
		approach_dy = data.approach_dy,
	}
	consistance_holder.try_hold_entity(ent, config.OWN_KEY, config.CONSISTANCE)
end

local function permanent_remove_record(ent)
	consistance_holder.try_remove_entity(ent, config.OWN_KEY)
end

function M.unregister(ent)
	if not ent then return end
	local hash = GetPtrHash(ent)
	local data = ent:GetData()[config.DATA_KEY]
	if data then clear_parts(data) end
	actives[hash] = nil
end

function M.register(ent)
	if not ent then return end
	actives[GetPtrHash(ent)] = ent
end

function M.clear_registry_only()
	for hash, ent in pairs(actives) do
		if ent and ent:Exists() then
			local data = ent:GetData()[config.DATA_KEY]
			if data then clear_parts(data) end
		end
		actives[hash] = nil
	end
end

function M.clear_all(remove_entities)
	for hash, ent in pairs(actives) do
		if ent and ent:Exists() then
			local data = ent:GetData()[config.DATA_KEY]
			if data then clear_parts(data) end
			if remove_entities then
				data = data or {}
				data.exiting = true
				ent:GetData()[config.DATA_KEY] = data
				ent:AddEntityFlags(EntityFlag.FLAG_NO_REWARD)
				permanent_remove_record(ent)
				ent:Remove()
			end
		end
		actives[hash] = nil
	end
end

function M.count()
	local n = 0
	for _, ent in pairs(actives) do
		if ent and ent:Exists() and not ent:IsDead() then n = n + 1 end
	end
	return n
end

function M.count_by_role()
	local out = { current = 0, next = 0, exit = 0 }
	for _, ent in pairs(actives) do
		if ent and ent:Exists() and not ent:IsDead() then
			local data = ent:GetData()[config.DATA_KEY]
			local role = data and data.role or "current"
			out[role] = (out[role] or 0) + 1
		end
	end
	return out
end

function M.count_species(species)
	local n = 0
	for _, ent in pairs(actives) do
		if ent and ent:Exists() and not ent:IsDead() then
			local data = ent:GetData()[config.DATA_KEY]
			if data and data.species == species and data.role ~= "exit" then
				n = n + 1
			end
		end
	end
	return n
end

function M.list()
	local out = {}
	for _, ent in pairs(actives) do
		if ent and ent:Exists() and not ent:IsDead() then
			out[#out + 1] = ent
		end
	end
	return out
end

function M.rebind_room_entities()
	M.clear_registry_only()
	local variant = enums.Entities.Minimal_Micro
	if not variant or variant < 0 then return 0 end
	local list = Isaac.FindByType(996, variant, -1, false, false)
	local n = 0
	for _, ent in ipairs(list) do
		if ent and ent:Exists() then
			if not M.try_restore(ent) then
				M.bootstrap_from_subtype(ent)
			end
			if ent:GetData()[config.DATA_KEY] then
				n = n + 1
			end
		end
	end
	return n
end

-- Align restored micros with current world_scale (exit outdated bands).
function M.reconcile_to_world_scale(world)
	world = tonumber(world) or scale_progress.get_world_scale()
	local changed = false
	if world <= 0 then
		for _, ent in ipairs(M.list()) do
			local data = ent:GetData()[config.DATA_KEY]
			if data and data.role ~= "exit" and not data.exiting then
				M.begin_exit(ent, data.visual_scale or ent.SpriteScale.X)
				changed = true
			end
		end
		return changed
	end
	for _, ent in ipairs(M.list()) do
		local data = ent:GetData()[config.DATA_KEY]
		if data and data.role ~= "exit" and not data.exiting then
			local band = config.SPECIES_SCALE[data.species]
			if band == nil then
				band = world
			end
			if band ~= world then
				M.begin_exit(ent, data.visual_scale or ent.SpriteScale.X)
				changed = true
			elseif data.role ~= "current" then
				data.role = "current"
				data.grow_frames = nil
				ent:GetData()[config.DATA_KEY] = data
				sync_consistance(ent, data)
				changed = true
			end
		end
	end
	return changed
end

local function apply_restored_flags(ent, npc, data)
	ent:AddEntityFlags(EntityFlag.FLAG_FRIENDLY | EntityFlag.FLAG_NO_TARGET | EntityFlag.FLAG_NO_REWARD)
	npc.CanShutDoors = false
	if config.GROUND_SPECIES[data.species] then
		ent.GridCollisionClass = EntityGridCollisionClass.GRIDCOLL_GROUND
	else
		ent.GridCollisionClass = EntityGridCollisionClass.GRIDCOLL_WALLS
	end
	local anim = config.SPECIES_ANIM[data.species]
	if anim then ent:GetSprite():Play(anim, true) end
end

-- Restore from Consistance payload only (safe during INIT).
function M.try_restore(ent)
	if not ent then return false end
	local npc = ent:ToNPC()
	if not npc or npc.Variant ~= enums.Entities.Minimal_Micro then return false end
	local existing = ent:GetData()[config.DATA_KEY]
	if existing then
		M.register(ent)
		return true
	end
	if not consistance_holder.try_check_entity(ent, config.OWN_KEY) then
		return false
	end
	local stored = ent:GetData()._Data and ent:GetData()._Data[config.OWN_KEY]
	if type(stored) ~= "table" then return false end
	local data = {
		species = stored.species or npc.SubType,
		role = stored.role or "current",
		owner_index = stored.owner_index,
		split_depth = stored.split_depth or 0,
		splits_left = stored.splits_left or 0,
		orbit_phase = stored.orbit_phase,
		exit_from = stored.exit_from,
		exit_to = stored.exit_to,
		exit_elapsed = stored.exit_elapsed,
		exit_frames = stored.exit_frames,
		grow_from = stored.grow_from,
		grow_to = stored.grow_to,
		grow_frames = stored.grow_frames,
		grow_total = stored.grow_total,
		split_cd = stored.split_cd,
		attach_left = stored.attach_left,
		host_kind = stored.host_kind,
		detach_grace = stored.detach_grace,
		approach_dx = stored.approach_dx,
		approach_dy = stored.approach_dy,
		exiting = false,
	}
	-- Safe rebuild incomplete exit/grow after restore.
	if data.role == "exit" and (not data.exit_from or not data.exit_to) then
		data.exit_from = data.visual_scale or 1
		data.exit_to = math.max(data.exit_from * 1.6, config.VISUAL.exit_mul)
		data.exit_elapsed = data.exit_elapsed or 0
		data.exit_frames = data.exit_frames or config.TRANSITION.frames
	end
	ent:GetData()[config.DATA_KEY] = data
	apply_restored_flags(ent, npc, data)
	M.register(ent)
	sync_consistance(ent, data)
	return true
end

-- Rewind/rebind fallback when Consistance miss but NPC still exists.
function M.bootstrap_from_subtype(ent)
	if not ent then return false end
	local npc = ent:ToNPC()
	if not npc or npc.Variant ~= enums.Entities.Minimal_Micro then return false end
	if ent:GetData()[config.DATA_KEY] then
		M.register(ent)
		return true
	end
	local species = npc.SubType
	if not config.SPECIES_ANIM[species] then return false end
	local data = {
		species = species,
		role = "current",
		owner_index = nil,
		split_depth = 0,
		splits_left = 0,
		exiting = false,
	}
	ent:GetData()[config.DATA_KEY] = data
	apply_restored_flags(ent, npc, data)
	M.register(ent)
	sync_consistance(ent, data)
	return true
end

-- Micro size is independent of player shrink. Normal = 1.0; grow/exit use dedicated tweens.
function M.target_scale_for_role(role, _dive, _world_scale)
	if role == "exit" then
		return config.VISUAL.exit_mul or config.TRANSITION.exit_mul or 2.2
	end
	return config.VISUAL.normal or 1.0
end

local function sync_collision_and_shadow(ent, data, mul)
	local combat = combat_ready(data)
	if combat then
		ent.EntityCollisionClass = EntityCollisionClass.ENTCOLL_ALL
		ent.Size = (config.VISUAL.base_collision_radius or 10) * math.max(0.35, mul)
	else
		ent.EntityCollisionClass = EntityCollisionClass.ENTCOLL_NONE
		ent.Size = 0.01
	end
	if ent.SetShadowSize then
		local base = config.VISUAL.base_shadow or 0.08
		if mul < 0.2 then
			ent:SetShadowSize(0)
		else
			ent:SetShadowSize(base * mul)
		end
	end
end

local function apply_visual_scale(ent, data)
	local role = data.role or "current"
	local mul

	if role == "exit" then
		local dur = math.max(1, data.exit_frames or config.TRANSITION.frames)
		local t = (data.exit_elapsed or 0) / dur
		if t > 1 then t = 1 end
		local te = t * t -- accelerating screen growth
		if data.exit_screen_to then
			-- Screen-visible inflate: entity_scale = base * g(t) / zoom(t)
			local g0 = data.exit_screen_from or 1
			local g1 = data.exit_screen_to or 4
			local g = g0 + (g1 - g0) * te
			local zoom = scale_progress.get_fx_zoom and scale_progress.get_fx_zoom() or 1
			if zoom < 0.05 then zoom = 0.05 end
			local base = data.exit_base or data.exit_from or 1
			mul = (base * g) / zoom
		else
			local from = data.exit_from or 1
			local to = data.exit_to or config.VISUAL.exit_mul
			mul = from + (to - from) * te
		end
	elseif data.grow_frames and data.grow_frames > 0 and data.grow_from and data.grow_to then
		local total = data.grow_total or config.TRANSITION.frames or config.AI.grow_frames
		local t = 1 - (data.grow_frames / math.max(1, total))
		if t < 0 then t = 0 end
		if t > 1 then t = 1 end
		-- Smooth grow-in.
		local tg = t * t * (3 - 2 * t)
		mul = data.grow_from + (data.grow_to - data.grow_from) * tg
	else
		mul = M.target_scale_for_role(role)
	end

	data.visual_scale = mul
	-- SpriteScale only: avoid stacking NPC.Scale with SpriteScale.
	ent.SpriteScale = Vector(mul, mul)
	sync_collision_and_shadow(ent, data, mul)
	local alpha = 1
	if role == "exit" then
		local dur = math.max(1, data.exit_frames or config.TRANSITION.frames)
		local t = (data.exit_elapsed or 0) / dur
		if t > 1 then t = 1 end
		-- Hold opacity early, fade late.
		if t < 0.55 then
			alpha = 1
		else
			alpha = math.max(0, 1 - (t - 0.55) / 0.45)
		end
	elseif data.grow_frames and data.grow_frames > 0 then
		local total = data.grow_total or config.TRANSITION.frames or config.AI.grow_frames
		local t = 1 - (data.grow_frames / math.max(1, total))
		if t < 0 then t = 0 end
		if t > 1 then t = 1 end
		alpha = math.max(0, math.min(1, t * 1.25))
	elseif mul < 0.12 then
		alpha = math.max(0.15, mul / 0.12)
	end
	local spr = ent:GetSprite()
	spr.Color = Color(1, 1, 1, alpha)
end

local function update_parts_visual(ent, data, alpha)
	if not data.parts then return end
	local mul = data.visual_scale or 1
	for _, p in ipairs(data.parts) do
		if p and p:Exists() then
			local ps = 0.55 * mul
			if data.species == config.SPECIES.ATOM then
				ps = 0.45 * mul
			end
			local spr = p:GetSprite()
			spr.Scale = Vector(ps, ps)
			spr.Color = Color(1, 1, 1, alpha or 1)
		end
	end
end

function M.begin_exit(ent, from_scale, opts)
	if not ent or not ent:Exists() then return end
	opts = opts or {}
	local data = ent:GetData()[config.DATA_KEY] or {}
	data.role = "exit"
	data.exiting = false -- still update until finished
	data.exit_from = from_scale or data.visual_scale or 1
	data.exit_base = data.exit_from
	data.exit_screen_from = nil
	data.exit_screen_to = nil
	data.exit_to = nil
	if opts.exit_screen_to then
		data.exit_screen_from = opts.exit_screen_from or 1
		data.exit_screen_to = opts.exit_screen_to
	elseif opts.exit_to then
		data.exit_to = opts.exit_to
	else
		data.exit_to = math.max(data.exit_from * 1.6, config.VISUAL.exit_mul)
	end
	data.exit_elapsed = 0
	data.exit_frames = opts.exit_frames or config.TRANSITION.exit_frames or config.TRANSITION.frames
	-- Keep chain nodes / electrons through exit; remove only at finish.
	data.attached_hash = nil
	ent:AddEntityFlags(EntityFlag.FLAG_NO_REWARD | EntityFlag.FLAG_FRIENDLY | EntityFlag.FLAG_NO_TARGET)
	ent:GetData()[config.DATA_KEY] = data
	sync_consistance(ent, data)
end

function M.promote_to_current(ent, from_scale)
	-- V0.5: no standing next-preview units; kept for debug/compat grow-in.
	if not ent or not ent:Exists() then return end
	local data = ent:GetData()[config.DATA_KEY] or {}
	local to = M.target_scale_for_role("current")
	data.role = "current"
	data.grow_from = from_scale or data.visual_scale or (config.TRANSITION.spawn_from or 0.05)
	if data.grow_from > to then
		to = data.grow_from
	end
	data.grow_to = to
	data.grow_total = config.TRANSITION.frames
	data.grow_frames = config.TRANSITION.frames
	ent:GetData()[config.DATA_KEY] = data
	sync_consistance(ent, data)
end

local function finish_exit(ent, data)
	clear_parts(data)
	data.exiting = true
	ent:AddEntityFlags(EntityFlag.FLAG_NO_REWARD)
	permanent_remove_record(ent)
	ent:Remove()
	M.unregister(ent)
end

local function tick_exit_parts(ent, data)
	-- Preserve structure motion while exiting (no attack / attach / split).
	if data.species == config.SPECIES.CHAIN_VIRUS then
		local parts = ensure_parts(ent, data, config.AI.chain_nodes)
		motion.follow_chain(ent, parts, config.AI.chain_spacing * (data.visual_scale or 1))
	elseif data.species == config.SPECIES.ATOM then
		data.orbit_phase = (data.orbit_phase or 0) + config.AI.orbit_speed
		local parts = ensure_parts(ent, data, 1)
		local electron = parts[1]
		if electron and electron:Exists() then
			local r = config.AI.orbit_radius * (data.visual_scale or 1)
			electron.Position = ent.Position + Vector(math.cos(data.orbit_phase) * r, math.sin(data.orbit_phase) * r)
			electron.Velocity = Vector(0, 0)
		end
	end
	local dur = math.max(1, data.exit_frames or config.TRANSITION.frames)
	local t = (data.exit_elapsed or 0) / dur
	if t > 1 then t = 1 end
	update_parts_visual(ent, data, math.max(0, 1 - t))
end

local function peer_list()
	return M.list()
end

local function ai_spore_cluster(ent, data, rng)
	motion.float_step(ent, data, rng, config.AI.float_accel, config.AI.float_max_speed)
	hurt_enemies_near(ent, data, 14, false)
end

local function ai_mycelium(ent, data, rng)
	local target = motion.seek_enemy_ground(ent, data, config.AI.ground_speed, config.AI.seek_range)
	if not target then
		motion.wander_ground(ent, data, rng, config.AI.ground_speed * 0.7)
	end
	hurt_enemies_near(ent, data, 12, false)
end

local function ai_amoeba(ent, data, rng)
	if not combat_ready(data) then
		motion.wander(ent, data, rng, config.AI.amoeba_speed * 0.5)
		return
	end
	local target = motion.seek_enemy(ent, data, config.AI.amoeba_speed, config.AI.seek_range)
	if target then
		local dist = ent.Position:Distance(target.Position)
		local reach = scaled_radius(28, data)
		if dist < reach then
			ent.Velocity = ent.Velocity * 0.5
			if contact_ok(data, target, 8) then
				target:TakeDamage(damage_amount(ent, true), 0, EntityRef(ent), 0)
			end
		end
	else
		motion.wander(ent, data, rng, config.AI.amoeba_speed)
	end
end

local function ai_paramecium(ent, data, rng)
	motion.bounce_slide(ent, data, rng, config.AI.paramecium_speed)
	local hit = motion.bounce_peers(ent, data, peer_list(), scaled_radius(config.AI.bounce_radius, data), config.AI.paramecium_speed)
	if hit then
		data.dir = data.dir or ent.Velocity
	end
	hurt_enemies_near(ent, data, 12, false)
end

local function ai_colony(ent, data, rng)
	motion.wander(ent, data, rng, config.AI.colony_speed)
	hurt_enemies_near(ent, data, 12, false)
	if data.role ~= "current" then return end
	if not combat_ready(data) then return end
	if data.grow_frames and data.grow_frames > 0 then return end
	data.split_cd = (data.split_cd or config.AI.split_interval) - 1
	local splits_left = data.splits_left
	if splits_left == nil then
		splits_left = (data.split_depth or 0) < config.AI.split_max_depth and 1 or 0
		data.splits_left = splits_left
	end
	if data.split_cd > 0 or splits_left <= 0 then return end
	if M.count_species(config.SPECIES.COLONY) >= config.POPULATION.colony_max then
		data.split_cd = config.AI.split_interval
		return
	end
	-- Binary fission: parent shrinks; sibling spawns small; both grow back.
	data.split_cd = config.AI.split_interval
	data.splits_left = splits_left - 1
	local cur = data.visual_scale or 1
	local small = cur * 0.55
	data.grow_from = small
	data.grow_to = cur
	data.grow_total = config.AI.grow_frames
	data.grow_frames = config.AI.grow_frames
	ent.SpriteScale = Vector(small, small)
	data.visual_scale = small

	local child = M.spawn_species(config.SPECIES.COLONY, ent.Position + motion.random_dir(rng):Resized(12), {
		role = "current",
		owner_index = data.owner_index,
		split_depth = (data.split_depth or 0) + 1,
		splits_left = data.splits_left,
		init_scale = small,
		grow_from = small,
		grow_to = cur,
		grow_frames = config.AI.grow_frames,
	}, rng)
	sync_consistance(ent, data)
	if child then
		-- no-op; spawn already configured
	end
end

local function kick_off_host(ent, data, host)
	local dir
	if data.approach_dx and data.approach_dy then
		dir = Vector(data.approach_dx, data.approach_dy)
	elseif host and host:Exists() then
		dir = ent.Position - host.Position
	else
		dir = Vector(0, 0)
	end
	if dir:Length() < 0.1 then
		local ang = (Game():GetFrameCount() % 360) * (math.pi / 180)
		dir = Vector(math.cos(ang), math.sin(ang))
	end
	data.vel = dir:Resized(config.AI.detach_kick)
	ent.Velocity = data.vel
	data.detach_grace = 20
	data.approach_dx = nil
	data.approach_dy = nil
end

local function remember_approach(ent, data, host)
	if not host then return end
	local dir = ent.Position - host.Position
	if dir:Length() < 0.1 then
		dir = ent.Velocity
	end
	if dir:Length() < 0.1 then
		dir = Vector(1, 0)
	end
	dir = dir:Resized(1)
	data.approach_dx = dir.X
	data.approach_dy = dir.Y
end

local function ai_spiked(ent, data, rng)
	if not combat_ready(data) then
		motion.float_step(ent, data, rng, config.AI.float_accel, config.AI.virus_speed * 0.5)
		return
	end
	if data.detach_grace and data.detach_grace > 0 then
		data.detach_grace = data.detach_grace - 1
		motion.float_step(ent, data, rng, config.AI.float_accel, config.AI.virus_speed + 1)
		return
	end
	if data.attached_hash then
		local host
		for _, e in ipairs(Isaac.FindInRadius(ent.Position, 240, EntityPartition.ENEMY)) do
			if GetPtrHash(e) == data.attached_hash then host = e break end
		end
		if host and host:Exists() and not host:IsDead() then
			ent.Position = host.Position
			ent.Velocity = Vector(0, 0)
			data.attach_left = (data.attach_left or config.AI.attach_duration) - 1
			if contact_ok(data, host, config.AI.attach_tick) then
				host:TakeDamage(damage_amount(ent, true), 0, EntityRef(ent), 0)
			end
			if data.attach_left <= 0 then
				data.attached_hash = nil
				kick_off_host(ent, data, host)
			end
			return
		end
		data.attached_hash = nil
		kick_off_host(ent, data, nil)
	end
	motion.float_step(ent, data, rng, config.AI.float_accel, config.AI.virus_speed)
	local near = Isaac.FindInRadius(ent.Position, scaled_radius(16, data), EntityPartition.ENEMY)
	for _, e in ipairs(near) do
		if e:IsVulnerableEnemy() and not e:HasEntityFlags(EntityFlag.FLAG_FRIENDLY) and not is_micro(e) then
			remember_approach(ent, data, e)
			data.attached_hash = GetPtrHash(e)
			data.attach_left = config.AI.attach_duration
			data.host_kind = "enemy"
			break
		end
	end
end

local function ai_chain(ent, data, rng)
	motion.float_step(ent, data, rng, config.AI.float_accel, config.AI.virus_speed)
	local parts = ensure_parts(ent, data, config.AI.chain_nodes)
	local spacing = config.AI.chain_spacing * (data.visual_scale or 1)
	motion.follow_chain(ent, parts, spacing)
	local node_scale = 0.55 * (data.visual_scale or 1)
	for _, p in ipairs(parts) do
		p:GetSprite().Scale = Vector(node_scale, node_scale)
		hurt_enemies_near(p, data, 10, false)
	end
	hurt_enemies_near(ent, data, 14, false)
end

local function ai_phage(ent, data, rng)
	if not combat_ready(data) then
		motion.float_step(ent, data, rng, config.AI.float_accel, config.AI.virus_speed * 0.5)
		return
	end
	if data.detach_grace and data.detach_grace > 0 then
		data.detach_grace = data.detach_grace - 1
		motion.float_step(ent, data, rng, config.AI.float_accel, config.AI.virus_speed + 1)
		return
	end
	if data.attached_hash then
		local host
		for _, other in pairs(actives) do
			if other and GetPtrHash(other) == data.attached_hash then host = other break end
		end
		if not host then
			for _, e in ipairs(Isaac.FindInRadius(ent.Position, 240, EntityPartition.ENEMY)) do
				if GetPtrHash(e) == data.attached_hash then host = e break end
			end
		end
		if host and host:Exists() and not host:IsDead() then
			ent.Position = host.Position
			ent.Velocity = Vector(0, 0)
			data.attach_left = (data.attach_left or config.AI.attach_duration) - 1
			if contact_ok(data, host, config.AI.attach_tick) then
				host:TakeDamage(damage_amount(ent, true), 0, EntityRef(ent), 0)
			end
			if data.attach_left <= 0 then
				data.attached_hash = nil
				kick_off_host(ent, data, host)
			end
			return
		end
		data.attached_hash = nil
		kick_off_host(ent, data, nil)
	end

	local micro = find_microbe(ent, config.AI.seek_range)
	if micro then
		ent.Velocity = (micro.Position - ent.Position):Resized(config.AI.virus_speed)
		if ent.Position:Distance(micro.Position) < scaled_radius(14, data) then
			remember_approach(ent, data, micro)
			data.attached_hash = GetPtrHash(micro)
			data.attach_left = config.AI.attach_duration
			data.host_kind = "microbe"
		end
	else
		local enemy = motion.seek_enemy(ent, data, config.AI.virus_speed, config.AI.seek_range)
		if enemy and ent.Position:Distance(enemy.Position) < scaled_radius(14, data) then
			remember_approach(ent, data, enemy)
			data.attached_hash = GetPtrHash(enemy)
			data.attach_left = config.AI.attach_duration
			data.host_kind = "enemy"
		elseif not enemy then
			motion.float_step(ent, data, rng, config.AI.float_accel, config.AI.virus_speed)
		end
	end
end

local function ai_molecule(ent, data, rng)
	motion.float_step(ent, data, rng, config.AI.float_accel * 0.7, config.AI.molecule_speed)
	data.rot = (data.rot or 0) + 2
	ent:GetSprite().Rotation = data.rot
	motion.molecule_collide(ent, data, peer_list(), scaled_radius(config.AI.bounce_radius, data), molecule_pairs)
	hurt_enemies_near(ent, data, 14, false)
end

local function ai_atom(ent, data, rng)
	motion.float_step(ent, data, rng, config.AI.float_accel * 0.5, config.AI.atom_speed)
	data.orbit_phase = (data.orbit_phase or 0) + config.AI.orbit_speed
	local parts = ensure_parts(ent, data, 1)
	local electron = parts[1]
	if electron and electron:Exists() then
		local r = config.AI.orbit_radius * (data.visual_scale or 1)
		local pos = ent.Position + Vector(math.cos(data.orbit_phase) * r, math.sin(data.orbit_phase) * r)
		electron.Position = pos
		electron.Velocity = Vector(0, 0)
		local es = 0.45 * (data.visual_scale or 1)
		electron:GetSprite().Scale = Vector(es, es)
		if not combat_ready(data) then
			return
		end
		local er = scaled_radius(10, data) * 0.7
		local list = Isaac.FindInRadius(pos, er, EntityPartition.ENEMY)
		for _, e in ipairs(list) do
			if e:IsVulnerableEnemy() and not e:HasEntityFlags(EntityFlag.FLAG_FRIENDLY) and not is_micro(e) then
				if contact_ok(data, e, nil) then
					e:TakeDamage(damage_amount(ent, true), 0, EntityRef(ent), 0)
				end
			end
		end
	end
end

local AI = {
	[config.SPECIES.SPORE_CLUSTER] = ai_spore_cluster,
	[config.SPECIES.MYCELIUM] = ai_mycelium,
	[config.SPECIES.AMOEBA] = ai_amoeba,
	[config.SPECIES.PARAMECIUM] = ai_paramecium,
	[config.SPECIES.COLONY] = ai_colony,
	[config.SPECIES.SPIKED_VIRUS] = ai_spiked,
	[config.SPECIES.CHAIN_VIRUS] = ai_chain,
	[config.SPECIES.PHAGE] = ai_phage,
	[config.SPECIES.MOLECULE] = ai_molecule,
	[config.SPECIES.ATOM] = ai_atom,
}

function M.spawn_species(species, pos, opts, rng)
	opts = opts or {}
	local variant = enums.Entities.Minimal_Micro
	if not variant or variant < 0 then return nil end
	local ent = Isaac.Spawn(996, variant, species, pos, Vector(0, 0), nil)
	if not ent then return nil end
	local npc = ent:ToNPC()
	ent:ClearEntityFlags(EntityFlag.FLAG_APPEAR)
	ent:AddEntityFlags(EntityFlag.FLAG_FRIENDLY | EntityFlag.FLAG_NO_TARGET | EntityFlag.FLAG_NO_REWARD)
	if config.GROUND_SPECIES[species] then
		ent.GridCollisionClass = EntityGridCollisionClass.GRIDCOLL_GROUND
	else
		ent.GridCollisionClass = EntityGridCollisionClass.GRIDCOLL_WALLS
	end
	if npc then
		npc.CanShutDoors = false
		local hp = config.POPULATION.hp_min + rng:RandomInt(math.max(1, config.POPULATION.hp_max - config.POPULATION.hp_min + 1))
		npc.MaxHitPoints = hp
		npc.HitPoints = hp
	end
	local anim = config.SPECIES_ANIM[species] or "Idle"
	local spr = ent:GetSprite()
	spr:Play(anim, true)
	local data = {
		species = species,
		role = opts.role or "current",
		owner_index = opts.owner_index,
		split_depth = opts.split_depth or 0,
		splits_left = opts.splits_left,
		exiting = false,
	}
	if data.splits_left == nil then
		data.splits_left = (data.split_depth < config.AI.split_max_depth) and 1 or 0
	end
	if opts.grow_from and opts.grow_to then
		data.grow_from = opts.grow_from
		data.grow_to = opts.grow_to
		data.grow_total = opts.grow_frames or config.AI.grow_frames
		data.grow_frames = data.grow_total
	end
	ent:GetData()[config.DATA_KEY] = data
	local init = opts.init_scale
	if init == nil and not (opts.grow_from and opts.grow_to) then
		init = M.target_scale_for_role(data.role)
	end
	if init then
		data.visual_scale = init
		ent.SpriteScale = Vector(init, init)
		sync_collision_and_shadow(ent, data, init)
	end
	M.register(ent)
	sync_consistance(ent, data)
	return ent
end

function M.exit_without_death(ent)
	-- Immediate remove path (debug / room clear). Prefer begin_exit for transitions.
	if not ent or not ent:Exists() then return end
	local data = ent:GetData()[config.DATA_KEY] or {}
	clear_parts(data)
	data.exiting = true
	ent:GetData()[config.DATA_KEY] = data
	ent:AddEntityFlags(EntityFlag.FLAG_NO_REWARD)
	permanent_remove_record(ent)
	ent:Remove()
	M.unregister(ent)
end

function M.update_all(rng)
	molecule_pairs = {}
	for hash, ent in pairs(actives) do
		if not ent or not ent:Exists() or ent:IsDead() then
			actives[hash] = nil
		else
			local data = ent:GetData()[config.DATA_KEY]
			if not data then
				-- skip
			elseif data.role == "exit" then
				data.exit_elapsed = (data.exit_elapsed or 0) + 1
				apply_visual_scale(ent, data)
				ent.Velocity = Vector(0, 0)
				tick_exit_parts(ent, data)
				if data.exit_elapsed >= (data.exit_frames or config.TRANSITION.frames) then
					finish_exit(ent, data)
				else
					sync_consistance(ent, data)
				end
			elseif data.exiting then
				-- skip
			else
				if data.grow_frames and data.grow_frames > 0 then
					data.grow_frames = data.grow_frames - 1
				end
				apply_visual_scale(ent, data)
				local fn = AI[data.species]
				if fn then
					fn(ent, data, rng)
				else
					motion.float_step(ent, data, rng, config.AI.float_accel, config.AI.float_max_speed)
				end
				if not ent:HasEntityFlags(EntityFlag.FLAG_FRIENDLY) then
					ent:AddEntityFlags(EntityFlag.FLAG_FRIENDLY | EntityFlag.FLAG_NO_TARGET | EntityFlag.FLAG_NO_REWARD)
				end
				local npc = ent:ToNPC()
				if npc then npc.CanShutDoors = false end
				if Game():GetFrameCount() % 30 == 0 then
					sync_consistance(ent, data)
				end
			end
		end
	end
end

function M.debug_attach_info()
	local rows = {}
	for _, ent in pairs(actives) do
		if ent and ent:Exists() then
			local data = ent:GetData()[config.DATA_KEY]
			if data and (data.species == config.SPECIES.SPIKED_VIRUS or data.species == config.SPECIES.PHAGE) then
				rows[#rows + 1] = {
					species = data.species,
					host = data.host_kind,
					left = data.attach_left,
					grace = data.detach_grace,
				}
			end
		end
	end
	return rows
end

return M
