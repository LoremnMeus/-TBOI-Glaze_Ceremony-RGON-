-- Room-level Witness squad: roster index, cell ownership, sync, half-ring formation.

local palette = require("Qing_Remaster_scripts.items.witness.palette")

local squad = {}

local INDEX_KEY = "Item_The_Witness_member_index"
local SYNC_TIMEOUT = 20

local FORMATION_SPAN = {
	[1] = 0,
	[2] = 42,
	[3] = 84,
	[4] = 126,
}
local FORMATION_SPAN_MAX = 140
local FORMATION_RADIUS = 42
local FORMATION_SOLO_OFFSET = Vector(0, -12)
local FORMATION_TURN_RATE = 0.18

local roster = {
	signature = nil,
	count = 0,
	members = {}, -- { ent, index, ptr }
	facing = Vector(0, -1),
	facing_smooth = Vector(0, -1),
}

local cycle = nil

local function living(ent)
	return ent and ent.Exists and ent:Exists() and not ent:IsDead()
end

local function ptr(ent)
	return GetPtrHash(ent)
end

local function room_key()
	local level = Game():GetLevel()
	local desc = level and level:GetCurrentRoomDesc()
	local list = desc and desc.ListIndex or -1
	local stage = level and level:GetStage() or 0
	local st = level and level:GetStageType() or 0
	return string.format("%s:%s:%s", tostring(stage), tostring(st), tostring(list))
end

local function sort_key(ent)
	-- Deterministic roster order only (index/color are 1..N after sort, never the hash itself).
	local seed = ent.InitSeed or 0
	local idx = ent.Index or 0
	return string.format("%010d:%010d", seed % 1000000000, idx % 1000000000)
end

function squad.clear()
	cycle = nil
end

function squad.get_cycle()
	return cycle
end

function squad.collect_familiars(variant)
	local out = {}
	for _, ent in ipairs(Isaac.FindByType(EntityType.ENTITY_FAMILIAR, variant, -1, false, false)) do
		if living(ent) then
			out[#out + 1] = ent
		end
	end
	return out
end

local function roster_signature(list)
	local parts = {}
	for i = 1, #list do
		parts[i] = tostring(ptr(list[i]))
	end
	table.sort(parts)
	return table.concat(parts, ",")
end

--- Rebuild contiguous member indices 1..N whenever the living set changes.
-- Returns changed=true when indices were rewritten.
function squad.refresh_roster(variant, on_index)
	local list = squad.collect_familiars(variant)
	table.sort(list, function(a, b)
		return sort_key(a) < sort_key(b)
	end)
	local sig = roster_signature(list)
	local changed = roster.signature ~= sig or roster.count ~= #list
	roster.signature = sig
	roster.count = #list
	roster.members = {}
	for i = 1, #list do
		local ent = list[i]
		local d = ent:GetData()
		local prev = d[INDEX_KEY]
		d[INDEX_KEY] = i
		roster.members[i] = { ent = ent, index = i, ptr = ptr(ent) }
		if on_index and (changed or prev ~= i) then
			on_index(ent, i, prev)
		end
	end
	return roster, changed
end

function squad.get_roster()
	return roster
end

function squad.get_member_index(ent)
	local d = ent and ent:GetData()
	return (d and d[INDEX_KEY]) or 1
end

function squad.get_color_id(ent)
	return squad.get_member_index(ent)
end

function squad.roster_count()
	return roster.count or 0
end

local function farthest_seeds(enemies, k)
	if #enemies == 0 or k <= 0 then return {} end
	k = math.min(k, #enemies)
	local seeds = { 1 }
	while #seeds < k do
		local best_i, best_d = nil, -1
		for i = 1, #enemies do
			local taken = false
			for _, s in ipairs(seeds) do
				if s == i then taken = true break end
			end
			if not taken then
				local mind = math.huge
				for _, s in ipairs(seeds) do
					local d = (enemies[i].Position - enemies[s].Position):LengthSquared()
					if d < mind then mind = d end
				end
				if mind > best_d then
					best_d = mind
					best_i = i
				end
			end
		end
		if not best_i then break end
		seeds[#seeds + 1] = best_i
	end
	return seeds
end

local function partition_enemies(enemies, member_n)
	local groups = {}
	for i = 1, member_n do
		groups[i] = {}
	end
	if member_n <= 0 then return groups end
	if #enemies == 0 then return groups end
	if member_n == 1 then
		for _, e in ipairs(enemies) do
			groups[1][#groups[1] + 1] = e
		end
		return groups
	end

	local seed_n = math.min(member_n, #enemies)
	local seeds = farthest_seeds(enemies, seed_n)
	local assign = {}
	for gi, si in ipairs(seeds) do
		assign[si] = gi
		groups[gi][#groups[gi] + 1] = enemies[si]
	end
	for i = 1, #enemies do
		if not assign[i] then
			local best_g, best_d = 1, math.huge
			for gi, si in ipairs(seeds) do
				local d = (enemies[i].Position - enemies[si].Position):LengthSquared()
				if d < best_d then
					best_d = d
					best_g = gi
				end
			end
			assign[i] = best_g
			groups[best_g][#groups[best_g] + 1] = enemies[i]
		end
	end

	for _ = 1, member_n do
		local big, small, big_n, small_n = 1, 1, #groups[1], #groups[1]
		for i = 2, member_n do
			local n = #groups[i]
			if n > big_n then big, big_n = i, n end
			if n < small_n then small, small_n = i, n end
		end
		if big_n - small_n <= 1 then break end
		local moved = table.remove(groups[big])
		if moved then
			groups[small][#groups[small] + 1] = moved
		else
			break
		end
	end

	-- Empty groups stay empty: extra members become support (residual heat), not forced onto the same enemy.
	return groups
end

--- Assign primary (enemy cover) vs support (residual heat) roles for one cycle.
-- Primaries = min(members, enemies); prefer the member closest to each group's centroid.
local function assign_roles(list, enemies)
	local all = enemies or {}
	for _, m in ipairs(list) do
		m.role = "support"
		m.enemies = all
		m.heat_sids = nil
		m.residual_heat = 0
	end
	if #list == 0 or #all == 0 then
		return
	end

	local primary_n = math.min(#list, #all)
	local groups = partition_enemies(all, primary_n)
	local used = {}

	for gi = 1, primary_n do
		local g = groups[gi]
		if g and #g > 0 then
			local cx, cy = 0, 0
			for _, e in ipairs(g) do
				cx = cx + e.Position.X
				cy = cy + e.Position.Y
			end
			cx = cx / #g
			cy = cy / #g
			local best_i, best_d = nil, math.huge
			for mi, m in ipairs(list) do
				if not used[mi] and living(m.ent) then
					local dx = m.ent.Position.X - cx
					local dy = m.ent.Position.Y - cy
					local d = dx * dx + dy * dy
					if d < best_d then
						best_d = d
						best_i = mi
					end
				end
			end
			if best_i then
				used[best_i] = true
				list[best_i].role = "primary"
				list[best_i].enemies = g
			end
		end
	end

	-- Solo / leftover: if somehow no primary was assigned, promote the first member.
	local any_primary = false
	for _, m in ipairs(list) do
		if m.role == "primary" then
			any_primary = true
			break
		end
	end
	if not any_primary and #list > 0 then
		list[1].role = "primary"
		list[1].enemies = all
	end
end

local function rebuild_cell_owner(c)
	c.cell_owner = {}
	c.occupied_cells = 0
	c.shared_cells = 0
	for _, m in ipairs(c.members) do
		if m.own_nodes then
			for idx, _ in pairs(m.own_nodes) do
				local prev = c.cell_owner[idx]
				if prev and prev ~= m.index then
					c.shared_cells = c.shared_cells + 1
				end
				c.cell_owner[idx] = m.index
				c.occupied_cells = c.occupied_cells + 1
			end
		end
	end
end

--- Open / refresh a shared attack cycle for living Witness familiars.
function squad.begin_cycle(members, enemies)
	local key = room_key()
	local list = {}
	for _, ent in ipairs(members) do
		if living(ent) then
			local index = squad.get_member_index(ent)
			list[#list + 1] = {
				ent = ent,
				ptr = ptr(ent),
				index = index,
				color_id = index,
				ready = false,
				ready_frame = nil,
				hold_ready = false,
				hold_frame = nil,
				own_nodes = nil,
				locked_nodes = nil,
				participating = false,
				in_wave = false,
				round_done = false,
				enemies = {},
				role = "support",
				heat_sids = nil,
				residual_heat = 0,
			}
		end
	end
	table.sort(list, function(a, b)
		return a.index < b.index
	end)

	assign_roles(list, enemies or {})

	cycle = {
		key = key,
		members = list,
		cell_owner = {},
		occupied_cells = 0,
		shared_cells = 0,
		claim_conflicts = 0,
		cycle_id = (Game():GetFrameCount() or 0) + (#list * 1000),
		opened_frame = Game():GetFrameCount(),
		reveal_frame = nil,
		attack_frame = nil,
		sync_started = false,
		attack_started = false,
		reveal_locked = false,
		attack_locked = false,
		finished = false,
		skipped = 0,
		team_heatmap = nil,
		team_heat_cover = {},
		team_heat_coverage = 0,
	}
	return cycle
end

function squad.member_of(ent)
	if not cycle or not living(ent) then return nil end
	if cycle.key ~= room_key() then
		squad.clear()
		return nil
	end
	local p = ptr(ent)
	for _, m in ipairs(cycle.members) do
		if m.ptr == p then return m, cycle end
	end
	return nil
end

function squad.assigned_enemies(ent)
	local m = squad.member_of(ent)
	return m and m.enemies or nil
end

function squad.get_role(ent)
	local m = squad.member_of(ent)
	return (m and m.role) or "primary"
end

function squad.set_team_heatmap(heatmap)
	if not cycle then return end
	cycle.team_heatmap = heatmap
	cycle.team_heat_cover = cycle.team_heat_cover or {}
	cycle.team_heat_coverage = cycle.team_heat_coverage or 0
end

function squad.get_team_heatmap()
	return cycle and cycle.team_heatmap or nil
end

--- Heat sample cover counts from other members (excludes `ent`).
function squad.team_heat_excluding(ent)
	local m, c = squad.member_of(ent)
	if not c then return {} end
	local out = {}
	for _, mem in ipairs(c.members) do
		if (not m or mem.index ~= m.index) and mem.heat_sids then
			for _, sid in ipairs(mem.heat_sids) do
				out[sid] = (out[sid] or 0) + 1
			end
		end
	end
	return out
end

local function recompute_team_heat_coverage(c)
	if not c then return 0 end
	local seen = {}
	local n = 0
	for _, mem in ipairs(c.members) do
		if mem.heat_sids then
			for _, sid in ipairs(mem.heat_sids) do
				if not seen[sid] then
					seen[sid] = true
					n = n + 1
				end
			end
		end
	end
	c.team_heat_coverage = n
	-- Rebuild aggregate cover map (all members).
	local cover = {}
	for _, mem in ipairs(c.members) do
		if mem.heat_sids then
			for _, sid in ipairs(mem.heat_sids) do
				cover[sid] = (cover[sid] or 0) + 1
			end
		end
	end
	c.team_heat_cover = cover
	return n
end

--- Register which heat samples this member's current path covers (for residual scoring).
function squad.register_path_heat(ent, heat_sids, residual_heat)
	local m, c = squad.member_of(ent)
	if not m or not c then return end
	m.heat_sids = nil
	if heat_sids and #heat_sids > 0 then
		local copy = {}
		for i = 1, #heat_sids do
			copy[i] = heat_sids[i]
		end
		m.heat_sids = copy
	end
	m.residual_heat = residual_heat or 0
	recompute_team_heat_coverage(c)
end

function squad.clear_path_heat(ent)
	local m, c = squad.member_of(ent)
	if not m then return end
	m.heat_sids = nil
	m.residual_heat = 0
	if c then
		recompute_team_heat_coverage(c)
	end
end

function squad.team_heat_stats()
	local c = cycle
	if not c then
		return { team_heat_coverage = 0, residual_hint = 0 }
	end
	return {
		team_heat_coverage = c.team_heat_coverage or 0,
		members = c.members,
	}
end

function squad.mark_ready(ent)
	local m = squad.member_of(ent)
	if not m then return end
	m.ready = true
	m.ready_frame = Game():GetFrameCount()
end

function squad.mark_hold_ready(ent)
	local m = squad.member_of(ent)
	if not m then return end
	m.hold_ready = true
	m.hold_frame = Game():GetFrameCount()
end

--- Atomic claim: validate entire path first; on failure keep previous ownership.
function squad.claim_path(ent, grid_nodes)
	local m, c = squad.member_of(ent)
	if not c or not m then return false end
	if not grid_nodes or #grid_nodes < 2 then
		c.claim_conflicts = (c.claim_conflicts or 0) + 1
		return false
	end

	for i = 1, #grid_nodes do
		local idx = grid_nodes[i]
		local owner = c.cell_owner[idx]
		if owner and owner ~= m.index then
			c.claim_conflicts = (c.claim_conflicts or 0) + 1
			return false
		end
	end

	-- Commit: release old, then take all new cells.
	if m.own_nodes then
		for idx, _ in pairs(m.own_nodes) do
			if c.cell_owner[idx] == m.index then
				c.cell_owner[idx] = nil
			end
		end
	end
	local own = {}
	for i = 1, #grid_nodes do
		local idx = grid_nodes[i]
		own[idx] = true
		c.cell_owner[idx] = m.index
	end
	m.own_nodes = own
	m.locked_nodes = nil
	rebuild_cell_owner(c)
	return true
end

--- Record the path actually locked for attack; shared_cells uses these.
function squad.lock_actual_path(ent, grid_nodes)
	local m, c = squad.member_of(ent)
	if not m or not c then return false end
	if not squad.claim_path(ent, grid_nodes) then
		return false
	end
	local locked = {}
	for i = 1, #grid_nodes do
		locked[grid_nodes[i]] = true
	end
	m.locked_nodes = locked
	m.participating = true
	-- Recompute shared from actual locked routes.
	c.shared_cells = 0
	local seen = {}
	for _, mem in ipairs(c.members) do
		if mem.locked_nodes then
			for idx, _ in pairs(mem.locked_nodes) do
				if seen[idx] and seen[idx] ~= mem.index then
					c.shared_cells = c.shared_cells + 1
				else
					seen[idx] = mem.index
				end
			end
		end
	end
	return c.shared_cells == 0
end

function squad.release_path(ent)
	local m, c = squad.member_of(ent)
	if not m or not c then return end
	if m.own_nodes then
		for idx, _ in pairs(m.own_nodes) do
			if c.cell_owner[idx] == m.index then
				c.cell_owner[idx] = nil
			end
		end
	end
	m.own_nodes = nil
	m.locked_nodes = nil
	m.heat_sids = nil
	m.residual_heat = 0
	rebuild_cell_owner(c)
	recompute_team_heat_coverage(c)
end

local function reevaluate_cycle(c)
	if not c or c.finished then return end
	local any_open = false
	for _, mem in ipairs(c.members) do
		if living(mem.ent) and (mem.participating or mem.in_wave) and not mem.round_done then
			any_open = true
			break
		end
	end
	if not any_open then
		c.finished = true
	end
end

--- Drop a member from the active wave without leaving a stuck cycle.
function squad.member_leave(ent)
	local m, c = squad.member_of(ent)
	if not m then return end
	squad.release_path(ent)
	m.participating = false
	m.in_wave = false
	m.ready = false
	m.hold_ready = false
	m.round_done = true
	if c then
		reevaluate_cycle(c)
	end
end

function squad.finish_cycle()
	if cycle then
		cycle.finished = true
	end
end

function squad.has_participants()
	if not cycle then return false end
	for _, mem in ipairs(cycle.members) do
		if mem.participating or mem.in_wave then
			return true
		end
	end
	return false
end

--- Foreign occupied cells for planner avoid_nodes (hard).
function squad.avoid_nodes_for(ent)
	local m, c = squad.member_of(ent)
	if not c then return nil end
	local foreign = {}
	for idx, owner in pairs(c.cell_owner) do
		if not m or owner ~= m.index then
			foreign[idx] = true
		end
	end
	return foreign
end

function squad.occupancy_stats()
	local c = cycle
	if not c then
		return { occupied_cells = 0, shared_cells = 0 }
	end
	return {
		occupied_cells = c.occupied_cells or 0,
		shared_cells = c.shared_cells or 0,
	}
end

--- Freeze who is still in the current sync stage (reveal or attack).
local function lock_stage(c, flag_name, locked_key)
	if c[locked_key] then return end
	c[locked_key] = true
	c.skipped = c.skipped or 0
	for _, mem in ipairs(c.members) do
		if mem.participating and living(mem.ent) and mem[flag_name] then
			mem.in_wave = true
		elseif mem.participating and living(mem.ent) then
			mem.in_wave = false
			mem.participating = false
			mem.round_done = true
			c.skipped = c.skipped + 1
		end
	end
	reevaluate_cycle(c)
end

local function sync_gate(c, ent, flag_name, frame_name, started_key, frame_key, locked_key)
	if not c then return true end
	local m = nil
	local p = ptr(ent)
	for _, mem in ipairs(c.members) do
		if mem.ptr == p then m = mem break end
	end
	if not m then return false end

	if not m.participating and not m.in_wave then
		return false
	end

	if c[started_key] then
		return m.in_wave == true
	end

	local living_n, ready_n, first_ready = 0, 0, nil
	for _, mem in ipairs(c.members) do
		if mem.participating and living(mem.ent) then
			living_n = living_n + 1
			if mem[flag_name] then
				ready_n = ready_n + 1
				local fr = mem[frame_name] or 0
				if not first_ready or fr < first_ready then
					first_ready = fr
				end
			end
		end
	end
	if living_n <= 0 then
		c.finished = true
		return false
	end
	if living_n <= 1 or ready_n >= living_n then
		lock_stage(c, flag_name, locked_key)
		c[started_key] = true
		c[frame_key] = Game():GetFrameCount()
		return m.in_wave == true
	end
	if first_ready and Game():GetFrameCount() - first_ready >= SYNC_TIMEOUT then
		lock_stage(c, flag_name, locked_key)
		c[started_key] = true
		c[frame_key] = Game():GetFrameCount()
		return m.in_wave == true
	end
	return false
end

function squad.can_start_reveal(ent)
	local _, c = squad.member_of(ent)
	if not c then return true end
	return sync_gate(c, ent, "ready", "ready_frame", "sync_started", "reveal_frame", "reveal_locked")
end

function squad.can_start_attack(ent)
	local _, c = squad.member_of(ent)
	if not c then return true end
	return sync_gate(c, ent, "hold_ready", "hold_frame", "attack_started", "attack_frame", "attack_locked")
end

function squad.mark_participating(ent, yes)
	local m, c = squad.member_of(ent)
	if m then
		m.participating = yes == true
		if not yes then
			m.in_wave = false
			m.round_done = true
			if c then reevaluate_cycle(c) end
		end
	end
end

function squad.mark_round_done(ent)
	local m, c = squad.member_of(ent)
	if not c then return true end
	if m then
		m.round_done = true
		m.participating = false
		m.in_wave = false
	end
	reevaluate_cycle(c)
	return c.finished == true
end

function squad.cycle_open()
	return cycle ~= nil and cycle.finished ~= true
end

function squad.reevaluate()
	if cycle then reevaluate_cycle(cycle) end
end

function squad.debug_cycle()
	local c = cycle
	if not c then
		return { cycle_id = 0, participants = 0, skipped = 0, claim_conflicts = 0, team_heat_coverage = 0 }
	end
	local parts = 0
	for _, mem in ipairs(c.members) do
		if mem.participating or mem.in_wave then parts = parts + 1 end
	end
	return {
		cycle_id = c.cycle_id or 0,
		participants = parts,
		skipped = c.skipped or 0,
		claim_conflicts = c.claim_conflicts or 0,
		shared_cells = c.shared_cells or 0,
		occupied_cells = c.occupied_cells or 0,
		team_heat_coverage = c.team_heat_coverage or 0,
	}
end

local function lerp_dir(a, b, t)
	local x = a.X + (b.X - a.X) * t
	local y = a.Y + (b.Y - a.Y) * t
	local len = math.sqrt(x * x + y * y)
	if len < 1e-4 then return a end
	return Vector(x / len, y / len)
end

--- Update shared facing from player motion; returns world offset for this familiar.
function squad.formation_offset(ent, player)
	local n = roster.count
	local index = squad.get_member_index(ent)
	if n <= 1 then
		return FORMATION_SOLO_OFFSET
	end

	if player and living(player) then
		local vel = player.Velocity
		if vel:Length() > 0.35 then
			roster.facing = vel:Normalized()
		end
	end
	roster.facing_smooth = lerp_dir(roster.facing_smooth or roster.facing, roster.facing, FORMATION_TURN_RATE)
	local face = roster.facing_smooth
	-- Half-ring opens opposite to travel (trail behind player), spanning left/right of -face.
	local back = Vector(-face.X, -face.Y)
	local span = FORMATION_SPAN[n] or FORMATION_SPAN_MAX
	local radius = FORMATION_RADIUS + math.max(0, n - 4) * 4
	local t = (n == 1) and 0.5 or ((index - 1) / (n - 1))
	local ang_deg = -span * 0.5 + span * t
	local ang = math.rad(ang_deg)
	local cos_a, sin_a = math.cos(ang), math.sin(ang)
	local dir = Vector(
		back.X * cos_a - back.Y * sin_a,
		back.X * sin_a + back.Y * cos_a
	)
	return dir:Resized(radius)
end

-- Compatibility alias used by older call sites.
squad.ensure_color = function(ent)
	return squad.get_member_index(ent)
end

squad.note_path_nodes = squad.claim_path

return squad
