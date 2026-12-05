local g = require("Qing_Remaster_scripts.core.globals")
local save = require("Qing_Remaster_scripts.core.savedata")
local enums = require("Qing_Remaster_scripts.core.enums")
local auxi = require("Qing_Remaster_scripts.auxiliary.functions")
local callback_manager = require("Qing_Remaster_scripts.core.callback_manager")
local input_holder = require("Qing_Remaster_scripts.others.Input_holder")

local item = {
	pre_ToCall = {},
	ToCall = {},
	myToCall = {},
	own_key = "Every_Entity_holder_",
	record_list = {},
	grid_data = {},
}

local ROOT = "Qing_Remaster_scripts"
local SERVICE_NAME = "Every_entity"
local SERVICE_PROTOCOL = 2
local SERVICE_PROVIDER = "Glaze_Ceremony"
local assemble_mod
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
local function emit(event, runner)
	if not item._service_is_owner() then return end
	local ok, dispatcher = pcall(require, ROOT .. ".core.Callback_dispatcher")
	if ok and dispatcher and dispatcher.broadcast then dispatcher.broadcast(event, runner) end
end

table.insert(item.pre_ToCall,#item.pre_ToCall + 1,{CallBack = ModCallbacks.MC_POST_NPC_INIT, params = nil,
Function = function(_,ent)
	if not item._service_is_owner() then return end
	emit("POST_EVERY_ENTITY_INIT",function(funct,params) if params == nil or params == ent.Type then funct(nil,ent) end end)
end,
})

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_NPC_UPDATE, params = nil,
Function = function(_,ent)
	if not item._service_is_owner() then return end
	emit("POST_EVERY_ENTITY_UPDATE",function(funct,params) if params == nil or params == ent.Type then funct(nil,ent) end end)
end,
})

table.insert(item.pre_ToCall,#item.pre_ToCall + 1,{CallBack = ModCallbacks.MC_FAMILIAR_INIT, params = nil,
Function = function(_,ent)
	if not item._service_is_owner() then return end
	emit("POST_EVERY_ENTITY_INIT",function(funct,params) if params == nil or params == ent.Type then funct(nil,ent) end end)
end,
})

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_FAMILIAR_UPDATE, params = nil,
Function = function(_,ent)
	if not item._service_is_owner() then return end
	emit("POST_EVERY_ENTITY_UPDATE",function(funct,params) if params == nil or params == ent.Type then funct(nil,ent) end end)
end,
})

table.insert(item.pre_ToCall,#item.pre_ToCall + 1,{CallBack = ModCallbacks.MC_POST_PLAYER_INIT, params = nil,
Function = function(_,ent)
	if not item._service_is_owner() then return end
	emit("POST_EVERY_ENTITY_INIT",function(funct,params) if params == nil or params == ent.Type then funct(nil,ent) end end)
end,
})

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_POST_PLAYER_UPDATE, params = nil,
Function = function(_,ent)
	if not item._service_is_owner() then return end
	emit("POST_EVERY_ENTITY_UPDATE",function(funct,params) if params == nil or params == ent.Type then funct(nil,ent) end end)
end,
})

table.insert(item.pre_ToCall,#item.pre_ToCall + 1,{CallBack = ModCallbacks.MC_POST_TEAR_INIT, params = nil,
Function = function(_,ent)
	if not item._service_is_owner() then return end
	emit("POST_EVERY_ENTITY_INIT",function(funct,params) if params == nil or params == ent.Type then funct(nil,ent) end end)
end,
})

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_POST_TEAR_UPDATE, params = nil,
Function = function(_,ent)
	if not item._service_is_owner() then return end
	emit("POST_EVERY_ENTITY_UPDATE",function(funct,params) if params == nil or params == ent.Type then funct(nil,ent) end end)
end,
})

table.insert(item.pre_ToCall,#item.pre_ToCall + 1,{CallBack = ModCallbacks.MC_POST_PROJECTILE_INIT, params = nil,
Function = function(_,ent)
	if not item._service_is_owner() then return end
	emit("POST_EVERY_ENTITY_INIT",function(funct,params) if params == nil or params == ent.Type then funct(nil,ent) end end)
end,
})

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_POST_PROJECTILE_UPDATE, params = nil,
Function = function(_,ent)
	if not item._service_is_owner() then return end
	emit("POST_EVERY_ENTITY_UPDATE",function(funct,params) if params == nil or params == ent.Type then funct(nil,ent) end end)
end,
})

table.insert(item.pre_ToCall,#item.pre_ToCall + 1,{CallBack = ModCallbacks.MC_POST_LASER_INIT, params = nil,
Function = function(_,ent)
	if not item._service_is_owner() then return end
	emit("POST_EVERY_ENTITY_INIT",function(funct,params) if params == nil or params == ent.Type then funct(nil,ent) end end)
end,
})

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_POST_LASER_UPDATE, params = nil,
Function = function(_,ent)
	if not item._service_is_owner() then return end
	emit("POST_EVERY_ENTITY_UPDATE",function(funct,params) if params == nil or params == ent.Type then funct(nil,ent) end end)
end,
})

table.insert(item.pre_ToCall,#item.pre_ToCall + 1,{CallBack = ModCallbacks.MC_POST_KNIFE_INIT, params = nil,
Function = function(_,ent)
	if not item._service_is_owner() then return end
	emit("POST_EVERY_ENTITY_INIT",function(funct,params) if params == nil or params == ent.Type then funct(nil,ent) end end)
end,
})

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_POST_KNIFE_UPDATE, params = nil,
Function = function(_,ent)
	if not item._service_is_owner() then return end
	emit("POST_EVERY_ENTITY_UPDATE",function(funct,params) if params == nil or params == ent.Type then funct(nil,ent) end end)
end,
})

table.insert(item.pre_ToCall,#item.pre_ToCall + 1,{CallBack = ModCallbacks.MC_POST_EFFECT_INIT, params = nil,
Function = function(_,ent)
	if not item._service_is_owner() then return end
	emit("POST_EVERY_ENTITY_INIT",function(funct,params) if params == nil or params == ent.Type then funct(nil,ent) end end)
end,
})

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_POST_EFFECT_UPDATE, params = nil,
Function = function(_,ent)
	if not item._service_is_owner() then return end
	emit("POST_EVERY_ENTITY_UPDATE",function(funct,params) if params == nil or params == ent.Type then funct(nil,ent) end end)
end,
})

table.insert(item.pre_ToCall,#item.pre_ToCall + 1,{CallBack = ModCallbacks.MC_POST_BOMB_INIT, params = nil,
Function = function(_,ent)
	if not item._service_is_owner() then return end
	emit("POST_EVERY_ENTITY_INIT",function(funct,params) if params == nil or params == ent.Type then funct(nil,ent) end end)
end,
})

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_POST_BOMB_UPDATE, params = nil,
Function = function(_,ent)
	if not item._service_is_owner() then return end
	emit("POST_EVERY_ENTITY_UPDATE",function(funct,params) if params == nil or params == ent.Type then funct(nil,ent) end end)
end,
})

table.insert(item.pre_ToCall,#item.pre_ToCall + 1,{CallBack = ModCallbacks.MC_POST_PICKUP_INIT, params = nil,
Function = function(_,ent)
	if not item._service_is_owner() then return end
	emit("POST_EVERY_ENTITY_INIT",function(funct,params) if params == nil or params == ent.Type then funct(nil,ent) end end)
	
end,
})

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_POST_PICKUP_UPDATE, params = nil,
Function = function(_,ent)
	if not item._service_is_owner() then return end
	emit("POST_EVERY_ENTITY_UPDATE",function(funct,params) if params == nil or params == ent.Type then funct(nil,ent) end end)
end,
})

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_USE_CARD, params = nil,
Function = function(_)
	if not item._service_is_owner() then return end
	local n_slots = Isaac.FindByType(6, -1, -1, false, false)
	for u,v in pairs(n_slots) do if v.FrameCount == 0 then item.init_slot(v) end end
end,
})

function item.kill_slot(ent,killer)
	if ent:GetData()[item.own_key.."Killed"] ~= true and ent:Exists() then
		emit("POST_SLOT_KILL",function(funct,params) if params == nil or params == ent.Variant then funct(nil,ent,killer) end end)
		ent:GetData()[item.own_key.."Killed"] = true
	end
end

function item.init_slot(v)
	if not REPENTOGON then emit("POST_SLOT_INIT",function(funct,params) if params == nil or params == v.Variant then funct(nil,v) end end) end
	emit("POST_EVERY_ENTITY_INIT",function(funct,params) if params == nil or params == v.Type then funct(nil,v) end end)
	v:GetData()[item.own_key.."Check"] = true
end

table.insert(item.pre_ToCall,#item.pre_ToCall + 1,{CallBack = ModCallbacks.MC_POST_NEW_ROOM, params = nil,
Function = function(_)
	if not item._service_is_owner() then return end
	local n_slots = Isaac.FindByType(6, -1, -1, false, false)
	for u,v in pairs(n_slots) do
		if not REPENTOGON then emit("POST_SLOT_INIT",function(funct,params) if params == nil or params == v.Variant then funct(nil,v) end end) end
		emit("POST_EVERY_ENTITY_INIT",function(funct,params) if params == nil or params == v.Type then funct(nil,v) end end)
		v:GetData()[item.own_key.."Check"] = true
	end
	if REPENTOGON then
		item.scan_room_grids()
	else
		item.grid_data = {}
	end
end,
})

function item.check_grid_name(gent)
	return gent:GetType() * 10000 + gent:GetVariant()
end

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_POST_UPDATE, params = nil,
Function = function(_)
	if not item._service_is_owner() then return end
	--[[
	for i = #(item.record_list),1,-1 do
		local v = item.record_list[i]
		if auxi.check_all_exists(v) ~= true then table.remove(item.record_list,i) 
		else
		end
	end
	--]]
	
	local n_slots = Isaac.FindByType(6, -1, -1, false, false)
	local explosions = nil
	local mamaMega = nil
	if not REPENTOGON then
		explosions = Isaac.FindByType(EntityType.ENTITY_EFFECT, EffectVariant.BOMB_EXPLOSION)
		mamaMega = Isaac.FindByType(EntityType.ENTITY_EFFECT, EffectVariant.MAMA_MEGA_EXPLOSION)
	end
	for u,v in pairs(n_slots) do
		if v.FrameCount == 1 and v:GetData()[item.own_key.."Check"] ~= true then		 --因效果而生成的在第0帧无法被检测到，所以必须慢一帧
			if not REPENTOGON then emit("POST_SLOT_INIT",function(funct,params) if params == nil or params == v.Variant then funct(nil,v) end end) end
			emit("POST_EVERY_ENTITY_INIT",function(funct,params) if params == nil or params == v.Type then funct(nil,v) end end)
		end
		if not REPENTOGON then emit("POST_SLOT_UPDATE",function(funct,params) if params == nil or params == v.Variant then funct(nil,v) end end) end
		emit("POST_EVERY_ENTITY_UPDATE",function(funct,params) if params == nil or params == v.Type then funct(nil,v) end end)
		if not REPENTOGON then
		local leg = v.Position - v.TargetPosition
		if leg:Length() > 0.0001 and v:GetData()[item.own_key.."Killed"] ~= true then 
			local tg_player = nil
			for playerNum = 1, Game():GetNumPlayers() do
				local player = Game():GetPlayer(playerNum - 1)
				if (tg_player == nil or (player.Position - v.Position):Length() < (tg_player.Position - v.Position):Length()) and (player.Position - v.Position):Length() <= (player.Size + v.Size) then tg_player = player end
			end
			if tg_player then
				if tg_player:GetEffects():HasCollectibleEffect(CollectibleType.COLLECTIBLE_MEGA_MUSH) then item.kill_slot(v,tg_player)
				else emit("POST_SLOT_COLLISION",function(funct,params) if params == nil or params == v.Variant then funct(nil,v,tg_player,nil) end end) end
			end
			if #mamaMega > 0 then item.kill_slot(v,mamaMega[1]) end
			if leg:Length() > 50 then item.kill_slot(v,v) end
		end
		end
	end
	
	if not REPENTOGON then
		for _, splosion in pairs(explosions) do
			local frame = splosion:GetSprite():GetFrame()
			if frame < 3 then
				local size = splosion.SpriteScale.X
				local nearby = Isaac.FindInRadius(splosion.Position, 75 * size)
				for u, v in pairs(nearby) do
					if v.Type == EntityType.ENTITY_SLOT then
						item.kill_slot(v,splosion)
					end
				end
			end
		end
	end
	
	if not REPENTOGON then
		local room = Game():GetRoom()
		local width = room:GetGridWidth()
		local height = room:GetGridHeight()
		for i = 0, width - 1 do
			for j = 0, height - 1 do
				local idx = i + j * width
				local gent = room:GetGridEntity(idx)
				if gent then
					local ok = pcall(function()
						return gent:GetType()
					end)
					if ok then
						if item.grid_data[idx] ~= item.check_grid_name(gent) then
							emit("POST_GRID_INIT",function(funct,params) if params == nil or params == gent:GetType() then funct(nil,idx,gent,item.grid_data[idx] or 0) end end)
							item.grid_data[idx] = item.check_grid_name(gent)
						end
						emit("POST_GRID_UPDATE",function(funct,params) if params == nil or params == gent:GetType() then funct(nil,idx,gent) end end)
					end
				end
			end
		end
	end
end,
})

function item.note_grid(grid, with_update)
	if not grid then return end
	local usable = pcall(function() return grid:GetType() end)
	if not usable then return end
	local idx = -1
	local got, value = pcall(function() return grid:GetGridIndex() end)
	if got and type(value) == "number" then idx = value end
	if idx < 0 then
		got, value = pcall(function() return Game():GetRoom():GetGridIndex(grid.Position) end)
		if got and type(value) == "number" then idx = value end
	end
	if idx < 0 then return end
	local key = grid:GetType() * 10000 + grid:GetVariant()
	if item.grid_data[idx] ~= key then
		local old = item.grid_data[idx] or 0
		emit("POST_GRID_INIT", function(funct, params)
			if params == nil or params == grid:GetType() then funct(nil, idx, grid, old) end
		end)
		item.grid_data[idx] = key
	end
	if with_update then
		emit("POST_GRID_UPDATE", function(funct, params)
			if params == nil or params == grid:GetType() then funct(nil, idx, grid) end
		end)
	end
end

function item.scan_room_grids()
	local room = Game():GetRoom()
	local width = room:GetGridWidth()
	local height = room:GetGridHeight()
	for y = 0, height - 1 do
		for x = 0, width - 1 do
			item.note_grid(room:GetGridEntity(x + y * width), false)
		end
	end
end

if REPENTOGON then
	local function bind_native(callback, fn)
		if callback == nil then return end
		table.insert(item.ToCall, #item.ToCall + 1, {CallBack = callback, params = nil, Function = function(...)
			if not item._service_is_owner() then return end
			return fn(...)
		end})
	end
	bind_native(ModCallbacks.MC_PRE_NEW_ROOM, function()
		item.grid_data = {}
	end)
	bind_native(ModCallbacks.MC_POST_SLOT_INIT, function(_, slot)
		emit("POST_SLOT_INIT", function(funct, params)
			if params == nil or params == slot.Variant then funct(nil, slot) end
		end)
	end)
	bind_native(ModCallbacks.MC_POST_SLOT_UPDATE, function(_, slot)
		emit("POST_SLOT_UPDATE", function(funct, params)
			if params == nil or params == slot.Variant then funct(nil, slot) end
		end)
	end)
	bind_native(ModCallbacks.MC_POST_SLOT_COLLISION, function(_, slot, collider, low)
		emit("POST_SLOT_COLLISION", function(funct, params)
			if params == nil or params == slot.Variant then funct(nil, slot, collider, low) end
		end)
	end)
	bind_native(ModCallbacks.MC_PRE_SLOT_CREATE_EXPLOSION_DROPS, function(_, slot)
		local data = slot:GetData()
		if data[item.own_key.."Killed"] == true then return end
		emit("POST_SLOT_KILL", function(funct, params)
			if params == nil or params == slot.Variant then funct(nil, slot, nil) end
		end)
		data[item.own_key.."Killed"] = true
	end)
	bind_native(ModCallbacks.MC_POST_GRID_ENTITY_SPAWN, function(_, grid)
		item.note_grid(grid, false)
	end)
	local grid_updates = {
		ModCallbacks.MC_POST_GRID_ENTITY_DECORATION_UPDATE,
		ModCallbacks.MC_POST_GRID_ENTITY_DOOR_UPDATE,
		ModCallbacks.MC_POST_GRID_ENTITY_FIRE_UPDATE,
		ModCallbacks.MC_POST_GRID_ENTITY_GRAVITY_UPDATE,
		ModCallbacks.MC_POST_GRID_ENTITY_LOCK_UPDATE,
		ModCallbacks.MC_POST_GRID_ENTITY_PIT_UPDATE,
		ModCallbacks.MC_POST_GRID_ENTITY_POOP_UPDATE,
		ModCallbacks.MC_POST_GRID_ENTITY_PRESSUREPLATE_UPDATE,
		ModCallbacks.MC_POST_GRID_ENTITY_ROCK_UPDATE,
		ModCallbacks.MC_POST_GRID_ENTITY_SPIKES_UPDATE,
		ModCallbacks.MC_POST_GRID_ENTITY_STAIRCASE_UPDATE,
		ModCallbacks.MC_POST_GRID_ENTITY_STATUE_UPDATE,
		ModCallbacks.MC_POST_GRID_ENTITY_TELEPORTER_UPDATE,
		ModCallbacks.MC_POST_GRID_ENTITY_TNT_UPDATE,
		ModCallbacks.MC_POST_GRID_ENTITY_TRAPDOOR_UPDATE,
		ModCallbacks.MC_POST_GRID_ENTITY_WEB_UPDATE,
	}
	for i = 1, #grid_updates do
		bind_native(grid_updates[i], function(_, grid)
			item.note_grid(grid, true)
		end)
	end
end

function item.Init()
	service_assemble().register({
		name = SERVICE_NAME,
		provider = SERVICE_PROVIDER,
		protocol = SERVICE_PROTOCOL,
		version = {2, 0, 0},
		implementation = item,
		requires = {},
		compatible = function() return true end,
	})
end

item.Init()

return item
