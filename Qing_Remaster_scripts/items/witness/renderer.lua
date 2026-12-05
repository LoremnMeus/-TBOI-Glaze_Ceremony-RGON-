-- Witness path renderer V1.14.3:
-- Fixed cross-sections + travel-aware raster; vertical merge; scroll-stable local cache.

local auxi = require("Qing_Remaster_scripts.auxiliary.functions")
local geometry = require("Qing_Remaster_scripts.items.witness.geometry")
local palette = require("Qing_Remaster_scripts.items.witness.palette")

local renderer = {}

local SOLID_ANM2 = "gfx/mimics/Incandescence_Flame/solid_pixel.anm2"
local SOLID_PX = 4
local SCAN_STEP = 1
local OUTLINE_STEP = 3

local solid = nil
local solid_failed = false
local active_render_offset = nil
local sprite_draws = 0

renderer.last_stats = {
	build_ms = 0,
	draw_ms = 0,
	primitive_count = 0,
	path_length = 0,
	drawn = 0,
	sprite_draw_calls = 0,
	outline_rebuilds = 0,
}

function renderer.begin_frame()
	active_render_offset = nil
end

local function now_ms()
	return (Isaac.GetTime and Isaac.GetTime()) or 0
end

local function ensure_solid()
	if solid then return solid end
	if solid_failed then return nil end
	local sp = Sprite()
	local ok = pcall(function()
		local loaded = sp:Load(SOLID_ANM2, true)
		if loaded == false then
			error("solid load failed")
		end
		sp:Play("Solid", true)
		sp:SetFrame("Solid", 0)
	end)
	if not ok then
		solid_failed = true
		return nil
	end
	solid = sp
	return solid
end

-- Room-space effect render (MeusNil POST_EFFECT_RENDER), not HUD.
-- WorldToScreen already matches mirrored gameplay view; do not apply ui_world
-- mirror conversion here (that is for HUD ↔ world only).
local function world_to_screen(x, y)
	local room = Game():GetRoom()
	local screen = Isaac.WorldToScreen(Vector(x, y))
	if active_render_offset then
		screen = screen + active_render_offset
		if room then
			screen = screen - room:GetRenderScrollOffset()
		end
	end
	return screen
end

local function project_point(p)
	local s = world_to_screen(p.X, p.Y)
	return { x = s.X, y = s.Y }
end

local function crossings(poly, y)
	local hits = {}
	local n = #poly
	for i = 1, n do
		local p = poly[i]
		local q = poly[i % n + 1]
		local y0, y1 = p.y, q.y
		if y0 ~= y1 then
			local ymin, ymax = y0, y1
			if ymin > ymax then ymin, ymax = ymax, ymin end
			if y >= ymin and y < ymax then
				local t = (y - y0) / (y1 - y0)
				hits[#hits + 1] = p.x + (q.x - p.x) * t
			end
		end
	end
	table.sort(hits)
	return hits
end

--- Draw even sub-pixel slices; never drop a positive-area fragment.
local function draw_rect(sp, x, y, w, h, rgb, alpha)
	if w <= 0 or h <= 0 then return end
	sp.Color = Color(rgb.r, rgb.g, rgb.b, alpha or 1)
	sp.Scale = Vector(math.max(w, 0.05) / SOLID_PX, math.max(h, 0.05) / SOLID_PX)
	sp.Rotation = 0
	sp:Render(Vector(x + w * 0.5, y + h * 0.5), Vector.Zero, Vector.Zero)
	sprite_draws = sprite_draws + 1
end

local function lerp(a, b, t)
	return a + (b - a) * t
end

local function clamp01(t)
	if t < 0 then return 0 end
	if t > 1 then return 1 end
	return t
end

--- Map a screen span onto travel arc using projected section centers (keeps direction).
local function span_arc_mapping(x0, x1, y, sa, sb, ca, cb)
	local ddx = cb.x - ca.x
	local ddy = cb.y - ca.y
	local axis_h = math.abs(ddx) >= math.abs(ddy)
	local s_lo = math.min(sa, sb)
	local s_hi = math.max(sa, sb)

	if axis_h then
		local function s_at_x(x)
			if math.abs(ddx) < 1e-9 then
				return 0.5 * (sa + sb)
			end
			return sa + (sb - sa) * ((x - ca.x) / ddx)
		end
		local s_a = s_at_x(x0)
		local s_b = s_at_x(x1)
		if s_a > s_hi then s_a = s_hi elseif s_a < s_lo then s_a = s_lo end
		if s_b > s_hi then s_b = s_hi elseif s_b < s_lo then s_b = s_lo end
		if s_a <= s_b then
			return s_a, s_b, "x", x0, x1
		end
		return s_b, s_a, "x", x1, x0
	end

	local y0 = y
	local y1 = y + SCAN_STEP
	local function s_at_y(yy)
		if math.abs(ddy) < 1e-9 then
			return 0.5 * (sa + sb)
		end
		return sa + (sb - sa) * ((yy - ca.y) / ddy)
	end
	local s_a = s_at_y(y0)
	local s_b = s_at_y(y1)
	if s_a > s_hi then s_a = s_hi elseif s_a < s_lo then s_a = s_lo end
	if s_b > s_hi then s_b = s_hi elseif s_b < s_lo then s_b = s_lo end
	if s_a <= s_b then
		return s_a, s_b, "y", y0, y1
	end
	return s_b, s_a, "y", y1, y0
end

--- Exact-row raster; each span keeps directional arc↔coordinate mapping.
local function raster_poly_tagged(poly, sa, sb, ca, cb, into_rows)
	if not poly or #poly < 3 then return end
	local ymin, ymax = poly[1].y, poly[1].y
	for i = 2, #poly do
		local y = poly[i].y
		if y < ymin then ymin = y end
		if y > ymax then ymax = y end
	end
	local y0 = math.floor(ymin)
	local y1 = math.ceil(ymax)
	for y = y0, y1 - 1, SCAN_STEP do
		local hits = crossings(poly, y + SCAN_STEP * 0.5)
		local i = 1
		while i + 1 <= #hits do
			local x0 = hits[i]
			local x1 = hits[i + 1]
			if x1 > x0 then
				local row = into_rows[y]
				if not row then
					row = {}
					into_rows[y] = row
				end
				local fs0, fs1, axis, u0, u1 = span_arc_mapping(x0, x1, y, sa, sb, ca, cb)
				row[#row + 1] = {
					x0 = x0,
					x1 = x1,
					s0 = fs0,
					s1 = fs1,
					axis = axis,
					u0 = u0,
					u1 = u1,
				}
			end
			i = i + 2
		end
	end
end

local function mapping_compatible(a, b)
	if (a.axis or "x") ~= (b.axis or "x") then
		return false
	end
	local da = (a.u1 or 0) - (a.u0 or 0)
	local db = (b.u1 or 0) - (b.u0 or 0)
	if math.abs(da) > 1e-4 and math.abs(db) > 1e-4 and (da > 0) ~= (db > 0) then
		return false
	end
	if a.axis == "y" then
		-- Same scan row of a vertical run: arc slices must agree.
		if math.abs((a.s0 or 0) - (b.s0 or 0)) > 0.6 then return false end
		if math.abs((a.s1 or 0) - (b.s1 or 0)) > 0.6 then return false end
		return true
	end
	-- Horizontal: junction x must map to nearly the same arc on both spans.
	local function s_at(sp, x)
		local span_u = (sp.u1 or 0) - (sp.u0 or 0)
		if math.abs(span_u) < 1e-9 then
			return sp.s0 or 0
		end
		return (sp.s0 or 0) + ((sp.s1 or 0) - (sp.s0 or 0)) * ((x - (sp.u0 or 0)) / span_u)
	end
	local xj = 0.5 * ((a.x1 or 0) + (b.x0 or 0))
	return math.abs(s_at(a, xj) - s_at(b, xj)) <= 0.75
end

local function merge_two_spans(a, b)
	local s0 = math.min(a.s0 or 0, b.s0 or 0)
	local s1 = math.max(a.s1 or 0, b.s1 or 0)
	local u0, u1
	if (a.s0 or 0) <= (b.s0 or 0) then
		u0 = a.u0
	else
		u0 = b.u0
	end
	if (a.s1 or 0) >= (b.s1 or 0) then
		u1 = a.u1
	else
		u1 = b.u1
	end
	return {
		x0 = math.min(a.x0, b.x0),
		x1 = math.max(a.x1, b.x1),
		s0 = s0,
		s1 = s1,
		axis = a.axis,
		u0 = u0,
		u1 = u1,
	}
end

--- Merge only when arc↔coordinate mappings stay compatible (never invent direction).
local function merge_row_spans(spans)
	if not spans or #spans == 0 then return {} end
	table.sort(spans, function(a, b)
		if a.x0 == b.x0 then return a.x1 < b.x1 end
		return a.x0 < b.x0
	end)
	local out = {}
	local cur = {
		x0 = spans[1].x0,
		x1 = spans[1].x1,
		s0 = spans[1].s0,
		s1 = spans[1].s1,
		axis = spans[1].axis,
		u0 = spans[1].u0,
		u1 = spans[1].u1,
	}
	for i = 2, #spans do
		local sp = spans[i]
		if sp.x0 <= cur.x1 + 0.01 and mapping_compatible(cur, sp) then
			cur = merge_two_spans(cur, sp)
		else
			out[#out + 1] = cur
			cur = {
				x0 = sp.x0,
				x1 = sp.x1,
				s0 = sp.s0,
				s1 = sp.s1,
				axis = sp.axis,
				u0 = sp.u0,
				u1 = sp.u1,
			}
		end
	end
	out[#out + 1] = cur
	return out
end

--- Stack scan rows into taller rects when geometry + arc mapping stay compatible.
local function can_merge_vertical(a, b)
	if math.abs((a.x or 0) - (b.x or 0)) > 0.02 then return false end
	if math.abs((a.w or 0) - (b.w or 0)) > 0.02 then return false end
	if math.abs(((a.y or 0) + (a.h or 0)) - (b.y or 0)) > 0.02 then return false end
	local axis_a = a.axis or "x"
	local axis_b = b.axis or "x"
	if axis_a ~= axis_b then return false end
	if axis_a == "y" then
		local da = (a.u1 or 0) - (a.u0 or 0)
		local db = (b.u1 or 0) - (b.u0 or 0)
		if math.abs(da) > 1e-4 and math.abs(db) > 1e-4 and (da > 0) ~= (db > 0) then
			return false
		end
		local overlap = math.min(a.s1 or 0, b.s1 or 0) - math.max(a.s0 or 0, b.s0 or 0)
		if overlap < -0.75 then return false end
		return true
	end
	-- Horizontal travel: stacked stroke thickness shares the same X↔arc map.
	if math.abs((a.s0 or 0) - (b.s0 or 0)) > 0.6 then return false end
	if math.abs((a.s1 or 0) - (b.s1 or 0)) > 0.6 then return false end
	if math.abs((a.u0 or 0) - (b.u0 or 0)) > 0.5 then return false end
	if math.abs((a.u1 or 0) - (b.u1 or 0)) > 0.5 then return false end
	return true
end

local function merge_vertical_pair(a, b)
	local s0 = math.min(a.s0 or 0, b.s0 or 0)
	local s1 = math.max(a.s1 or 0, b.s1 or 0)
	local u0, u1 = a.u0, a.u1
	if (a.axis or "x") == "y" then
		if (a.s0 or 0) <= (b.s0 or 0) then
			u0 = a.u0
		else
			u0 = b.u0
		end
		if (a.s1 or 0) >= (b.s1 or 0) then
			u1 = a.u1
		else
			u1 = b.u1
		end
	end
	return {
		x = a.x,
		y = a.y,
		w = a.w,
		h = (b.y + b.h) - a.y,
		s0 = s0,
		s1 = s1,
		axis = a.axis,
		u0 = u0,
		u1 = u1,
	}
end

local function merge_vertical_rects(rects)
	if not rects or #rects <= 1 then return rects or {} end
	table.sort(rects, function(a, b)
		if math.abs(a.x - b.x) > 0.01 then return a.x < b.x end
		if math.abs(a.w - b.w) > 0.01 then return a.w < b.w end
		return a.y < b.y
	end)
	local out = {}
	local cur = rects[1]
	for i = 2, #rects do
		local rc = rects[i]
		if can_merge_vertical(cur, rc) then
			cur = merge_vertical_pair(cur, rc)
		else
			out[#out + 1] = cur
			cur = rc
		end
	end
	out[#out + 1] = cur
	return out
end

local function merge_vertical_fill(rects)
	if not rects or #rects <= 1 then return rects or {} end
	table.sort(rects, function(a, b)
		if math.abs(a.x - b.x) > 0.01 then return a.x < b.x end
		if math.abs(a.w - b.w) > 0.01 then return a.w < b.w end
		return a.y < b.y
	end)
	local out = {}
	local cur = {
		x = rects[1].x,
		y = rects[1].y,
		w = rects[1].w,
		h = rects[1].h,
	}
	for i = 2, #rects do
		local rc = rects[i]
		if math.abs(cur.x - rc.x) <= 0.02
			and math.abs(cur.w - rc.w) <= 0.02
			and math.abs((cur.y + cur.h) - rc.y) <= 0.02
		then
			cur.h = (rc.y + rc.h) - cur.y
		else
			out[#out + 1] = cur
			cur = { x = rc.x, y = rc.y, w = rc.w, h = rc.h }
		end
	end
	out[#out + 1] = cur
	return out
end

--- Build tagged body rects from locked world samples (identity-stable silhouette).
local function build_tagged_body_rects(samples, project_fn)
	local rows = {}
	if not samples or #samples < 2 then return {} end
	project_fn = project_fn or project_point

	for i = 1, #samples - 1 do
		local a, b = samples[i], samples[i + 1]
		local la = project_fn(a.left)
		local lb = project_fn(b.left)
		local rb = project_fn(b.right)
		local ra = project_fn(a.right)
		local ca = project_fn(a.center or a.left)
		local cb = project_fn(b.center or b.left)
		local poly = { la, lb, rb, ra }
		raster_poly_tagged(poly, a.s, b.s, ca, cb, rows)
	end

	local ys = {}
	for y, _ in pairs(rows) do
		ys[#ys + 1] = y
	end
	table.sort(ys)

	local rects = {}
	for _, y in ipairs(ys) do
		local spans = merge_row_spans(rows[y])
		for i = 1, #spans do
			local sp = spans[i]
			rects[#rects + 1] = {
				x = sp.x0,
				y = y,
				w = sp.x1 - sp.x0,
				h = SCAN_STEP,
				s0 = sp.s0,
				s1 = sp.s1,
				axis = sp.axis,
				u0 = sp.u0,
				u1 = sp.u1,
			}
		end
	end
	return merge_vertical_rects(rects)
end

local function build_fill_rects(poly)
	-- End caps have no travel arc; flat fill only.
	local rows = {}
	local dummy = { x = 0, y = 0 }
	raster_poly_tagged(poly, 0, 0, dummy, dummy, rows)
	local ys = {}
	for y, _ in pairs(rows) do
		ys[#ys + 1] = y
	end
	table.sort(ys)
	local rects = {}
	for _, y in ipairs(ys) do
		local spans = merge_row_spans(rows[y])
		for i = 1, #spans do
			local sp = spans[i]
			rects[#rects + 1] = {
				x = sp.x0,
				y = y,
				w = sp.x1 - sp.x0,
				h = SCAN_STEP,
			}
		end
	end
	return merge_vertical_fill(rects)
end

--- Split one tagged rect by travel arc: cyan [0,completed] / white (completed,reveal].
local function emit_progress_fragments(rc, completed, reveal, into_done, into_pending)
	local s0 = rc.s0 or 0
	local s1 = rc.s1 or s0
	if s1 < s0 then s0, s1 = s1, s0 end
	local span = s1 - s0
	if reveal <= s0 + 1e-9 then
		return
	end

	-- Degenerate arc (stroke overhang / clamped ends): whole rect appears at s0.
	if span <= 1e-9 then
		local frag = { x = rc.x, y = rc.y, w = rc.w, h = rc.h }
		if completed > s0 + 1e-9 then
			into_done[#into_done + 1] = frag
		else
			into_pending[#into_pending + 1] = frag
		end
		return
	end

	local vis_hi = math.min(s1, reveal)
	if vis_hi <= s0 + 1e-9 then
		return
	end

	local axis = rc.axis
	if axis ~= "x" and axis ~= "y" then
		axis = (rc.w >= rc.h) and "x" or "y"
	end
	local u0, u1 = rc.u0, rc.u1
	if u0 == nil or u1 == nil then
		if axis == "x" then
			u0, u1 = rc.x, rc.x + rc.w
		else
			u0, u1 = rc.y, rc.y + rc.h
		end
	end

	local function pos_at(s)
		return lerp(u0, u1, clamp01((s - s0) / span))
	end

	local function add_frag(bucket, pa, pb)
		local lo, hi = pa, pb
		if hi < lo then lo, hi = hi, lo end
		if hi <= lo + 1e-6 then return end
		if axis == "x" then
			bucket[#bucket + 1] = { x = lo, y = rc.y, w = hi - lo, h = rc.h }
		else
			bucket[#bucket + 1] = { x = rc.x, y = lo, w = rc.w, h = hi - lo }
		end
	end

	local done_hi = math.min(vis_hi, completed)
	if done_hi > s0 then
		add_frag(into_done, pos_at(s0), pos_at(done_hi))
	end
	if vis_hi > math.max(s0, completed) then
		local pend_lo = math.max(s0, completed)
		add_frag(into_pending, pos_at(pend_lo), pos_at(vis_hi))
	end
end

local function screen_bounds()
	local size = auxi.GetScreenSize()
	local mult = auxi.check_screen_multi(Vector(1, 1))
	return size.X * mult.X, size.Y * mult.Y
end

local function rect_on_screen(x, y, w, h, pad)
	pad = pad or 4
	local sw, sh = screen_bounds()
	return (x + w) >= -pad and (y + h) >= -pad and x <= (sw + pad) and y <= (sh + pad)
end

local function draw_rects(sp, rects, rgb, alpha, ox, oy)
	if not rects then return 0 end
	ox = ox or 0
	oy = oy or 0
	local n = 0
	for i = 1, #rects do
		local rc = rects[i]
		local x = rc.x + ox
		local y = rc.y + oy
		if rect_on_screen(x, y, rc.w, rc.h) then
			draw_rect(sp, x, y, rc.w, rc.h, rgb, alpha)
			n = n + 1
		end
	end
	return n
end

local function path_token(path)
	if not path then return nil end
	if path.grid_nodes and #path.grid_nodes > 0 then
		local n = #path.grid_nodes
		return table.concat({
			tostring(n),
			tostring(path.grid_nodes[1]),
			tostring(path.grid_nodes[n]),
			string.format("%.2f", path.total_length or 0),
			tostring(geometry.CORNER_R),
			tostring(geometry.LINE_WIDTH),
		}, ":")
	end
	return string.format("L%.2fN%d", path.total_length or 0, path.nodes and #path.nodes or 0)
end

--- Invalidate raster only when projection structure changes (not camera scroll).
local function structure_key(offset)
	local room = Game():GetRoom()
	local mirror = room and room:IsMirrorWorld() == true
	local size = auxi.GetScreenSize()
	local mult = auxi.check_screen_multi(Vector(1, 1))
	local ox = offset and offset.X or 0
	local oy = offset and offset.Y or 0
	return string.format(
		"%.1f:%.1f:%.3f:%.3f:%.1f:%.1f:%s",
		size.X, size.Y, mult.X, mult.Y, ox, oy, mirror and "1" or "0"
	)
end

function renderer.build_cache(path)
	local t0 = now_ms()
	local total = path.total_length or 0
	local start_pt = path.nodes and path.nodes[1] or nil
	local end_pt = path.nodes and path.nodes[#path.nodes] or nil
	local samples = geometry.build_stroke_samples(path, OUTLINE_STEP)
	local anchor = start_pt
	if (not anchor) and samples and samples[1] and samples[1].center then
		anchor = samples[1].center
	end
	local cache = {
		token = path_token(path),
		total = total,
		samples = samples,
		anchor_world = anchor and Vector(anchor.X, anchor.Y) or Vector.Zero,
		body_rects = nil,
		struct_key = nil,
		anchor_screen = nil,
		outline_rebuilds = 0,
		start = start_pt and {
			world = geometry.disk_poly(start_pt, geometry.ENDPOINT_R),
			rects = nil,
		} or nil,
		finish = end_pt and {
			world = geometry.disk_poly(end_pt, geometry.ENDPOINT_R),
			rects = nil,
		} or nil,
		count = 1,
	}
	path._witness_draw = cache
	renderer.last_stats.build_ms = now_ms() - t0
	renderer.last_stats.primitive_count = samples and #samples or 0
	renderer.last_stats.path_length = total
	renderer.last_stats.outline_rebuilds = 0
	return cache
end

function renderer.ensure_cache(path)
	if not path then return nil end
	local token = path_token(path)
	local cache = path._witness_draw
	if cache and cache.token == token and cache.samples then
		return cache
	end
	return renderer.build_cache(path)
end

local function ensure_raster(cache, offset)
	local aw = cache.anchor_world or Vector.Zero
	local anchor_screen = world_to_screen(aw.X, aw.Y)
	cache.anchor_screen = anchor_screen

	local skey = structure_key(offset)
	if cache.struct_key == skey and cache.body_rects then
		return
	end

	cache.struct_key = skey
	cache.outline_rebuilds = (cache.outline_rebuilds or 0) + 1

	local function project_local(p)
		local s = world_to_screen(p.X, p.Y)
		return { x = s.X - anchor_screen.X, y = s.Y - anchor_screen.Y }
	end

	cache.body_rects = build_tagged_body_rects(cache.samples, project_local)
	if cache.start and cache.start.world then
		local poly = {}
		for i = 1, #cache.start.world do
			poly[i] = project_local(cache.start.world[i])
		end
		cache.start.rects = build_fill_rects(poly)
	end
	if cache.finish and cache.finish.world then
		local poly = {}
		for i = 1, #cache.finish.world do
			poly[i] = project_local(cache.finish.world[i])
		end
		cache.finish.rects = build_fill_rects(poly)
	end
	renderer.last_stats.primitive_count = cache.body_rects and #cache.body_rects or 0
	renderer.last_stats.outline_rebuilds = cache.outline_rebuilds
end

local function draw_endpoint(sp, ep, rgb, alpha, ox, oy)
	if not ep or not ep.rects then return 0 end
	return draw_rects(sp, ep.rects, rgb, alpha, ox, oy)
end

local function rect_key(rc)
	local x0 = math.floor(rc.x * 100 + 0.5)
	local y0 = math.floor(rc.y * 100 + 0.5)
	local x1 = math.floor((rc.x + rc.w) * 100 + 0.5)
	local y1 = math.floor((rc.y + rc.h) * 100 + 0.5)
	return string.format("%d:%d:%d:%d", x0, y0, x1, y1)
end

--- Pure silhouette of tagged body rects (full geometry; ignore travel clip).
function renderer.silhouette_keys(body_rects, reveal)
	local keys = {}
	if not body_rects then return keys end
	reveal = reveal or math.huge
	for i = 1, #body_rects do
		local rc = body_rects[i]
		local s0 = rc.s0 or 0
		if s0 < reveal - 1e-9 then
			keys[#keys + 1] = rect_key(rc)
		end
	end
	table.sort(keys)
	return keys
end

--- Silhouette from actual emit_progress_fragments clip output.
function renderer.progress_silhouette_keys(body_rects, reveal, completed)
	local keys = {}
	if not body_rects then return keys end
	reveal = reveal or 0
	completed = completed or 0
	local done_frags, pend_frags = {}, {}
	for i = 1, #body_rects do
		emit_progress_fragments(body_rects[i], completed, reveal, done_frags, pend_frags)
	end
	for i = 1, #done_frags do
		keys[#keys + 1] = rect_key(done_frags[i])
	end
	for i = 1, #pend_frags do
		keys[#keys + 1] = rect_key(pend_frags[i])
	end
	table.sort(keys)
	return keys
end

function renderer.masks_equal(a, b)
	if #a ~= #b then return false end
	for i = 1, #a do
		if a[i] ~= b[i] then return false end
	end
	return true
end

--- Offline-friendly: build tagged rects from world samples with a custom projector.
function renderer.build_tagged_rects_from_samples(samples, project_fn)
	return build_tagged_body_rects(samples, project_fn)
end

--- Offline-friendly: expose travel-aware progress clip.
function renderer.emit_progress_fragments(rc, completed, reveal, into_done, into_pending)
	return emit_progress_fragments(rc, completed, reveal, into_done, into_pending)
end

--- Draw path from one locked local raster; camera scroll only translates the anchor.
function renderer.draw_path(path, reveal, completed, opts)
	if not path then return end
	opts = opts or {}
	local alpha = opts.alpha
	if alpha == nil then alpha = 1 end
	if alpha <= 0.01 then return end

	local total = path.total_length or 0
	reveal = math.max(0, math.min(total, reveal or 0))
	completed = math.max(0, math.min(reveal, completed or 0))
	if reveal <= 0.2 and not opts.show_start then return end

	local sp = ensure_solid()
	if not sp then return end

	local show_start = opts.show_start
	if show_start == nil then show_start = reveal > 0.05 end
	local show_end = opts.show_end
	if show_end == nil then show_end = reveal >= total - 0.05 end

	active_render_offset = opts.render_offset
	sprite_draws = 0
	local t_draw = now_ms()
	local cache = renderer.ensure_cache(path)
	ensure_raster(cache, opts.render_offset)

	local ax = cache.anchor_screen and cache.anchor_screen.X or 0
	local ay = cache.anchor_screen and cache.anchor_screen.Y or 0
	local done_rgb = opts.done_rgb or palette.path_color(opts.color_id or 1)
	local white = palette.WHITE
	local drawn = 0

	local body = cache.body_rects or {}
	local fully_done = completed >= total - 0.05 and reveal >= total - 0.05
	if fully_done then
		drawn = drawn + draw_rects(sp, body, done_rgb, alpha, ax, ay)
	else
		local done_frags, pend_frags = {}, {}
		local direct_done, direct_pend = {}, {}
		for i = 1, #body do
			local rc = body[i]
			local s0 = rc.s0 or 0
			local s1 = rc.s1 or s0
			if s1 < s0 then s0, s1 = s1, s0 end
			if reveal <= s0 + 1e-9 then
				-- still hidden
			elseif s1 <= completed + 1e-9 then
				direct_done[#direct_done + 1] = rc
			elseif s0 >= completed - 1e-9 and s1 <= reveal + 1e-9 then
				direct_pend[#direct_pend + 1] = rc
			else
				emit_progress_fragments(rc, completed, reveal, done_frags, pend_frags)
			end
		end
		drawn = drawn + draw_rects(sp, direct_done, done_rgb, alpha, ax, ay)
		drawn = drawn + draw_rects(sp, direct_pend, white, alpha, ax, ay)
		drawn = drawn + draw_rects(sp, done_frags, done_rgb, alpha, ax, ay)
		drawn = drawn + draw_rects(sp, pend_frags, white, alpha, ax, ay)
	end

	if show_start then
		local start_rgb = (completed > 0.2) and done_rgb or white
		drawn = drawn + draw_endpoint(sp, cache.start, start_rgb, alpha, ax, ay)
	end
	if show_end then
		local end_rgb = (completed >= total - 0.05) and done_rgb or white
		drawn = drawn + draw_endpoint(sp, cache.finish, end_rgb, alpha, ax, ay)
	end

	renderer.last_stats.draw_ms = now_ms() - t_draw
	renderer.last_stats.drawn = drawn
	renderer.last_stats.sprite_draw_calls = sprite_draws
	renderer.last_stats.path_length = total
	renderer.last_stats.outline_rebuilds = cache.outline_rebuilds or 0
	active_render_offset = nil
end

return renderer
