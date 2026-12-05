-- 共享玩家身份。运行时只有一份身份表，Owner 负责识别和分配。
-- 每个模组都把这份表写入自己的存档。读档时汇总各模组的历史记录，再决定恢复哪一份。
-- 对不上的局内记录可以重新初始化，保存始终允许。

local item = {ToCall = {}}
local ROOT = "Qing_Remaster_scripts"
local SERVICE_NAME = "Player_identity"
local SERVICE_PROTOCOL = 2
local SERVICE_PROVIDER = "Glaze_Ceremony"
local STATE_KEY = "Assemble_player_identity_v2"
local TARGET_ID = 508

item.Forgot = {
	[PlayerType.PLAYER_THEFORGOTTEN] = true,
	[PlayerType.PLAYER_THESOUL] = true,
}
item.Lazarus = {
	[PlayerType.PLAYER_LAZARUS_B] = 29,
	[PlayerType.PLAYER_LAZARUS2_B] = 38,
}

local function state()
	local s = rawget(_G, STATE_KEY)
	if type(s) ~= "table" then
		s = {players = {}, lazarus_player = nil, snapshots = {}}
		rawset(_G, STATE_KEY, s)
	end
	s.players = s.players or {}
	s.snapshots = s.snapshots or {}
	return s
end

local auxi, globals_mod, assemble_mod
local function get_auxi()
	if not auxi then auxi = require(ROOT .. ".auxiliary.functions") end
	return auxi
end
local function get_globals()
	if not globals_mod then globals_mod = require(ROOT .. ".core.globals") end
	return globals_mod
end
local function service_assemble()
	if not assemble_mod then assemble_mod = require(ROOT .. ".others.Assemble_holder") end
	return assemble_mod
end

function item._service_is_owner()
	local ok, asm = pcall(service_assemble)
	if not ok or asm == nil or asm.is_owner == nil or asm.has_providers == nil then return true end
	if not asm.has_providers(SERVICE_NAME, SERVICE_PROTOCOL) then return true end
	return asm.is_owner(SERVICE_NAME, SERVICE_PROTOCOL, item) == true
end

local function owner_impl()
	local ok, asm = pcall(service_assemble)
	if not ok or asm == nil then return nil end
	if asm.peek_implementation then return asm.peek_implementation(SERVICE_NAME, SERVICE_PROTOCOL) end
	return nil
end

local function forward(method, ...)
	if item._service_is_owner() then return nil, false end
	local impl = owner_impl()
	if impl and impl ~= item and type(impl[method]) == "function" then
		return impl[method](...), true
	end
	return nil, false
end

function item.players()
	return state().players
end

function item.provider()
	return SERVICE_PROVIDER
end

function item.replace_players(list)
	local players = state().players
	for k in pairs(players) do players[k] = nil end
	for i, row in ipairs(list or {}) do
		players[i] = row
	end
	state().lazarus_player = nil
end

function item.note_snapshot(provider, list)
	state().snapshots[tostring(provider or SERVICE_PROVIDER)] = list
end

local function meta_same(a, b)
	a, b = a or {}, b or {}
	return a.Seed == b.Seed and a.PlayerType == b.PlayerType and a.Index == b.Index
		and a.FoundSoul == b.FoundSoul and a.shared == b.shared
end

function item.snapshot_matches(provider)
	local saved = state().snapshots[tostring(provider or SERVICE_PROVIDER)]
	if type(saved) ~= "table" then return true end
	local players = state().players
	if #saved ~= #players then return false end
	for i, row in ipairs(saved) do
		local cur = players[i]
		if cur == nil or row.__INDEX ~= cur.__INDEX or not meta_same(row.__META, cur.__META) then
			return false
		end
	end
	return true
end

local function identity_signature(list)
	if type(list) ~= "table" then return "" end
	local parts = {}
	for i, row in ipairs(list) do
		local meta = type(row) == "table" and row.__META or nil
		meta = type(meta) == "table" and meta or {}
		parts[i] = tostring(type(row) == "table" and row.__INDEX or "")
			.. ":" .. tostring(meta.Seed)
			.. ":" .. tostring(meta.PlayerType)
			.. ":" .. tostring(meta.Index)
			.. ":" .. tostring(meta.FoundSoul)
			.. ":" .. tostring(meta.shared)
	end
	return table.concat(parts, "|")
end

function item.begin_load_round()
	local expected = 1
	local ok, asm = pcall(service_assemble)
	if ok and asm and asm.provider_count then
		local count = asm.provider_count(SERVICE_NAME, SERVICE_PROTOCOL)
		if type(count) == "number" and count > 0 then expected = count end
	end
	state().load_round = {expected = expected, got = 0, submissions = {}}
end

function item.load_round_open()
	local round = state().load_round
	return type(round) == "table" and round.resolved ~= true
end

function item.current_start_seed()
	local seeds = Game():GetSeeds()
	if seeds and seeds.GetStartSeed then return seeds:GetStartSeed() end
	return nil
end

-- true：这份记录属于当前局。false：属于另一局。nil：旧档还没有 START_SEED。
-- 已有本局标记时，没有标记的旧档不参与比较。
-- 没有任何本局标记时，旧档仍按原身份规则恢复这一次，保存后会写上 START_SEED。
function item.classify_run_seed(saved_seed)
	local saved = nil
	if type(saved_seed) == "number" then saved = saved_seed
	elseif type(saved_seed) == "string" then saved = tonumber(saved_seed) end
	if saved == nil then return nil end
	local current = item.current_start_seed()
	if current ~= nil and saved == current then return true end
	return false
end

local function resolve_load_round(round)
	round.resolved = true
	local stamped, legacy = {}, {}
	for _, sub in pairs(round.submissions) do
		if sub.continue and type(sub.list) == "table" and #sub.list > 0 then
			if sub.same_run == true then
				stamped[#stamped + 1] = sub
			elseif sub.same_run == nil then
				legacy[#legacy + 1] = sub
			end
		end
	end
	local pool = #stamped > 0 and stamped or legacy
	local chosen = {}
	local chosen_signature = identity_signature(chosen)
	local conflict = false
	if #pool > 0 then
		chosen = pool[1].list
		chosen_signature = identity_signature(chosen)
		for i = 2, #pool do
			if identity_signature(pool[i].list) ~= chosen_signature then
				conflict = true
				break
			end
		end
		if conflict then
			chosen = {}
			chosen_signature = identity_signature(chosen)
		end
	end
	item.replace_players(chosen)
	for provider, sub in pairs(round.submissions) do
		local in_pool = false
		for i = 1, #pool do
			if pool[i] == sub then in_pool = true break end
		end
		local mode = "fresh"
		if sub.continue and sub.same_run == false then
			print("[PlayerIdentity] " .. tostring(provider) .. " run data belongs to a different run. It starts fresh and will save normally.")
		elseif not conflict and sub.continue and #pool == 0 and sub.same_run ~= false then
			mode = "restore"
		elseif not conflict and in_pool and type(sub.list) == "table" and identity_signature(sub.list) == chosen_signature then
			mode = "restore"
		elseif sub.continue and not conflict and sub.same_run == nil and #stamped > 0 then
			print("[PlayerIdentity] " .. tostring(provider) .. " has no run seed, while another mod has this run. Its run data starts fresh and will save normally.")
		elseif sub.continue and not conflict and type(sub.list) == "table" and #sub.list == 0 and #chosen > 0 and sub.same_run ~= false then
			print("[PlayerIdentity] " .. tostring(provider) .. " has no saved player identity for this continue. Its run data starts fresh and will save normally.")
		elseif sub.continue and conflict and in_pool then
			print("[PlayerIdentity] " .. tostring(provider) .. " run data is not applied because its player identity does not match. It starts fresh and will save normally.")
		end
		if type(sub.apply) == "function" then sub.apply(mode) end
	end
	state().load_round = nil
end

function item.finish_load_round()
	local round = state().load_round
	if type(round) ~= "table" or round.resolved == true then
		state().load_round = nil
		return
	end
	resolve_load_round(round)
end

function item.submit_saved_identity(provider, list, continue, apply, same_run)
	local round = state().load_round
	if type(round) ~= "table" or round.resolved == true then
		if type(apply) == "function" then apply(continue == true and "restore" or "fresh") end
		return
	end
	local key = tostring(provider)
	if round.submissions[key] == nil then round.got = round.got + 1 end
	round.submissions[key] = {
		list = type(list) == "table" and list or {},
		continue = continue == true,
		same_run = same_run,
		apply = apply,
	}
	if round.got >= round.expected then resolve_load_round(round) end
end

function item.sanitize_players(players)
	local out = {}
	for i, pData in ipairs(players or {}) do
		local meta = pData.__META or {}
		out[i] = {
			__INDEX = pData.__INDEX,
			__META = {
				Index = meta.Index,
				Seed = meta.Seed,
				PlayerType = meta.PlayerType,
				shared = meta.shared,
				Seeded = meta.Seeded,
				Once_type = meta.Once_type,
				Frame = meta.Frame,
				CIndex = meta.CIndex,
				FoundSoul = meta.FoundSoul == true or nil,
				FoundSoulSeq = meta.FoundSoulSeq,
			},
		}
	end
	return out
end

local function gameplay_active()
	local g = get_globals()
	if type(g.is_gameplay_world_active) == "function" then return g.is_gameplay_world_active() == true end
	return g.Started == true
end

local function publish(event, ...)
	local ok, dispatcher = pcall(require, ROOT .. ".core.Callback_dispatcher")
	if ok and dispatcher and type(dispatcher.work) == "function" then
		dispatcher.work(event, ...)
	end
end

local function probe_notify(event, player, extra)
	-- Observation only: private probes subscribe via Callback_dispatcher.
	-- Assemble/common code must never touch package or Qing-private debug modules.
	local row = type(extra) == "table" and extra or {}
	row.event = tostring(event or "?")
	row.source = "player_identity"
	if player then
		pcall(function()
			row.init_seed = player.InitSeed
			row.controller_index = player.ControllerIndex
			row.player_type = player:GetPlayerType()
			row.persistent_index = player:GetData().__Index
		end)
	end
	publish("PLAYER_IDENTITY_OBSERVE", row, player)
end

local FOUND_SOUL_VARIANT = (PlayerVariant and PlayerVariant.FOUND_SOUL) or 1
local FOUND_SOUL_BABY = (BabySubType and BabySubType.BABY_FOUND_SOUL) or 59

function item.is_found_soul_player(player)
	local forwarded, did = forward("is_found_soul_player", player)
	if did then return forwarded end
	if not player or player.Variant ~= FOUND_SOUL_VARIANT or not player.GetBabySkin then return false end
	local ok, skin = pcall(function() return player:GetBabySkin() end)
	return ok and skin == FOUND_SOUL_BABY
end

local function list_found_soul_slots()
	local slots = {}
	for i, pData in ipairs(item.players()) do
		local meta = pData and pData.__META
		if meta and meta.FoundSoul then
			slots[#slots + 1] = {index = i, seq = tonumber(meta.FoundSoulSeq) or i}
		end
	end
	table.sort(slots, function(a, b)
		if a.seq == b.seq then return a.index < b.index end
		return a.seq < b.seq
	end)
	return slots
end

local function next_found_soul_seq()
	local max_seq = 0
	for _, slot in ipairs(list_found_soul_slots()) do
		if slot.seq > max_seq then max_seq = slot.seq end
	end
	return max_seq + 1
end

local function index_on_field(idx, except_player)
	if not idx then return false end
	local same = get_auxi().check_for_the_same
	for i = 0, Game():GetNumPlayers() - 1 do
		local p = Game():GetPlayer(i)
		if p and p:Exists() and not (except_player and same and same(p, except_player)) then
			if p:GetData().__Index == idx then return true end
		end
	end
	return false
end

local function bind_player(player, idx)
	local pData = item.players()[idx]
	if not pData or not pData.__META then return false end
	local meta = pData.__META
	player:GetData().__Index = idx
	meta.player = player
	meta.Seed = player.InitSeed
	meta.Index = player.ControllerIndex
	meta.CIndex = nil
	meta.PlayerType = player:GetPlayerType()
	meta.Frame = Isaac.GetFrameCount()
	meta.NowFrame = Isaac.GetFrameCount()
	return true
end

function item.get_sub_idx(player)
	local forwarded, did = forward("get_sub_idx", player)
	if did then return forwarded end
	local idx = player:GetData().__Index
	local row = idx and item.players()[idx]
	if row and row.__META and row.__META.shared then return row.__META.shared end
	return idx
end

function item.try_reclaim_found_soul(player, reason)
	local forwarded, did = forward("try_reclaim_found_soul", player, reason)
	if did then return forwarded end
	if not item.is_found_soul_player(player) or player:GetData().__Index ~= nil then return false end
	for _, slot in ipairs(list_found_soul_slots()) do
		if not index_on_field(slot.index, player) and bind_player(player, slot.index) then
			probe_notify("RECONCILIATION", player, {match_method = "found_soul_sequence_reclaim", reason = reason, new_index = slot.index})
			return true
		end
	end
	return false
end

local function sync_found_soul_meta(player, idx)
	local pData = item.players()[idx]
	if not pData or not pData.__META or not pData.__META.FoundSoul then return false end
	if not item.is_found_soul_player(player) then return false end
	local meta = pData.__META
	meta.player = player
	meta.Seed = player.InitSeed
	meta.Index = player.ControllerIndex
	meta.CIndex = nil
	meta.PlayerType = player:GetPlayerType()
	meta.NowFrame = Isaac.GetFrameCount()
	return true
end

function item.add_player(player, tp, opts)
	local forwarded, did = forward("add_player", player, tp, opts)
	if did then return forwarded end
	opts = opts or {}
	local players = item.players()
	local mark_found_soul = opts.found_soul == true or item.is_found_soul_player(player)
	local pData = {
		__INDEX = #players + 1,
		__META = {
			Index = player.ControllerIndex,
			Seed = player.InitSeed,
			Frame = Isaac.GetFrameCount(),
			PlayerType = player:GetPlayerType(),
			player = player,
		},
	}
	if mark_found_soul then
		pData.__META.FoundSoul = true
		pData.__META.FoundSoulSeq = next_found_soul_seq()
	end
	local st = state()
	if st.lazarus_player then
		local prev = players[st.lazarus_player]
		if prev and prev.__META and prev.__META.Frame == Isaac.GetFrameCount() and item.Lazarus[player:GetPlayerType()] then
			prev.__META.shared = #players + 1
			pData.__META.shared = st.lazarus_player
		end
		st.lazarus_player = nil
	elseif item.Lazarus[player:GetPlayerType()] then
		st.lazarus_player = #players + 1
	end
	players[#players + 1] = pData
	player:GetData().__Index = #players
	probe_notify("PLAYER_ID_ALLOCATED", player, {reason = tp, new_index = #players})
	publish("POST_PLAYER_INIT_OVER", player)
	return #players
end

function item.check_p_data(player)
	local forwarded, did = forward("check_p_data", player)
	if did then return forwarded end
	local tp = player:GetPlayerType()
	for i, plyr in ipairs(item.players()) do
		local meta = plyr.__META or {}
		local exact = player.InitSeed == meta.Seed and tp == meta.PlayerType
		local forgot = item.Forgot[tp] and item.Forgot[meta.PlayerType] and meta.Frame == Isaac.GetFrameCount()
		if player.ControllerIndex == meta.Index and (exact or forgot) then
			player:GetData().__Index = i
			meta.player = player
			meta.Seed = player.InitSeed
			meta.CIndex = nil
			meta.PlayerType = tp
			meta.Frame = Isaac.GetFrameCount()
			probe_notify("PLAYER_ID_REUSED", player, {match_method = forgot and "check_p_data_forgot" or "check_p_data", new_index = i})
			return true
		end
	end
	return false
end

function item.check_vague_data(player)
	local forwarded, did = forward("check_vague_data", player)
	if did then return forwarded end
	local tp = player:GetPlayerType()
	local alive = get_auxi().check_all_exists
	local best_fit, best_i
	for i, plyr in ipairs(item.players()) do
		local meta = plyr.__META or {}
		local type_ok = tp == meta.PlayerType or (item.Forgot[tp] and item.Forgot[meta.PlayerType]) or (tp == 0 and meta.Once_type == 0)
		if player.ControllerIndex == meta.Index and type_ok and alive(meta.player) ~= true then
			if best_fit == nil or ((best_fit.NowFrame or 0) > (meta.NowFrame or 0)) then
				best_fit = meta
				best_i = i
			end
		end
	end
	if not best_fit then return false end
	player:GetData().__Index = best_i
	best_fit.Seeded = best_fit.Seed
	best_fit.Seed = player.InitSeed
	best_fit.player = player
	best_fit.PlayerType = tp
	best_fit.Frame = Isaac.GetFrameCount()
	player:GetData()["SaveData_check"] = true
	probe_notify("PLAYER_ID_REUSED", player, {match_method = "check_vague_data", new_index = best_i})
	return true
end

function item.try_find_idx(player, tp)
	local forwarded, did = forward("try_find_idx", player, tp)
	if did then return forwarded end
	if item.check_p_data(player) then return end
	local vague_eligible = Game():GetFrameCount() ~= 0 and not gameplay_active()
	if vague_eligible and item.check_vague_data(player) then return end
	local idx = player:GetData().__Index
	local row = idx and item.players()[idx]
	local row_ok = type(row) == "table" and type(row.__META) == "table" and row.__INDEX == idx
	if idx and row_ok and row.__META.FoundSoul and item.is_found_soul_player(player) then
		sync_found_soul_meta(player, idx)
		return
	end
	if idx ~= nil and not row_ok then
		player:GetData().__Index = nil
	end
	if player:GetData().__Index == nil then
		if item.try_reclaim_found_soul(player, tp) then return end
		item.add_player(player, tp, {found_soul = item.is_found_soul_player(player)})
	end
end

function item.on_player_init(player)
	if not item._service_is_owner() then return end
	item.try_find_idx(player, "Init")
end

function item.on_player_update(player)
	if not item._service_is_owner() then return end
	local players = item.players()
	local idx = player:GetData().__Index
	if item.is_found_soul_player(player) and idx and players[idx] and players[idx].__META and not players[idx].__META.FoundSoul then
		local meta = players[idx].__META
		meta.FoundSoul = true
		meta.FoundSoulSeq = meta.FoundSoulSeq or next_found_soul_seq()
		sync_found_soul_meta(player, idx)
	end
	if idx and players[idx] and players[idx].__INDEX == idx then
		local meta = players[idx].__META
		if meta.Index == player.ControllerIndex and player.InitSeed == meta.Seed then
			local pt = player:GetPlayerType()
			if meta.PlayerType ~= pt then
				local old_type = meta.PlayerType
				if old_type == 0 then meta.Once_type = 0 end
				publish("POST_PLAYER_SHIFT", player, old_type)
				meta.PlayerType = pt
			end
			meta.NowFrame = Isaac.GetFrameCount()
			meta.player = player
			return
		end
		if meta.FoundSoul and item.is_found_soul_player(player) then
			sync_found_soul_meta(player, idx)
			return
		end
	end
	item.try_find_idx(player, "Update")
end

function item.rebind_players()
	local forwarded, did = forward("rebind_players")
	if did then return forwarded end
	for playerNum = 1, Game():GetNumPlayers() do
		local player = Game():GetPlayer(playerNum - 1)
		if not item.check_p_data(player) then item.check_vague_data(player) end
	end
end

function item.recover_cindex(player)
	local forwarded, did = forward("recover_cindex", player)
	if did then return forwarded end
	if not item.tg_player or get_auxi().check_for_the_same(player, item.tg_player) ~= true then return end
	local tp = rawget(_G, "tp")
	for i, plyr in ipairs(item.players()) do
		local meta = plyr.__META or {}
		local cseed = player:GetCollectibleRNG(TARGET_ID):GetSeed()
		if get_auxi().check_all_exists(meta.player) ~= true and player.ControllerIndex == meta.Index and meta.CIndex and meta.CIndex == cseed and tp == meta.PlayerType then
			player:GetData().__Index = i
			meta.player = player
			meta.Seed = player.InitSeed
			meta.CIndex = nil
			meta.Frame = Isaac.GetFrameCount()
			break
		end
	end
end

local SERVICE_REQUIRES = {
	"players", "replace_players", "add_player", "try_find_idx", "get_sub_idx",
}

function item.Init()
	service_assemble().register({
		name = SERVICE_NAME,
		provider = SERVICE_PROVIDER,
		protocol = SERVICE_PROTOCOL,
		version = {2, 0, 0},
		implementation = item,
		requires = SERVICE_REQUIRES,
		compatible = function() return true end,
	})
end

item.Init()

return item
