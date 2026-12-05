-- Escaped Process / 逃逸进程
-- V0.4.1: handoff keeps per-layer playback (no blind Continue(true)).
-- V0.5: held familiar protect / teleport / decoy / hide (escaped_process_held).

local save = require("Qing_Remaster_scripts.core.savedata")
local enums = require("Qing_Remaster_scripts.core.enums")
local g = require("Qing_Remaster_scripts.core.globals")
local unique = require("Qing_Remaster_scripts.others.Unique_holder")
local pedestal_encounter = require("Qing_Remaster_scripts.others.Pedestal_Encounter_holder")
local morph_txn = require("Qing_Remaster_scripts.others.Pickup_Morph_Transaction_holder")

local item = {
	ToCall = {},
	pre_ToCall = {},
	myToCall = {},
	entity = enums.Items.Escaped_Process,
	own_key = "Item_Escaped_Process_",
	MAX_ESCAPES = 3,
	SEARCH_HIT_CHANCE = 0.30,
	PHASE_A = 12, -- normal float
	PHASE_B = 10, -- rise
	PHASE_C = 16, -- four clones flee + Q0 appear
	PHASE_D = 10, -- Q0 settle
	RESERVED_TIMEOUT = 90,
}

local STATE_KEY = item.own_key .. "state"
local DEBUG_KEY = item.own_key .. "debug"
local REPLACEMENT_GENS_KEY = item.own_key .. "replacement_gens"
local DATA_SOURCE = item.own_key .. "source_pool"
local DATA_DELIVERY = item.own_key .. "delivery_token"
local DATA_ESCAPE = item.own_key .. "escape_sess"
local DATA_ESCAPE_STARTED = item.own_key .. "escape_started"
local DATA_ESCAPE_SESSION = item.own_key .. "escape_session_id"
local DATA_REPLACEMENT_PENDING = item.own_key .. "replacement_pending"
local ICON_ANM2 = "gfx/ui/collectible_icon_centered.anm2"
-- Vanilla collectible ANM2 head layer (same as Deadwood_of_Stillrite).
local HEAD_LAYER_ID = 1
-- Fixed replacement when no legal Q0 exists in source or mode treasure pool.
local FIXED_FALLBACK_ID = CollectibleType.COLLECTIBLE_MISSING_NO

-- Optional lifecycle probe emitter (set by escaped_process_lifecycle_probe; no require).
local _lifecycle_probe_emit = nil
local escape_session_serial = 0
local last_escape_tick_game_frame = nil
local last_escape_tick_session = nil
local last_logged_anim_stage = nil
local last_render_probe = nil -- { session_id, stage, icon_ok, head_visible }
local last_claim_skip = nil -- { gen, reason, pending_n, token }
local q0_icon_sprite = nil
local q0_icon_id = nil

function item.set_lifecycle_probe_emitter(fn)
	_lifecycle_probe_emit = type(fn) == "function" and fn or nil
end

local function probe_base_fields()
	local st = save.elses[STATE_KEY]
	return {
		phase = st and st.phase or nil,
		escape_count = st and st.escape_count or nil,
	}
end

local function probe_full_state_fields()
	local st = save.elses[STATE_KEY]
	local dbg = item[DEBUG_KEY]
	return {
		last_source_pool = st and st.last_source_pool or nil,
		has_reserved = st and st.reserved ~= nil,
		has_present = st and st.present ~= nil,
		has_active_escape = st and st.active_escape ~= nil,
		force_search_hit = dbg and dbg.force_search_hit == true,
		force_next = dbg and dbg.force_next == true,
		force_draw = dbg and dbg.force_draw ~= nil,
	}
end

local function plog(event_name, fields)
	if not _lifecycle_probe_emit then return end
	local row = probe_base_fields()
	if type(fields) == "table" then
		for k, v in pairs(fields) do
			row[k] = v
		end
	end
	pcall(_lifecycle_probe_emit, event_name, row)
end

local function entity_probe_fields(pickup)
	if not pickup then return {} end
	local gid = nil
	pcall(function()
		local gen = unique.resolve_generation and unique.resolve_generation(pickup)
		gid = gen and tonumber(gen.id) or nil
	end)
	local ptr = nil
	pcall(function() ptr = GetPtrHash(pickup) end)
	local d = pickup.GetData and pickup:GetData() or {}
	return {
		generation_id = gid,
		init_seed = pickup.InitSeed,
		ptr = ptr,
		subtype = pickup.SubType,
		delivery_token = d[DATA_DELIVERY],
		source_pool = d[DATA_SOURCE],
		session_id = d[DATA_ESCAPE_SESSION] or (d[DATA_ESCAPE] and d[DATA_ESCAPE].session_id) or nil,
		options_index = pickup.OptionsPickupIndex,
	}
end

local function merge_fields(a, b)
	local out = {}
	if type(a) == "table" then
		for k, v in pairs(a) do out[k] = v end
	end
	if type(b) == "table" then
		for k, v in pairs(b) do out[k] = v end
	end
	return out
end

local function log_state_change(from_phase, to_phase, reason)
	if from_phase == to_phase then return end
	plog("STATE_CHANGE", merge_fields(probe_full_state_fields(), {
		from_phase = from_phase,
		to_phase = to_phase,
		reason = reason,
	}))
end

local POOL_LABEL = {
	[ItemPoolType.POOL_TREASURE] = "Treasure",
	[ItemPoolType.POOL_SHOP] = "Shop",
	[ItemPoolType.POOL_BOSS] = "Boss",
	[ItemPoolType.POOL_DEVIL] = "Devil",
	[ItemPoolType.POOL_ANGEL] = "Angel",
	[ItemPoolType.POOL_SECRET] = "Secret",
	[ItemPoolType.POOL_LIBRARY] = "Library",
	[ItemPoolType.POOL_CURSE] = "Curse",
	[ItemPoolType.POOL_PLANETARIUM] = "Planetarium",
	[ItemPoolType.POOL_ULTRA_SECRET] = "UltraSecret",
	[ItemPoolType.POOL_GOLDEN_CHEST] = "GoldenChest",
	[ItemPoolType.POOL_GREED_TREASURE] = "GreedTreasure",
	[ItemPoolType.POOL_GREED_BOSS] = "GreedBoss",
	[ItemPoolType.POOL_GREED_SHOP] = "GreedShop",
	[ItemPoolType.POOL_GREED_DEVIL] = "GreedDevil",
	[ItemPoolType.POOL_GREED_ANGEL] = "GreedAngel",
	[ItemPoolType.POOL_GREED_CURSE] = "GreedCurse",
	[ItemPoolType.POOL_GREED_SECRET] = "GreedSecret",
}

local icon_sprite = nil
-- Same-frame / short-lived draw delivery queue (not save.elses).
local pending_draws = {}
local delivery_serial = 0
local debug_spawn_queue = nil
local debug_reset_queued = false

local function default_state()
	return {
		-- idle | reserved | present | escaping | searching | finished
		phase = "idle",
		escape_count = 0,
		last_source_pool = nil,
		history = {},
		search_log = {},
		search_rng_seed = nil,
		active_escape = nil,
		reserved = nil,
		-- Present offer tracking (generation destroyed → restore Searching).
		present = nil, -- { generation_id, room_key, token }
		handled_gens = {},
		-- Per searching round (persist until next ESCAPE_COMMIT).
		guaranteed_pool = nil,
		checked_pools = {}, -- [tostring(pool)] = true
		last_hit_kind = nil, -- chance | guaranteed | forced
		last_replacement = nil, -- { id, kind, pool }
		last_fail = nil,
		last_success = nil,
		last_search = nil,
		last_search_skip = nil,
		show_stage = nil,
		show_frame = nil,
	}
end

local function state()
	save.elses[STATE_KEY] = save.elses[STATE_KEY] or default_state()
	local st = save.elses[STATE_KEY]
	st.phase = st.phase or "idle"
	st.escape_count = tonumber(st.escape_count) or 0
	st.history = st.history or {}
	st.search_log = st.search_log or {}
	st.handled_gens = st.handled_gens or {}
	st.checked_pools = st.checked_pools or {}
	st.search_seen_gens = nil
	return st
end

local function mode_treasure_pool()
	if Game():IsGreedMode() then
		return ItemPoolType.POOL_GREED_TREASURE
	end
	return ItemPoolType.POOL_TREASURE
end

local function debug_state()
	item[DEBUG_KEY] = item[DEBUG_KEY] or {
		force_next = false,
		force_search_hit = false,
		force_draw = nil, -- { pool=, seed=, serial= }
		-- nil | "skip_source" | "skip_all_pools" (one-shot replacement test)
		force_replacement = nil,
		search_chance = nil,
		selected_pool = nil,
		last_spawn_msg = nil,
		last_draw_token = nil,
	}
	local dbg = item[DEBUG_KEY]
	if dbg.selected_pool == nil then
		dbg.selected_pool = mode_treasure_pool()
	end
	return dbg
end

local function pool_name(pool)
	if pool == nil then return "nil" end
	return POOL_LABEL[pool] or ("Pool#" .. tostring(pool))
end

local function candidate_pools()
	if Game():IsGreedMode() then
		return {
			ItemPoolType.POOL_GREED_TREASURE,
			ItemPoolType.POOL_GREED_BOSS,
			ItemPoolType.POOL_GREED_SHOP,
			ItemPoolType.POOL_GREED_DEVIL,
			ItemPoolType.POOL_GREED_ANGEL,
			ItemPoolType.POOL_GREED_CURSE,
			ItemPoolType.POOL_GREED_SECRET,
		}
	end
	return {
		ItemPoolType.POOL_TREASURE,
		ItemPoolType.POOL_SHOP,
		ItemPoolType.POOL_BOSS,
		ItemPoolType.POOL_DEVIL,
		ItemPoolType.POOL_ANGEL,
		ItemPoolType.POOL_SECRET,
		ItemPoolType.POOL_LIBRARY,
		ItemPoolType.POOL_CURSE,
		ItemPoolType.POOL_PLANETARIUM,
		ItemPoolType.POOL_ULTRA_SECRET,
	}
end

local function debug_spawn_pools()
	if Game():IsGreedMode() then
		return {
			{ id = ItemPoolType.POOL_GREED_TREASURE, label = "Greed Treasure" },
			{ id = ItemPoolType.POOL_GREED_SHOP, label = "Greed Shop" },
			{ id = ItemPoolType.POOL_GREED_BOSS, label = "Greed Boss" },
			{ id = ItemPoolType.POOL_GREED_DEVIL, label = "Greed Devil" },
			{ id = ItemPoolType.POOL_GREED_ANGEL, label = "Greed Angel" },
			{ id = ItemPoolType.POOL_GREED_SECRET, label = "Greed Secret" },
		}
	end
	return {
		{ id = ItemPoolType.POOL_TREASURE, label = "Treasure" },
		{ id = ItemPoolType.POOL_SHOP, label = "Shop" },
		{ id = ItemPoolType.POOL_BOSS, label = "Boss" },
		{ id = ItemPoolType.POOL_DEVIL, label = "Devil" },
		{ id = ItemPoolType.POOL_ANGEL, label = "Angel" },
		{ id = ItemPoolType.POOL_SECRET, label = "Secret" },
	}
end

local function is_candidate_pool(pool)
	for _, p in ipairs(candidate_pools()) do
		if p == pool then return true end
	end
	return false
end

local function guarantee_candidate_pools()
	if Game():IsGreedMode() then
		return {
			ItemPoolType.POOL_GREED_TREASURE,
			ItemPoolType.POOL_GREED_SHOP,
			ItemPoolType.POOL_GREED_BOSS,
		}
	end
	return {
		ItemPoolType.POOL_TREASURE,
		ItemPoolType.POOL_SHOP,
		ItemPoolType.POOL_BOSS,
	}
end

local function checked_pool_list(st)
	local out = {}
	if not st or type(st.checked_pools) ~= "table" then return out end
	for key, flag in pairs(st.checked_pools) do
		if flag then
			local pool = tonumber(key)
			out[#out + 1] = pool_name(pool)
		end
	end
	table.sort(out)
	return out
end

local function is_pool_checked(st, pool)
	if not st or pool == nil then return false end
	return st.checked_pools and st.checked_pools[tostring(pool)] == true
end

local function mark_pool_checked(st, pool)
	if not st or pool == nil then return end
	st.checked_pools = st.checked_pools or {}
	st.checked_pools[tostring(pool)] = true
end

local function make_rng(seed)
	local rng = RNG()
	local s = tonumber(seed) or 1
	if s == 0 then s = 1 end
	rng:SetSeed(s, 35)
	return rng
end

local function next_search_rng(st)
	if not st.search_rng_seed or st.search_rng_seed == 0 then
		local seeds = Game():GetSeeds()
		st.search_rng_seed = (seeds and seeds:GetStartSeed()) or Random()
		if st.search_rng_seed == 0 then st.search_rng_seed = 1 end
	end
	local rng = make_rng(st.search_rng_seed)
	st.search_rng_seed = rng:Next()
	if st.search_rng_seed == 0 then st.search_rng_seed = 1 end
	return rng
end

--- Start a Searching round: clear checked pools and pick a guaranteed pool (exclude last source).
local function begin_search_round(st, exclude_pool)
	st.checked_pools = {}
	st.guaranteed_pool = nil
	local cands = {}
	for _, p in ipairs(guarantee_candidate_pools()) do
		if p ~= exclude_pool then
			cands[#cands + 1] = p
		end
	end
	if #cands == 0 then
		for _, p in ipairs(candidate_pools()) do
			if p ~= exclude_pool then
				cands[#cands + 1] = p
			end
		end
	end
	if #cands > 0 then
		local rng = next_search_rng(st)
		local idx = (rng:RandomInt(#cands) or 0) + 1
		st.guaranteed_pool = cands[idx]
	end
	plog("SEARCH_ROUND_BEGIN", {
		guaranteed_pool = st.guaranteed_pool,
		pool_name = pool_name(st.guaranteed_pool),
		exclude_pool = exclude_pool,
		exclude_name = pool_name(exclude_pool),
		escape_count = st.escape_count,
	})
end

--- Legacy Continue: Searching without guaranteed_pool → init once (no escape_count bump).
local function ensure_search_round(st)
	if not st then return end
	if st.phase ~= "searching" then return end
	if (tonumber(st.escape_count) or 0) <= 0 then return end
	if st.guaranteed_pool ~= nil then return end
	begin_search_round(st, st.last_source_pool)
end

local function set_fail(st, reason, extra)
	st.last_fail = {
		reason = reason,
		frame = Game():GetFrameCount(),
		extra = extra,
	}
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

local function generation_id_of(pickup)
	if not pickup then return nil end
	local gen = unique.resolve_generation and unique.resolve_generation(pickup)
	return gen and tonumber(gen.id) or nil
end

local function replacement_gens()
	local m = save.elses[REPLACEMENT_GENS_KEY]
	if type(m) ~= "table" then
		m = {}
		save.elses[REPLACEMENT_GENS_KEY] = m
	end
	return m
end

local function mark_escape_replacement(pickup)
	if not pickup or not pickup:Exists() then
		return false
	end
	local gid = generation_id_of(pickup)
	if not gid then
		pickup:GetData()[DATA_REPLACEMENT_PENDING] = true
		return false
	end
	replacement_gens()[tostring(gid)] = true
	pickup:GetData()[DATA_REPLACEMENT_PENDING] = nil
	plog("REPLACEMENT_MARK", {
		generation_id = gid,
		subtype = pickup.SubType,
	})
	return true
end

local function try_resolve_pending_replacement(pickup)
	if not pickup or not pickup:Exists() then
		return
	end
	if pickup:GetData()[DATA_REPLACEMENT_PENDING] ~= true then
		return
	end
	mark_escape_replacement(pickup)
end

local function is_escape_replacement_pedestal(ent)
	if not ent or not ent.Exists or not ent:Exists() then
		return false
	end
	if ent.Type ~= EntityType.ENTITY_PICKUP or ent.Variant ~= PickupVariant.PICKUP_COLLECTIBLE then
		return false
	end
	try_resolve_pending_replacement(ent)
	local gid = generation_id_of(ent)
	if not gid then
		return false
	end
	return replacement_gens()[tostring(gid)] == true
end

local function set_source_pool(pickup, pool)
	if not pickup or pool == nil then return end
	pickup:GetData()[DATA_SOURCE] = pool
end

local function get_source_pool(pickup)
	if not pickup then return nil end
	return pickup:GetData()[DATA_SOURCE]
end

local function alloc_delivery_token()
	delivery_serial = delivery_serial + 1
	return delivery_serial
end

local function prune_pending_draws()
	local frame = Game():GetFrameCount()
	local kept = {}
	for i = 1, #pending_draws do
		local row = pending_draws[i]
		if row and not row.claimed and (frame - (row.frame or 0)) <= item.RESERVED_TIMEOUT then
			kept[#kept + 1] = row
		elseif row and row.claimed and (frame - (row.frame or 0)) <= 30 then
			kept[#kept + 1] = row
		end
	end
	pending_draws = kept
end

local function record_ep_draw(pool, seed, kind)
	prune_pending_draws()
	local token = alloc_delivery_token()
	local row = {
		token = token,
		pool = pool,
		seed = seed,
		frame = Game():GetFrameCount(),
		kind = kind or "natural",
		claimed = false,
	}
	pending_draws[#pending_draws + 1] = row
	plog("DELIVERY_CREATE", {
		token = token,
		pool = pool,
		pool_name = pool_name(pool),
		seed = seed,
		kind = kind or "natural",
	})
	return row
end

local function enter_reserved(st, row, opts)
	opts = opts or {}
	local from = st.phase
	st.phase = "reserved"
	st.reserved = {
		token = row.token,
		pool = row.pool,
		seed = row.seed,
		frame = row.frame,
		kind = row.kind,
		restore_force_hit = opts.restore_force_hit == true,
	}
	log_state_change(from, "reserved", "enter_reserved")
	plog("RESERVED_ENTER", {
		token = row.token,
		pool = row.pool,
		pool_name = pool_name(row.pool),
		seed = row.seed,
		kind = row.kind,
		restore_force_hit = opts.restore_force_hit == true,
	})
end

local function clear_reserved(st)
	st.reserved = nil
end

local function clear_present(st)
	st.present = nil
end

local function set_present_offer(st, pickup, token)
	local gid = generation_id_of(pickup)
	st.present = {
		generation_id = gid,
		room_key = room_key(),
		token = token or (pickup and pickup:GetData()[DATA_DELIVERY]) or nil,
	}
	st.phase = "present"
end

local function restore_after_failed_delivery(st, reason)
	local from = st.phase
	local restore_force = st.reserved and st.reserved.restore_force_hit == true
	clear_reserved(st)
	clear_present(st)
	if (tonumber(st.escape_count) or 0) > 0 then
		st.phase = "searching"
	else
		st.phase = "idle"
	end
	if restore_force then
		debug_state().force_search_hit = true
		plog("FORCE_HIT_RESTORE", { reason = reason or "delivery_failed" })
	end
	log_state_change(from, st.phase, reason or "delivery_failed")
	plog("DELIVERY_TIMEOUT", { reason = reason or "delivery_failed", restore_force = restore_force })
	set_fail(st, reason or "delivery_failed")
end

local function restore_after_present_lost(st, reason)
	local from = st.phase
	clear_present(st)
	clear_reserved(st)
	if from == "finished" or st.phase == "finished" then return end
	if (tonumber(st.escape_count) or 0) > 0 then
		st.phase = "searching"
	else
		st.phase = "idle"
	end
	log_state_change(from, st.phase, reason or "present_lost")
	plog("PRESENT_LOST", { reason = reason or "present_lost" })
	set_fail(st, reason or "present_lost")
end

local function clear_ep_runtime_data(pickup)
	if not pickup then return end
	local d = pickup:GetData()
	d[DATA_SOURCE] = nil
	d[DATA_DELIVERY] = nil
	d[DATA_ESCAPE] = nil
	d[DATA_ESCAPE_STARTED] = nil
end

local function plog_claim_skip(pickup, fields)
	local row = merge_fields(entity_probe_fields(pickup), fields or {})
	local gen = row.generation_id
	local reason = row.reason
	local pending_n = #pending_draws
	local token = row.prefer_token or row.delivery_token
	if last_claim_skip
		and last_claim_skip.gen == gen
		and last_claim_skip.reason == reason
		and last_claim_skip.pending_n == pending_n
		and last_claim_skip.token == token
	then
		return
	end
	last_claim_skip = {
		gen = gen,
		reason = reason,
		pending_n = pending_n,
		token = token,
	}
	plog("CLAIM_SKIP", row)
end

local function claim_draw_for_pickup(pickup, prefer_token)
	if not pickup then return nil end
	-- Already bound: never re-claim a different draw.
	if get_source_pool(pickup) ~= nil then
		plog_claim_skip(pickup, { reason = "already_has_source", prefer_token = prefer_token })
		return nil
	end
	prune_pending_draws()
	local frame = Game():GetFrameCount()
	local best = nil
	if prefer_token ~= nil then
		for i = #pending_draws, 1, -1 do
			local row = pending_draws[i]
			if row and not row.claimed and row.token == prefer_token then
				best = row
				break
			end
		end
		-- Exact token required: no fallback to other draws.
	else
		for i = #pending_draws, 1, -1 do
			local row = pending_draws[i]
			if row and not row.claimed and (frame - (row.frame or 0)) <= item.RESERVED_TIMEOUT then
				best = row
				break
			end
		end
	end
	if not best then
		plog_claim_skip(pickup, {
			reason = prefer_token ~= nil and "token_miss" or "no_pending",
			prefer_token = prefer_token,
		})
		return nil
	end
	best.claimed = true
	best.claim_frame = frame
	best.claim_gen = generation_id_of(pickup)
	set_source_pool(pickup, best.pool)
	pickup:GetData()[DATA_DELIVERY] = best.token
	last_claim_skip = nil
	local st = state()
	if st.reserved and st.reserved.token == best.token then
		-- Successful delivery consumes forced-hit opportunity.
		st.reserved.restore_force_hit = false
		clear_reserved(st)
	end
	if st.phase == "reserved" or st.phase == "searching" or st.phase == "idle" or st.phase == "present" then
		set_present_offer(st, pickup, best.token)
		plog("PRESENT_ENTER", merge_fields(entity_probe_fields(pickup), {
			token = best.token,
			pool = best.pool,
			pool_name = pool_name(best.pool),
		}))
	end
	plog("CLAIM_SUCCESS", merge_fields(entity_probe_fields(pickup), {
		token = best.token,
		pool = best.pool,
		pool_name = pool_name(best.pool),
		kind = best.kind,
	}))
	return best
end

local function show_total_frames()
	return item.PHASE_A + item.PHASE_B + item.PHASE_C + item.PHASE_D
end

local function stage_of_frame(t)
	if t < item.PHASE_A then return "A", t end
	t = t - item.PHASE_A
	if t < item.PHASE_B then return "B", t end
	t = t - item.PHASE_B
	if t < item.PHASE_C then return "C", t end
	t = t - item.PHASE_C
	return "D", t
end

local function load_collectible_icon_sprite(collectible_id)
	local sp = Sprite()
	local ok = pcall(function()
		sp:Load(ICON_ANM2, true)
		local cfg = Isaac.GetItemConfig():GetCollectible(collectible_id)
		local gfx = cfg and cfg.GfxFileName
		if gfx and gfx ~= "" then
			sp:ReplaceSpritesheet(0, gfx)
			sp:LoadGraphics()
		end
		sp:Play("Idle", true)
		sp:SetFrame(0)
	end)
	if not ok then
		return nil
	end
	return sp
end

local function ensure_icon_sprite()
	if icon_sprite then return icon_sprite end
	icon_sprite = load_collectible_icon_sprite(item.entity)
	return icon_sprite
end

local function ensure_q0_icon_sprite(q0_id)
	q0_id = tonumber(q0_id)
	if not q0_id then return nil end
	if q0_icon_sprite and q0_icon_id == q0_id then
		return q0_icon_sprite
	end
	q0_icon_sprite = load_collectible_icon_sprite(q0_id)
	q0_icon_id = q0_icon_sprite and q0_id or nil
	return q0_icon_sprite
end

local function store_xy(vec)
	if not vec then return { X = 0, Y = 0 } end
	return { X = tonumber(vec.X) or 0, Y = tonumber(vec.Y) or 0 }
end

local function load_xy(stored)
	if not stored then return Vector.Zero end
	if type(stored) == "userdata" then
		return stored
	end
	return Vector(tonumber(stored.X) or 0, tonumber(stored.Y) or 0)
end

--- Align centered collectible icon to native head-layer icon center (Deadwood formula).
local function head_local_anchor(pickup)
	local sprite = pickup and pickup:GetSprite()
	if not sprite or not sprite.GetLayerFrameData then
		return Vector.Zero
	end
	local ok, frame = pcall(function()
		return sprite:GetLayerFrameData(HEAD_LAYER_ID)
	end)
	if not ok or not frame then
		return Vector.Zero
	end
	local frame_pos = (frame.GetPos and frame:GetPos()) or Vector.Zero
	local pivot = (frame.GetPivot and frame:GetPivot()) or Vector(16, 32)
	local w = (frame.GetWidth and frame:GetWidth()) or 32
	local h = (frame.GetHeight and frame:GetHeight()) or 32
	local scale = (frame.GetScale and frame:GetScale()) or Vector(1, 1)
	local sx = scale.X or 1
	local sy = scale.Y or 1
	-- ANM2 editor uses percent (100); baked RGON values are usually unit scale.
	if math.abs(sx) > 8 then sx = sx / 100 end
	if math.abs(sy) > 8 then sy = sy / 100 end
	local icon_center = Vector(w * 0.5, h * 0.5)
	local off = icon_center - pivot
	local local_anchor = frame_pos + Vector(off.X * sx, off.Y * sy)
	if sprite.FlipX then
		local_anchor = Vector(-local_anchor.X, local_anchor.Y)
	end
	return local_anchor
end

local function capture_sprite_pose(pickup)
	local sprite = pickup and pickup:GetSprite()
	local pose = {
		overlay_anim = "",
		overlay_frame = 0,
		main_anim = "",
		main_frame = 0,
		local_anchor = Vector.Zero,
	}
	if not sprite then
		return pose
	end
	pcall(function()
		if sprite.GetOverlayAnimation then
			pose.overlay_anim = sprite:GetOverlayAnimation() or ""
		end
		if sprite.GetOverlayFrame then
			pose.overlay_frame = sprite:GetOverlayFrame() or 0
		end
		if sprite.GetAnimation then
			pose.main_anim = sprite:GetAnimation() or ""
		end
		if sprite.GetFrame then
			pose.main_frame = sprite:GetFrame() or 0
		end
	end)
	pose.local_anchor = head_local_anchor(pickup)
	return pose
end

local function escape_render_pos(pickup, callback_offset, local_anchor)
	return Isaac.WorldToRenderPosition(
		pickup.Position + (pickup.PositionOffset or Vector.Zero)
	)
		+ (callback_offset or Vector.Zero)
		+ (pickup.SpriteOffset or Vector.Zero)
		+ (local_anchor or Vector.Zero)
end

local function anim_length(sprite, anim_name, prefer_overlay)
	local len = nil
	if not sprite or not anim_name or anim_name == "" then
		return 0
	end
	pcall(function()
		if prefer_overlay and sprite.GetOverlayAnimationData then
			local data = sprite:GetOverlayAnimationData()
			if data and data.GetName and data:GetName() == anim_name and data.GetLength then
				len = data:GetLength()
				return
			end
		end
		if sprite.GetAnimationData then
			local data = sprite:GetAnimationData(anim_name)
			if data and data.GetLength then
				len = data:GetLength()
			end
		end
	end)
	return tonumber(len) or 0
end

local function capture_playback_flags(sprite)
	local main_playing = false
	local overlay_playing = false
	if not sprite then
		return main_playing, overlay_playing
	end
	pcall(function()
		local main = sprite.GetAnimation and sprite:GetAnimation() or ""
		if main ~= "" and sprite.IsPlaying then
			main_playing = sprite:IsPlaying(main) == true
		end
		local overlay = sprite.GetOverlayAnimation and sprite:GetOverlayAnimation() or ""
		if overlay ~= "" and sprite.IsOverlayPlaying then
			overlay_playing = sprite:IsOverlayPlaying(overlay) == true
		end
	end)
	return main_playing, overlay_playing
end

--- Prefer single-arg SetOverlayFrame(frame) (RGON: does not stop playback).
--- Returns ok, used_named_setter.
local function set_overlay_frame_once(sprite, anim, frame)
	if not sprite or not anim or anim == "" then return false, false end
	frame = tonumber(frame) or 0
	local cur = ""
	pcall(function()
		if sprite.GetOverlayAnimation then
			cur = sprite:GetOverlayAnimation() or ""
		end
	end)
	if cur == anim then
		local ok = pcall(function()
			sprite:SetOverlayFrame(frame)
		end)
		if ok then
			return true, false
		end
	end
	local ok = pcall(function()
		sprite:SetOverlayFrame(anim, frame)
	end)
	return ok == true, true
end

--- Prefer single-arg SetFrame(frame) when already on the target main anim.
--- Returns ok, used_named_setter.
local function set_main_frame_once(sprite, anim, frame)
	if not sprite or not anim or anim == "" then return false, false end
	frame = tonumber(frame) or 0
	local cur = ""
	pcall(function()
		if sprite.GetAnimation then
			cur = sprite:GetAnimation() or ""
		end
	end)
	if cur == anim then
		local ok = pcall(function()
			sprite:SetFrame(frame)
		end)
		if ok then
			return true, false
		end
	end
	local ok = pcall(function()
		sprite:SetFrame(anim, frame)
	end)
	return ok == true, true
end

local function anchor_dist2(a, b)
	local ax = (a and a.X) or 0
	local ay = (a and a.Y) or 0
	local bx = (b and b.X) or 0
	local by = (b and b.Y) or 0
	local dx = ax - bx
	local dy = ay - by
	return dx * dx + dy * dy
end

--- Restore only layers that were playing before handoff. Never Continue(true).
--- Alternates (non-loop overlay pose) stays stopped if it was stopped.
local function restore_playback_flags(sprite, main_was_playing, overlay_was_playing)
	if not sprite then return end
	pcall(function()
		if main_was_playing and sprite.Continue then
			-- Continue(false): main only; do not wake Overlay.
			sprite:Continue(false)
		end
		if overlay_was_playing and sprite.ContinueOverlay then
			sprite:ContinueOverlay()
		end
	end)
end

--- One-shot visual handoff after Morph: align frames, preserve per-layer playback state.
local function apply_escape_visual_handoff(pickup, sess)
	if not pickup or not pickup:Exists() then return end
	local sprite = pickup:GetSprite()
	local target = load_xy(sess and sess.start_local_anchor)
	local preferred_overlay = (sess and sess.overlay_anim) or ""
	local preferred_overlay_frame = tonumber(sess and sess.overlay_frame) or 0
	local preferred_main = (sess and sess.main_anim) or ""
	local preferred_main_frame = tonumber(sess and sess.main_frame) or 0
	local chosen_overlay = ""
	local chosen_overlay_frame = 0
	local chosen_main = ""
	local chosen_main_frame = 0
	local used_named_overlay = false
	local used_named_main = false
	local main_was_playing = false
	local overlay_was_playing = false

	if sprite then
		-- Capture post-Morph playback before any SetFrame / SetOverlayFrame.
		main_was_playing, overlay_was_playing = capture_playback_flags(sprite)

		local post_overlay = ""
		pcall(function()
			if sprite.GetOverlayAnimation then
				post_overlay = sprite:GetOverlayAnimation() or ""
			end
		end)

		if preferred_overlay ~= "" then
			local ok, named = set_overlay_frame_once(sprite, preferred_overlay, preferred_overlay_frame)
			if ok then
				local cur = ""
				pcall(function() cur = sprite:GetOverlayAnimation() or "" end)
				if cur == preferred_overlay then
					chosen_overlay = preferred_overlay
					chosen_overlay_frame = preferred_overlay_frame
					used_named_overlay = named
				end
			end
		end

		if chosen_overlay == "" then
			local anim = (post_overlay ~= "" and post_overlay) or preferred_overlay
			if anim ~= "" then
				local len = anim_length(sprite, anim, true)
				if len <= 0 then len = anim_length(sprite, anim, false) end
				if len <= 0 then len = 1 end
				local best_f, best_d = 0, math.huge
				local best_named = false
				for f = 0, len - 1 do
					local ok, named = set_overlay_frame_once(sprite, anim, f)
					if ok then
						local d = anchor_dist2(head_local_anchor(pickup), target)
						if d < best_d then
							best_d = d
							best_f = f
							best_named = named
						end
					end
				end
				local ok, named = set_overlay_frame_once(sprite, anim, best_f)
				if ok then
					chosen_overlay = anim
					chosen_overlay_frame = best_f
					used_named_overlay = named or best_named
				end
			end
		end

		-- Pedestal bob lives on main Idle/ShopIdle; align once so native icon matches frozen end pose.
		local post_main = ""
		pcall(function()
			if sprite.GetAnimation then
				post_main = sprite:GetAnimation() or ""
			end
		end)
		local main_anim = preferred_main
		if main_anim == "" then main_anim = post_main end
		if main_anim ~= "" then
			if preferred_main ~= "" then
				local ok, named = set_main_frame_once(sprite, preferred_main, preferred_main_frame)
				if ok and anchor_dist2(head_local_anchor(pickup), target) <= 2.25 then
					chosen_main = preferred_main
					chosen_main_frame = preferred_main_frame
					used_named_main = named
				end
			end
			if chosen_main == "" then
				local len = anim_length(sprite, main_anim, false)
				if len <= 0 then len = 1 end
				local best_f, best_d = 0, math.huge
				local best_named = false
				for f = 0, len - 1 do
					local ok, named = set_main_frame_once(sprite, main_anim, f)
					if ok then
						local d = anchor_dist2(head_local_anchor(pickup), target)
						if d < best_d then
							best_d = d
							best_f = f
							best_named = named
						end
					end
				end
				local ok, named = set_main_frame_once(sprite, main_anim, best_f)
				if ok then
					chosen_main = main_anim
					chosen_main_frame = best_f
					used_named_main = named or best_named
				end
			end
		end

		-- Only resume layers that were playing. Named setters may stop playback; single-arg usually does not.
		if used_named_main or used_named_overlay then
			restore_playback_flags(sprite, main_was_playing, overlay_was_playing)
		else
			-- Single-arg path should keep playback; if a layer still stopped but was playing, resume that layer only.
			local main_now, overlay_now = capture_playback_flags(sprite)
			restore_playback_flags(
				sprite,
				main_was_playing and not main_now,
				overlay_was_playing and not overlay_now
			)
		end
	end

	plog("ESCAPE_OVERLAY_HANDOFF", merge_fields(entity_probe_fields(pickup), {
		session_id = sess and sess.session_id or nil,
		overlay_anim = chosen_overlay,
		overlay_frame = chosen_overlay_frame,
		main_anim = chosen_main,
		main_frame = chosen_main_frame,
		preferred_overlay = preferred_overlay,
		preferred_overlay_frame = preferred_overlay_frame,
		preferred_main = preferred_main,
		preferred_main_frame = preferred_main_frame,
		target_anchor_x = target.X,
		target_anchor_y = target.Y,
		main_was_playing = main_was_playing,
		overlay_was_playing = overlay_was_playing,
		used_named_main = used_named_main,
		used_named_overlay = used_named_overlay,
	}))
end

local function copy_pose_fields(dst, sess)
	if not dst or not sess then return end
	dst.start_local_anchor = sess.start_local_anchor
	dst.overlay_anim = sess.overlay_anim
	dst.overlay_frame = sess.overlay_frame
	dst.main_anim = sess.main_anim
	dst.main_frame = sess.main_frame
end

--- Deterministic escape visual params from logic frame (Render must not advance time).
local function escape_visual_params(frame, q0_id)
	local stage, local_t = stage_of_frame(frame or 0)
	local out = {
		stage = stage,
		local_t = local_t,
		rise = 0,
		ep_scale = 1,
		draw_ep_body = false,
		clones = nil,
		q0 = nil,
	}
	if stage == "A" then
		out.draw_ep_body = true
		out.rise = 0
		out.ep_scale = 1
	elseif stage == "B" then
		local t = local_t / math.max(1, item.PHASE_B - 1)
		if t < 0 then t = 0 end
		if t > 1 then t = 1 end
		-- Float most of the way, brief pause near the top.
		local rise_t = math.min(1, t / 0.72)
		local eased = 1 - (1 - rise_t) * (1 - rise_t)
		out.draw_ep_body = true
		out.rise = 14 * eased
		out.ep_scale = 1 - 0.1 * eased
	elseif stage == "C" then
		local t = local_t / math.max(1, item.PHASE_C - 1)
		if t < 0 then t = 0 end
		if t > 1 then t = 1 end
		local accel = t * t
		local base_rise = 14
		local outer_x = 36 * accel
		local inner_x = 18 * accel
		local up = 12 * accel
		local a_outer = math.max(0, 1 - t)
		local a_inner = math.max(0, 1 - t * 1.3)
		local sc_outer = math.max(0.35, 1 - 0.55 * t)
		local sc_inner = math.max(0.3, 1 - 0.65 * t)
		out.rise = base_rise
		out.clones = {
			{ dx = -outer_x, dy = -(base_rise + up * 1.15), a = a_outer, scale = sc_outer },
			{ dx = outer_x, dy = -(base_rise + up * 1.15), a = a_outer, scale = sc_outer },
			{ dx = -inner_x, dy = -(base_rise + up * 0.85), a = a_inner, scale = sc_inner },
			{ dx = inner_x, dy = -(base_rise + up * 0.85), a = a_inner, scale = sc_inner },
		}
		-- Q0 begins forming mid/late C while clones still flee.
		local q0_t = 0
		if t > 0.42 then
			q0_t = (t - 0.42) / 0.58
			if q0_t > 1 then q0_t = 1 end
		end
		if q0_t > 0 and q0_id then
			out.q0 = {
				id = q0_id,
				dy = -base_rise,
				a = 0.15 + 0.7 * q0_t,
				scale = 0.88 + 0.07 * q0_t,
				bright = 0.55 * (1 - q0_t),
			}
		end
	elseif stage == "D" then
		local t = local_t / math.max(1, item.PHASE_D - 1)
		if t < 0 then t = 0 end
		if t > 1 then t = 1 end
		local eased = 1 - (1 - t) * (1 - t)
		if q0_id then
			out.q0 = {
				id = q0_id,
				dy = -14 * (1 - eased),
				a = 1,
				scale = 0.95 + 0.05 * eased,
				bright = 0.2 * (1 - eased),
			}
		end
	end
	return out
end

local function set_head_visible(pickup, visible)
	local sprite = pickup and pickup:GetSprite()
	if not sprite then return end
	local head = sprite:GetLayer("head")
	if not head then return end
	if head.SetVisible then
		head:SetVisible(visible == true)
	end
	if head.SetColor then
		head:SetColor(Color(1, 1, 1, visible and 1 or 0))
	end
end

local function restore_pickup_visual(pickup)
	if not pickup or not pickup:Exists() then return end
	set_head_visible(pickup, true)
end

local function is_escaping_pickup(pickup)
	if not pickup or (pickup.SubType or 0) ~= item.entity then
		return false
	end
	return pickup:GetData()[DATA_ESCAPE] ~= nil
end

local function roll_quality_zero_from_pool(pool, rng)
	local itempool = Game():GetItemPool()
	if not itempool or not itempool.GetCollectiblesFromPool then
		return nil, "no_pool_api"
	end
	local list = itempool:GetCollectiblesFromPool(pool)
	if type(list) ~= "table" then
		return nil, "empty_pool_list"
	end
	local config = Isaac.GetItemConfig()
	local candidates = {}
	local total_w = 0
	for _, info in pairs(list) do
		local id = type(info) == "table" and info.itemID or info
		id = tonumber(id)
		if id and id > 0 and id ~= item.entity then
			local weight = type(info) == "table" and tonumber(info.weight) or 1
			local unlocked = not (type(info) == "table" and info.isUnlocked == false)
			if unlocked and weight and weight > 0 then
				local cfg = config:GetCollectible(id)
				if cfg
					and not cfg.Hidden
					and (cfg.Tags & ItemConfig.TAG_QUEST) ~= ItemConfig.TAG_QUEST
					and tonumber(cfg.Quality) == 0
					and (cfg.Type == ItemType.ITEM_PASSIVE
						or cfg.Type == ItemType.ITEM_FAMILIAR
						or cfg.Type == ItemType.ITEM_ACTIVE)
				then
					candidates[#candidates + 1] = { id = id, w = weight }
					total_w = total_w + weight
				end
			end
		end
	end
	if #candidates == 0 or total_w <= 0 then
		return nil, "no_q0_in_source_pool"
	end
	local roll = rng:RandomFloat() * total_w
	local acc = 0
	for i = 1, #candidates do
		acc = acc + candidates[i].w
		if roll <= acc then
			return candidates[i].id, nil
		end
	end
	return candidates[#candidates].id, nil
end

--- source Q0 → mode treasure Q0 → Missing No. Source pool identity is unchanged for Searching.
local function select_escape_replacement(source_pool, rng)
	local dbg = debug_state()
	local force = dbg.force_replacement
	dbg.force_replacement = nil

	local function try_pool(pool)
		if force == "skip_all_pools" then
			return nil
		end
		if force == "skip_source" and pool == source_pool then
			return nil
		end
		local id = roll_quality_zero_from_pool(pool, rng)
		return id
	end

	local id = try_pool(source_pool)
	if id then
		local row = { id = id, kind = "source", pool = source_pool }
		plog("REPLACEMENT_SELECTED", {
			replacement_id = id,
			replacement_kind = row.kind,
			replacement_pool = source_pool,
			pool_name = pool_name(source_pool),
			source_pool = source_pool,
			force_replacement = force,
		})
		return row
	end

	local treasure = mode_treasure_pool()
	if treasure ~= source_pool or force == "skip_source" then
		id = try_pool(treasure)
		if id then
			local row = { id = id, kind = "treasure_fallback", pool = treasure }
			plog("REPLACEMENT_SELECTED", {
				replacement_id = id,
				replacement_kind = row.kind,
				replacement_pool = treasure,
				pool_name = pool_name(treasure),
				source_pool = source_pool,
				force_replacement = force,
			})
			return row
		end
	end

	local row = { id = FIXED_FALLBACK_ID, kind = "fixed_fallback", pool = nil }
	plog("REPLACEMENT_SELECTED", {
		replacement_id = row.id,
		replacement_kind = row.kind,
		replacement_pool = nil,
		source_pool = source_pool,
		force_replacement = force,
	})
	return row
end

local function cancel_escape(pickup, reason)
	local st = state()
	local sess = pickup and pickup:GetData() and pickup:GetData()[DATA_ESCAPE]
	if pickup and pickup:Exists() then
		pickup:GetData()[DATA_ESCAPE] = nil
		pickup:GetData()[DATA_ESCAPE_STARTED] = nil
		restore_pickup_visual(pickup)
	end
	st.active_escape = nil
	st.show_stage = nil
	st.show_frame = nil
	clear_present(st)
	if (tonumber(st.escape_count) or 0) > 0 then
		st.phase = "searching"
	else
		st.phase = "idle"
	end
	log_state_change("escaping", st.phase, reason or "escape_cancelled")
	plog("ESCAPE_CANCEL", merge_fields(entity_probe_fields(pickup), {
		reason = reason or "escape_cancelled",
		session_id = sess and sess.session_id or nil,
		generation_id = sess and sess.generation_id or nil,
	}))
	set_fail(st, reason or "escape_cancelled", sess and sess.generation_id)
end

local function begin_escape(pickup, source_pool, event)
	local st = state()
	local gid = event and event.generation_id or generation_id_of(pickup)
	if gid == nil then
		set_fail(st, "no_generation")
		return false
	end
	if st.handled_gens[tostring(gid)] or (pickup:GetData()[DATA_ESCAPE_STARTED] == true) then
		set_fail(st, "gen_already_handled")
		return false
	end
	if st.phase == "finished" then
		set_fail(st, "finished")
		return false
	end
	if st.active_escape and not st.active_escape.completed then
		set_fail(st, "escape_already_active")
		return false
	end
	if st.phase == "escaping" then
		set_fail(st, "already_escaping")
		return false
	end
	if st.escape_count >= item.MAX_ESCAPES then
		st.handled_gens[tostring(gid)] = true
		set_present_offer(st, pickup, pickup:GetData()[DATA_DELIVERY])
		set_fail(st, "escape_cap_reached")
		return false
	end
	if not is_candidate_pool(source_pool) then
		set_fail(st, "source_pool_not_candidate", pool_name(source_pool))
		return false
	end

	local rng = next_search_rng(st)
	local repl = select_escape_replacement(source_pool, rng)
	local q0 = repl and repl.id or nil
	if not q0 then
		set_fail(st, "replacement_failed")
		set_present_offer(st, pickup, pickup:GetData()[DATA_DELIVERY])
		return false
	end
	st.last_replacement = {
		id = q0,
		kind = repl.kind,
		pool = repl.pool,
		source_pool = source_pool,
		frame = Game():GetFrameCount(),
	}

	st.handled_gens[tostring(gid)] = true
	pickup:GetData()[DATA_ESCAPE_STARTED] = true
	escape_session_serial = escape_session_serial + 1
	local session_id = escape_session_serial
	local from = st.phase
	-- Capture native head pose BEFORE hiding head; freeze as show origin/end target.
	local pose = capture_sprite_pose(pickup)
	local sess = {
		generation_id = gid,
		source_pool = source_pool,
		q0_id = q0,
		replacement_kind = repl.kind,
		replacement_pool = repl.pool,
		frame = 0,
		room_key = room_key(),
		completed = false,
		options_index = pickup.OptionsPickupIndex or 0,
		ptr = GetPtrHash(pickup),
		session_id = session_id,
		start_local_anchor = store_xy(pose.local_anchor),
		overlay_anim = pose.overlay_anim,
		overlay_frame = pose.overlay_frame,
		main_anim = pose.main_anim,
		main_frame = pose.main_frame,
	}
	pickup:GetData()[DATA_ESCAPE] = sess
	pickup:GetData()[DATA_ESCAPE_SESSION] = session_id
	st.active_escape = {
		generation_id = gid,
		source_pool = source_pool,
		q0_id = q0,
		replacement_kind = sess.replacement_kind,
		replacement_pool = sess.replacement_pool,
		frame = 0,
		room_key = sess.room_key,
		options_index = sess.options_index,
		completed = false,
		session_id = session_id,
	}
	copy_pose_fields(st.active_escape, sess)
	st.phase = "escaping"
	st.show_stage = "A"
	st.show_frame = 0
	last_logged_anim_stage = "A"
	clear_reserved(st)
	clear_present(st)
	set_head_visible(pickup, false)
	log_state_change(from, "escaping", "escape_begin")
	plog("ESCAPE_BEGIN", merge_fields(entity_probe_fields(pickup), {
		session_id = session_id,
		source_pool = source_pool,
		pool_name = pool_name(source_pool),
		q0_id = q0,
		replacement_kind = repl.kind,
		replacement_pool = repl.pool,
		entry = event and event.entry or nil,
		overlay_anim = sess.overlay_anim,
		overlay_frame = sess.overlay_frame,
		main_anim = sess.main_anim,
		main_frame = sess.main_frame,
		anchor_x = sess.start_local_anchor and sess.start_local_anchor.X or nil,
		anchor_y = sess.start_local_anchor and sess.start_local_anchor.Y or nil,
	}))
	plog("ESCAPE_STAGE", { session_id = session_id, stage_name = "A", frame = 0 })
	return true
end

local function finish_escape(pickup, sess)
	local st = state()
	if not sess or sess.completed then
		return
	end
	if not pickup or not pickup:Exists() then
		sess.completed = true
		st.active_escape = nil
		st.show_stage = nil
		st.show_frame = nil
		restore_after_failed_delivery(st, "escape_target_lost")
		return
	end
	if (pickup.SubType or 0) ~= item.entity then
		cancel_escape(pickup, "escape_subtype_changed")
		return
	end
	local gid = generation_id_of(pickup)
	if gid and sess.generation_id and tonumber(gid) ~= tonumber(sess.generation_id) then
		cancel_escape(pickup, "escape_generation_mismatch")
		return
	end

	local q0 = sess.q0_id
	local source_pool = sess.source_pool
	if not q0 then
		cancel_escape(pickup, "escape_missing_q0")
		return
	end

	-- Detach escape session before Morph so morph_txn does not treat Q0 replace as interrupt.
	local sid = sess.session_id
	plog("ESCAPE_FINISH_BEGIN", merge_fields(entity_probe_fields(pickup), {
		session_id = sid,
		q0_id = q0,
		source_pool = source_pool,
		pool_name = pool_name(source_pool),
	}))
	sess.completed = true
	pickup:GetData()[DATA_ESCAPE] = nil
	pickup:GetData()[DATA_ESCAPE_STARTED] = nil

	local morph_ok = false
	pedestal_encounter.with_suppressed_encounter(item.own_key, function()
		pickup:Morph(
			EntityType.ENTITY_PICKUP,
			PickupVariant.PICKUP_COLLECTIBLE,
			q0,
			true,
			true,
			true
		)
	end)
	if pickup:Exists() and (pickup.SubType or 0) == q0 then
		morph_ok = true
	end
	plog("ESCAPE_MORPH_RESULT", merge_fields(entity_probe_fields(pickup), {
		session_id = sid,
		q0_id = q0,
		success = morph_ok,
		result_subtype = pickup:Exists() and pickup.SubType or nil,
	}))
	if not morph_ok then
		st.active_escape = nil
		st.show_stage = nil
		st.show_frame = nil
		restore_pickup_visual(pickup)
		plog("ESCAPE_VISUAL_RESTORE", merge_fields(entity_probe_fields(pickup), { reason = "morph_failed" }))
		set_fail(st, "morph_failed", q0)
		local from = "escaping"
		if pickup:Exists() and (pickup.SubType or 0) == item.entity then
			st.phase = "present"
		elseif (tonumber(st.escape_count) or 0) > 0 then
			st.phase = "searching"
		else
			st.phase = "idle"
		end
		log_state_change(from, st.phase, "morph_failed")
		return
	end

	-- Morph succeeded: set Overlay/main pose to match frozen show endpoint, then restore head.
	apply_escape_visual_handoff(pickup, sess)
	restore_pickup_visual(pickup)
	plog("ESCAPE_VISUAL_RESTORE", merge_fields(entity_probe_fields(pickup), { reason = "escape_commit_handoff" }))
	-- Bind EID footnote to post-Morph generation identity (not collectible ID / entity pointer).
	mark_escape_replacement(pickup)

	-- Pool Q0 consumption; fixed Missing No is a direct Morph target (no pool pull).
	if sess.replacement_kind ~= "fixed_fallback" then
		local itempool = Game():GetItemPool()
		if itempool and itempool.RemoveCollectible then
			itempool:RemoveCollectible(q0)
		end
	end

	local next_count = (tonumber(st.escape_count) or 0) + 1
	if next_count > item.MAX_ESCAPES then
		next_count = item.MAX_ESCAPES
	end
	st.escape_count = next_count
	st.last_source_pool = source_pool
	local from = "escaping"
	st.phase = "searching"
	local record = {
		index = st.escape_count,
		source_pool = source_pool,
		q0_id = q0,
		replacement_kind = sess.replacement_kind,
		replacement_pool = sess.replacement_pool,
		frame = Game():GetFrameCount(),
	}
	st.history[#st.history + 1] = record
	st.last_success = record
	st.last_fail = nil
	st.active_escape = nil
	st.show_stage = nil
	st.show_frame = nil
	clear_reserved(st)
	clear_present(st)
	begin_search_round(st, source_pool)
	log_state_change(from, "searching", "escape_commit")
	plog("ESCAPE_COMMIT", {
		session_id = sid,
		escape_count = st.escape_count,
		q0_id = q0,
		source_pool = source_pool,
		pool_name = pool_name(source_pool),
		replacement_kind = sess.replacement_kind,
		replacement_pool = sess.replacement_pool,
		guaranteed_pool = st.guaranteed_pool,
	})
end

local function tick_escape(pickup)
	if not g.is_gameplay_world_active or not g.is_gameplay_world_active() then
		return
	end
	local st = state()
	local sess = pickup:GetData()[DATA_ESCAPE]
	if not sess then
		local active = st.active_escape
		local gid = generation_id_of(pickup)
		if active
			and not active.completed
			and gid
			and tonumber(active.generation_id) == gid
			and active.room_key == room_key()
		then
			local before_frame = active.frame or 0
			local sid = active.session_id
			sess = {
				generation_id = active.generation_id,
				source_pool = active.source_pool,
				q0_id = active.q0_id,
				replacement_kind = active.replacement_kind,
				replacement_pool = active.replacement_pool,
				frame = before_frame,
				room_key = active.room_key,
				completed = false,
				options_index = active.options_index or 0,
				ptr = GetPtrHash(pickup),
				session_id = sid,
			}
			copy_pose_fields(sess, active)
			pickup:GetData()[DATA_ESCAPE] = sess
			pickup:GetData()[DATA_ESCAPE_STARTED] = true
			if sid then pickup:GetData()[DATA_ESCAPE_SESSION] = sid end
			st.phase = "escaping"
			plog("ESCAPE_RESUME", merge_fields(entity_probe_fields(pickup), {
				session_id = sid,
				frame = before_frame,
				generation_id = gid,
				has_frozen_anchor = sess.start_local_anchor ~= nil,
			}))
		else
			return
		end
	end
	if sess.completed then return end
	if sess.room_key ~= room_key() then
		st.active_escape = {
			generation_id = sess.generation_id,
			source_pool = sess.source_pool,
			q0_id = sess.q0_id,
			replacement_kind = sess.replacement_kind,
			replacement_pool = sess.replacement_pool,
			frame = sess.frame,
			room_key = sess.room_key,
			options_index = sess.options_index,
			completed = false,
			session_id = sess.session_id,
		}
		copy_pose_fields(st.active_escape, sess)
		return
	end

	local gf = Game():GetFrameCount()
	local sid = sess.session_id or pickup:GetData()[DATA_ESCAPE_SESSION]
	if last_escape_tick_game_frame == gf and last_escape_tick_session == sid then
		plog("ESCAPE_DUPLICATE_TICK", merge_fields(entity_probe_fields(pickup), {
			session_id = sid,
			frame = sess.frame,
		}))
	end
	last_escape_tick_game_frame = gf
	last_escape_tick_session = sid

	local active = st.active_escape
	if active then
		local mismatch = false
		if active.session_id and sid and active.session_id ~= sid then mismatch = true end
		if active.generation_id and sess.generation_id and tonumber(active.generation_id) ~= tonumber(sess.generation_id) then
			mismatch = true
		end
		if active.frame and sess.frame and tonumber(active.frame) ~= tonumber(sess.frame) then
			-- Before increment; note only large mismatches.
			if math.abs((active.frame or 0) - (sess.frame or 0)) > 1 then
				mismatch = true
			end
		end
		if mismatch then
			plog("ESCAPE_SESSION_MISMATCH", {
				session_id = sid,
				active_session = active.session_id,
				sess_frame = sess.frame,
				active_frame = active.frame,
				sess_gen = sess.generation_id,
				active_gen = active.generation_id,
			})
		end
	end

	local prev_frame = sess.frame or 0
	sess.frame = prev_frame + 1
	if sess.frame < prev_frame then
		plog("ESCAPE_FRAME_REGRESSION", merge_fields(entity_probe_fields(pickup), {
			session_id = sid,
			from_frame = prev_frame,
			to_frame = sess.frame,
		}))
	end
	local stage = stage_of_frame(sess.frame - 1)
	if stage ~= last_logged_anim_stage then
		plog("ESCAPE_STAGE", merge_fields(entity_probe_fields(pickup), {
			session_id = sid,
			stage_name = stage,
			frame = sess.frame,
			from_stage = last_logged_anim_stage,
		}))
		last_logged_anim_stage = stage
	end
	st.show_stage = stage
	st.show_frame = sess.frame
	st.phase = "escaping"
	st.active_escape = {
		generation_id = sess.generation_id,
		source_pool = sess.source_pool,
		q0_id = sess.q0_id,
		replacement_kind = sess.replacement_kind,
		replacement_pool = sess.replacement_pool,
		frame = sess.frame,
		room_key = sess.room_key,
		options_index = sess.options_index,
		completed = false,
		session_id = sid,
	}
	copy_pose_fields(st.active_escape, sess)
	set_head_visible(pickup, false)

	if sess.frame >= show_total_frames() then
		finish_escape(pickup, sess)
	end
end

local function search_chance()
	local dbg = debug_state()
	if dbg.search_chance ~= nil then
		return tonumber(dbg.search_chance) or item.SEARCH_HIT_CHANCE
	end
	return item.SEARCH_HIT_CHANCE
end

local function note_search_skip(fields)
	local st = state()
	st.last_search_skip = {
		reason = fields and fields.reason or nil,
		pool = fields and fields.pool or nil,
		pool_name = fields and (fields.pool_name or pool_name(fields.pool)) or nil,
		frame = Game():GetFrameCount(),
		force_armed = fields and fields.force_armed,
		selected = fields and fields.selected,
	}
	plog("SEARCH_SKIP", fields)
end

local function try_search_hijack(selected, pool, decrease, seed)
	local st = state()
	local dbg = debug_state()
	local force_armed = dbg.force_search_hit == true
	if st.phase ~= "searching" then
		note_search_skip({ reason = "not_searching", pool = pool, pool_name = pool_name(pool), selected = selected, decrease = decrease == true, force_armed = force_armed })
		return nil
	end
	ensure_search_round(st)
	if decrease ~= true then
		note_search_skip({ reason = "non_consuming", pool = pool, pool_name = pool_name(pool), selected = selected, force_armed = force_armed })
		return nil
	end
	if unique.is_missing_override_active and unique.is_missing_override_active() then
		note_search_skip({ reason = "unique_override", pool = pool, pool_name = pool_name(pool), selected = selected, force_armed = force_armed })
		return nil
	end
	if not is_candidate_pool(pool) then
		note_search_skip({ reason = "not_candidate_pool", pool = pool, pool_name = pool_name(pool), selected = selected, force_armed = force_armed })
		return nil
	end
	if st.last_source_pool ~= nil and pool == st.last_source_pool then
		-- Do not consume force_search_hit on excluded last source.
		note_search_skip({
			reason = "same_as_last_source",
			pool = pool,
			pool_name = pool_name(pool),
			selected = selected,
			force_armed = force_armed,
		})
		return nil
	end
	if is_pool_checked(st, pool) then
		-- Already failed this round; no force consume.
		note_search_skip({
			reason = "pool_already_checked",
			pool = pool,
			pool_name = pool_name(pool),
			selected = selected,
			force_armed = force_armed,
			guaranteed_pool = st.guaranteed_pool,
		})
		return nil
	end
	if selected == item.entity then
		note_search_skip({ reason = "already_ep", pool = pool, pool_name = pool_name(pool), selected = selected, force_armed = force_armed })
		return nil
	end

	local hit = false
	local forced = false
	local hit_kind = nil
	local roll = nil
	local chance = search_chance()
	if st.guaranteed_pool ~= nil and pool == st.guaranteed_pool then
		hit = true
		hit_kind = "guaranteed"
		-- Natural guaranteed hit does not consume debug force flag.
	elseif dbg.force_search_hit then
		hit = true
		forced = true
		hit_kind = "forced"
		dbg.force_search_hit = false
	else
		local rng = next_search_rng(st)
		roll = rng:RandomFloat()
		hit = roll < chance
		hit_kind = "chance"
		if not hit then
			mark_pool_checked(st, pool)
		end
	end
	plog("SEARCH_ROLL", {
		pool = pool,
		pool_name = pool_name(pool),
		seed = seed,
		selected = selected,
		roll = roll,
		chance = chance,
		forced = forced,
		hit_kind = hit_kind,
		force_armed_before = force_armed,
		guaranteed_pool = st.guaranteed_pool,
		hit = hit,
	})

	local entry = {
		pool = pool,
		hit = hit,
		forced = forced,
		hit_kind = hit_kind,
		frame = Game():GetFrameCount(),
		selected = selected,
	}
	st.last_search = entry
	st.last_hit_kind = hit and hit_kind or st.last_hit_kind
	st.search_log[#st.search_log + 1] = entry
	while #st.search_log > 32 do
		table.remove(st.search_log, 1)
	end

	if not hit then
		return nil
	end

	local row = record_ep_draw(pool, seed, hit_kind == "forced" and "search_forced" or ("search_" .. tostring(hit_kind)))
	enter_reserved(st, row, { restore_force_hit = forced })
	plog("DRAW_OVERRIDE", {
		pool = pool,
		pool_name = pool_name(pool),
		seed = seed,
		selected = selected,
		result_id = item.entity,
		token = row.token,
		forced = forced,
		hit_kind = hit_kind,
	})
	return item.entity
end

local function try_offer_escape(pickup, reason)
	plog("OFFER_ATTEMPT", merge_fields(entity_probe_fields(pickup), { entry = reason }))
	if not pickup or not pickup:Exists() then
		plog("OFFER_SKIP", { entry = reason, reason = "missing_pickup" })
		return false
	end
	if (pickup.SubType or 0) ~= item.entity then
		plog("OFFER_SKIP", merge_fields(entity_probe_fields(pickup), { entry = reason, reason = "not_ep" }))
		return false
	end
	if not g.is_gameplay_world_active or not g.is_gameplay_world_active() then
		plog("OFFER_SKIP", merge_fields(entity_probe_fields(pickup), { entry = reason, reason = "world_inactive" }))
		return false
	end
	local st = state()
	if st.phase == "finished" then
		plog("OFFER_SKIP", merge_fields(entity_probe_fields(pickup), { entry = reason, reason = "finished" }))
		return false
	end
	if st.phase == "escaping" or is_escaping_pickup(pickup) then
		plog("OFFER_SKIP", merge_fields(entity_probe_fields(pickup), { entry = reason, reason = "already_escaping" }))
		return false
	end

	if get_source_pool(pickup) == nil then
		claim_draw_for_pickup(pickup, pickup:GetData()[DATA_DELIVERY])
	end
	local source_pool = get_source_pool(pickup)
	if source_pool == nil then
		set_fail(st, "no_source_pool", reason)
		plog("OFFER_SKIP", merge_fields(entity_probe_fields(pickup), { entry = reason, reason = "no_source_pool" }))
		return false
	end

	local gid = generation_id_of(pickup)
	if st.escape_count >= item.MAX_ESCAPES then
		if gid then st.handled_gens[tostring(gid)] = true end
		clear_reserved(st)
		set_present_offer(st, pickup, pickup:GetData()[DATA_DELIVERY])
		plog("OFFER_SKIP", merge_fields(entity_probe_fields(pickup), { entry = reason, reason = "escape_cap_reached" }))
		return false
	end

	return begin_escape(pickup, source_pool, { generation_id = gid, entry = reason })
end

--- Bind source / Present only. Escape start is Encounter (normal) or Morph (reroll).
local function bind_ep_appearance(pickup)
	if not pickup or (pickup.SubType or 0) ~= item.entity then return end
	local prefer = pickup:GetData()[DATA_DELIVERY]
	if get_source_pool(pickup) == nil then
		-- Prefer exact token when known; otherwise latest unclaimed draw.
		claim_draw_for_pickup(pickup, prefer)
	end
	local st = state()
	if get_source_pool(pickup) ~= nil then
		if st.phase == "reserved" or st.phase == "searching" or st.phase == "idle" or st.phase == "present" then
			set_present_offer(st, pickup, pickup:GetData()[DATA_DELIVERY])
		end
	end
end

local function find_spawn_pos()
	local room = Game():GetRoom()
	local player = Isaac.GetPlayer(0)
	local base = (player and player.Position) or room:GetCenterPos()
	return room:FindFreePickupSpawnPosition(base, 40, true)
end

local function process_debug_spawn()
	local req = debug_spawn_queue
	if not req then return end
	debug_spawn_queue = nil
	local dbg = debug_state()
	dbg.last_draw_token = nil
	plog("DEBUG_EXECUTE", {
		pool = req.pool,
		pool_name = pool_name(req.pool),
		force_ep = req.force_ep == true,
		reason = req.reason,
	})
	if not g.is_gameplay_world_active or not g.is_gameplay_world_active() then
		dbg.last_spawn_msg = "not in gameplay"
		plog("DRAW_RETURN", { success = false, reason = "not_in_gameplay" })
		return
	end
	local pool = req.pool
	if pool == nil or not is_candidate_pool(pool) then
		dbg.last_spawn_msg = "invalid pool"
		plog("DRAW_RETURN", { success = false, reason = "invalid_pool", pool = pool })
		return
	end
	local itempool = Game():GetItemPool()
	if not itempool then
		dbg.last_spawn_msg = "no itempool"
		return
	end
	local seeds = Game():GetSeeds()
	local seed = (seeds and seeds:GetStartSeed()) or Random()
	seed = seed + Game():GetFrameCount() * 17 + (delivery_serial + 1) * 97
	if seed == 0 then seed = 1 end
	local rng = make_rng(seed)
	local draw_seed = rng:Next()
	if draw_seed == 0 then draw_seed = 1 end

	if req.force_ep then
		dbg.force_draw = {
			pool = pool,
			seed = draw_seed,
			serial = alloc_delivery_token(),
		}
	end

	local id = itempool:GetCollectible(pool, true, draw_seed)
	-- Always clear scoped force after this draw attempt.
	local force_left = dbg.force_draw
	dbg.force_draw = nil

	if req.force_ep and id ~= item.entity then
		dbg.last_spawn_msg = string.format(
			"force EP draw failed: got %s from %s (seed=%s)%s",
			tostring(id),
			pool_name(pool),
			tostring(draw_seed),
			force_left and " [force uncleared in PRE]" or ""
		)
		plog("DRAW_RETURN", {
			success = false,
			reason = "force_ep_miss",
			result_id = id,
			pool = pool,
			pool_name = pool_name(pool),
			seed = draw_seed,
		})
		return
	end

	local pos = find_spawn_pos()
	local ent = Isaac.Spawn(
		EntityType.ENTITY_PICKUP,
		PickupVariant.PICKUP_COLLECTIBLE,
		id,
		pos,
		Vector.Zero,
		nil
	)
	local pickup = ent and ent:ToPickup()
	-- INIT / claim path binds source; do not re-claim here.
	-- If force EP succeeded, prefer exact token from this draw.
	if pickup and id == item.entity and dbg.last_draw_token then
		local token = dbg.last_draw_token
		dbg.last_draw_token = nil
		if get_source_pool(pickup) == nil then
			claim_draw_for_pickup(pickup, token)
		end
		bind_ep_appearance(pickup)
	end
	dbg.last_spawn_msg = string.format(
		"spawned %s from %s (force_ep=%s)",
		tostring(id),
		pool_name(pool),
		tostring(req.force_ep == true)
	)
	plog("DRAW_RETURN", merge_fields(pickup and entity_probe_fields(pickup) or {}, {
		result_id = id,
		pool = pool,
		pool_name = pool_name(pool),
		force_ep = req.force_ep == true,
		spawned = pickup ~= nil,
	}))
end

local function tick_reserved_timeout()
	local st = state()
	if st.phase ~= "reserved" or not st.reserved then return end
	local age = Game():GetFrameCount() - (st.reserved.frame or 0)
	if age <= item.RESERVED_TIMEOUT then return end
	local token = st.reserved.token
	local found = false
	for _, ent in ipairs(Isaac.FindByType(EntityType.ENTITY_PICKUP, PickupVariant.PICKUP_COLLECTIBLE, item.entity, false, false)) do
		local pickup = ent:ToPickup()
		if pickup and pickup:GetData()[DATA_DELIVERY] == token then
			found = true
			set_present_offer(st, pickup, token)
			clear_reserved(st)
			break
		end
	end
	if not found then
		for i = #pending_draws, 1, -1 do
			if pending_draws[i].token == token then
				table.remove(pending_draws, i)
			end
		end
		restore_after_failed_delivery(st, "reserved_timeout")
	end
end

local function tick_present_loss()
	local st = state()
	if st.phase ~= "present" or not st.present then return end
	if st.phase == "finished" then return end
	-- Only judge destruction while still in the offer's room.
	if st.present.room_key ~= room_key() then
		return
	end
	local gid = tonumber(st.present.generation_id)
	local found = false
	for _, ent in ipairs(Isaac.FindByType(EntityType.ENTITY_PICKUP, PickupVariant.PICKUP_COLLECTIBLE, item.entity, false, false)) do
		local pickup = ent:ToPickup()
		if pickup and pickup:Exists() and not pickup:IsDead() then
			local pg = generation_id_of(pickup)
			if gid and pg and tonumber(pg) == gid then
				found = true
				break
			end
			-- Fallback: same delivery token if generation unavailable.
			if st.present.token and pickup:GetData()[DATA_DELIVERY] == st.present.token then
				found = true
				break
			end
		end
	end
	if not found then
		restore_after_present_lost(st, "present_destroyed")
	end
end

local function process_debug_reset()
	if not debug_reset_queued then return end
	debug_reset_queued = false
	plog("DEBUG_RESET_BEGIN", {})
	for _, ent in ipairs(Isaac.FindByType(EntityType.ENTITY_PICKUP, PickupVariant.PICKUP_COLLECTIBLE, -1, false, false)) do
		local pickup = ent:ToPickup()
		if pickup then
			local d = pickup:GetData()
			if d[DATA_ESCAPE] or d[DATA_SOURCE] or d[DATA_DELIVERY] or d[DATA_ESCAPE_STARTED] then
				clear_ep_runtime_data(pickup)
				restore_pickup_visual(pickup)
			end
		end
	end
	save.elses[STATE_KEY] = default_state()
	item[DEBUG_KEY] = {
		force_next = false,
		force_search_hit = false,
		force_draw = nil,
		force_replacement = nil,
		search_chance = nil,
		selected_pool = mode_treasure_pool(),
		last_spawn_msg = "reset complete",
		last_draw_token = nil,
	}
	pending_draws = {}
	debug_spawn_queue = nil
	last_escape_tick_game_frame = nil
	last_escape_tick_session = nil
	last_logged_anim_stage = nil
	last_render_probe = nil
	last_claim_skip = nil
	icon_sprite = nil
	q0_icon_sprite = nil
	q0_icon_id = nil
	plog("DEBUG_RESET_DONE", {})
end

-- ---- Callbacks ----

table.insert(item.pre_ToCall, #item.pre_ToCall + 1, {
	CallBack = ModCallbacks.MC_PRE_GET_COLLECTIBLE,
	params = nil,
	Function = function(_, pool, decrease, seed)
		local dbg = debug_state()
		plog("DRAW_PRE", {
			pool = pool,
			pool_name = pool_name(pool),
			decrease = decrease == true,
			seed = seed,
			force_draw = dbg.force_draw ~= nil,
			force_next = dbg.force_next == true,
		})
		if decrease ~= true then return end
		if unique.is_missing_override_active and unique.is_missing_override_active() then
			return
		end
		if dbg.force_draw
			and dbg.force_draw.pool == pool
			and (dbg.force_draw.seed == nil or dbg.force_draw.seed == seed)
		then
			dbg.force_draw = nil
			local row = record_ep_draw(pool, seed, "debug_force")
			dbg.last_draw_token = row.token
			local st = state()
			if st.phase == "searching" or st.phase == "idle" then
				enter_reserved(st, row)
			end
			plog("DRAW_RETURN", { result_id = item.entity, pool = pool, pool_name = pool_name(pool), seed = seed, kind = "debug_force" })
			return item.entity
		end
		if not dbg.force_next then return end
		dbg.force_next = false
		local row = record_ep_draw(pool, seed, "debug_force_next")
		dbg.last_draw_token = row.token
		local st = state()
		if st.phase == "searching" or st.phase == "idle" then
			enter_reserved(st, row)
		end
		plog("DRAW_RETURN", { result_id = item.entity, pool = pool, pool_name = pool_name(pool), seed = seed, kind = "debug_force_next" })
		return item.entity
	end,
})

table.insert(item.ToCall, #item.ToCall + 1, {
	CallBack = ModCallbacks.MC_POST_GET_COLLECTIBLE,
	params = nil,
	Function = function(_, selected, pool, decrease, seed)
		plog("DRAW_POST", {
			selected = selected,
			result_id = selected,
			pool = pool,
			pool_name = pool_name(pool),
			decrease = decrease == true,
			seed = seed,
		})
		if decrease ~= true then
			return
		end
		if selected == item.entity then
			local st = state()
			local already = false
			for i = #pending_draws, 1, -1 do
				local row = pending_draws[i]
				if row and not row.claimed and row.pool == pool and row.seed == seed
					and (Game():GetFrameCount() - (row.frame or 0)) <= 2
				then
					already = true
					if st.phase == "searching" then
						enter_reserved(st, row)
					end
					break
				end
			end
			if not already then
				local row = record_ep_draw(pool, seed, "natural")
				if st.phase == "searching" then
					enter_reserved(st, row)
				end
			end
			return
		end
		local hijack = try_search_hijack(selected, pool, decrease, seed)
		if hijack then
			return hijack
		end
	end,
})

table.insert(item.ToCall, #item.ToCall + 1, {
	CallBack = ModCallbacks.MC_POST_PICKUP_INIT,
	params = PickupVariant.PICKUP_COLLECTIBLE,
	Function = function(_, pickup)
		if (pickup.SubType or 0) ~= item.entity then return end
		plog("PICKUP_INIT", entity_probe_fields(pickup))
		bind_ep_appearance(pickup)
	end,
})

table.insert(item.myToCall, #item.myToCall + 1, {
	CallBack = enums.Callbacks.POST_PEDESTAL_ENCOUNTER,
	params = nil,
	Function = function(_, event)
		local pickup = event and event.pickup
		if not pickup or not pickup:Exists() then return end
		if (event.subtype or pickup.SubType) ~= item.entity then return end
		plog("ENCOUNTER", merge_fields(entity_probe_fields(pickup), {
			generation_id = event.generation_id,
		}))
		try_offer_escape(pickup, "encounter")
	end,
})

morph_txn.register(item.own_key, {
	priority = -20,
	match_pre = function(pickup)
		return pickup
			and pickup.Type == EntityType.ENTITY_PICKUP
			and pickup.Variant == PickupVariant.PICKUP_COLLECTIBLE
	end,
	capture = function(pickup)
		if not pickup then return nil end
		local escaping = is_escaping_pickup(pickup)
		local was_ep = (pickup.SubType or 0) == item.entity
		local snap = {
			was_ep = was_ep,
			escaping = escaping,
			source_pool = get_source_pool(pickup),
			delivery = pickup:GetData()[DATA_DELIVERY],
			generation_id = generation_id_of(pickup),
			sess = escaping and pickup:GetData()[DATA_ESCAPE] or nil,
		}
		plog("MORPH_PRE", merge_fields(entity_probe_fields(pickup), {
			was_ep = was_ep,
			escaping = escaping,
			session_id = snap.sess and snap.sess.session_id or nil,
		}))
		return snap
	end,
	on_post = function(txn)
		-- Morph holder fields: target + source_snapshot (not pickup/payload).
		local pickup = txn and txn.target
		if not pickup or not pickup:Exists() then return end
		local snap = txn.source_snapshot
		local now_ep = (pickup.SubType or 0) == item.entity
		plog("MORPH_POST", merge_fields(entity_probe_fields(pickup), {
			was_ep = snap and snap.was_ep,
			escaping = snap and snap.escaping,
			before_subtype = snap and snap.sess and nil or (txn.before and txn.before.subtype),
			now_ep = now_ep,
			kind = txn.kind,
			session_id = snap and snap.sess and snap.sess.session_id or nil,
		}))

		if snap and snap.escaping and not now_ep then
			cancel_escape(pickup, "morph_interrupt")
			return
		end

		-- Present EP morphed away (e.g. D6 on 4th appearance): restore Searching.
		if snap and snap.was_ep and not snap.escaping and not now_ep then
			local st = state()
			if st.phase == "present" then
				restore_after_present_lost(st, "present_morphed_away")
			end
			clear_ep_runtime_data(pickup)
			restore_pickup_visual(pickup)
			return
		end

		if now_ep then
			local cur_token = pickup:GetData()[DATA_DELIVERY]
			local cur_source = get_source_pool(pickup)
			local old_token = snap and snap.delivery
			-- Morph order: PRE → GetCollectible → INIT (may CLAIM_SUCCESS) → POST.
			-- Keep a token claimed during this Morph; only clear stale inheritance from the pre-Morph item.
			local keep_fresh_claim = false
			if cur_token ~= nil and cur_source ~= nil then
				if old_token == nil or cur_token ~= old_token then
					keep_fresh_claim = true
				else
					for i = #pending_draws, 1, -1 do
						local row = pending_draws[i]
						if row and row.token == cur_token and row.claimed then
							keep_fresh_claim = true
							break
						end
					end
				end
			end
			if not (snap and snap.was_ep) then
				if keep_fresh_claim then
					-- Drop only show-session leftovers; preserve source/delivery from INIT claim.
					local d = pickup:GetData()
					d[DATA_ESCAPE] = nil
					d[DATA_ESCAPE_STARTED] = nil
					d[DATA_ESCAPE_SESSION] = nil
				else
					clear_ep_runtime_data(pickup)
				end
			end
			-- Claim only when still unbound (do not re-claim an already claimed token).
			if get_source_pool(pickup) == nil then
				claim_draw_for_pickup(pickup, nil)
			end
			-- Present must track the post-Morph generation.
			if get_source_pool(pickup) ~= nil then
				local st = state()
				if st.phase == "reserved" or st.phase == "searching" or st.phase == "idle" or st.phase == "present" then
					set_present_offer(st, pickup, pickup:GetData()[DATA_DELIVERY])
				end
			end
			bind_ep_appearance(pickup)
			try_offer_escape(pickup, "morph_post")
		end
	end,
})

table.insert(item.ToCall, #item.ToCall + 1, {
	CallBack = ModCallbacks.MC_POST_PICKUP_UPDATE,
	params = PickupVariant.PICKUP_COLLECTIBLE,
	Function = function(_, pickup)
		try_resolve_pending_replacement(pickup)
		if (pickup.SubType or 0) ~= item.entity then
			return
		end
		if get_source_pool(pickup) == nil then
			claim_draw_for_pickup(pickup, pickup:GetData()[DATA_DELIVERY])
		end
		if not is_escaping_pickup(pickup) then
			local room = Game():GetRoom()
			local room_frame = room and room:GetFrameCount() or 0
			-- Mid-room backup only (avoid starting under room-transition / pregen).
			if room_frame > 0 then
				local st = state()
				if st.phase == "present"
					and st.escape_count < item.MAX_ESCAPES
					and get_source_pool(pickup) ~= nil
				then
					local gid = generation_id_of(pickup)
					if gid and not st.handled_gens[tostring(gid)] then
						try_offer_escape(pickup, "update_backup")
					end
				end
			end
		end
		tick_escape(pickup)
	end,
})

table.insert(item.ToCall, #item.ToCall + 1, {
	CallBack = ModCallbacks.MC_POST_UPDATE,
	params = nil,
	Function = function()
		process_debug_reset()
		process_debug_spawn()
		tick_reserved_timeout()
		tick_present_loss()
		local st = state()
		local active = st.active_escape
		if active and not active.completed and active.room_key == room_key() then
			local found = false
			for _, ent in ipairs(Isaac.FindByType(EntityType.ENTITY_PICKUP, PickupVariant.PICKUP_COLLECTIBLE, item.entity, false, false)) do
				local pickup = ent:ToPickup()
				local gid = generation_id_of(pickup)
				if gid and tonumber(active.generation_id) == gid then
					found = true
					break
				end
			end
			if not found then
				st.active_escape = nil
				st.show_stage = nil
				st.show_frame = nil
				clear_present(st)
				if (tonumber(st.escape_count) or 0) > 0 then
					st.phase = "searching"
				else
					st.phase = "idle"
				end
				set_fail(st, "escape_orphaned")
			end
		end
	end,
})

table.insert(item.ToCall, #item.ToCall + 1, {
	CallBack = ModCallbacks.MC_PRE_PICKUP_COLLISION,
	params = PickupVariant.PICKUP_COLLECTIBLE,
	Function = function(_, pickup, collider, low)
		if is_escaping_pickup(pickup) then
			return false
		end
	end,
})

table.insert(item.ToCall, #item.ToCall + 1, {
	CallBack = ModCallbacks.MC_POST_PICKUP_RENDER,
	params = PickupVariant.PICKUP_COLLECTIBLE,
	Function = function(_, pickup, offset)
		local sess = pickup:GetData()[DATA_ESCAPE]
		if not sess or sess.completed then return end
		if (pickup.SubType or 0) ~= item.entity then return end
		set_head_visible(pickup, false)
		local sp = ensure_icon_sprite()
		local vis = escape_visual_params(sess.frame or 0, sess.q0_id)
		local stage = vis.stage
		local sid = sess.session_id or pickup:GetData()[DATA_ESCAPE_SESSION]
		local head = pickup:GetSprite() and pickup:GetSprite():GetLayer("head")
		local head_visible = false
		if head and head.IsVisible then
			local ok_vis, vis_flag = pcall(function() return head:IsVisible() end)
			if ok_vis then head_visible = vis_flag == true end
		end
		local icon_ok = sp ~= nil
		local q0_sp = nil
		if vis.q0 and vis.q0.id then
			q0_sp = ensure_q0_icon_sprite(vis.q0.id)
		end
		local prev = last_render_probe
		-- Business stages use ESCAPE_STAGE; RENDER_DRAW only for anomalies.
		local anomaly = nil
		if not icon_ok then
			anomaly = "ep_icon_missing"
		elseif vis.q0 and not q0_sp then
			anomaly = "q0_icon_missing"
		elseif head_visible then
			anomaly = "head_still_visible"
		end
		if anomaly and (not prev or prev.session_id ~= sid or prev.stage ~= stage or prev.anomaly ~= anomaly) then
			last_render_probe = {
				session_id = sid,
				stage = stage,
				icon_ok = icon_ok,
				head_visible = head_visible,
				anomaly = anomaly,
			}
			plog("RENDER_DRAW", merge_fields(entity_probe_fields(pickup), {
				session_id = sid,
				stage_name = stage,
				frame = sess.frame,
				icon_loaded = icon_ok,
				q0_icon_loaded = q0_sp ~= nil,
				has_head_layer = head ~= nil,
				head_visible = head_visible,
				reason = anomaly,
			}))
		elseif not anomaly then
			last_render_probe = {
				session_id = sid,
				stage = stage,
				icon_ok = icon_ok,
				head_visible = head_visible,
				anomaly = nil,
			}
		end

		-- Freeze head-local anchor from escape begin; only recompute entity render base each frame.
		local frozen = load_xy(sess.start_local_anchor)
		if not sess.start_local_anchor then
			-- Legacy / incomplete session: capture once, then freeze.
			frozen = head_local_anchor(pickup)
			sess.start_local_anchor = store_xy(frozen)
			local active = state().active_escape
			if active then
				active.start_local_anchor = sess.start_local_anchor
			end
		end
		local pos = escape_render_pos(pickup, offset, frozen)

		local function draw_sprite(target, dx, dy, alpha, scale, bright)
			if not target then return end
			local b = bright or 0
			target.Color = Color(1, 1, 1, alpha or 1, b, b, b)
			target.Scale = Vector(scale or 1, scale or 1)
			target:Render(Vector(pos.X + (dx or 0), pos.Y + (dy or 0)), Vector.Zero, Vector.Zero)
		end

		if vis.draw_ep_body and sp then
			draw_sprite(sp, 0, -vis.rise, 1, vis.ep_scale, 0)
		end
		if vis.clones and sp then
			for i = 1, #vis.clones do
				local c = vis.clones[i]
				if c.a and c.a > 0.01 then
					draw_sprite(sp, c.dx, c.dy, c.a, c.scale, 0)
				end
			end
		end
		if vis.q0 and q0_sp then
			draw_sprite(q0_sp, 0, vis.q0.dy, vis.q0.a, vis.q0.scale, vis.q0.bright)
		end
	end,
})

local function on_acquired()
	local st = state()
	local from = st.phase
	st.phase = "finished"
	st.active_escape = nil
	st.show_stage = nil
	st.show_frame = nil
	clear_reserved(st)
	clear_present(st)
	log_state_change(from, "finished", "acquired")
	plog("ACQUIRED", { from_phase = from })
end

table.insert(item.myToCall, #item.myToCall + 1, {
	CallBack = enums.Callbacks.POST_GAIN_COLLECTIBLE,
	params = item.entity,
	Function = function(_, player, collid)
		if collid == item.entity then
			on_acquired()
		end
	end,
})

if ModCallbacks.MC_POST_ADD_COLLECTIBLE then
	table.insert(item.ToCall, #item.ToCall + 1, {
		CallBack = ModCallbacks.MC_POST_ADD_COLLECTIBLE,
		params = item.entity,
		Function = function(_, collid)
			if collid == item.entity then
				on_acquired()
			end
		end,
	})
end

table.insert(item.myToCall, #item.myToCall + 1, {
	CallBack = enums.Callbacks.PRE_GAME_STARTED,
	params = nil,
	Function = function(_, continue)
		if not continue then
			save.elses[STATE_KEY] = default_state()
			save.elses[REPLACEMENT_GENS_KEY] = {}
		else
			save.elses[STATE_KEY] = save.elses[STATE_KEY] or default_state()
			save.elses[REPLACEMENT_GENS_KEY] = save.elses[REPLACEMENT_GENS_KEY] or {}
		end
		item[DEBUG_KEY] = {
			force_next = false,
			force_search_hit = false,
			force_draw = nil,
			force_replacement = nil,
			search_chance = nil,
			selected_pool = nil,
			last_spawn_msg = nil,
			last_draw_token = nil,
		}
		pending_draws = {}
		delivery_serial = 0
		debug_spawn_queue = nil
		debug_reset_queued = false
		icon_sprite = nil
		q0_icon_sprite = nil
		q0_icon_id = nil
		last_render_probe = nil
		last_claim_skip = nil
		last_logged_anim_stage = nil
	end,
})

table.insert(item.myToCall, #item.myToCall + 1, {
	CallBack = enums.Callbacks.PRE_NEW_LEVEL,
	params = nil,
	Function = function()
		local st = state()
		plog("NEW_LEVEL", {
			phase = st.phase,
			has_active_escape = st.active_escape ~= nil,
			has_present = st.present ~= nil,
			has_reserved = st.reserved ~= nil,
		})
		if st.phase == "finished" then return end
		-- Cross-floor: previous room offer is unreachable; resume searching.
		if st.phase == "present" then
			restore_after_present_lost(st, "present_unreachable_new_level")
		elseif st.phase == "escaping" or (st.active_escape and not st.active_escape.completed) then
			st.active_escape = nil
			st.show_stage = nil
			st.show_frame = nil
			clear_present(st)
			local from = "escaping"
			if (tonumber(st.escape_count) or 0) > 0 then
				st.phase = "searching"
			else
				st.phase = "idle"
			end
			log_state_change(from, st.phase, "escape_interrupted_new_level")
			set_fail(st, "escape_interrupted_new_level")
		elseif st.phase == "reserved" then
			restore_after_failed_delivery(st, "reserved_unreachable_new_level")
		end
	end,
})

table.insert(item.pre_ToCall, #item.pre_ToCall + 1, {
	CallBack = ModCallbacks.MC_POST_NEW_ROOM,
	params = nil,
	Function = function()
		prune_pending_draws()
		local st = state()
		plog("NEW_ROOM", {
			phase = st.phase,
			has_active_escape = st.active_escape ~= nil,
			has_present = st.present ~= nil,
			has_reserved = st.reserved ~= nil,
			room = room_key(),
		})
		local active = st.active_escape
		if not active or active.completed then return end
		if active.room_key == room_key() then
			local found = false
			for _, ent in ipairs(Isaac.FindByType(EntityType.ENTITY_PICKUP, PickupVariant.PICKUP_COLLECTIBLE, item.entity, false, false)) do
				local pickup = ent:ToPickup()
				local gid = generation_id_of(pickup)
				if gid and tonumber(active.generation_id) == gid then
					found = true
					break
				end
			end
			if not found then
				st.active_escape = nil
				st.show_stage = nil
				st.show_frame = nil
				clear_present(st)
				if (tonumber(st.escape_count) or 0) > 0 then
					st.phase = "searching"
				else
					st.phase = "idle"
				end
				set_fail(st, "escape_interrupted")
			end
		end
	end,
})

-- ---- Debug ----

function item.debug_snapshot()
	local st = state()
	ensure_search_round(st)
	local dbg = debug_state()
	local reserved_pool = st.reserved and st.reserved.pool or nil
	return {
		phase = st.phase,
		escape_count = st.escape_count,
		last_source_pool = st.last_source_pool,
		last_source_name = pool_name(st.last_source_pool),
		guaranteed_pool = st.guaranteed_pool,
		guaranteed_pool_name = pool_name(st.guaranteed_pool),
		checked_pools = checked_pool_list(st),
		last_hit_kind = st.last_hit_kind,
		last_replacement = st.last_replacement,
		reserved_pool = reserved_pool,
		reserved_pool_name = pool_name(reserved_pool),
		reserved = st.reserved,
		show_stage = st.show_stage,
		show_frame = st.show_frame,
		active_escape = st.active_escape,
		present = st.present,
		history = st.history,
		search_log = st.search_log,
		last_search = st.last_search,
		last_search_skip = st.last_search_skip,
		last_fail = st.last_fail,
		last_success = st.last_success,
		force_next = dbg.force_next == true,
		force_search_hit = dbg.force_search_hit == true,
		force_draw = dbg.force_draw,
		force_replacement = dbg.force_replacement,
		search_chance = search_chance(),
		selected_pool = dbg.selected_pool,
		selected_pool_name = pool_name(dbg.selected_pool),
		last_spawn_msg = dbg.last_spawn_msg,
		pending_draws = #pending_draws,
	}
end

local SEARCH_SKIP_HINT = {
	not_searching = "非 Searching 状态",
	non_consuming = "非消耗性抽取",
	unique_override = "Unique override 生效中",
	not_candidate_pool = "非合法候选池",
	same_as_last_source = "与上次逃离的道具池相同，强制命中仍在等待",
	pool_already_checked = "本轮该池已判定失败，不再重掷",
	already_ep = "原始结果已是逃逸进程",
}

local HIT_KIND_HINT = {
	chance = "30%随机",
	guaranteed = "保底",
	forced = "调试强制",
}

local REPLACEMENT_KIND_HINT = {
	source = "当前池",
	treasure_fallback = "宝箱池兜底",
	fixed_fallback = "固定兜底(编号丢失)",
}

function item.debug_status_text()
	local snap = item.debug_snapshot()
	local lines = {}
	lines[#lines + 1] = string.format(
		"State: %s | Escape: %s/%s | Last source: %s",
		tostring(snap.phase):upper(),
		tostring(snap.escape_count),
		tostring(item.MAX_ESCAPES),
		tostring(snap.last_source_name)
	)
	lines[#lines + 1] = string.format(
		"Search chance: %.0f%% | Force next draw: %s | Force search hit waiting: %s",
		(snap.search_chance or 0) * 100,
		snap.force_next and "ON" or "OFF",
		snap.force_search_hit and "WAITING" or "OFF"
	)
	lines[#lines + 1] = string.format(
		"Guaranteed pool: %s | Checked: %s",
		tostring(snap.guaranteed_pool_name),
		(#(snap.checked_pools or {}) > 0) and table.concat(snap.checked_pools, ", ") or "None"
	)
	if snap.last_hit_kind then
		lines[#lines + 1] = "Last hit kind: " .. (HIT_KIND_HINT[snap.last_hit_kind] or tostring(snap.last_hit_kind))
	end
	if snap.last_replacement then
		local r = snap.last_replacement
		lines[#lines + 1] = string.format(
			"Last replacement: %s | id=%s | pool=%s",
			REPLACEMENT_KIND_HINT[r.kind] or tostring(r.kind),
			tostring(r.id),
			tostring(pool_name(r.pool))
		)
	end
	if snap.force_replacement then
		lines[#lines + 1] = "Next replacement test: " .. tostring(snap.force_replacement)
	end
	if snap.reserved then
		lines[#lines + 1] = string.format(
			"Reserved delivery: pool=%s token=%s kind=%s",
			tostring(snap.reserved_pool_name),
			tostring(snap.reserved.token),
			tostring(snap.reserved.kind)
		)
	else
		lines[#lines + 1] = "Reserved delivery: None"
	end
	if snap.present then
		lines[#lines + 1] = string.format(
			"Present offer: gen=%s token=%s room=%s",
			tostring(snap.present.generation_id),
			tostring(snap.present.token),
			tostring(snap.present.room_key)
		)
	else
		lines[#lines + 1] = "Present offer: None"
	end
	if snap.active_escape then
		local a = snap.active_escape
		lines[#lines + 1] = string.format(
			"Active escape: gen=%s q0=%s stage=%s frame=%s/%s",
			tostring(a.generation_id),
			tostring(a.q0_id),
			tostring(snap.show_stage),
			tostring(a.frame),
			tostring(show_total_frames())
		)
	else
		lines[#lines + 1] = "Active escape: None"
	end
	if snap.last_search then
		local s = snap.last_search
		lines[#lines + 1] = string.format(
			"Last search: %s -> %s%s",
			pool_name(s.pool),
			s.hit and "HIT" or "miss",
			s.forced and " (forced)" or ""
		)
	end
	if snap.last_search_skip then
		local sk = snap.last_search_skip
		local hint = SEARCH_SKIP_HINT[sk.reason] or tostring(sk.reason)
		lines[#lines + 1] = string.format(
			"Last search skip: %s | pool=%s%s",
			hint,
			tostring(sk.pool_name or pool_name(sk.pool)),
			(sk.force_armed and " | force仍在等待") or ""
		)
		if sk.reason == "same_as_last_source" and snap.force_search_hit then
			lines[#lines + 1] = "与上次逃离的道具池相同，强制命中仍在等待"
		end
		if sk.reason == "pool_already_checked" and snap.force_search_hit then
			lines[#lines + 1] = "本轮该池已排除，强制命中仍在等待；请换未判定过的池"
		end
	end
	if snap.selected_pool ~= nil
		and snap.last_source_pool ~= nil
		and snap.selected_pool == snap.last_source_pool
	then
		lines[#lines + 1] = "当前道具池不会触发潜伏判定，请选择其他道具池。"
	end
	if snap.selected_pool ~= nil and snap.checked_pools then
		local sel_name = snap.selected_pool_name
		for i = 1, #snap.checked_pools do
			if snap.checked_pools[i] == sel_name then
				lines[#lines + 1] = "当前道具池本轮已排除，连续重掷不会再判定。"
				break
			end
		end
	end
	if snap.last_success then
		local s = snap.last_success
		lines[#lines + 1] = string.format(
			"Last escape ok #%s src=%s q0=%s",
			tostring(s.index),
			pool_name(s.source_pool),
			tostring(s.q0_id)
		)
	end
	if snap.last_fail then
		lines[#lines + 1] = "Last fail: " .. tostring(snap.last_fail.reason)
			.. (snap.last_fail.extra and ("/" .. tostring(snap.last_fail.extra)) or "")
	end
	if snap.last_spawn_msg then
		lines[#lines + 1] = "Last spawn: " .. tostring(snap.last_spawn_msg)
	end
	lines[#lines + 1] = "Selected test pool: " .. tostring(snap.selected_pool_name)
	return table.concat(lines, "\n")
end

function item.debug_force_next_natural()
	debug_state().force_next = true
	return "Escaped Process: next consuming GetCollectible yields this item"
end

function item.debug_force_search_hit()
	debug_state().force_search_hit = true
	plog("FORCE_HIT_ARM", {})
	return "Escaped Process: next valid Searching opportunity will hit"
end

function item.debug_set_search_chance(v)
	local dbg = debug_state()
	if v == nil then
		dbg.search_chance = nil
		return "search chance restored to " .. tostring(item.SEARCH_HIT_CHANCE)
	end
	v = tonumber(v)
	if not v then return "invalid chance" end
	dbg.search_chance = math.max(0, math.min(1, v))
	return "search chance=" .. tostring(dbg.search_chance)
end

function item.debug_clear_force()
	local dbg = debug_state()
	dbg.force_next = false
	dbg.force_search_hit = false
	dbg.force_draw = nil
	dbg.force_replacement = nil
	dbg.last_draw_token = nil
	plog("FORCE_HIT_CLEAR", {})
	return "force flags cleared"
end

function item.debug_force_replacement_skip_source()
	debug_state().force_replacement = "skip_source"
	return "next escape: skip source-pool Q0 (treasure/fixed fallback)"
end

function item.debug_force_replacement_skip_all_pools()
	debug_state().force_replacement = "skip_all_pools"
	return "next escape: skip all pool Q0 (fixed Missing No fallback)"
end

function item.debug_reset_run_state()
	debug_reset_queued = true
	debug_state().last_spawn_msg = "reset queued"
	plog("DEBUG_RESET_QUEUE", {})
	return "Escaped Process reset queued for next UPDATE"
end

function item.debug_set_selected_pool(pool)
	local dbg = debug_state()
	pool = tonumber(pool)
	if pool == nil then return "invalid pool" end
	dbg.selected_pool = pool
	return "selected pool=" .. pool_name(pool)
end

function item.debug_list_spawn_pools()
	return debug_spawn_pools()
end

function item.debug_queue_pool_spawn(pool, force_ep)
	pool = tonumber(pool)
	if pool == nil then
		return false, "invalid pool"
	end
	if not is_candidate_pool(pool) then
		return false, "pool not in candidate list"
	end
	debug_spawn_queue = {
		pool = pool,
		force_ep = force_ep == true,
		reason = force_ep and "debug_force_ep" or "debug_natural_pool",
	}
	local dbg = debug_state()
	dbg.last_spawn_msg = "queued " .. pool_name(pool) .. (force_ep and " (force EP)" or " (natural/search)")
	plog("DEBUG_REQUEST", {
		pool = pool,
		pool_name = pool_name(pool),
		force_ep = force_ep == true,
		msg = dbg.last_spawn_msg,
	})
	return true, dbg.last_spawn_msg
end

function item.debug_queue_treasure_escape()
	return item.debug_queue_pool_spawn(mode_treasure_pool(), true)
end

function item.debug_queue_selected_pool_spawn(force_ep)
	local dbg = debug_state()
	if dbg.selected_pool == nil or not is_candidate_pool(dbg.selected_pool) then
		dbg.selected_pool = mode_treasure_pool()
	end
	return item.debug_queue_pool_spawn(dbg.selected_pool, force_ep == true)
end

-- Held effect (familiar protect). Bridge probe emit into pedestal plog.
do
	local held = require("Qing_Remaster_scripts.items.escaped_process_held")
	held.install(item)
	item._held_probe_bridge = plog
end

-- Dynamic EID footnote on escape-replacement pedestals only (generation-scoped).
if EID and EID.addDescriptionModifier then
	EID:addDescriptionModifier("qing_escaped_process_replacement", function(desc)
		local ent = desc and desc.Entity
		return is_escape_replacement_pedestal(ent)
	end, function(desc)
		local ent = desc and desc.Entity
		if not is_escape_replacement_pedestal(ent) then
			return desc
		end
		local lang = "en_us"
		if EID.getLanguage then
			lang = EID:getLanguage() or lang
		end
		local icon = "{{Collectible" .. tostring(item.entity) .. "}} "
		local line
		if lang == "zh_cn" then
			line = "#" .. icon .. "逃逸进程留下的替代品"
		else
			line = "#" .. icon .. "Left behind by Escaped Process"
		end
		EID:appendToDescription(desc, line)
		return desc
	end)
end

return item
