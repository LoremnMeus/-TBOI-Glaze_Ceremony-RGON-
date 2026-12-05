local g = require("Qing_Remaster_scripts.core.globals")
local save = require("Qing_Remaster_scripts.core.savedata")
local enums = require("Qing_Remaster_scripts.core.enums")
local auxi = require("Qing_Remaster_scripts.auxiliary.functions")
local callback_manager = require("Qing_Remaster_scripts.core.callback_manager")
local input_holder = require("Qing_Remaster_scripts.others.Input_holder")
local delay_buffer = require("Qing_Remaster_scripts.auxiliary.delay_buffer")

local ROOT = "Qing_Remaster_scripts"
local SERVICE_NAME = "Next_level"
local SERVICE_PROTOCOL = 2
local SERVICE_PROVIDER = "Glaze_Ceremony"

local item = {
	pre_ToCall = {},
	ToCall = {},
	post_ToCall = {},
	pre_myToCall = {},
	myToCall = {},
	record_ptr = nil,
	lifecycle_ready = false,
	pending_room = false,
}

local assemble_mod
local function service_assemble()
	if not assemble_mod then assemble_mod = require(ROOT .. ".others.Assemble_holder") end
	return assemble_mod
end

local function owner_impl()
	local ok, asm = pcall(service_assemble)
	if not ok or asm == nil or asm.peek_implementation == nil then return nil end
	return asm.peek_implementation(SERVICE_NAME, SERVICE_PROTOCOL)
end

local function seal_assemble()
	local ok, asm = pcall(service_assemble)
	if ok and asm and asm.seal then asm.seal() end
end

local function dispatch(event, ...)
	local ok, dispatcher = pcall(require, ROOT .. ".core.Callback_dispatcher")
	if ok and dispatcher and dispatcher.dispatch then dispatcher.dispatch(event, ...) end
end

function item._service_is_owner()
	local ok, asm = pcall(service_assemble)
	if not ok or asm == nil or asm.is_owner == nil or asm.has_providers == nil then return true end
	if not asm.has_providers(SERVICE_NAME, SERVICE_PROTOCOL) then return true end
	return asm.is_owner(SERVICE_NAME, SERVICE_PROTOCOL, item) == true
end

function item.is_new_level()
	local level = Game():GetLevel()
	local rooms = level:GetRooms()
	local desc = level:GetCurrentRoomDesc()
	for i = 1, rooms.Size do
		local targ = rooms:Get(i - 1)
		local cnt = 0
		if GetPtrHash(targ) == GetPtrHash(desc) then cnt = 1 end
		if targ.VisitedCount ~= cnt then return false end
	end
	return true
end

local function live_room_args()
	local room = Game():GetRoom()
	local level = Game():GetLevel()
	local desc = level and level.GetCurrentRoomDesc and level:GetCurrentRoomDesc() or nil
	return room, desc
end

function item.request_new_room(room, desc)
	if not item._service_is_owner() then
		local impl = owner_impl()
		if impl and impl ~= item and impl.request_new_room then return impl.request_new_room(room, desc) end
		return
	end
	if item.has_triggered2 ~= nil then return end
	if not item.lifecycle_ready then
		item.pending_room = true
		return
	end
	-- 首房可能早于初始化。此时不保存引擎对象，初始化结束后再读当前房间。
	-- 那一次等待只发生在开局玩家生成前，当前房间就是刚进入的房间。
	if room == nil and desc == nil and REPENTOGON then
		room, desc = live_room_args()
	end
	item.has_triggered2 = true
	item.pending_room = false
	if room == nil and desc == nil then
		dispatch("PRE_NEW_ROOM")
	else
		dispatch("PRE_NEW_ROOM", nil, room, desc)
	end
end

local function identity_api()
	local ok, identity = pcall(require, ROOT .. ".core.Player_identity")
	if ok then return identity end
end

local function open_identity_round()
	local identity = identity_api()
	if identity and identity.begin_load_round then identity.begin_load_round() end
end

local function finish_identity_round()
	local identity = identity_api()
	if identity and identity.finish_load_round then identity.finish_load_round() end
end

local function begin_game(continue)
	seal_assemble()
	open_identity_round()
	dispatch("PRE_PRE_GAME_STARTED", continue)
	finish_identity_round()
	dispatch("PRE_GAME_STARTED", continue)
	dispatch("POST_PRE_GAME_STARTED", continue)
	item.lifecycle_ready = true
	if item.pending_room then item.request_new_room() end
end

table.insert(item.pre_myToCall,#item.pre_myToCall + 1,{CallBack = enums.Callbacks.PRE_NEW_ROOM, params = nil,
Function = function(_)
	if not item._service_is_owner() then return end
	local level = Game():GetLevel()
	if not item.should_not_trigger and not item.has_triggered and item.is_new_level() then
		dispatch("PRE_PRE_NEW_LEVEL", item.now_level)
		item.has_triggered = true
	end
	item.now_level = level:GetStage()
end,
})

table.insert(item.post_ToCall,#item.post_ToCall + 1,{CallBack = ModCallbacks.MC_USE_ITEM, params = CollectibleType.COLLECTIBLE_GLOWING_HOUR_GLASS,
Function = function(_, coll, rng, player, flags, slot, data)
	if not item._service_is_owner() then return end
	item.should_not_trigger = true
end,
})

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_POST_NEW_LEVEL, params = nil,
Function = function(_)
	if not item._service_is_owner() then return end
	if item.has_triggered == nil and not item.should_not_trigger then
		dispatch("PRE_NEW_LEVEL", item.now_level)
	end
	item.has_triggered = nil
end,
})

table.insert(item.myToCall,#item.myToCall + 1,{CallBack = enums.Callbacks.PRE_GAME_STARTED, params = nil,
Function = function(_,continue)
	if not item._service_is_owner() then return end
	if continue then
		item.now_level = Game():GetLevel():GetStage()
		item.should_not_trigger = true
		item.has_triggered = true
	else
		item.now_level = -1
		item.has_triggered = nil
		item.should_not_trigger = nil
	end
end,
})

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_PRE_GAME_EXIT, params = nil,
Function = function(_,shouldsave)
	if not item._service_is_owner() then return end
	if save.should_load2 ~= true then
		item.renewer = nil
		item.lifecycle_ready = false
		item.pending_room = false
	end
end,
})

table.insert(item.pre_ToCall,#item.pre_ToCall + 1,{CallBack = ModCallbacks.MC_POST_PLAYER_INIT, params = nil,
priority = -10000000,
Function = function(_,player)
	if not item._service_is_owner() then return end
	local TotPlayers = #Isaac.FindByType(EntityType.ENTITY_PLAYER)
	if TotPlayers == 0 and item.renewer ~= true then
		local continue = true
		if Game():GetFrameCount() == 0 then continue = false end
		begin_game(continue)
		item.renewer = true
	end
end,
})

table.insert(item.pre_ToCall,#item.pre_ToCall + 1,{CallBack = ModCallbacks.MC_POST_NEW_ROOM, params = nil,
Function = function(_,ent)
	if not item._service_is_owner() then return end
	if not REPENTOGON then item.request_new_room() end
	if item.has_triggered2 then item.has_triggered2 = nil end
	if not item.should_not_trigger and item.has_triggered and item.is_new_level() then
		dispatch("PRE_NEW_LEVEL", item.now_level)
		item.has_triggered = true
	end
	item.should_not_trigger = nil
end,
})

table.insert(item.pre_ToCall,#item.pre_ToCall + 1,{CallBack = ModCallbacks.MC_PRE_ROOM_ENTITY_SPAWN, params = nil,
Function = function(_,tp,vr,st)
	if not item._service_is_owner() then return end
	if REPENTOGON then return end
	item.request_new_room()
end,
})

table.insert(item.myToCall,#item.myToCall + 1,{CallBack = enums.Callbacks.POST_EVERY_ENTITY_INIT, params = nil,
Function = function(_,ent)
	if not item._service_is_owner() then return end
	if REPENTOGON then return end
	if Game():GetRoom():GetFrameCount() == -1 then item.request_new_room() end
end,
})

if REPENTOGON and ModCallbacks.MC_PRE_NEW_ROOM then
	table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_PRE_NEW_ROOM, params = nil,
	Function = function(_, room, desc)
		if not item._service_is_owner() then return end
		item.request_new_room(room, desc)
	end,
	})
end

function item.Init()
	service_assemble().register({
		name = SERVICE_NAME,
		provider = SERVICE_PROVIDER,
		protocol = SERVICE_PROTOCOL,
		version = {2, 0, 0},
		implementation = item,
		requires = {"request_new_room"},
		compatible = function() return true end,
	})
end

item.Init()

return item
