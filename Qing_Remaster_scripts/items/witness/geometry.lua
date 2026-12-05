-- Shared Witness path geometry: grid centers -> line/arc segments.
-- Render, movement, and sweep hit all consume this module.

local geometry = {}

geometry.GRID = 40
geometry.CORNER_R = 16
geometry.LINE_WIDTH = 5
geometry.ENDPOINT_R = 9
-- Legacy tile scale (kept for unused static tilesheet reference).
geometry.SPRITE_SCALE = (2 / 3)

local DIR = {
	N = 1,
	E = 2,
	S = 4,
	W = 8,
}

geometry.DIR = DIR

local DIR_VEC = {
	[DIR.N] = Vector(0, -1),
	[DIR.E] = Vector(1, 0),
	[DIR.S] = Vector(0, 1),
	[DIR.W] = Vector(-1, 0),
}

geometry.DIR_VEC = DIR_VEC

-- Base anim + clockwise degrees for the 4-tile sheet.
local MASK_DRAW = {
	[DIR.N + DIR.S] = { anim = "Straight", rot = 0 },
	[DIR.E + DIR.W] = { anim = "Straight", rot = 90 },
	[DIR.N + DIR.E] = { anim = "Corner", rot = 0 },
	[DIR.E + DIR.S] = { anim = "Corner", rot = 90 },
	[DIR.S + DIR.W] = { anim = "Corner", rot = 180 },
	[DIR.W + DIR.N] = { anim = "Corner", rot = 270 },
	[DIR.N] = { anim_start = "Start", anim_end = "End", rot = 0 },
	[DIR.E] = { anim_start = "Start", anim_end = "End", rot = 90 },
	[DIR.S] = { anim_start = "Start", anim_end = "End", rot = 180 },
	[DIR.W] = { anim_start = "Start", anim_end = "End", rot = 270 },
}

local function dir_between(a, b)
	local dx = b.X - a.X
	local dy = b.Y - a.Y
	if math.abs(dx) >= math.abs(dy) then
		if dx > 0.01 then return DIR.E end
		if dx < -0.01 then return DIR.W end
	else
		if dy > 0.01 then return DIR.S end
		if dy < -0.01 then return DIR.N end
	end
	return nil
end

geometry.dir_between = dir_between

local function mask_draw(mask, role)
	local info = MASK_DRAW[mask]
	if not info then
		return "End", 0
	end
	if info.anim then
		return info.anim, info.rot
	end
	if role == "start" then
		return info.anim_start, info.rot
	end
	return info.anim_end, info.rot
end

geometry.mask_draw = mask_draw

local function atan2(y, x)
	if math.atan2 then
		return math.atan2(y, x)
	end
	return math.atan(y, x)
end

local function signed_angle_delta(a0, a1)
	return (a1 - a0 + math.pi) % (2 * math.pi) - math.pi
end

local function append_line(segments, a, b, s)
	local len = (b - a):Length()
	if len <= 0.05 then
		return s
	end
	segments[#segments + 1] = {
		kind = "line",
		a = Vector(a.X, a.Y),
		b = Vector(b.X, b.Y),
		s0 = s,
		s1 = s + len,
		length = len,
	}
	return s + len
end

local function append_arc(segments, c, r, ang0, ang1, s)
	local dlt = signed_angle_delta(ang0, ang1)
	local len = math.abs(dlt) * r
	if len <= 0.05 then
		return s
	end
	segments[#segments + 1] = {
		kind = "arc",
		c = Vector(c.X, c.Y),
		r = r,
		ang0 = ang0,
		ang1 = ang0 + dlt,
		s0 = s,
		s1 = s + len,
		length = len,
	}
	return s + len
end

--- Build tile descriptors + continuous geometry from ordered world-space node centers.
function geometry.build(nodes, opts)
	opts = opts or {}
	local corner_r = opts.corner_r or geometry.CORNER_R
	local out = {
		nodes = {},
		tiles = {},
		segments = {},
		total_length = 0,
		turn_count = 0,
		node_s = {},
	}
	if type(nodes) ~= "table" or #nodes < 1 then
		return out
	end

	for i = 1, #nodes do
		local p = nodes[i]
		out.nodes[i] = Vector(p.X, p.Y)
	end

	local n = #out.nodes
	if n == 1 then
		out.tiles[1] = {
			pos = out.nodes[1],
			mask = 0,
			anim = "End",
			rot = 0,
			role = "solo",
			s0 = 0,
			s1 = 0,
		}
		out.node_s[1] = 0
		return out
	end

	local masks = {}
	for i = 1, n do
		local mask = 0
		if i > 1 then
			local d = dir_between(out.nodes[i], out.nodes[i - 1])
			if d then mask = mask + d end
		end
		if i < n then
			local d = dir_between(out.nodes[i], out.nodes[i + 1])
			if d then mask = mask + d end
		end
		masks[i] = mask
		local role = "mid"
		if i == 1 then role = "start"
		elseif i == n then role = "finish" end
		local anim, rot = mask_draw(mask, role)
		out.tiles[i] = {
			pos = out.nodes[i],
			mask = mask,
			anim = anim,
			rot = rot,
			role = role,
			s0 = 0,
			s1 = 0,
		}
	end

	local cursor = out.nodes[1]
	local s = 0
	out.node_s[1] = 0
	out.tiles[1].s0 = 0

	for i = 2, n do
		local prev = out.nodes[i - 1]
		local cur = out.nodes[i]
		local nxt = out.nodes[i + 1]
		local travel_in = dir_between(prev, cur)
		local in_v = travel_in and DIR_VEC[travel_in] or (cur - prev):Normalized()

		if i < n then
			local travel_out = dir_between(cur, nxt)
			local out_v = travel_out and DIR_VEC[travel_out] or (nxt - cur):Normalized()
			local turn = travel_in and travel_out and travel_in ~= travel_out
			if turn then
				local tin = cur - in_v * corner_r
				local tout = cur + out_v * corner_r
				local tile_enter_s = s
				s = append_line(out.segments, cursor, tin, s)
				local arc_c = cur + (-in_v + out_v) * corner_r
				local v0 = tin - arc_c
				local v1 = tout - arc_c
				local ang0 = atan2(v0.Y, v0.X)
				local ang1 = atan2(v1.Y, v1.X)
				s = append_arc(out.segments, arc_c, corner_r, ang0, ang1, s)
				cursor = tout
				out.turn_count = out.turn_count + 1
				out.node_s[i] = s
				-- Corner tile owns from approach tangent through leave tangent.
				out.tiles[i].s0 = tile_enter_s
				out.tiles[i].s1 = s
			else
				local line_start_s = s
				s = append_line(out.segments, cursor, cur, s)
				cursor = cur
				out.node_s[i] = s
				-- Straight mid node owns half of incoming + half of outgoing later.
				out.tiles[i].s0 = line_start_s
				out.tiles[i].s1 = s
			end
		else
			local line_start_s = s
			s = append_line(out.segments, cursor, cur, s)
			cursor = cur
			out.node_s[i] = s
			out.tiles[i].s0 = line_start_s
			out.tiles[i].s1 = s
		end
	end

	out.total_length = s

	-- Start tile: from 0 to midpoint of first edge (or first corner enter).
	out.tiles[1].s0 = 0
	if n >= 2 then
		local first_mid = (out.node_s[1] + out.node_s[2]) * 0.5
		if out.tiles[2].role == "mid" or out.tiles[2].anim == "Corner" then
			-- Prefer geometric midpoint along first segment for start stub ownership.
			out.tiles[1].s1 = math.min(first_mid, out.tiles[2].s0 > 0 and out.tiles[2].s0 or first_mid)
			if out.tiles[2].anim == "Corner" then
				out.tiles[1].s1 = out.tiles[2].s0
			else
				-- Split straight edge with previous tile ownership rewrite.
				local split = first_mid
				out.tiles[1].s1 = split
				out.tiles[2].s0 = split
			end
		else
			out.tiles[1].s1 = first_mid
		end
	end

	-- Straight chain: ensure adjacent straight tiles meet at edge midpoints.
	for i = 2, n - 1 do
		if out.tiles[i].anim == "Straight" then
			local prev_s = out.node_s[i - 1] or 0
			local here = out.node_s[i] or 0
			local next_s = out.node_s[i + 1] or out.total_length
			out.tiles[i].s0 = (prev_s + here) * 0.5
			out.tiles[i].s1 = (here + next_s) * 0.5
		end
	end

	-- Finish tile ends at total length; start of finish is mid of last edge unless corner owned it.
	if n >= 2 then
		local last = out.tiles[n]
		local prev = out.tiles[n - 1]
		if prev.anim == "Corner" then
			last.s0 = prev.s1
		elseif last.anim ~= "Corner" then
			local prev_s = out.node_s[n - 1] or 0
			local here = out.node_s[n] or out.total_length
			last.s0 = (prev_s + here) * 0.5
			if prev.anim == "Straight" then
				prev.s1 = last.s0
			end
		end
		last.s1 = out.total_length
	end

	out.tiles[1].s0 = 0
	if out.tiles[2] and out.tiles[2].anim == "Straight" then
		out.tiles[1].s1 = out.tiles[2].s0
	elseif out.tiles[2] and out.tiles[2].anim == "Corner" then
		out.tiles[1].s1 = out.tiles[2].s0
	end

	return out
end

local function pos_on_segment(seg, s)
	if seg.kind == "line" then
		local t = 0
		if seg.length > 1e-6 then
			t = (s - seg.s0) / seg.length
		end
		t = math.max(0, math.min(1, t))
		return seg.a + (seg.b - seg.a) * t
	end
	local t = 0
	if seg.length > 1e-6 then
		t = (s - seg.s0) / seg.length
	end
	t = math.max(0, math.min(1, t))
	local ang = seg.ang0 + (seg.ang1 - seg.ang0) * t
	return Vector(seg.c.X + math.cos(ang) * seg.r, seg.c.Y + math.sin(ang) * seg.r)
end

--- Segments are ordered by cumulative arc; binary-search the owning segment.
local function find_segment(segs, s)
	local lo, hi = 1, #segs
	while lo < hi do
		local mid = math.floor((lo + hi) / 2)
		if s > segs[mid].s1 + 1e-6 then
			lo = mid + 1
		else
			hi = mid
		end
	end
	return segs[lo], lo
end

function geometry.position_at(path, distance)
	if not path or not path.segments or #path.segments == 0 then
		if path and path.nodes and path.nodes[1] then
			return Vector(path.nodes[1].X, path.nodes[1].Y)
		end
		return Vector.Zero
	end
	local s = math.max(0, math.min(path.total_length or 0, distance or 0))
	local seg = find_segment(path.segments, s)
	if seg then
		return pos_on_segment(seg, s)
	end
	local last = path.nodes[#path.nodes]
	return Vector(last.X, last.Y)
end

--- Estimated logic frames from dash start until arc length `s` is reached.
-- opts.start_delay_frames: frames before dash begins (reveal+hold, etc.)
-- opts.attack_speed: world units per logic frame while dashing
function geometry.arrival_frames(path, s, opts)
	opts = opts or {}
	local total = (path and path.total_length) or 0
	local dist = math.max(0, math.min(total, s or 0))
	local speed = math.max(1e-3, opts.attack_speed or 32)
	local delay = math.max(0, opts.start_delay_frames or 0)
	return delay + dist / speed
end

function geometry.tangent_at(path, distance)
	if not path or not path.segments or #path.segments == 0 then
		return Vector(1, 0)
	end
	local s = math.max(0, math.min(path.total_length or 0, distance or 0))
	local seg = find_segment(path.segments, s)
	if not seg then
		return Vector(1, 0)
	end
	if seg.kind == "line" then
		local d = seg.b - seg.a
		if d:Length() < 1e-6 then return Vector(1, 0) end
		return d:Normalized()
	end
	local t = 0
	if seg.length > 1e-6 then
		t = (s - seg.s0) / seg.length
	end
	local ang = seg.ang0 + (seg.ang1 - seg.ang0) * math.max(0, math.min(1, t))
	local sign = (seg.ang1 >= seg.ang0) and 1 or -1
	return Vector(-math.sin(ang) * sign, math.cos(ang) * sign)
end

function geometry.sample_range(path, s0, s1, step)
	local pts = {}
	if not path then return pts end
	s0 = math.max(0, s0 or 0)
	s1 = math.max(s0, math.min(path.total_length or 0, s1 or 0))
	step = math.max(2, step or 8)
	local s = s0
	while s < s1 do
		pts[#pts + 1] = geometry.position_at(path, s)
		s = s + step
	end
	pts[#pts + 1] = geometry.position_at(path, s1)
	return pts
end

function geometry.point_segment_dist(p, a, b)
	local ab = b - a
	local len2 = ab:LengthSquared()
	if len2 < 1e-8 then
		return (p - a):Length()
	end
	local t = ((p.X - a.X) * ab.X + (p.Y - a.Y) * ab.Y) / len2
	t = math.max(0, math.min(1, t))
	local q = a + ab * t
	return (p - q):Length()
end

function geometry.dist_to_path_range(path, pos, s0, s1, step)
	local pts = geometry.sample_range(path, s0, s1, step)
	local best = math.huge
	if #pts == 0 then return best end
	if #pts == 1 then
		return (pos - pts[1]):Length()
	end
	for i = 1, #pts - 1 do
		local d = geometry.point_segment_dist(pos, pts[i], pts[i + 1])
		if d < best then best = d end
	end
	return best
end

--- Distance from point to a polyline of world positions (grid centers / edge samples).
function geometry.dist_to_polyline(pos, points)
	if not points or #points == 0 then return math.huge end
	if #points == 1 then return (pos - points[1]):Length() end
	local best = math.huge
	for i = 1, #points - 1 do
		local d = geometry.point_segment_dist(pos, points[i], points[i + 1])
		if d < best then best = d end
	end
	return best
end

local function perp(tangent)
	local t = tangent
	if not t or t:Length() < 1e-6 then
		t = Vector(1, 0)
	else
		t = t:Normalized()
	end
	return Vector(-t.Y, t.X)
end

local function append_semicircle(poly, center, outward, half, from_sign, to_sign, steps)
	-- from_sign/to_sign: -1 = right side of outward, +1 = left side.
	local a0 = atan2(outward.Y, outward.X) + from_sign * (math.pi * 0.5)
	local a1 = atan2(outward.Y, outward.X) + to_sign * (math.pi * 0.5)
	local dlt = signed_angle_delta(a0, a1)
	steps = math.max(4, steps or 6)
	for i = 1, steps do
		local t = i / steps
		local ang = a0 + dlt * t
		poly[#poly + 1] = Vector(center.X + math.cos(ang) * half, center.Y + math.sin(ang) * half)
	end
end

function geometry.disk_poly(center, radius, steps)
	local poly = {}
	if not center then return poly end
	radius = radius or geometry.ENDPOINT_R
	steps = math.max(8, steps or 14)
	for i = 0, steps - 1 do
		local ang = (i / steps) * math.pi * 2
		poly[#poly + 1] = Vector(center.X + math.cos(ang) * radius, center.Y + math.sin(ang) * radius)
	end
	return poly
end

--- Fixed stroke cross-sections for the full path lifetime (s = 0 .. total).
-- Samples are locked once; progress only interpolates between neighbors.
function geometry.build_stroke_samples(path, step)
	local samples = {}
	if not path then return samples end
	local total = path.total_length or 0
	if total <= 1e-6 then return samples end
	step = math.max(2, step or 3)
	local half = geometry.LINE_WIDTH * 0.5
	local s = 0
	while true do
		local p = geometry.position_at(path, s)
		local t = geometry.tangent_at(path, s)
		local n = perp(t) * half
		samples[#samples + 1] = {
			s = s,
			center = Vector(p.X, p.Y),
			left = p + n,
			right = p - n,
			tangent = Vector(t.X, t.Y),
		}
		if s >= total - 1e-6 then break end
		s = math.min(total, s + step)
	end
	return samples
end

--- Interpolate a cross-section at arc length s from locked samples.
function geometry.section_at_samples(samples, s)
	if not samples or #samples == 0 then return nil end
	if s <= samples[1].s then
		local a = samples[1]
		return {
			s = a.s,
			center = Vector(a.center.X, a.center.Y),
			left = Vector(a.left.X, a.left.Y),
			right = Vector(a.right.X, a.right.Y),
			tangent = Vector(a.tangent.X, a.tangent.Y),
		}
	end
	local last = samples[#samples]
	if s >= last.s then
		return {
			s = last.s,
			center = Vector(last.center.X, last.center.Y),
			left = Vector(last.left.X, last.left.Y),
			right = Vector(last.right.X, last.right.Y),
			tangent = Vector(last.tangent.X, last.tangent.Y),
		}
	end
	for i = 1, #samples - 1 do
		local a, b = samples[i], samples[i + 1]
		if s <= b.s + 1e-9 then
			local span = b.s - a.s
			local t = (span > 1e-9) and ((s - a.s) / span) or 0
			local function lerp_v(u, v)
				return Vector(u.X + (v.X - u.X) * t, u.Y + (v.Y - u.Y) * t)
			end
			local tang = lerp_v(a.tangent, b.tangent)
			if tang:Length() > 1e-6 then
				tang = tang:Normalized()
			else
				tang = Vector(a.tangent.X, a.tangent.Y)
			end
			return {
				s = s,
				center = lerp_v(a.center, b.center),
				left = lerp_v(a.left, b.left),
				right = lerp_v(a.right, b.right),
				tangent = tang,
			}
		end
	end
	return nil
end

--- Closed world-space outline for stroke window [s0, s1].
-- opts.start_cap / opts.end_cap: "round" | "flat" | "none"
-- opts.samples: locked cross-sections; when present, never re-sample from changing s0.
function geometry.outline_range(path, s0, s1, step, opts)
	opts = opts or {}
	local start_cap = opts.start_cap or "round"
	local end_cap = opts.end_cap or "round"
	local poly = {}
	if not path then return poly end
	local total = path.total_length or 0
	s0 = math.max(0, s0 or 0)
	s1 = math.max(s0, math.min(total, s1 or 0))
	local half = geometry.LINE_WIDTH * 0.5
	if s1 - s0 < 0.35 then
		local c = geometry.position_at(path, (s0 + s1) * 0.5)
		return geometry.disk_poly(c, half, 10)
	end

	step = math.max(2, step or 3)
	local left = {}
	local right = {}
	local centers = {}
	local segs = path.segments or {}
	local si = 1
	while si <= #segs and segs[si].s1 < s0 - 1e-6 do
		si = si + 1
	end
	local function sample_at(s)
		while si < #segs and s > segs[si].s1 + 1e-6 do
			si = si + 1
		end
		local seg = segs[si]
		if not seg then
			return geometry.position_at(path, s), geometry.tangent_at(path, s)
		end
		local p = pos_on_segment(seg, s)
		local t
		if seg.kind == "line" then
			local d = seg.b - seg.a
			t = (d:Length() < 1e-6) and Vector(1, 0) or d:Normalized()
		else
			local u = 0
			if seg.length > 1e-6 then
				u = (s - seg.s0) / seg.length
			end
			u = math.max(0, math.min(1, u))
			local ang = seg.ang0 + (seg.ang1 - seg.ang0) * u
			local sign = (seg.ang1 >= seg.ang0) and 1 or -1
			t = Vector(-math.sin(ang) * sign, math.cos(ang) * sign)
		end
		return p, t
	end
	local s = s0
	while true do
		local p, t = sample_at(s)
		local n = perp(t) * half
		centers[#centers + 1] = { p = p, t = t }
		left[#left + 1] = p + n
		right[#right + 1] = p - n
		if s >= s1 - 1e-6 then break end
		s = math.min(s1, s + step)
	end

	for i = 1, #left do
		poly[#poly + 1] = left[i]
	end
	local end_c = centers[#centers]
	if end_cap == "round" then
		append_semicircle(poly, end_c.p, end_c.t, half, 1, -1, 7)
	elseif end_cap == "flat" then
		poly[#poly + 1] = right[#right]
	end
	local right_start = (end_cap == "flat") and (#right - 1) or #right
	for i = right_start, 1, -1 do
		poly[#poly + 1] = right[i]
	end
	local start_c = centers[1]
	if start_cap == "round" then
		append_semicircle(poly, start_c.p, start_c.t * -1, half, 1, -1, 7)
	elseif start_cap == "flat" then
		poly[#poly + 1] = left[1]
	end
	return poly
end

--- Length of path arc [s0,s1] that lies within radius of center.
function geometry.contact_length(path, center, radius, s0, s1, step)
	if not path or not center then return 0 end
	local total = path.total_length or 0
	s0 = math.max(0, s0 or 0)
	s1 = math.max(s0, math.min(total, s1 or 0))
	if s1 <= s0 + 1e-6 then return 0 end
	step = math.max(2, step or 4)
	local contact = 0
	local s = s0
	local prev = geometry.position_at(path, s)
	local prev_in = (prev - center):Length() <= radius
	while s < s1 do
		local ns = math.min(s1, s + step)
		local nxt = geometry.position_at(path, ns)
		local nin = (nxt - center):Length() <= radius
		local seg = (nxt - prev):Length()
		if prev_in and nin then
			contact = contact + seg
		elseif prev_in or nin then
			local a, b = s, ns
			for _ = 1, 4 do
				local m = (a + b) * 0.5
				local mp = geometry.position_at(path, m)
				local min = (mp - center):Length() <= radius
				if min == prev_in then
					a = m
				else
					b = m
				end
			end
			local cross = geometry.position_at(path, (a + b) * 0.5)
			if prev_in then
				contact = contact + (cross - prev):Length()
			else
				contact = contact + (nxt - cross):Length()
			end
		end
		prev = nxt
		prev_in = nin
		s = ns
	end
	return contact
end

--- True if arc distance `s` currently sits on a rounded corner segment.
function geometry.is_corner_s(path, s)
	if not path or not path.segments or #path.segments == 0 then return false end
	s = math.max(0, math.min(path.total_length or 0, s or 0))
	local seg = find_segment(path.segments, s)
	return seg and seg.kind == "arc"
end

--- Closest arc-length sample to a world position within [s_lo, s_hi].
function geometry.closest_s(path, pos, s_lo, s_hi, step)
	if not path or not pos then return s_lo or 0 end
	local total = path.total_length or 0
	s_lo = math.max(0, s_lo or 0)
	s_hi = math.max(s_lo, math.min(total, s_hi or total))
	step = math.max(2, step or 4)
	local best_s = s_lo
	local best_d = math.huge
	local s = s_lo
	while true do
		local p = geometry.position_at(path, s)
		local d = (p - pos):LengthSquared()
		if d < best_d then
			best_d = d
			best_s = s
		end
		if s >= s_hi - 1e-6 then break end
		s = math.min(s_hi, s + step)
	end
	-- Local refine: project onto polyline chords around the coarse sample.
	local refine_lo = math.max(s_lo, best_s - step)
	local refine_hi = math.min(s_hi, best_s + step)
	local a = geometry.position_at(path, refine_lo)
	local b = geometry.position_at(path, refine_hi)
	local ab = b - a
	local len2 = ab:LengthSquared()
	if len2 > 1e-6 then
		local t = ((pos.X - a.X) * ab.X + (pos.Y - a.Y) * ab.Y) / len2
		t = math.max(0, math.min(1, t))
		best_s = refine_lo + (refine_hi - refine_lo) * t
	end
	return best_s
end

return geometry
