-- Pure layout math for legacy above-player collectible grids.
-- Owns: columns/rows, whole-grid screen clamp, uniform scale, vertical scroll window, index move over valid cells.
-- Does NOT own: input callbacks, sprite lifetime, item lists, selection sessions, or confirm settlement.

local ui = require("Qing_Remaster_scripts.auxiliary.ui")

local M = {
	ICON_ANM2 = "gfx/ui/collectible_icon_centered.anm2",
	DEFAULTS = {
		icon_size = 32,
		spacing = 34,
		min_scale = 0.6,
		aspect = 1.6,
		margin_left = 55,
		margin_right = 55,
		margin_top = 28,
		margin_bottom = 24,
	},
}

local function merge_opts(opts)
	opts = opts or {}
	local d = M.DEFAULTS
	return {
		icon_size = tonumber(opts.icon_size) or d.icon_size,
		spacing = tonumber(opts.spacing) or d.spacing,
		min_scale = tonumber(opts.min_scale) or d.min_scale,
		aspect = tonumber(opts.aspect) or d.aspect,
		margin_left = tonumber(opts.margin_left) or d.margin_left,
		margin_right = tonumber(opts.margin_right) or d.margin_right,
		margin_top = tonumber(opts.margin_top) or d.margin_top,
		margin_bottom = tonumber(opts.margin_bottom) or d.margin_bottom,
	}
end

local function clamp(v, lo, hi)
	if v < lo then return lo end
	if v > hi then return hi end
	return v
end

function M.get_safe_rect(opts)
	local cfg = merge_opts(opts)
	local screen = ui.GetScreenSize()
	local x0 = cfg.margin_left
	local y0 = cfg.margin_top
	local x1 = screen.X - cfg.margin_right
	local y1 = screen.Y - cfg.margin_bottom
	if x1 < x0 + 8 then
		x0 = 8
		x1 = screen.X - 8
	end
	if y1 < y0 + 8 then
		y0 = 8
		y1 = screen.Y - 8
	end
	return {
		x0 = x0,
		y0 = y0,
		x1 = x1,
		y1 = y1,
		width = x1 - x0,
		height = y1 - y0,
		screen = screen,
	}
end

--- Prefer a wide rectangle (~aspect). Column count is independent of player Y.
-- opts.safe：若由 compute() 传入自定义安全区，必须使用它，不能再取全屏边距。
function M.choose_columns(count, opts)
	count = math.max(1, math.floor(tonumber(count) or 1))
	opts = opts or {}
	local cfg = merge_opts(opts)
	local safe = opts.safe or M.get_safe_rect(cfg)
	-- 列数不得超过候选数量，避免单图标按两列布局而偏到左侧
	local max_cols = math.min(count, math.max(1,
		math.floor((safe.width - cfg.icon_size) / math.max(1, cfg.spacing)) + 1))
	local ideal = math.ceil(math.sqrt(count * cfg.aspect))
	local cols = clamp(ideal, 1, max_cols)
	-- Widen until rows/cols stays near aspect, without exceeding max_cols.
	local rows = math.ceil(count / cols)
	while cols < max_cols and rows > 1 do
		local next_cols = cols + 1
		local next_rows = math.ceil(count / next_cols)
		local cur_ratio = cols / math.max(1, rows)
		local next_ratio = next_cols / math.max(1, next_rows)
		if math.abs(next_ratio - cfg.aspect) <= math.abs(cur_ratio - cfg.aspect) then
			cols = next_cols
			rows = next_rows
		else
			break
		end
	end
	-- If still taller than available height at min scale, widen further.
	local min_sp = cfg.spacing * cfg.min_scale
	local min_icon = cfg.icon_size * cfg.min_scale
	local max_rows_fit = math.max(1, math.floor((safe.height - min_icon) / math.max(1, min_sp)) + 1)
	while cols < max_cols and math.ceil(count / cols) > max_rows_fit do
		cols = cols + 1
	end
	return cols, math.ceil(count / cols)
end

local function shift_into_safe(origin_x, origin_y, cols, rows, spacing, icon_size, safe)
	local half = icon_size * 0.5
	local left = origin_x - half
	local right = origin_x + (cols - 1) * spacing + half
	local top = origin_y - half
	local bottom = origin_y + (rows - 1) * spacing + half
	local dx = 0
	local dy = 0
	if left < safe.x0 then dx = safe.x0 - left end
	if right + dx > safe.x1 then dx = safe.x1 - right end
	if top < safe.y0 then dy = safe.y0 - top end
	if bottom + dy > safe.y1 then dy = safe.y1 - bottom end
	return origin_x + dx, origin_y + dy
end

--- Fit a horizontal row (Core Brooch / Alchemy recipe bar).
-- preferred_first: preferred screen center of first cell.
function M.fit_horizontal_row(opts)
	opts = opts or {}
	local cfg = merge_opts(opts)
	local count = math.max(1, math.floor(tonumber(opts.count) or 1))
	local preferred = opts.preferred_first or Vector(0, 0)
	local safe = opts.safe or M.get_safe_rect(cfg)
	local need_w = (count - 1) * cfg.spacing + cfg.icon_size
	local scale = 1
	if need_w > safe.width then
		scale = math.max(cfg.min_scale, safe.width / need_w)
	end
	local spacing = cfg.spacing * scale
	local icon = cfg.icon_size * scale
	local origin_x = preferred.X
	local origin_y = preferred.Y
	origin_x, origin_y = shift_into_safe(origin_x, origin_y, count, 1, spacing, icon, safe)
	local positions = {}
	for i = 1, count do
		positions[i] = Vector(origin_x + (i - 1) * spacing, origin_y)
	end
	return {
		count = count,
		scale = scale,
		spacing = spacing,
		icon_size = icon,
		origin = Vector(origin_x, origin_y),
		positions = positions,
		safe = safe,
	}
end

--- Compute a scrollable/clamped grid above (or around) preferred_anchor.
-- preferred_anchor: preferred bottom-center of the visible grid (player-head style).
-- count: number of real cells to navigate (no empty pad cells).
-- selected_index: 0-based.
function M.compute(opts)
	opts = opts or {}
	local cfg = merge_opts(opts)
	local count = math.max(0, math.floor(tonumber(opts.count) or 0))
	local preferred = opts.preferred_anchor or Vector(0, 0)
	local selected = math.max(0, math.floor(tonumber(opts.selected_index) or 0))
	local safe = opts.safe or M.get_safe_rect(cfg)
	if count <= 0 then
		return {
			count = 0,
			columns = 1,
			rows = 0,
			visible_rows = 0,
			scroll_row = 0,
			scale = 1,
			spacing = cfg.spacing,
			icon_size = cfg.icon_size,
			origin = Vector(preferred.X, preferred.Y),
			safe = safe,
		}
	end

	local columns = opts.columns
	local total_rows
	if columns then
		columns = math.max(1, math.floor(columns))
		total_rows = math.ceil(count / columns)
	else
		columns, total_rows = M.choose_columns(count, {
			icon_size = cfg.icon_size,
			spacing = cfg.spacing,
			min_scale = cfg.min_scale,
			aspect = cfg.aspect,
			margin_left = cfg.margin_left,
			margin_right = cfg.margin_right,
			margin_top = cfg.margin_top,
			margin_bottom = cfg.margin_bottom,
			safe = safe,
		})
	end

	local need_w = (columns - 1) * cfg.spacing + cfg.icon_size
	local need_h = (total_rows - 1) * cfg.spacing + cfg.icon_size
	local scale = 1
	if need_w > safe.width or need_h > safe.height then
		local sx = safe.width / math.max(1, need_w)
		local sy = safe.height / math.max(1, need_h)
		scale = math.max(cfg.min_scale, math.min(1, sx, sy))
	end

	local spacing = cfg.spacing * scale
	local icon = cfg.icon_size * scale
	local max_visible = math.max(1, math.floor((safe.height - icon) / math.max(1, spacing)) + 1)
	local visible_rows = math.min(total_rows, max_visible)
	local scroll_row = 0
	if total_rows > visible_rows then
		local sel_row = math.floor(selected / columns)
		scroll_row = clamp(sel_row - math.floor((visible_rows - 1) * 0.5), 0, total_rows - visible_rows)
	end

	-- Prefer placing the visible block so its bottom-center sits on preferred_anchor.
	local origin_x = preferred.X - (columns - 1) * spacing * 0.5
	local origin_y = preferred.Y - (visible_rows - 1) * spacing
	if opts.anchor_mode == "center" then
		origin_y = preferred.Y - (visible_rows - 1) * spacing * 0.5
	elseif opts.anchor_mode == "top" then
		origin_y = preferred.Y
	end
	origin_x, origin_y = shift_into_safe(origin_x, origin_y, columns, visible_rows, spacing, icon, safe)

	return {
		count = count,
		columns = columns,
		rows = total_rows,
		visible_rows = visible_rows,
		scroll_row = scroll_row,
		scale = scale,
		spacing = spacing,
		icon_size = icon,
		origin = Vector(origin_x, origin_y),
		safe = safe,
		cfg = cfg,
	}
end

function M.cell_pos(layout, index0)
	if not layout or layout.count <= 0 then return nil end
	index0 = math.floor(tonumber(index0) or 0)
	if index0 < 0 or index0 >= layout.count then return nil end
	local cols = layout.columns
	local row = math.floor(index0 / cols)
	local col = index0 % cols
	local vis = row - (layout.scroll_row or 0)
	if vis < 0 or vis >= (layout.visible_rows or layout.rows) then
		return nil
	end
	return Vector(
		layout.origin.X + col * layout.spacing,
		layout.origin.Y + vis * layout.spacing
	)
end

function M.is_cell_visible(layout, index0)
	return M.cell_pos(layout, index0) ~= nil
end

--- Move across valid cells only. dir: 4=left 5=right 6=up 7=down.
function M.move_index(layout, index0, dir, valid_count)
	valid_count = math.max(0, math.floor(tonumber(valid_count) or (layout and layout.count) or 0))
	if valid_count <= 0 then return 0 end
	index0 = clamp(math.floor(tonumber(index0) or 0), 0, valid_count - 1)
	if not layout or not layout.columns then
		return index0
	end
	local cols = layout.columns
	local rows = math.ceil(valid_count / cols)
	local x = index0 % cols
	local y = math.floor(index0 / cols)

	local function at(nx, ny)
		local idx = nx + ny * cols
		if idx >= 0 and idx < valid_count then return idx end
		return nil
	end

	if dir == 5 then
		for step = 1, cols do
			local nx = (x + step) % cols
			local hit = at(nx, y)
			if hit then return hit end
			-- last row may be short: wrap to next filled cell on same row cycle
		end
		-- If current row sparse, walk forward through linear indices.
		return (index0 + 1) % valid_count
	elseif dir == 4 then
		for step = 1, cols do
			local nx = (x - step + cols * 4) % cols
			local hit = at(nx, y)
			if hit then return hit end
		end
		return (index0 - 1 + valid_count) % valid_count
	elseif dir == 7 then
		for step = 1, rows do
			local ny = (y + step) % rows
			local hit = at(x, ny)
			if hit then return hit end
			-- fall back to last valid on that row
			local row_start = ny * cols
			local row_end = math.min(valid_count - 1, row_start + cols - 1)
			if row_end >= row_start then
				return clamp(row_start + x, row_start, row_end)
			end
		end
	elseif dir == 6 then
		for step = 1, rows do
			local ny = (y - step + rows * 4) % rows
			local hit = at(x, ny)
			if hit then return hit end
			local row_start = ny * cols
			local row_end = math.min(valid_count - 1, row_start + cols - 1)
			if row_end >= row_start then
				return clamp(row_start + x, row_start, row_end)
			end
		end
	end
	return index0
end

function M.make_icon_sprite(sheet)
	local sprite = Sprite()
	sprite:Load(M.ICON_ANM2, true)
	sprite:Play("Idle", true)
	if sheet then
		sprite:ReplaceSpritesheet(0, sheet)
		sprite:LoadGraphics()
	end
	return sprite
end

function M.apply_scale(sprite, scale)
	if not sprite then return end
	scale = tonumber(scale) or 1
	sprite.Scale = Vector(scale, scale)
end

return M
