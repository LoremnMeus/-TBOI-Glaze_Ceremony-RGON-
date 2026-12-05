-- Witness path planner V1.9: V1.8 net-score transforms + local enemy edge queries.
-- Heat growth is secondary and must never drop already-covered enemies.
-- Fixed start is immutable after select_start.

local auxi = require("Qing_Remaster_scripts.auxiliary.functions")
local geometry = require("Qing_Remaster_scripts.items.witness.geometry")

local planner = {}

local CONFIG = {
	ATTACK_RADIUS = 24,
	MIN_PATH_EDGES = 6,
	TARGET_EDGES_LO = 8,
	TARGET_EDGES_HI = 12,
	HEAT_RADIUS = 60,
	HEAT_PRED_FRAMES = 20,
	HEAT_MAX_DISP = 120,
	HEAT_SAMPLE = 20,
	HEAT_PEAK = 1.0,
	-- Forward-weighted prediction samples (frame offset, weight).
	HEAT_PRED_POINTS = {
		{ t = 0, w = 0.25 },
		{ t = 6, w = 0.45 },
		{ t = 12, w = 1.00 },
		{ t = 20, w = 0.75 },
		{ t = 28, w = 0.30 },
	},
	STEP_COST = 1.0,
	OBSTACLE_COST = 100.0,
	EDGE_COST = 0.20,
	TURN_COST = 0.15,
	MIN_DELTA_S = 0.02,
	MAX_PLAN_MS = 10,
	MAX_OPS = 800,
	START_CANDIDATES = 6,
	BFS_NODE_CAP = 400,
	PATCH_TRIES = 24,
	GROW_TRIES = 48,
	CLEAN_TRIES = 16,
	PERIPH_BAND_LO = 40,
	PERIPH_BAND_HI = 80,
	PERIPH_BAND_OK = 20,
	PERIPH_BAND_FAR = 120,
	-- Other Witness path cells are a hard block (never soft-fallback overlap).
	AVOID_HARD = true,
	-- Support (residual-heat) routes: shorter, no obstacle punch-through.
	SUPPORT_MIN_EDGES = 4,
	SUPPORT_MAX_EDGES = 8,
	SUPPORT_MIN_HEAT = 0.35,
	SUPPORT_SEED_TRIES = 3,
	-- Support seed mix: residual + raw - approach distance (in grid cells).
	SUPPORT_SCORE_RESIDUAL = 0.7,
	SUPPORT_SCORE_RAW = 0.3,
	SUPPORT_APPROACH_PENALTY = 0.08,
	-- Other members' sample coverage decays residual value; never hard-zeros it.
	RESIDUAL_DECAY = 0.35,
	PRED_STEP = 8,
	PRED_HISTORY = 5,
	PRED_STABLE_DOT = 0.55,
}

planner.CONFIG = CONFIG

local DIR_DELTA = {
	{ dir = geometry.DIR.N, dx = 0, dy = -1, id = 1 },
	{ dir = geometry.DIR.E, dx = 1, dy = 0, id = 2 },
	{ dir = geometry.DIR.S, dx = 0, dy = 1, id = 3 },
	{ dir = geometry.DIR.W, dx = -1, dy = 0, id = 4 },
}

local last_diag = {
	cand_evals = 0,
	ops = 0,
	cover = 0,
	heat = 0,
	enemies = 0,
	targets = 0,
	length = 0,
	skeleton_len = 0,
	nodes = 0,
	turns = 0,
	obstacle = 0,
	obstacle_cells = 0,
	obstacle_fallback = false,
	ms = 0,
	plan_ms = 0,
	heat_ms = 0,
	grid_ms = 0,
	edge_ms = 0,
	search_ms = 0,
	budget_hit = false,
	fail_reason = nil,
	used_backup = false,
	patched = 0,
	transforms = 0,
	start_changes = 0,
}

function planner.get_last_diag()
	return last_diag
end

local function now_ms()
	return (Isaac.GetTime and Isaac.GetTime()) or 0
end

local function enemy_radius(ent)
	local size = ent.Size or 0
	if size < 1 and ent.SizeMulti then
		size = math.max(ent.SizeMulti.X, ent.SizeMulti.Y) * 10
	end
	return math.max(8, size)
end

local function terrain_cost(room, index)
	local grid = room:GetGridEntity(index)
	if not grid then
		return CONFIG.STEP_COST, false, false
	end
	local cc = grid.CollisionClass
	if cc == GridCollisionClass.COLLISION_WALL
		or cc == GridCollisionClass.COLLISION_WALL_EXCEPT_PLAYER
	then
		return nil, true, false
	end
	if cc == GridCollisionClass.COLLISION_SOLID
		or cc == GridCollisionClass.COLLISION_OBJECT
		or cc == GridCollisionClass.COLLISION_PIT
	then
		return CONFIG.STEP_COST + CONFIG.OBSTACLE_COST, false, true
	end
	return CONFIG.STEP_COST, false, false
end

function planner.build_grid(room, allow_obstacles)
	room = room or Game():GetRoom()
	if allow_obstacles == nil then allow_obstacles = true end
	local width = room:GetGridWidth()
	local height = room:GetGridHeight()
	local cells = {}
	local valid_list = {}

	for y = 0, height - 1 do
		for x = 0, width - 1 do
			local index = x + y * width
			local pos = room:GetGridPosition(index)
			if room:IsPositionInRoom(pos, 0) then
				local cost, blocked, is_obstacle = terrain_cost(room, index)
				if not blocked and cost and (allow_obstacles or not is_obstacle) then
					local cell = {
						index = index,
						x = x,
						y = y,
						pos = Vector(pos.X, pos.Y),
						cost = cost,
						is_obstacle = is_obstacle == true,
						neighbors = {},
						nb_map = {},
					}
					cells[index] = cell
					valid_list[#valid_list + 1] = cell
				end
			end
		end
	end

	for _, cell in ipairs(valid_list) do
		for _, d in ipairs(DIR_DELTA) do
			local nx, ny = cell.x + d.dx, cell.y + d.dy
			if nx >= 0 and ny >= 0 and nx < width and ny < height then
				local nidx = nx + ny * width
				local ncell = cells[nidx]
				if ncell then
					cell.neighbors[#cell.neighbors + 1] = {
						index = nidx,
						dir = d.dir,
						dir_id = d.id,
						cost = ncell.cost,
					}
					cell.nb_map[nidx] = d.dir
				end
			end
		end
	end

	return {
		room = room,
		width = width,
		height = height,
		cells = cells,
		valid = valid_list,
		allow_obstacles = allow_obstacles == true,
	}
end

local PRED_HIST_KEY = "Qing_Witness_pred_hist"

local function snapshot_enemies(list)
	local out = {}
	list = list or auxi.getenemies()
	for _, ent in ipairs(list) do
		if ent and ent.Exists and ent:Exists() and not ent:IsDead() then
			local pos = Vector(ent.Position.X, ent.Position.Y)
			local d = ent:GetData()
			local hist = d[PRED_HIST_KEY]
			if type(hist) ~= "table" then
				hist = {}
				d[PRED_HIST_KEY] = hist
			end
			hist[#hist + 1] = Vector(pos.X, pos.Y)
			local keep = CONFIG.PRED_HISTORY or 5
			while #hist > keep do
				table.remove(hist, 1)
			end
			out[#out + 1] = {
				ent = ent,
				ptr = GetPtrHash(ent),
				pos = pos,
				vel = Vector(ent.Velocity.X, ent.Velocity.Y),
				radius = enemy_radius(ent),
				hist = hist,
				pred = {}, -- frames -> { pos, disp, clamped }
			}
		end
	end
	return out
end

local function enemy_is_moving(enemy)
	local vel = enemy.vel or Vector.Zero
	return vel:Length() > 2
end

--- 0..1: recent displacement directions agree with current velocity.
local function motion_stability(enemy)
	local hist = enemy.hist
	local vel = enemy.vel or Vector.Zero
	local speed = vel:Length()
	if speed < 0.35 or not hist or #hist < 2 then
		return speed < 0.35 and 1 or 0.5
	end
	local dir = vel:Normalized()
	local dots, n = 0, 0
	for i = 2, #hist do
		local d = hist[i] - hist[i - 1]
		local len = d:Length()
		if len > 0.5 then
			local u = d:Normalized()
			dots = dots + (u.X * dir.X + u.Y * dir.Y)
			n = n + 1
		end
	end
	if n <= 0 then
		return 0.45
	end
	local avg = dots / n
	local thr = CONFIG.PRED_STABLE_DOT or 0.55
	if avg >= thr then
		return 1
	end
	if avg <= 0 then
		return 0.25
	end
	return 0.25 + 0.75 * (avg / thr)
end

--- Walk along velocity; stop at room edge / wall. Shared by heatmap and predicted cover.
local function predict_at(room, enemy, frames)
	frames = frames or 0
	enemy.pred = enemy.pred or {}
	local cached = enemy.pred[frames]
	if cached then
		return cached.pos, cached.disp, cached.clamped
	end

	room = room or Game():GetRoom()
	local vel = enemy.vel or Vector.Zero
	local speed = vel:Length()
	if frames <= 0 or speed < 0.15 then
		local pos = Vector(enemy.pos.X, enemy.pos.Y)
		local info = { pos = pos, disp = Vector(0, 0), clamped = false }
		enemy.pred[frames] = info
		return info.pos, info.disp, false
	end

	local stability = motion_stability(enemy)
	local adj_frames = frames * (0.35 + 0.65 * stability)
	local max_disp = math.min(CONFIG.HEAT_MAX_DISP, speed * adj_frames)
	local dir = vel:Normalized()
	local step = CONFIG.PRED_STEP or 8
	local pos = Vector(enemy.pos.X, enemy.pos.Y)
	local traveled = 0
	local clamped = false

	while traveled + 0.01 < max_disp do
		local advance = math.min(step, max_disp - traveled)
		local nxt = Vector(pos.X + dir.X * advance, pos.Y + dir.Y * advance)
		if not room:IsPositionInRoom(nxt, 0) then
			clamped = true
			break
		end
		local idx = room:GetGridIndex(nxt)
		local _, blocked = terrain_cost(room, idx)
		if blocked then
			clamped = true
			break
		end
		pos = nxt
		traveled = traveled + advance
	end

	local disp = Vector(pos.X - enemy.pos.X, pos.Y - enemy.pos.Y)
	local info = { pos = pos, disp = disp, clamped = clamped }
	enemy.pred[frames] = info
	return info.pos, info.disp, clamped
end

local function predict_disp_at(room, enemy, frames)
	local _, disp = predict_at(room, enemy, frames)
	return disp
end

local function predict_disp(enemy)
	return predict_disp_at(Game():GetRoom(), enemy, CONFIG.HEAT_PRED_FRAMES)
end

local EDGE_SAMPLE_OFFSETS_H = nil
local EDGE_SAMPLE_OFFSETS_V = nil

local function build_edge_offset_templates()
	if EDGE_SAMPLE_OFFSETS_H then return end
	local step = CONFIG.HEAT_SAMPLE
	local R = CONFIG.ATTACK_RADIUS
	local edge_len = geometry.GRID
	local max_i = math.ceil((edge_len + R) / step) + 1
	local max_j = math.ceil(R / step) + 1
	EDGE_SAMPLE_OFFSETS_H = {}
	EDGE_SAMPLE_OFFSETS_V = {}
	for i = -max_i, max_i do
		for j = -max_j, max_j do
			local px, py = i * step, j * step
			if geometry.point_segment_dist(Vector(px, py), Vector(0, 0), Vector(edge_len, 0)) <= R + 0.01 then
				EDGE_SAMPLE_OFFSETS_H[#EDGE_SAMPLE_OFFSETS_H + 1] = { i = i, j = j }
			end
			if geometry.point_segment_dist(Vector(px, py), Vector(0, 0), Vector(0, edge_len)) <= R + 0.01 then
				EDGE_SAMPLE_OFFSETS_V[#EDGE_SAMPLE_OFFSETS_V + 1] = { i = i, j = j }
			end
		end
	end
end
build_edge_offset_templates()

local function edge_key(a, b)
	if a < b then return a * 100000 + b end
	return b * 100000 + a
end

local function decode_edge_key(key)
	local a = math.floor(key / 100000)
	local b = key % 100000
	return a, b
end

--- Decay heat samples already covered by other squad members (residual heatmap).
-- H' = H * RESIDUAL_DECAY ^ C; overlaps stay useful but preferred less.
local function apply_residual_heatmap(heatmap, cover_map)
	if not heatmap or not cover_map then
		return heatmap
	end
	local any = false
	for _, c in pairs(cover_map) do
		if c and c > 0 then
			any = true
			break
		end
	end
	if not any then
		return heatmap
	end
	local decay = CONFIG.RESIDUAL_DECAY or 0.35
	local heat = {}
	local total = 0
	for i = 1, #(heatmap.heat or {}) do
		local c = cover_map[i] or 0
		local factor = (c > 0) and (decay ^ c) or 1
		heat[i] = (heatmap.heat[i] or 0) * factor
		total = total + heat[i]
	end
	return {
		samples = heatmap.samples,
		heat = heat,
		total = total,
		ox = heatmap.ox,
		oy = heatmap.oy,
		step = heatmap.step,
		w = heatmap.w,
		h = heatmap.h,
	}
end

local function heat_sids_from_st(st)
	local sids = {}
	if not st or not st.heat_ref then return sids end
	for sid, ref in pairs(st.heat_ref) do
		if (ref or 0) > 0 then
			sids[#sids + 1] = sid
		end
	end
	return sids
end

local function raw_heat_from_st(st, raw_heatmap)
	if not st or not st.heat_ref or not raw_heatmap or not raw_heatmap.heat then
		return st and st.covered_heat or 0
	end
	local sum = 0
	for sid, ref in pairs(st.heat_ref) do
		if (ref or 0) > 0 then
			sum = sum + (raw_heatmap.heat[sid] or 0)
		end
	end
	return sum
end

--- Role-aware acceptance: primary needs enemy cover; support needs cover OR raw heat.
-- Residual heat is only for ranking / growth, never a hard reject for support.
function planner.path_ok(role, covered_enemies, raw_heat)
	if role == "support" then
		return (covered_enemies or 0) > 0 or (raw_heat or 0) >= CONFIG.SUPPORT_MIN_HEAT
	end
	return (covered_enemies or 0) > 0
end

local function heat_index(hm, ix, iy)
	if ix < 0 or iy < 0 or ix >= hm.w or iy >= hm.h then return nil end
	return iy * hm.w + ix + 1
end

local function world_to_heat_ij(hm, x, y)
	return math.floor((x - hm.ox) / hm.step + 0.5), math.floor((y - hm.oy) / hm.step + 0.5)
end

local function build_heatmap(room, enemies)
	local empty = { samples = {}, heat = {}, total = 0, ox = 0, oy = 0, step = CONFIG.HEAT_SAMPLE, w = 0, h = 0 }
	if #enemies == 0 then return empty end

	local points = CONFIG.HEAT_PRED_POINTS or {
		{ t = 0, w = 0.25 },
		{ t = 12, w = 1.0 },
	}

	local min_x, min_y = math.huge, math.huge
	local max_x, max_y = -math.huge, -math.huge
	local pad = CONFIG.HEAT_RADIUS + CONFIG.HEAT_MAX_DISP
	local any_clamped = false
	local pred_dx, pred_dy = 0, 0
	for _, e in ipairs(enemies) do
		for _, pt in ipairs(points) do
			local q, disp, clamped = predict_at(room, e, pt.t)
			if clamped then any_clamped = true end
			if pt.t == 12 or pt.t == CONFIG.HEAT_PRED_FRAMES then
				pred_dx, pred_dy = disp.X, disp.Y
			end
			min_x = math.min(min_x, e.pos.X, q.X)
			min_y = math.min(min_y, e.pos.Y, q.Y)
			max_x = math.max(max_x, e.pos.X, q.X)
			max_y = math.max(max_y, e.pos.Y, q.Y)
		end
	end
	last_diag.pred_dx = pred_dx
	last_diag.pred_dy = pred_dy
	last_diag.pred_clamped = any_clamped
	min_x = min_x - pad; min_y = min_y - pad
	max_x = max_x + pad; max_y = max_y + pad

	local step = CONFIG.HEAT_SAMPLE
	local ox = math.floor(min_x / step) * step
	local oy = math.floor(min_y / step) * step
	local w = math.max(1, math.floor((max_x - ox) / step) + 1)
	local h = math.max(1, math.floor((max_y - oy) / step) + 1)
	local samples, heat = {}, {}
	for i = 1, w * h do
		local ix = (i - 1) % w
		local iy = math.floor((i - 1) / w)
		samples[i] = Vector(ox + ix * step, oy + iy * step)
		heat[i] = 0
	end
	local hm = { samples = samples, heat = heat, total = 0, ox = ox, oy = oy, step = step, w = w, h = h }

	local radius = CONFIG.HEAT_RADIUS
	for _, e in ipairs(enemies) do
		local moving = enemy_is_moving(e)
		if not moving then
			local a = e.pos
			local ix0 = math.max(0, math.floor((a.X - radius - ox) / step))
			local ix1 = math.min(w - 1, math.ceil((a.X + radius - ox) / step))
			local iy0 = math.max(0, math.floor((a.Y - radius - oy) / step))
			local iy1 = math.min(h - 1, math.ceil((a.Y + radius - oy) / step))
			for iy = iy0, iy1 do
				for ix = ix0, ix1 do
					local idx = heat_index(hm, ix, iy)
					local p = samples[idx]
					if room:IsPositionInRoom(p, 0) then
						local d = (p - a):Length()
						if d < radius then
							heat[idx] = heat[idx] + CONFIG.HEAT_PEAK * (1 - d / radius)
						end
					end
				end
			end
		else
			-- Weighted max across constrained prediction times.
			local scratch = {}
			local ix0, ix1, iy0, iy1 = w, -1, h, -1
			local pred_pos = {}
			for _, pt in ipairs(points) do
				local q = predict_at(room, e, pt.t)
				pred_pos[pt.t] = q
				ix0 = math.min(ix0, math.max(0, math.floor((q.X - radius - ox) / step)))
				ix1 = math.max(ix1, math.min(w - 1, math.ceil((q.X + radius - ox) / step)))
				iy0 = math.min(iy0, math.max(0, math.floor((q.Y - radius - oy) / step)))
				iy1 = math.max(iy1, math.min(h - 1, math.ceil((q.Y + radius - oy) / step)))
			end
			for iy = iy0, iy1 do
				for ix = ix0, ix1 do
					local idx = heat_index(hm, ix, iy)
					local p = samples[idx]
					if room:IsPositionInRoom(p, 0) then
						local best = 0
						for _, pt in ipairs(points) do
							local q = pred_pos[pt.t]
							local d = (p - q):Length()
							if d < radius then
								local wgt = pt.w or 1
								-- Far frames after a clamp contribute less.
								if e.pred and e.pred[pt.t] and e.pred[pt.t].clamped and pt.t > 12 then
									wgt = wgt * 0.35
								end
								local v = wgt * CONFIG.HEAT_PEAK * (1 - d / radius)
								if v > best then best = v end
							end
						end
						if best > 0 then
							scratch[idx] = best
						end
					end
				end
			end
			for idx, v in pairs(scratch) do
				heat[idx] = heat[idx] + v
			end
		end
	end
	local total = 0
	for i = 1, #heat do total = total + heat[i] end
	hm.total = total
	return hm
end

function planner.build_shared_heatmap(room, enemy_list)
	room = room or Game():GetRoom()
	local enemies = snapshot_enemies(enemy_list or auxi.getenemies())
	return build_heatmap(room, enemies), enemies
end

--- Edge metadata: heat over all edges; enemy cover via local grid neighborhoods.
local function build_edge_meta(grid, heatmap, enemies)
	build_edge_offset_templates()
	local meta = {}
	local enemy_edges = {}
	for i = 1, #enemies do enemy_edges[i] = {} end
	local seen = {}

	-- Pass 1: heat samples for every legal edge (no enemy loop).
	for _, cell in ipairs(grid.valid) do
		for _, nb in ipairs(cell.neighbors) do
			local key = edge_key(cell.index, nb.index)
			if not seen[key] then
				seen[key] = true
				local a = cell.pos
				local b = grid.cells[nb.index].pos
				local horizontal = math.abs(a.Y - b.Y) < 0.1
				local templates = horizontal and EDGE_SAMPLE_OFFSETS_H or EDGE_SAMPLE_OFFSETS_V
				local sx, sy = math.min(a.X, b.X), math.min(a.Y, b.Y)
				local base_ix = math.floor((sx - heatmap.ox) / heatmap.step + 0.5)
				local base_iy = math.floor((sy - heatmap.oy) / heatmap.step + 0.5)
				local heats = {}
				for _, off in ipairs(templates) do
					local idx = heat_index(heatmap, base_ix + off.i, base_iy + off.j)
					if idx then heats[#heats + 1] = idx end
				end
				meta[key] = { heat = heats, enemies = {}, predicted = {} }
			end
		end
	end

	local function mark_cover_around(ei, focus_pos, direct, cover_out)
		local enemy = enemies[ei]
		local reach = CONFIG.ATTACK_RADIUS + enemy.radius
		local pad = reach + geometry.GRID
		local room = grid.room or Game():GetRoom()
		local anchor_idx = room and room:GetGridIndex(focus_pos) or 0
		local cx = anchor_idx % grid.width
		local cy = math.floor(anchor_idx / grid.width)
		local span = math.ceil(pad / geometry.GRID) + 1
		local marked = {}
		local best, best_d
		for dy = -span, span do
			for dx = -span, span do
				local idx = (cx + dx) + (cy + dy) * grid.width
				local cell = grid.cells[idx]
				if cell then
					local d = (cell.pos - focus_pos):Length()
					if d <= reach + geometry.GRID * 0.75 then
						if cover_out then
							cover_out[#cover_out + 1] = cell
						end
						if not best_d or d < best_d then
							best_d = d
							best = cell
						end
					end
					for _, nb in ipairs(cell.neighbors) do
						local key = edge_key(cell.index, nb.index)
						if not marked[key] then
							marked[key] = true
							local m = meta[key]
							local other = grid.cells[nb.index]
							if m and other
								and geometry.point_segment_dist(focus_pos, cell.pos, other.pos) <= reach
							then
								if direct then
									local already = false
									for _, id in ipairs(m.enemies) do
										if id == ei then already = true break end
									end
									if not already then
										m.enemies[#m.enemies + 1] = ei
									end
								else
									local already = false
									for _, id in ipairs(m.predicted) do
										if id == ei then already = true break end
									end
									if not already then
										m.predicted[#m.predicted + 1] = ei
									end
									-- Moving enemies: predicted edges also satisfy primary cover BFS.
									local already_e = false
									for _, id in ipairs(m.enemies) do
										if id == ei then already_e = true break end
									end
									if not already_e then
										m.enemies[#m.enemies + 1] = ei
									end
								end
								local listed = false
								for _, ek in ipairs(enemy_edges[ei]) do
									if ek == key then listed = true break end
								end
								if not listed then
									enemy_edges[ei][#enemy_edges[ei] + 1] = key
								end
							end
						end
					end
				end
			end
		end
		return best
	end

	-- Pass 2: direct cover at current position; moving enemies also get predicted cover.
	local enemy_cells = {}
	local cover_sets = {}
	for ei, enemy in ipairs(enemies) do
		local cover = {}
		local best = mark_cover_around(ei, enemy.pos, true, cover)
		if enemy_is_moving(enemy) then
			-- Same constrained 12f prediction used by the heatmap.
			local room = grid.room or Game():GetRoom()
			local pred = predict_at(room, enemy, 12)
			local pred_best = mark_cover_around(ei, pred, false, cover)
			if pred_best then
				best = pred_best
			end
		end
		enemy_cells[ei] = best
		cover_sets[ei] = cover
	end

	return meta, enemy_edges, enemy_cells, cover_sets
end

local function budget_ok(state)
	if (state.ops or 0) >= CONFIG.MAX_OPS then
		state.budget_hit = true
		return false
	end
	if state.t0 and CONFIG.MAX_PLAN_MS > 0 and (now_ms() - state.t0) >= CONFIG.MAX_PLAN_MS then
		state.budget_hit = true
		return false
	end
	return true
end

local function bump(state, n)
	state.ops = (state.ops or 0) + (n or 1)
end

local function nearest_cell(grid, pos)
	local best, best_d
	for _, cell in ipairs(grid.valid) do
		local d = (cell.pos - pos):LengthSquared()
		if not best_d or d < best_d then
			best_d = d
			best = cell
		end
	end
	return best
end

local function path_obstacle_cells(grid, nodes)
	local count, cost = 0, 0
	for _, index in ipairs(nodes) do
		local cell = grid.cells[index]
		if cell and cell.is_obstacle then
			count = count + 1
			cost = cost + CONFIG.OBSTACLE_COST
		end
	end
	return cost, count
end

local function path_turn_count(nodes, grid)
	if #nodes < 3 then return 0 end
	local turns = 0
	for i = 2, #nodes - 1 do
		local a, b, c = grid.cells[nodes[i - 1]], grid.cells[nodes[i]], grid.cells[nodes[i + 1]]
		if a and b and c then
			local d0 = geometry.dir_between(a.pos, b.pos)
			local d1 = geometry.dir_between(b.pos, c.pos)
			if d0 and d1 and d0 ~= d1 then turns = turns + 1 end
		end
	end
	return turns
end

local function world_nodes_of(grid, indices)
	local pts = {}
	for _, index in ipairs(indices) do
		local cell = grid.cells[index]
		if cell then pts[#pts + 1] = Vector(cell.pos.X, cell.pos.Y) end
	end
	return pts
end

--- Create mutable path state with refcounts.
local function make_path_state(nodes, edge_meta, heatmap)
	local st = {
		nodes = {},
		occupied = {},
		enemy_ref = {},
		covered_enemies = 0,
		heat_ref = {},
		covered_heat = 0,
	}
	for i = 1, #nodes do
		st.nodes[i] = nodes[i]
		st.occupied[nodes[i]] = true
	end
	local function add_edge(a, b)
		local m = edge_meta[edge_key(a, b)]
		if not m then return end
		for _, ei in ipairs(m.enemies) do
			local prev = st.enemy_ref[ei] or 0
			st.enemy_ref[ei] = prev + 1
			if prev == 0 then st.covered_enemies = st.covered_enemies + 1 end
		end
		for _, sid in ipairs(m.heat) do
			local prev = st.heat_ref[sid] or 0
			st.heat_ref[sid] = prev + 1
			if prev == 0 then
				st.covered_heat = st.covered_heat + (heatmap.heat[sid] or 0)
			end
		end
	end
	for i = 1, #nodes - 1 do
		add_edge(nodes[i], nodes[i + 1])
	end
	return st
end

local function apply_edge_delta(st, edge_meta, heatmap, a, b, sign)
	local m = edge_meta[edge_key(a, b)]
	if not m then return true end
	for _, ei in ipairs(m.enemies) do
		local prev = st.enemy_ref[ei] or 0
		local nxt = prev + sign
		if nxt < 0 then return false end
		st.enemy_ref[ei] = nxt
		if prev == 0 and nxt > 0 then
			st.covered_enemies = st.covered_enemies + 1
		elseif prev > 0 and nxt == 0 then
			st.covered_enemies = st.covered_enemies - 1
		end
	end
	for _, sid in ipairs(m.heat) do
		local prev = st.heat_ref[sid] or 0
		local nxt = prev + sign
		if nxt < 0 then return false end
		st.heat_ref[sid] = nxt
		local h = heatmap.heat[sid] or 0
		if prev == 0 and nxt > 0 then
			st.covered_heat = st.covered_heat + h
		elseif prev > 0 and nxt == 0 then
			st.covered_heat = st.covered_heat - h
		end
	end
	return true
end

--- Net heat/enemy delta for removing and adding edge pairs (union-safe via refcounts).
local function simulate_transform(st, edge_meta, heatmap, remove_pairs, add_pairs)
	local heat_delta = {}
	local enemy_delta = {}
	local function touch(pairs, sign)
		for _, pair in ipairs(pairs) do
			local m = edge_meta[edge_key(pair[1], pair[2])]
			if m then
				for _, sid in ipairs(m.heat) do
					heat_delta[sid] = (heat_delta[sid] or 0) + sign
				end
				for _, ei in ipairs(m.enemies) do
					enemy_delta[ei] = (enemy_delta[ei] or 0) + sign
				end
			end
		end
	end
	touch(remove_pairs or {}, -1)
	touch(add_pairs or {}, 1)

	local dH = 0
	for sid, d in pairs(heat_delta) do
		local prev = st.heat_ref[sid] or 0
		local nxt = prev + d
		local h = heatmap.heat[sid] or 0
		if prev <= 0 and nxt > 0 then
			dH = dH + h
		elseif prev > 0 and nxt <= 0 then
			dH = dH - h
		end
	end

	local lost_enemy = false
	local gained_enemy = 0
	for ei, d in pairs(enemy_delta) do
		local prev = st.enemy_ref[ei] or 0
		local nxt = prev + d
		if prev > 0 and nxt <= 0 then
			lost_enemy = true
		elseif prev <= 0 and nxt > 0 then
			gained_enemy = gained_enemy + 1
		end
	end
	return dH, lost_enemy, gained_enemy
end

local function score_transform(dH, dL, dT, gained_enemy)
	if gained_enemy and gained_enemy > 0 then
		return 1000 + dH - CONFIG.EDGE_COST * dL - CONFIG.TURN_COST * dT
	end
	return dH - CONFIG.EDGE_COST * dL - CONFIG.TURN_COST * dT
end

local last_route_sig = nil

local function route_signature(nodes)
	if not nodes or #nodes < 2 then return nil end
	local n = math.min(6, #nodes)
	local parts = {}
	for i = 1, n do parts[i] = tostring(nodes[i]) end
	return table.concat(parts, ",")
end

--- Simulate whether removing edges would drop any currently-covered enemy to zero.
local function would_lose_enemy(st, edge_meta, remove_pairs)
	local temp = {}
	for _, pair in ipairs(remove_pairs) do
		local m = edge_meta[edge_key(pair[1], pair[2])]
		if m then
			for _, ei in ipairs(m.enemies) do
				temp[ei] = (temp[ei] or 0) + 1
			end
		end
	end
	for ei, dec in pairs(temp) do
		local cur = st.enemy_ref[ei] or 0
		if cur > 0 and cur - dec <= 0 then
			return true
		end
	end
	return false
end

local function has_edge(grid, a, b)
	local cell = grid.cells[a]
	return cell and cell.nb_map and cell.nb_map[b] ~= nil
end

--- Other Witness path cells are never exempt (including start/goal/allow).
local function foreign_blocked(state, idx)
	if not state or not state.avoid_nodes then
		return false
	end
	return state.avoid_nodes[idx] == true and CONFIG.AVOID_HARD ~= false
end

--- BFS to any goal in goal_set (or single goal_idx). Returns node chain or nil.
local function bfs_connect(grid, start_idx, goal_idx, occupied, allow, state, goal_set)
	local goals = goal_set
	if not goals then
		if goal_idx == nil then return nil end
		goals = { [goal_idx] = true }
	end
	if goals[start_idx] then return { start_idx } end
	if not grid.cells[start_idx] then return nil end
	local q = { start_idx }
	local head = 1
	local came = { [start_idx] = false }
	local expanded = 0
	while head <= #q and expanded < CONFIG.BFS_NODE_CAP do
		if not budget_ok(state) then return nil end
		bump(state)
		expanded = expanded + 1
		local cur = q[head]
		head = head + 1
		if goals[cur] then
			local chain = { cur }
			while came[chain[#chain]] do
				chain[#chain + 1] = came[chain[#chain]]
			end
			local out = {}
			for i = #chain, 1, -1 do out[#out + 1] = chain[i] end
			return out
		end
		local cell = grid.cells[cur]
		if cell then
			for _, nb in ipairs(cell.neighbors) do
				local n = nb.index
				if came[n] == nil then
					local is_goal = goals[n] == true
					local blocked = occupied[n] and not (allow and allow[n]) and not is_goal and n ~= start_idx
					if not blocked and foreign_blocked(state, n) and not is_goal then
						blocked = true
					end
					-- Goals themselves must still not be foreign-owned.
					if is_goal and foreign_blocked(state, n) then
						blocked = true
					end
					if not blocked then
						came[n] = cur
						q[#q + 1] = n
					end
				end
			end
		end
	end
	return nil
end

local function edge_covers_targets(edge_meta, a, b, target_set)
	local m = edge_meta[edge_key(a, b)]
	if not m or not m.enemies then return false end
	for _, ei in ipairs(m.enemies) do
		if target_set[ei] then
			return true
		end
	end
	return false
end

--- BFS until a traversed edge actually covers a target enemy (not merely a peripheral cell).
local function bfs_cover_edge(grid, start_idx, edge_meta, target_eis, occupied, allow, state)
	if not grid.cells[start_idx] or not target_eis or #target_eis == 0 then
		return nil
	end
	local target_set = {}
	for _, ei in ipairs(target_eis) do
		target_set[ei] = true
	end
	-- Already standing on a covering edge endpoint: check start's incident covering edges.
	local start_cell = grid.cells[start_idx]
	if start_cell then
		for _, nb in ipairs(start_cell.neighbors) do
			local n = nb.index
			if not foreign_blocked(state, n)
				and edge_covers_targets(edge_meta, start_idx, n, target_set)
			then
				return { start_idx, n }
			end
		end
	end

	local q = { start_idx }
	local head = 1
	local came = { [start_idx] = false }
	local expanded = 0
	while head <= #q and expanded < CONFIG.BFS_NODE_CAP do
		if not budget_ok(state) then return nil end
		bump(state)
		expanded = expanded + 1
		local cur = q[head]
		head = head + 1
		local cell = grid.cells[cur]
		if cell then
			for _, nb in ipairs(cell.neighbors) do
				local n = nb.index
				if came[n] == nil then
					local blocked = occupied[n] and not (allow and allow[n]) and n ~= start_idx
					if not blocked and foreign_blocked(state, n) then
						blocked = true
					end
					if not blocked then
						came[n] = cur
						if edge_covers_targets(edge_meta, cur, n, target_set) then
							local chain = { n, cur }
							while came[chain[#chain]] do
								chain[#chain + 1] = came[chain[#chain]]
							end
							local out = {}
							for i = #chain, 1, -1 do out[#out + 1] = chain[i] end
							return out
						end
						q[#q + 1] = n
					end
				elseif edge_covers_targets(edge_meta, cur, n, target_set) then
					-- Reach a known node via a covering edge: still a success if path reconstructs.
					local chain = { n }
					local walk = cur
					local guard = 0
					chain[#chain + 1] = walk
					while came[walk] and guard < CONFIG.BFS_NODE_CAP do
						walk = came[walk]
						chain[#chain + 1] = walk
						guard = guard + 1
					end
					local out = {}
					for i = #chain, 1, -1 do out[#out + 1] = chain[i] end
					-- Dedup if n already in ancestor path.
					local seen = {}
					local clean = {}
					for i = 1, #out do
						if not seen[out[i]] then
							seen[out[i]] = true
							clean[#clean + 1] = out[i]
						end
					end
					if #clean >= 2 then
						return clean
					end
				end
			end
		end
	end
	return nil
end

local function enemy_anchor_cell(grid, enemy, enemy_edges, edge_meta)
	-- Prefer a free cell incident to a covering edge, closest to enemy.
	local best, best_d
	local keys = enemy_edges[enemy] or {}
	for _, key in ipairs(keys) do
		-- decode endpoints from key is awkward; scan neighbors near enemy instead.
	end
	local reach = CONFIG.ATTACK_RADIUS + (grid._enemies and grid._enemies[enemy] and grid._enemies[enemy].radius or 8)
	-- Fall back: nearest valid cell within reach of enemy position.
	local epos = grid._enemies and grid._enemies[enemy] and grid._enemies[enemy].pos
	if not epos then return nil end
	for _, cell in ipairs(grid.valid) do
		local d = (cell.pos - epos):Length()
		if d <= reach + geometry.GRID * 0.75 then
			if not best_d or d < best_d then
				best_d = d
				best = cell
			end
		end
	end
	return best
end

local function pick_enemy_cells(grid, enemies)
	local cells = {}
	local cover_sets = {}
	for i, enemy in ipairs(enemies) do
		local reach = CONFIG.ATTACK_RADIUS + enemy.radius
		local set = {}
		local best, best_d
		for _, cell in ipairs(grid.valid) do
			local d = (cell.pos - enemy.pos):Length()
			if d <= reach + geometry.GRID * 0.75 then
				set[#set + 1] = cell
				if not best_d or d < best_d then
					best_d = d
					best = cell
				end
			end
		end
		cells[i] = best
		cover_sets[i] = set
	end
	return cells, cover_sets
end

local function peripheral_pair(enemy_cells, from_pos)
	local ids = {}
	for i, cell in pairs(enemy_cells) do
		if cell then ids[#ids + 1] = i end
	end
	if #ids == 0 then return nil, nil end
	if #ids == 1 then return ids[1], ids[1] end

	local best_a, best_b, best_score = ids[1], ids[2], -1
	for i = 1, #ids do
		for j = i + 1, #ids do
			local ca, cb = enemy_cells[ids[i]], enemy_cells[ids[j]]
			local dist = (ca.pos - cb.pos):Length()
			local mid = (ca.pos + cb.pos) * 0.5
			local approach = from_pos and (mid - from_pos):Length() or 0
			local score = dist - approach * 0.15
			if score > best_score then
				best_score = score
				best_a, best_b = ids[i], ids[j]
			end
		end
	end
	return best_a, best_b
end

local function start_band_score(dist, enemy_radius)
	local lo = CONFIG.PERIPH_BAND_LO + math.max(0, (enemy_radius or 8) - 8) * 0.5
	local hi = CONFIG.PERIPH_BAND_HI + math.max(0, (enemy_radius or 8) - 8) * 0.5
	if dist < CONFIG.PERIPH_BAND_OK then
		return -3
	elseif dist < lo then
		return 1
	elseif dist <= hi then
		return 4
	elseif dist <= CONFIG.PERIPH_BAND_FAR then
		return 2
	end
	return -1
end

--- Peripheral / randomized fixed start. Avoids always standing on enemy feet.
local function choose_fixed_start(grid, enemies, enemy_cells, cover_sets, from_pos, prefer_end_a, prefer_end_b, exclude, rng)
	local scored = {}
	local function consider(cell, enemy)
		if not cell or (exclude and exclude[cell.index]) then return end
		if #(cell.neighbors or {}) <= 0 then return end
		local e = enemy or enemies[prefer_end_a] or enemies[1]
		local center = e and e.pos or cell.pos
		local er = e and e.radius or 8
		local d_enemy = (cell.pos - center):Length()
		local band = start_band_score(d_enemy, er)
		local d_from = from_pos and (cell.pos - from_pos):Length() / geometry.GRID or 0
		local score = band * 10 - d_from * 0.25
		if last_route_sig then
			local head = tostring(cell.index) .. ","
			if last_route_sig == tostring(cell.index) or last_route_sig:sub(1, #head) == head then
				score = score - 1.5
			end
		end
		scored[#scored + 1] = { cell = cell, score = score }
	end

	local focus = {}
	if prefer_end_a then focus[#focus + 1] = prefer_end_a end
	if prefer_end_b and prefer_end_b ~= prefer_end_a then focus[#focus + 1] = prefer_end_b end
	if #focus == 0 then
		for i = 1, #enemies do focus[#focus + 1] = i end
	end

	for _, ei in ipairs(focus) do
		local set = cover_sets and cover_sets[ei]
		if set and #set > 0 then
			for _, cell in ipairs(set) do
				consider(cell, enemies[ei])
			end
		elseif enemy_cells[ei] then
			consider(enemy_cells[ei], enemies[ei])
		end
	end

	-- Also consider a ring of peripheral cells around focus enemies (40-80 band).
	for _, ei in ipairs(focus) do
		local e = enemies[ei]
		if e then
			local lo = CONFIG.PERIPH_BAND_LO + math.max(0, (e.radius or 8) - 8) * 0.5
			local hi = CONFIG.PERIPH_BAND_HI + math.max(0, (e.radius or 8) - 8) * 0.5
			for _, cell in ipairs(grid.valid) do
				local d = (cell.pos - e.pos):Length()
				if d >= lo and d <= hi then
					consider(cell, e)
				end
			end
		end
	end

	if #scored == 0 then
		for _, cell in ipairs(grid.valid) do
			consider(cell, enemies[1])
			if #scored >= 24 then break end
		end
	end

	table.sort(scored, function(a, b) return a.score > b.score end)
	if #scored == 0 then return nil end

	local best = scored[1].score
	local pool = {}
	local seen = {}
	for i = 1, #scored do
		local cell = scored[i].cell
		if not seen[cell.index] and scored[i].score >= best - 1.25 then
			seen[cell.index] = true
			pool[#pool + 1] = cell
		end
		if #pool >= CONFIG.START_CANDIDATES then break end
	end
	if rng and rng.RandomInt and #pool > 1 then
		return pool[rng:RandomInt(#pool) + 1]
	end
	if #pool > 1 then
		local pick = 1 + (Game():GetFrameCount() + pool[1].index) % #pool
		return pool[pick]
	end
	return pool[1]
end

local function replace_subpath(st, grid, edge_meta, heatmap, i0, i1, new_mid, state)
	-- Replace nodes[i0..i1] interior with new_mid (exclusive of endpoints nodes[i0], nodes[i1]).
	-- new_mid should be the full replacement chain from nodes[i0] to nodes[i1] inclusive.
	if not new_mid or #new_mid < 2 then return false end
	if new_mid[1] ~= st.nodes[i0] or new_mid[#new_mid] ~= st.nodes[i1] then return false end
	bump(state)

	local old_seg = {}
	for i = i0, i1 do old_seg[#old_seg + 1] = st.nodes[i] end

	-- Check new interior free (own path + foreign Witness ownership).
	for i = 2, #new_mid - 1 do
		local idx = new_mid[i]
		if st.occupied[idx] then
			local in_old = false
			for j = i0 + 1, i1 - 1 do
				if st.nodes[j] == idx then in_old = true; break end
			end
			if not in_old then return false end
		end
		if foreign_blocked(state, idx) then
			return false
		end
		if not grid.cells[idx] then return false end
	end
	for i = 1, #new_mid - 1 do
		if not has_edge(grid, new_mid[i], new_mid[i + 1]) then return false end
	end

	local remove_pairs = {}
	for i = 1, #old_seg - 1 do
		remove_pairs[#remove_pairs + 1] = { old_seg[i], old_seg[i + 1] }
	end
	if would_lose_enemy(st, edge_meta, remove_pairs) then
		-- Allow if new path restores those enemies; compute net.
		-- Conservative: reject if any enemy covered only by removed edges and not in new edges.
		local lost = {}
		for _, pair in ipairs(remove_pairs) do
			local m = edge_meta[edge_key(pair[1], pair[2])]
			if m then
				for _, ei in ipairs(m.enemies) do
					lost[ei] = (lost[ei] or 0) + 1
				end
			end
		end
		local gained = {}
		for i = 1, #new_mid - 1 do
			local m = edge_meta[edge_key(new_mid[i], new_mid[i + 1])]
			if m then
				for _, ei in ipairs(m.enemies) do
					gained[ei] = true
				end
			end
		end
		for ei, dec in pairs(lost) do
			local cur = st.enemy_ref[ei] or 0
			if cur > 0 and cur - dec <= 0 and not gained[ei] then
				return false
			end
		end
	end

	-- Apply: remove old edges/occupancy, insert new.
	for i = 1, #old_seg - 1 do
		apply_edge_delta(st, edge_meta, heatmap, old_seg[i], old_seg[i + 1], -1)
	end
	for i = i0 + 1, i1 - 1 do
		st.occupied[st.nodes[i]] = nil
	end

	local new_nodes = {}
	for i = 1, i0 - 1 do new_nodes[#new_nodes + 1] = st.nodes[i] end
	for i = 1, #new_mid do new_nodes[#new_nodes + 1] = new_mid[i] end
	for i = i1 + 1, #st.nodes do new_nodes[#new_nodes + 1] = st.nodes[i] end
	st.nodes = new_nodes
	st.occupied = {}
	for i = 1, #st.nodes do st.occupied[st.nodes[i]] = true end
	for i = 1, #new_mid - 1 do
		apply_edge_delta(st, edge_meta, heatmap, new_mid[i], new_mid[i + 1], 1)
	end
	return true
end

local function extend_tip(st, grid, edge_meta, heatmap, tip_cell_idx, state)
	-- Extend free end (last node) toward tip_cell via BFS; start node fixed.
	-- Returning true without appending nodes was a false patch success — reject no-ops.
	if #st.nodes < 1 then return false end
	local start_fixed = st.nodes[1]
	local tip = st.nodes[#st.nodes]
	if tip == tip_cell_idx then return false end
	local allow = { [tip] = true, [tip_cell_idx] = true }
	local conn = bfs_connect(grid, tip, tip_cell_idx, st.occupied, allow, state)
	if not conn or #conn < 2 then return false end
	local added = 0
	-- Append without duplicating tip.
	for i = 2, #conn do
		local idx = conn[i]
		if st.occupied[idx] and idx ~= tip_cell_idx then return false end
		if foreign_blocked(state, idx) then return false end
		if #st.nodes >= (#grid.valid) then return false end
		local prev = st.nodes[#st.nodes]
		st.nodes[#st.nodes + 1] = idx
		st.occupied[idx] = true
		apply_edge_delta(st, edge_meta, heatmap, prev, idx, 1)
		added = added + 1
	end
	-- Ensure start unchanged.
	if st.nodes[1] ~= start_fixed then return false end
	return added > 0
end

--- Pick a real cover-edge endpoint for patching; never the current tip itself.
local function pick_patch_target(st, grid, edge_meta, enemy_edges, ei, state)
	local tip = st.nodes[#st.nodes]
	local tip_pos = grid.cells[tip] and grid.cells[tip].pos
	local best, best_d
	local keys = enemy_edges and enemy_edges[ei] or {}
	for _, key in ipairs(keys) do
		local a, b = decode_edge_key(key)
		for _, idx in ipairs({ a, b }) do
			if idx ~= tip and grid.cells[idx] and not foreign_blocked(state, idx) then
				local d = tip_pos and (grid.cells[idx].pos - tip_pos):Length() or 0
				if not best_d or d < best_d then
					best_d = d
					best = grid.cells[idx]
				end
			end
		end
	end
	return best
end

local function turns_after_replace(st, grid, i0, i1, new_mid)
	local trial = {}
	for i = 1, i0 - 1 do trial[#trial + 1] = st.nodes[i] end
	for i = 1, #new_mid do trial[#trial + 1] = new_mid[i] end
	for i = i1 + 1, #st.nodes do trial[#trial + 1] = st.nodes[i] end
	return path_turn_count(trial, grid)
end

local function try_bulge(st, grid, edge_meta, heatmap, i, state)
	if i < 1 or i >= #st.nodes then return false, 0 end
	local a, b = st.nodes[i], st.nodes[i + 1]
	local acell, bcell = grid.cells[a], grid.cells[b]
	if not acell or not bcell then return false, 0 end
	bump(state)
	local dx, dy = bcell.x - acell.x, bcell.y - acell.y
	local sides = { { lx = -dy, ly = dx }, { lx = dy, ly = -dx } }
	local turns0 = path_turn_count(st.nodes, grid)
	local best = nil
	local candidates = {}

	for _, s in ipairs(sides) do
		local cx, cy = acell.x + s.lx, acell.y + s.ly
		local dx2, dy2 = bcell.x + s.lx, bcell.y + s.ly
		if cx >= 0 and cy >= 0 and dx2 >= 0 and dy2 >= 0
			and cx < grid.width and cy < grid.height and dx2 < grid.width and dy2 < grid.height then
			local c = cx + cy * grid.width
			local d = dx2 + dy2 * grid.width
			if grid.cells[c] and grid.cells[d]
				and not st.occupied[c] and not st.occupied[d]
				and not foreign_blocked(state, c)
				and not foreign_blocked(state, d)
				and has_edge(grid, a, c) and has_edge(grid, c, d) and has_edge(grid, d, b)
			then
				local rem = { { a, b } }
				local add = { { a, c }, { c, d }, { d, b } }
				local dH, lost, gained = simulate_transform(st, edge_meta, heatmap, rem, add)
				if not lost then
					local new_mid = { a, c, d, b }
					local turns1 = turns_after_replace(st, grid, i, i + 1, new_mid)
					local dL, dT = 2, turns1 - turns0
					local score = score_transform(dH, dL, dT, gained)
					if gained > 0 or score >= CONFIG.MIN_DELTA_S then
						candidates[#candidates + 1] = { c = c, d = d, score = score, dH = dH }
					end
				end
			end
		end
	end
	if #candidates == 0 then return false, 0 end
	table.sort(candidates, function(u, v) return u.score > v.score end)
	best = candidates[1]
	if state.rng and state.rng.RandomInt and #candidates > 1 then
		local top = best.score
		local pool = {}
		for _, cand in ipairs(candidates) do
			if cand.score >= top - CONFIG.MIN_DELTA_S then
				pool[#pool + 1] = cand
			end
		end
		best = pool[state.rng:RandomInt(#pool) + 1]
	end
	if #st.nodes + 2 > #grid.valid then return false, 0 end

	apply_edge_delta(st, edge_meta, heatmap, a, b, -1)
	table.insert(st.nodes, i + 1, best.d)
	table.insert(st.nodes, i + 1, best.c)
	st.occupied[best.c] = true
	st.occupied[best.d] = true
	apply_edge_delta(st, edge_meta, heatmap, a, best.c, 1)
	apply_edge_delta(st, edge_meta, heatmap, best.c, best.d, 1)
	apply_edge_delta(st, edge_meta, heatmap, best.d, b, 1)
	return true, best.score
end

local function try_corner_flip(st, grid, edge_meta, heatmap, i, state)
	if i < 1 or i + 2 > #st.nodes then return false, 0 end
	local a, b, d = st.nodes[i], st.nodes[i + 1], st.nodes[i + 2]
	local acell, bcell, dcell = grid.cells[a], grid.cells[b], grid.cells[d]
	if not acell or not bcell or not dcell then return false, 0 end
	bump(state)
	local cx = acell.x + dcell.x - bcell.x
	local cy = acell.y + dcell.y - bcell.y
	if cx < 0 or cy < 0 or cx >= grid.width or cy >= grid.height then return false, 0 end
	local c = cx + cy * grid.width
	if not grid.cells[c] or st.occupied[c] then return false, 0 end
	if foreign_blocked(state, c) then return false, 0 end
	if not (has_edge(grid, a, c) and has_edge(grid, c, d)) then return false, 0 end

	local turns0 = path_turn_count(st.nodes, grid)
	local rem = { { a, b }, { b, d } }
	local add = { { a, c }, { c, d } }
	local dH, lost, gained = simulate_transform(st, edge_meta, heatmap, rem, add)
	if lost then return false, 0 end
	local trial = {}
	for t = 1, i - 1 do trial[#trial + 1] = st.nodes[t] end
	trial[#trial + 1] = a
	trial[#trial + 1] = c
	trial[#trial + 1] = d
	for t = i + 3, #st.nodes do trial[#trial + 1] = st.nodes[t] end
	local dT = path_turn_count(trial, grid) - turns0
	local score = score_transform(dH, 0, dT, gained)
	if gained <= 0 and score < CONFIG.MIN_DELTA_S then
		return false, 0
	end

	apply_edge_delta(st, edge_meta, heatmap, a, b, -1)
	apply_edge_delta(st, edge_meta, heatmap, b, d, -1)
	st.occupied[b] = nil
	st.nodes[i + 1] = c
	st.occupied[c] = true
	apply_edge_delta(st, edge_meta, heatmap, a, c, 1)
	apply_edge_delta(st, edge_meta, heatmap, c, d, 1)
	return true, score
end

local function try_dent(st, grid, edge_meta, heatmap, i, state)
	if i < 1 or i + 3 > #st.nodes then return false, 0 end
	local a, c, d, b = st.nodes[i], st.nodes[i + 1], st.nodes[i + 2], st.nodes[i + 3]
	if not has_edge(grid, a, b) then return false, 0 end
	bump(state)
	local turns0 = path_turn_count(st.nodes, grid)
	local rem = { { a, c }, { c, d }, { d, b } }
	local add = { { a, b } }
	local dH, lost, gained = simulate_transform(st, edge_meta, heatmap, rem, add)
	if lost then return false, 0 end
	local trial = {}
	for t = 1, i do trial[#trial + 1] = st.nodes[t] end
	trial[#trial + 1] = b
	for t = i + 4, #st.nodes do trial[#trial + 1] = st.nodes[t] end
	local dT = path_turn_count(trial, grid) - turns0
	local score = score_transform(dH, -2, dT, gained)
	if gained <= 0 and score < CONFIG.MIN_DELTA_S then
		return false, 0
	end

	apply_edge_delta(st, edge_meta, heatmap, a, c, -1)
	apply_edge_delta(st, edge_meta, heatmap, c, d, -1)
	apply_edge_delta(st, edge_meta, heatmap, d, b, -1)
	st.occupied[c] = nil
	st.occupied[d] = nil
	table.remove(st.nodes, i + 2)
	table.remove(st.nodes, i + 1)
	apply_edge_delta(st, edge_meta, heatmap, a, b, 1)
	return true, score
end

local function validate_nodes(grid, nodes)
	if not nodes or #nodes < 2 then return false end
	local seen = {}
	for i = 1, #nodes do
		local idx = nodes[i]
		if not grid.cells[idx] then return false end
		if seen[idx] then return false end
		seen[idx] = true
		if i > 1 and not has_edge(grid, nodes[i - 1], idx) then return false end
	end
	return true
end

local function absolute_max_edges(grid)
	return math.max(1, #grid.valid - 1)
end

local function edge_heat_sum(m, heatmap)
	if not m or not m.heat then return 0 end
	local s = 0
	for _, sid in ipairs(m.heat) do
		s = s + (heatmap.heat[sid] or 0)
	end
	return s
end

--- Only heat samples not already covered by the current path (true incremental gain).
local function edge_new_heat_sum(m, heatmap, heat_ref)
	if not m or not m.heat then return 0 end
	local s = 0
	for _, sid in ipairs(m.heat) do
		if (heat_ref and heat_ref[sid] or 0) <= 0 then
			s = s + (heatmap.heat[sid] or 0)
		end
	end
	return s
end

local function support_seed_score(residual_h, raw_h, approach_grids)
	local wr = CONFIG.SUPPORT_SCORE_RESIDUAL or 0.7
	local ww = CONFIG.SUPPORT_SCORE_RAW or 0.3
	local pen = CONFIG.SUPPORT_APPROACH_PENALTY or 0.08
	return wr * (residual_h or 0) + ww * (raw_h or 0) - pen * (approach_grids or 0)
end

--- Grow a short residual-heat support skeleton from a high-value free edge.
-- Tries up to SUPPORT_SEED_TRIES high-value seeds; first acceptable path wins.
local function build_support_skeleton(grid, edge_meta, heatmap, from_pos, fixed_start_cell, state)
	local start_exclude = {}
	if state and state.exclude_starts then
		for k, v in pairs(state.exclude_starts) do start_exclude[k] = v end
	end
	if state and state.avoid_nodes then
		for k, v in pairs(state.avoid_nodes) do start_exclude[k] = v end
	end

	local raw_hm = (state and state.raw_heatmap) or heatmap
	local anchor = fixed_start_cell and fixed_start_cell.pos or from_pos
	local candidates = {}
	for key, m in pairs(edge_meta) do
		local a, b = decode_edge_key(key)
		if grid.cells[a] and grid.cells[b]
			and not foreign_blocked(state, a)
			and not foreign_blocked(state, b)
			and not start_exclude[a]
			and not start_exclude[b]
		then
			local residual_h = edge_heat_sum(m, heatmap)
			local raw_h = edge_heat_sum(m, raw_hm)
			if residual_h >= CONFIG.SUPPORT_MIN_HEAT * 0.15 or raw_h >= CONFIG.SUPPORT_MIN_HEAT * 0.25 then
				local approach = 0
				if anchor then
					local da = (grid.cells[a].pos - anchor):Length()
					local db = (grid.cells[b].pos - anchor):Length()
					approach = math.min(da, db) / geometry.GRID
				end
				local score = support_seed_score(residual_h, raw_h, approach)
				candidates[#candidates + 1] = {
					a = a,
					b = b,
					heat = residual_h,
					raw = raw_h,
					approach = approach,
					score = score,
				}
			end
		end
	end
	if #candidates == 0 then
		last_diag.support_fail = "no_seed"
		return nil
	end
	table.sort(candidates, function(u, v) return u.score > v.score end)
	last_diag.support_seed_heat = candidates[1].raw or candidates[1].heat or 0

	local seed_n = math.min(CONFIG.SUPPORT_SEED_TRIES or 3, #candidates)
	local seeds = {}
	for i = 1, seed_n do
		seeds[i] = candidates[i]
	end
	if state and state.rng and state.rng.RandomInt and #candidates > 1 then
		local top = candidates[1].score
		local pool = {}
		for i = 1, math.min(8, #candidates) do
			if candidates[i].score >= top - 0.15 then
				pool[#pool + 1] = candidates[i]
			end
		end
		for i = 1, seed_n do
			if #pool == 0 then break end
			local idx = state.rng:RandomInt(#pool) + 1
			seeds[i] = pool[idx]
			table.remove(pool, idx)
		end
	end

	local function try_seed(pick)
		local nodes
		if fixed_start_cell then
			if foreign_blocked(state, fixed_start_cell.index) or start_exclude[fixed_start_cell.index] then
				return nil
			end
			local sa, sb = pick.a, pick.b
			local da = (grid.cells[sa].pos - fixed_start_cell.pos):LengthSquared()
			local db = (grid.cells[sb].pos - fixed_start_cell.pos):LengthSquared()
			if db < da then sa, sb = sb, sa end
			if sa == fixed_start_cell.index then
				nodes = { sa, sb }
			else
				local conn = bfs_connect(
					grid,
					fixed_start_cell.index,
					sa,
					{},
					{ [fixed_start_cell.index] = true },
					state
				)
				if not conn or #conn < 1 then return nil end
				nodes = {}
				for i = 1, #conn do nodes[i] = conn[i] end
				if nodes[#nodes] ~= sb then
					if has_edge(grid, nodes[#nodes], sb) and not foreign_blocked(state, sb) then
						local dup = false
						for _, n in ipairs(nodes) do if n == sb then dup = true break end end
						if not dup then nodes[#nodes + 1] = sb end
					end
				end
			end
		else
			local a, b = pick.a, pick.b
			local da = from_pos and (grid.cells[a].pos - from_pos):LengthSquared() or 0
			local db = from_pos and (grid.cells[b].pos - from_pos):LengthSquared() or 0
			if db < da then a, b = b, a end
			nodes = { a, b }
		end
		if not nodes or #nodes < 2 then return nil end

		local st = make_path_state(nodes, edge_meta, heatmap)
		local max_edges = CONFIG.SUPPORT_MAX_EDGES

		local function tip_extend(from_end)
			local tip = from_end and st.nodes[#st.nodes] or st.nodes[1]
			local best_nb, best_h
			local cell = grid.cells[tip]
			if not cell then return false end
			for _, nb in ipairs(cell.neighbors) do
				local n = nb.index
				if not st.occupied[n] and not foreign_blocked(state, n) and not start_exclude[n] then
					local h = edge_new_heat_sum(edge_meta[edge_key(tip, n)], heatmap, st.heat_ref)
					if h > (best_h or -1) then
						best_h = h
						best_nb = n
					end
				end
			end
			if not best_nb or (best_h or 0) < CONFIG.MIN_DELTA_S then
				return false
			end
			if #st.nodes - 1 >= max_edges then return false end
			if from_end then
				local prev = st.nodes[#st.nodes]
				st.nodes[#st.nodes + 1] = best_nb
				st.occupied[best_nb] = true
				apply_edge_delta(st, edge_meta, heatmap, prev, best_nb, 1)
			else
				if fixed_start_cell then return false end
				local prev = st.nodes[1]
				table.insert(st.nodes, 1, best_nb)
				st.occupied[best_nb] = true
				apply_edge_delta(st, edge_meta, heatmap, best_nb, prev, 1)
			end
			return true
		end

		for _ = 1, CONFIG.SUPPORT_MAX_EDGES do
			if not budget_ok(state) then break end
			if #st.nodes - 1 >= max_edges then break end
			local grew = tip_extend(true)
			if not grew and not fixed_start_cell then
				grew = tip_extend(false)
			end
			if not grew then break end
		end

		local raw = raw_heat_from_st(st, raw_hm)
		if #st.nodes < 2 or not planner.path_ok("support", st.covered_enemies, raw) then
			return nil
		end
		st._raw_heat = raw
		return st
	end

	for i = 1, #seeds do
		if not budget_ok(state) then break end
		local st = try_seed(seeds[i])
		if st then
			return st, 0
		end
	end
	last_diag.support_fail = "seed_try_failed"
	return nil
end

local function build_skeleton(grid, enemies, enemy_cells, cover_sets, edge_meta, heatmap, from_pos, fixed_start_cell, state, enemy_edges)
	local a_id, b_id = peripheral_pair(enemy_cells, from_pos)
	if not a_id then return nil end

	local start_exclude = {}
	if state and state.exclude_starts then
		for k, v in pairs(state.exclude_starts) do start_exclude[k] = v end
	end
	if state and state.avoid_nodes then
		for k, v in pairs(state.avoid_nodes) do start_exclude[k] = v end
	end

	local start_cell = fixed_start_cell
	if not start_cell then
		start_cell = choose_fixed_start(grid, enemies, enemy_cells, cover_sets, from_pos, a_id, b_id, start_exclude, state and state.rng)
	elseif start_exclude[start_cell.index] then
		return nil
	end
	if not start_cell then return nil end

	local target_eis = {}
	if a_id then target_eis[#target_eis + 1] = a_id end
	if b_id and b_id ~= a_id then target_eis[#target_eis + 1] = b_id end
	for ei = 1, #enemies do
		local seen = false
		for _, t in ipairs(target_eis) do
			if t == ei then seen = true break end
		end
		if not seen then target_eis[#target_eis + 1] = ei end
	end

	-- Skeleton succeeds only after traversing a real covering edge.
	local nodes = bfs_cover_edge(
		grid,
		start_cell.index,
		edge_meta,
		target_eis,
		{},
		{ [start_cell.index] = true },
		state
	)
	if not nodes or #nodes < 2 then
		-- Fallback short local arm; cover patch below must still land a real edge.
		nodes = { start_cell.index }
		local tip = start_cell
		for _ = 1, 3 do
			local options = {}
			for _, nb in ipairs(tip.neighbors) do
				local used = false
				for _, n in ipairs(nodes) do if n == nb.index then used = true break end end
				if not used and grid.cells[nb.index] and not foreign_blocked(state, nb.index) then
					options[#options + 1] = grid.cells[nb.index]
				end
			end
			if #options == 0 then break end
			local nxt = options[1]
			if state and state.rng and state.rng.RandomInt and #options > 1 then
				nxt = options[state.rng:RandomInt(#options) + 1]
			elseif #options > 1 then
				nxt = options[1 + (tip.index + #nodes) % #options]
			end
			nodes[#nodes + 1] = nxt.index
			tip = nxt
		end
		if #nodes < 2 then return nil end
	end

	local st = make_path_state(nodes, edge_meta, heatmap)
	local skeleton_cover = st.covered_enemies
	last_diag.skeleton_cover = skeleton_cover

	-- Patch uncovered enemies via real cover-edge endpoints (never the tip itself).
	local patched = 0
	local patch_added_nodes = 0
	for pass = 1, CONFIG.PATCH_TRIES do
		if not budget_ok(state) then break end
		if st.covered_enemies >= #enemies then break end
		local missing
		for ei = 1, #enemies do
			if (st.enemy_ref[ei] or 0) <= 0 then
				missing = ei
				break
			end
		end
		if not missing then break end

		local cover_before = st.covered_enemies
		local nodes_before = #st.nodes
		last_diag.patch_cover_before = cover_before

		local target = pick_patch_target(st, grid, edge_meta, enemy_edges, missing, state)
		if not target then
			-- Last resort: nearest true cover-set cell that is not the tip.
			local tip = st.nodes[#st.nodes]
			local cover = cover_sets and cover_sets[missing]
			local tip_pos = grid.cells[tip] and grid.cells[tip].pos
			local best, best_d
			if cover then
				for _, cell in ipairs(cover) do
					if cell.index ~= tip and not foreign_blocked(state, cell.index) then
						local d = tip_pos and (cell.pos - tip_pos):Length() or 0
						if not best_d or d < best_d then
							best_d = d
							best = cell
						end
					end
				end
			end
			target = best
		end
		if not target then
			break
		end

		local ok = extend_tip(st, grid, edge_meta, heatmap, target.index, state)
		if not ok then
			local best_i, best_j, best_conn, best_len
			for i = 1, #st.nodes do
				if not budget_ok(state) then break end
				for j = i + 1, math.min(#st.nodes, i + 12) do
					local allow = { [st.nodes[i]] = true, [st.nodes[j]] = true, [target.index] = true }
					local c1 = bfs_connect(grid, st.nodes[i], target.index, st.occupied, allow, state)
					local c2 = c1 and bfs_connect(grid, target.index, st.nodes[j], st.occupied, allow, state)
					if c1 and c2 then
						local mid = {}
						for k = 1, #c1 do mid[#mid + 1] = c1[k] end
						for k = 2, #c2 do mid[#mid + 1] = c2[k] end
						local clash = false
						local mid_set = {}
						for k = 2, #mid - 1 do
							if mid_set[mid[k]] then clash = true break end
							mid_set[mid[k]] = true
							if st.occupied[mid[k]] then
								local in_win = false
								for t = i + 1, j - 1 do if st.nodes[t] == mid[k] then in_win = true break end end
								if not in_win then clash = true break end
							end
						end
						if not clash then
							local len = #mid
							if not best_len or len < best_len then
								best_len = len
								best_i, best_j, best_conn = i, j, mid
							end
						end
					end
				end
			end
			if best_conn then
				ok = replace_subpath(st, grid, edge_meta, heatmap, best_i, best_j, best_conn, state)
			end
		end

		local added = math.max(0, #st.nodes - nodes_before)
		patch_added_nodes = patch_added_nodes + added
		last_diag.patch_cover_after = st.covered_enemies
		last_diag.patch_added_nodes = patch_added_nodes
		-- Only count patches that actually increase enemy cover.
		if st.covered_enemies > cover_before then
			patched = patched + 1
		elseif not ok then
			-- Could not improve this missing enemy; try the next if any.
		end
	end

	st._raw_heat = raw_heat_from_st(st, state and state.raw_heatmap or heatmap)
	last_diag.final_cover = st.covered_enemies
	return st, patched
end

local function rebuild_state_from_nodes(nodes, edge_meta, heatmap)
	return make_path_state(nodes, edge_meta, heatmap)
end

local function snapshot_nodes(nodes)
	local out = {}
	for i = 1, #nodes do out[i] = nodes[i] end
	return out
end

local function restore_state(st, snap, edge_meta, heatmap)
	local restored = rebuild_state_from_nodes(snap, edge_meta, heatmap)
	st.nodes = restored.nodes
	st.occupied = restored.occupied
	st.enemy_ref = restored.enemy_ref
	st.covered_enemies = restored.covered_enemies
	st.heat_ref = restored.heat_ref
	st.covered_heat = restored.covered_heat
end

local function grow_heat(st, grid, edge_meta, heatmap, state)
	local transforms = 0
	local abs_max = absolute_max_edges(grid)
	local support = state and state.role == "support"
	local target_hi = support and CONFIG.SUPPORT_MAX_EDGES or CONFIG.TARGET_EDGES_HI
	local min_edges = support and CONFIG.SUPPORT_MIN_EDGES or CONFIG.MIN_PATH_EDGES
	if support then
		abs_max = math.min(abs_max, CONFIG.SUPPORT_MAX_EDGES)
	end

	for _ = 1, CONFIG.GROW_TRIES do
		if not budget_ok(state) then break end
		if #st.nodes - 1 >= abs_max then break end
		local grew = false
		local soft_cap = (#st.nodes - 1) >= target_hi
		local need_len = (#st.nodes - 1) < min_edges

		for i = 1, #st.nodes - 1 do
			if not budget_ok(state) then break end
			if #st.nodes - 1 >= abs_max then break end
			local snap = snapshot_nodes(st.nodes)
			local ok, score = try_bulge(st, grid, edge_meta, heatmap, i, state)
			if ok then
				-- Soft length cap still demands meaningful net score unless path is too short.
				-- Support: never grow into near-zero residual heat just to pad length.
				if soft_cap and not need_len and (score or 0) < CONFIG.MIN_DELTA_S * 2 then
					restore_state(st, snap, edge_meta, heatmap)
				elseif support and (score or 0) < CONFIG.MIN_DELTA_S then
					restore_state(st, snap, edge_meta, heatmap)
				else
					transforms = transforms + 1
					grew = true
					soft_cap = (#st.nodes - 1) >= target_hi
					need_len = (#st.nodes - 1) < min_edges
				end
			else
				local ok2 = try_corner_flip(st, grid, edge_meta, heatmap, i, state)
				if ok2 then
					transforms = transforms + 1
					grew = true
				end
			end
		end
		if not grew then break end
	end

	for _ = 1, CONFIG.CLEAN_TRIES do
		if not budget_ok(state) then break end
		local cleaned = false
		for i = 1, #st.nodes - 3 do
			local ok = try_dent(st, grid, edge_meta, heatmap, i, state)
			if ok then
				transforms = transforms + 1
				cleaned = true
				break
			end
		end
		if not cleaned then break end
	end

	return transforms
end

local function finalize(grid, st, enemies, fallback, used_backup, skeleton_len, patched, transforms)
	if not st or not validate_nodes(grid, st.nodes) then return nil end
	local pts = world_nodes_of(grid, st.nodes)
	local geom = geometry.build(pts)
	local obst_cost, obst_cells = path_obstacle_cells(grid, st.nodes)
	local gn = {}
	for i = 1, #st.nodes do gn[i] = st.nodes[i] end
	geom.grid_nodes = gn
	geom.covered_count = st.covered_enemies
	geom.residual_heat = st.covered_heat
	geom.raw_heat = st._raw_heat or st.covered_heat
	geom.heat_score = geom.raw_heat
	geom.heat_sids = heat_sids_from_st(st)
	geom.obstacle_cost = obst_cost
	geom.obstacle_cells = obst_cells
	geom.enemy_total = #enemies
	geom.obstacle_fallback = fallback == true
	geom.pred_cover = st.covered_enemies
	geom.quality = st.covered_heat
	geom.min_enemy_dist = 0
	geom.used_backup = used_backup == true
	geom.is_backup = used_backup == true
	geom.skeleton_len = skeleton_len or math.max(0, #st.nodes - 1)
	geom.patched = patched or 0
	geom.transforms = transforms or 0
	geom.role = st._role
	return geom
end

local function reset_diag(enemies)
	last_diag = {
		cand_evals = 0,
		ops = 0,
		cover = 0,
		heat = 0,
		enemies = #enemies,
		targets = #enemies,
		length = 0,
		skeleton_len = 0,
		nodes = 0,
		turns = 0,
		obstacle = 0,
		obstacle_cells = 0,
		obstacle_fallback = false,
		ms = 0,
		plan_ms = 0,
		heat_ms = 0,
		grid_ms = 0,
		edge_ms = 0,
		search_ms = 0,
		budget_hit = false,
		fail_reason = nil,
		used_backup = false,
		patched = 0,
		transforms = 0,
		start_changes = last_diag.start_changes or 0,
		skeleton_cover = 0,
		patch_cover_before = 0,
		patch_cover_after = 0,
		patch_added_nodes = 0,
		final_cover = 0,
		raw_heat = 0,
		residual_heat = 0,
		role = nil,
		pred_dx = 0,
		pred_dy = 0,
		pred_clamped = false,
		support_seed_heat = 0,
		support_rebuild = false,
		support_fail = nil,
	}
end

local function fill_diag(geom, state, t0, fail_reason)
	if geom then
		last_diag.cover = geom.covered_count or 0
		last_diag.final_cover = geom.covered_count or 0
		last_diag.heat = geom.raw_heat or geom.heat_score or 0
		last_diag.raw_heat = geom.raw_heat or geom.heat_score or 0
		last_diag.residual_heat = geom.residual_heat or 0
		last_diag.length = math.max(0, #(geom.grid_nodes or {}) - 1)
		last_diag.skeleton_len = geom.skeleton_len or last_diag.length
		last_diag.nodes = #(geom.grid_nodes or {})
		last_diag.obstacle = geom.obstacle_cost or 0
		last_diag.obstacle_cells = geom.obstacle_cells or 0
		last_diag.obstacle_fallback = geom.obstacle_fallback == true
		last_diag.used_backup = geom.used_backup == true
		last_diag.patched = geom.patched or 0
		last_diag.transforms = geom.transforms or 0
		last_diag.role = geom.role
		last_diag.fail_reason = nil
	else
		last_diag.fail_reason = fail_reason or "no_path"
	end
	if state then
		last_diag.ops = state.ops or 0
		last_diag.cand_evals = state.ops or 0
		last_diag.budget_hit = state.budget_hit == true
		if state.budget_hit and not geom then
			last_diag.fail_reason = "budget"
		end
	end
	last_diag.ms = now_ms() - t0
	last_diag.plan_ms = last_diag.ms
end

local function prepare_context(room, enemies, allow_obstacles, state)
	local t_heat = now_ms()
	local base_heat = (state and state.team_heatmap) or build_heatmap(room, enemies)
	if state then
		state.raw_heatmap = base_heat
	end
	local heatmap = apply_residual_heatmap(base_heat, state and state.residual_cover)
	last_diag.heat_ms = (last_diag.heat_ms or 0) + (now_ms() - t_heat)

	local t_grid = now_ms()
	local grid = planner.build_grid(room, allow_obstacles)
	grid._enemies = enemies
	last_diag.grid_ms = (last_diag.grid_ms or 0) + (now_ms() - t_grid)

	local t_edge = now_ms()
	-- Edge enemy cover uses geometry, not heat values; build against residual grid coords.
	local edge_meta, enemy_edges, enemy_cells, cover_sets = build_edge_meta(grid, heatmap, enemies)
	last_diag.edge_ms = (last_diag.edge_ms or 0) + (now_ms() - t_edge)

	return grid, heatmap, edge_meta, enemy_edges, enemy_cells, cover_sets
end

local function path_hits_foreign(nodes, state)
	if not nodes or not state or not state.avoid_nodes then return false end
	for i = 1, #nodes do
		if state.avoid_nodes[nodes[i]] then
			return true
		end
	end
	return false
end

local function run_pipeline(grid, heatmap, edge_meta, enemies, enemy_cells, cover_sets, from_pos, fixed_start, existing, state, fallback, enemy_edges)
	local t_search = now_ms()
	state.enemy_total = #enemies
	local mode = state.mode or "full"
	local role = state.role or "primary"

	local st, patched
	local skeleton_len = 0
	local transforms = 0

	if existing and existing.grid_nodes and validate_nodes(grid, existing.grid_nodes)
		and not path_hits_foreign(existing.grid_nodes, state)
	then
		-- Keep fixed start: existing path must begin at fixed_start cell.
		local start_cell = fixed_start and nearest_cell(grid, fixed_start) or nil
		if start_cell and existing.grid_nodes[1] == start_cell.index then
			st = make_path_state(existing.grid_nodes, edge_meta, heatmap)
			skeleton_len = math.max(0, #st.nodes - 1)
			-- Support: geometry-legal but heat-dead routes must not block a rebuild.
			if role == "support" then
				local raw0 = raw_heat_from_st(st, state.raw_heatmap or heatmap)
				if not planner.path_ok("support", st.covered_enemies, raw0) then
					st = nil
					last_diag.support_rebuild = true
					last_diag.support_fail = "stale_backup"
				end
			else
				-- Re-patch missing enemies on updated snapshot (primary only).
				patched = 0
				for pass = 1, CONFIG.PATCH_TRIES do
					if not budget_ok(state) then break end
					if st.covered_enemies >= #enemies then break end
					local missing
					for ei = 1, #enemies do
						if (st.enemy_ref[ei] or 0) <= 0 then
							missing = ei
							break
						end
					end
					if not missing then break end
					local cover_before = st.covered_enemies
					local tip_target = pick_patch_target(st, grid, edge_meta, enemy_edges, missing, state)
					if not tip_target then
						local tip = st.nodes[#st.nodes]
						local cover = cover_sets and cover_sets[missing]
						local tip_pos = grid.cells[tip] and grid.cells[tip].pos
						local best, best_d
						if cover then
							for _, cell in ipairs(cover) do
								if cell.index ~= tip and not foreign_blocked(state, cell.index) then
									local d = tip_pos and (cell.pos - tip_pos):Length() or 0
									if not best_d or d < best_d then
										best_d = d
										best = cell
									end
								end
							end
						end
						tip_target = best
					end
					if tip_target and extend_tip(st, grid, edge_meta, heatmap, tip_target.index, state) then
						if st.covered_enemies > cover_before then
							patched = patched + 1
						end
					end
				end
			end
		end
	end

	if not st and mode ~= "grow" then
		local start_cell = fixed_start and nearest_cell(grid, fixed_start) or nil
		if role == "support" then
			if last_diag.support_rebuild then
				-- Rebuild from the locked start once; do not thrash start points.
				last_diag.support_fail = nil
			end
			st, patched = build_support_skeleton(grid, edge_meta, heatmap, from_pos, start_cell, state)
			if st and last_diag.support_rebuild then
				last_diag.support_fail = nil
			elseif not st and last_diag.support_rebuild then
				last_diag.support_fail = last_diag.support_fail or "rebuild_failed"
			end
		else
			st, patched = build_skeleton(
				grid, enemies, enemy_cells, cover_sets, edge_meta, heatmap, from_pos, start_cell, state, enemy_edges
			)
		end
		if st then skeleton_len = math.max(0, #st.nodes - 1) end
	end

	if not st then
		last_diag.search_ms = (last_diag.search_ms or 0) + (now_ms() - t_search)
		if role == "support" and not last_diag.support_fail then
			last_diag.support_fail = "no_path"
		end
		return nil
	end

	st._role = role
	if mode ~= "skeleton" then
		transforms = grow_heat(st, grid, edge_meta, heatmap, state)
	end
	st._raw_heat = raw_heat_from_st(st, state.raw_heatmap or heatmap)
	last_diag.search_ms = (last_diag.search_ms or 0) + (now_ms() - t_search)
	last_diag.final_cover = st.covered_enemies

	if not planner.path_ok(role, st.covered_enemies, st._raw_heat) then
		if role == "support" then
			last_diag.support_fail = "value_reject"
		end
		return nil
	end
	return finalize(grid, st, enemies, fallback, false, skeleton_len, patched or 0, transforms)
end

function planner.select_start(from_pos, opts)
	opts = opts or {}
	local t0 = now_ms()
	local room = opts.room or Game():GetRoom()
	local enemies = opts.enemies or snapshot_enemies(opts.enemy_list or auxi.getenemies())
	reset_diag(enemies)
	local role = opts.role or "primary"
	if #enemies == 0 then
		last_diag.fail_reason = "no_enemies"
		return nil, nil, last_diag
	end

	local state = {
		ops = 0,
		t0 = nil,
		budget_hit = false,
		rng = opts.rng,
		exclude_starts = opts.exclude_starts,
		avoid_nodes = opts.avoid_nodes,
		mode = opts.mode or "full",
		role = role,
		team_heatmap = opts.team_heatmap,
		residual_cover = opts.residual_cover,
	}
	local grid, heatmap, edge_meta, enemy_edges, enemy_cells, cover_sets = prepare_context(room, enemies, false, state)
	if #grid.valid == 0 or heatmap.total < 0 then
		fill_diag(nil, state, t0, "no_start")
		return nil, nil, last_diag
	end

	-- Search budget starts after prepare so heatmap/grid/edge work cannot consume it alone.
	state.t0 = now_ms()
	local geom = run_pipeline(
		grid, heatmap, edge_meta, enemies, enemy_cells, cover_sets, from_pos, nil, nil, state, false, enemy_edges
	)
	if (not geom or not planner.path_ok(role, geom.covered_count, geom.raw_heat or geom.heat_score))
		and not state.budget_hit
		and role ~= "support"
	then
		-- Obstacle fallback only for primary when clear finished without a usable skeleton.
		state.t0 = nil
		local grid2, heat2, meta2, edges2, cells2, cover2 = prepare_context(room, enemies, true, state)
		local state2 = {
			ops = state.ops,
			t0 = now_ms(),
			budget_hit = false,
			rng = state.rng,
			exclude_starts = state.exclude_starts,
			avoid_nodes = state.avoid_nodes,
			mode = state.mode,
			role = role,
			team_heatmap = state.team_heatmap,
			residual_cover = state.residual_cover,
			raw_heatmap = state.raw_heatmap,
		}
		geom = run_pipeline(
			grid2, heat2, meta2, enemies, cells2, cover2, from_pos, nil, nil, state2, true, edges2
		)
		state.ops = state2.ops
		state.budget_hit = state2.budget_hit
	end

	if not geom or not geom.nodes or #geom.nodes < 2
		or not planner.path_ok(role, geom.covered_count, geom.raw_heat or geom.heat_score)
	then
		fill_diag(nil, state, t0, state.budget_hit and "budget" or "start_dead")
		return nil, nil, last_diag
	end

	geom.used_backup = true
	geom.is_backup = true
	geom.role = role
	fill_diag(geom, state, t0, nil)
	last_diag.used_backup = true
	last_route_sig = route_signature(geom.grid_nodes)
	local start_pos = Vector(geom.nodes[1].X, geom.nodes[1].Y)
	return start_pos, geom, last_diag
end

function planner.plan(from_pos, opts)
	opts = opts or {}
	local t0 = now_ms()
	local room = opts.room or Game():GetRoom()
	local enemies = opts.enemies or snapshot_enemies(opts.enemy_list or auxi.getenemies())
	reset_diag(enemies)
	local role = opts.role or "primary"
	if #enemies == 0 then
		last_diag.fail_reason = "no_enemies"
		return nil, last_diag
	end

	local state = {
		ops = 0,
		t0 = nil,
		budget_hit = false,
		rng = opts.rng,
		exclude_starts = opts.exclude_starts,
		avoid_nodes = opts.avoid_nodes,
		mode = opts.mode or "full",
		role = role,
		team_heatmap = opts.team_heatmap,
		residual_cover = opts.residual_cover,
	}
	local backup = opts.backup_path
	local fixed = opts.fixed_start

	local grid, heatmap, edge_meta, enemy_edges, enemy_cells, cover_sets = prepare_context(room, enemies, false, state)

	-- Validate backup against current clear grid before trusting it.
	-- Budget timeout must not bypass terrain validity.
	local backup_valid = backup and backup.grid_nodes and validate_nodes(grid, backup.grid_nodes)
	if backup_valid and fixed then
		local sc = nearest_cell(grid, fixed)
		if not sc or backup.grid_nodes[1] ~= sc.index then
			backup_valid = false
		end
	end

	-- Search budget starts after prepare.
	state.t0 = now_ms()
	local geom = run_pipeline(
		grid, heatmap, edge_meta, enemies, enemy_cells, cover_sets, from_pos, fixed,
		backup_valid and backup or nil, state, false, enemy_edges
	)

	if geom and planner.path_ok(role, geom.covered_count, geom.raw_heat or geom.heat_score) then
		geom.role = role
		fill_diag(geom, state, t0, nil)
		last_route_sig = route_signature(geom.grid_nodes)
		return geom, last_diag
	end

	if state.budget_hit then
		if backup_valid then
			-- Re-score backup with current refs; accept by raw heat / cover, not residual alone.
			local st = make_path_state(backup.grid_nodes, edge_meta, heatmap)
			st._role = role
			st._raw_heat = raw_heat_from_st(st, state.raw_heatmap or heatmap)
			if planner.path_ok(role, st.covered_enemies, st._raw_heat) then
				local g = finalize(grid, st, enemies, false, true, backup.skeleton_len, 0, 0)
				if g then
					g.role = role
					fill_diag(g, state, t0, nil)
					last_diag.used_backup = true
					last_diag.budget_hit = true
					return g, last_diag
				end
			end
		end
		fill_diag(nil, state, t0, "budget")
		return nil, last_diag
	end

	-- True clear miss: obstacle fallback only for primary.
	if role ~= "support" then
		state.t0 = nil
		local grid2, heat2, meta2, edges2, cells2, cover2 = prepare_context(room, enemies, true, state)
		state.t0 = now_ms()
		local geom2 = run_pipeline(
			grid2, heat2, meta2, enemies, cells2, cover2, from_pos, fixed, nil, state, true, edges2
		)
		if geom2 and planner.path_ok(role, geom2.covered_count, geom2.raw_heat or geom2.heat_score) then
			geom2.role = role
			fill_diag(geom2, state, t0, nil)
			last_route_sig = route_signature(geom2.grid_nodes)
			return geom2, last_diag
		end
	end

	if backup_valid then
		local st = make_path_state(backup.grid_nodes, edge_meta, heatmap)
		st._role = role
		st._raw_heat = raw_heat_from_st(st, state.raw_heatmap or heatmap)
		if planner.path_ok(role, st.covered_enemies, st._raw_heat) then
			local g = finalize(grid, st, enemies, false, true, backup.skeleton_len, 0, 0)
			if g then
				g.role = role
				fill_diag(g, state, t0, nil)
				last_diag.used_backup = true
				return g, last_diag
			end
		end
		fill_diag(nil, state, t0, "backup_invalid")
		return nil, last_diag
	end

	fill_diag(nil, state, t0, state.budget_hit and "budget" or "no_path")
	return nil, last_diag
end

function planner.eval_backup(path, opts)
	opts = opts or {}
	local room = opts.room or Game():GetRoom()
	local enemies = opts.enemies or snapshot_enemies(opts.enemy_list or auxi.getenemies())
	local role = opts.role or "primary"
	if not path or not path.grid_nodes then return 0, #enemies, 0, 0, nil end
	local grid = planner.build_grid(room, path.obstacle_fallback == true and role ~= "support")
	if not validate_nodes(grid, path.grid_nodes) then return 0, #enemies, 0, 0, nil end
	local avoid = opts.avoid_nodes
	if avoid then
		for i = 1, #path.grid_nodes do
			if avoid[path.grid_nodes[i]] then
				return 0, #enemies, 0, 0, nil
			end
		end
	end
	local base = opts.team_heatmap or build_heatmap(room, enemies)
	local heatmap = apply_residual_heatmap(base, opts.residual_cover)
	local edge_meta = build_edge_meta(grid, heatmap, enemies)
	local st = make_path_state(path.grid_nodes, edge_meta, heatmap)
	local residual = st.covered_heat
	local raw = raw_heat_from_st(st, base)
	local sids = heat_sids_from_st(st)
	-- cover, enemy_total, raw_heat (acceptance), residual_heat (ranking), heat_sids
	return st.covered_enemies, #enemies, raw, residual, sids
end

return planner
