local g = require("Qing_Remaster_scripts.core.globals")
local save = require("Qing_Remaster_scripts.core.savedata")
local enums = require("Qing_Remaster_scripts.core.enums")
local auxi = require("Qing_Remaster_scripts.auxiliary.functions")
local sound_tracker = require("Qing_Remaster_scripts.auxiliary.sound_tracker")
local delay_buffer = require("Qing_Remaster_scripts.auxiliary.delay_buffer")
local slot_render_holder = require("Qing_Remaster_scripts.callbacks.slot_render_holder")
local gui = require("Qing_Remaster_scripts.auxiliary.gui")
local ui = require("Qing_Remaster_scripts.auxiliary.ui")
local grid_layout = require("Qing_Remaster_scripts.auxiliary.selection_grid_layout")
local selection_holder = require("Qing_Remaster_scripts.others.selection_holder")

local item = {
	ToCall = {},
	myToCall = {},
	post_ToCall = {},
	entity = enums.Items.Core_Brooch,
	own_key = "Item_Core_Brooch_",
	start_pos = Vector(0,-50),
	dir_time_limit = 20,
	maxlimit = 3,
	buffinfo = {
		[1] = {name = "speed",cache = CacheFlag.CACHE_SPEED,
			toget = function(player) return player.MoveSpeed end,mul = 0.6,},
		[2] = {name = "tear",cache = CacheFlag.CACHE_FIREDELAY,
			toget = function(player) return 30 / (player.MaxFireDelay + 1) end,mul = 1.5,},
		[3] = {name = "damage",cache = CacheFlag.CACHE_DAMAGE,
			toget = function(player) return player.Damage end,mul = 3,},
		[4] = {name = "range",cache = CacheFlag.CACHE_RANGE,
			toget = function(player) return player.TearRange end,mul = 4.5 * 40,},
		[5] = {name = "shotspeed",cache = CacheFlag.CACHE_SHOTSPEED,
			toget = function(player) return player.ShotSpeed end,mul = 0.6,},
		[6] = {name = "luck",cache = CacheFlag.CACHE_LUCK,
			toget = function(player) return player.Luck end,mul = 6,},
	},
}

local function get_roots()
	local effect_key = item.own_key .. "effect"
	local buff_key = item.own_key .. "buff"
	local select_key = item.own_key .. "ToSelect"
	local effect = save.elses[effect_key]
	if type(effect) ~= "table" then
		effect = {}
		save.elses[effect_key] = effect
	end
	local buff = save.elses[buff_key]
	if type(buff) ~= "table" then
		buff = {}
		save.elses[buff_key] = buff
	end
	local select_state = save.elses[select_key]
	if type(select_state) ~= "table" then
		select_state = {}
		save.elses[select_key] = select_state
	end
	return effect, buff, select_state
end

local function get_player_state(player)
	local idx = player and player.GetData and player:GetData().__Index
	if idx == nil then return nil end
	local effect, buff, select_state = get_roots()
	if type(buff[idx]) ~= "table" then
		buff[idx] = {}
	end
	return {
		idx = idx,
		effect = effect,
		buff_root = buff,
		buff = buff[idx],
		select_root = select_state,
	}
end

table.insert(item.myToCall,#item.myToCall + 1,{CallBack = enums.Callbacks.PRE_GAME_STARTED, params = nil,
Function = function(_,continue)
	if not continue then
		save.elses[item.own_key.."effect"] = {}
	end
	get_roots()
end,
})

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_USE_ITEM, params = item.entity,
Function = function(_,colid,rng,player,useFlags,activeSlot,customVarData)
	local ret = true
	local d = player:GetData()
	if useFlags & UseFlag.USE_CARBATTERY == UseFlag.USE_CARBATTERY then
	else
		if d[item.own_key.."effect"] then
			d[item.own_key.."effect"] = nil
			player:AnimateCollectible(item.entity,"HideItem","PlayerPickup")
			selection_holder.remove_select(player,item.own_key)
		else d[item.own_key.."lift"] = {} d[item.own_key.."effect"] = {} item.last_open_dir = 9 end
		local st = get_player_state(player)
		if not st then return {Discharge = false} end
		local selected = st.select_root[st.idx]
		if selected == nil then
			selected = item.makechoice(player)
			st.select_root[st.idx] = selected
		end
		return {Discharge = false}
	end
	return ret
end,
})

function item.makechoice(player)
	local rng = player:GetCollectibleRNG(item.entity)
	local tbl = auxi.randomTable({1,2,3,4,5,6,},rng)
	return tbl
end

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_POST_PLAYER_RENDER, params = nil,
Function = function(_,player,offset)
	local room = Game():GetRoom()
	local s = player:GetSprite()
	local d = player:GetData()
	if (Game():GetRoom():GetRenderMode() ~= RenderMode.RENDER_WATER_REFLECT) then
		if d[item.own_key.."effect"] and player:IsHoldingItem() then
			if selection_holder.check_select(player,item.own_key) then
				--render_selector(player)
				local st = get_player_state(player)
				if not st then return end
				local selected = st.select_root[st.idx]
				if selected == nil then
					selected = item.makechoice(player)
					st.select_root[st.idx] = selected
				end
				local preferred = Isaac.WorldToScreen(player.Position) + item.start_pos - Vector(((item.maxlimit - 1) / 2) * 34, 0)
				local row = grid_layout.fit_horizontal_row({
					count = item.maxlimit,
					preferred_first = preferred,
				})
				local scale = row.scale or 1
				for i = 1,item.maxlimit do
					local info = item.buffinfo[selected[i] or 1]
					local s = grid_layout.make_icon_sprite("gfx/ui/status/"..(info.name)..".png")
					grid_layout.apply_scale(s, scale)
					local stpos = row.positions[i]
					local is_selected = (i - 1) == (d[item.own_key.."effect"].selected or 0)
					if not is_selected then s.Color = Color(1,1,1,1,-0.2,-0.2,-0.2) end
					s:Render(stpos,Vector(0,0),Vector(0,0))
					if is_selected then
						local s2 = grid_layout.make_icon_sprite("gfx/ui/math/catch_mark.png")
						grid_layout.apply_scale(s2, scale)
						s2:Render(stpos,Vector(0,0),Vector(0,0))
					end
				end
			end
		end
	end
end,
})

local function move(player,dir)
	local d = player:GetData()
	local idx = player:GetData().__Index
	if dir == 4 or dir == 6 then d[item.own_key.."effect"].selected = ((d[item.own_key.."effect"].selected or 0) - 1) % item.maxlimit end
	if dir == 5 or dir == 7 then d[item.own_key.."effect"].selected = ((d[item.own_key.."effect"].selected or 0) + 1) % item.maxlimit end
	if dir == 9 then
		local st = get_player_state(player)
		if not st then return 0 end
		local count = (st.effect[st.idx] or 0) + 1
		st.effect[st.idx] = count
		local choices = st.select_root[st.idx]
		for i = 1,item.maxlimit do
			local info = item.buffinfo[(choices and choices[i]) or 1]
			local selected = (i - 1) == (d[item.own_key.."effect"].selected or 0)
			if selected then st.buff[info.name] = (st.buff[info.name] or 0) + item.maxlimit * 0.1
			else st.buff[info.name] = (st.buff[info.name] or 0) - 0.1 end
			player:AddCacheFlags(info.cache)
		end
		player:GetData().should_evaluate_on_update_once = true
		st.select_root[st.idx] = nil
		local slot = auxi.check_slot_with_item(player,item.entity)
		player:UseActiveItem(item.entity,slot >= 0 and UseFlag.USE_OWNED or UseFlag.USE_MIMIC,slot)
		if count >= 10 then
			st.effect[st.idx] = 0
			player:RemoveCollectible(item.entity)
			player:AnimateSad()
			Game():BombExplosionEffects(player.Position,player.Damage * 5,BitSet128(0,0),Color(1,1,1,1,0.3,0,0),player,1,false,false)
			local q = Isaac.Spawn(5,350,enums.Trinkets.Broken_Brooch,player.Position,Vector(0,0),player):ToPickup()		--Game():GetRoom():FindFreePickupSpawnPosition(player.Position,10,true)
			q:Morph(5,350,enums.Trinkets.Broken_Brooch,true,true,true)
			q.Velocity = auxi.RoundVector(q:GetDropRNG(),1,{leg2 = 5,})
			sound_tracker.PlayStackedSound(267,1,1,false,0,2)
		else sound_tracker.PlayStackedSound(268,1,1,false,0,2) end
	end
	return 0
end

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_EVALUATE_CACHE, params = nil,
Function = function(_,player,cacheFlag)
	local st = get_player_state(player)
	if not st then return end
	local buff = st.buff
			if cacheFlag == CacheFlag.CACHE_DAMAGE then
				player.Damage = player.Damage + (buff.damage or 0)
			end
			if cacheFlag == CacheFlag.CACHE_FIREDELAY then
				player.MaxFireDelay = auxi.TearsUp(player.MaxFireDelay,(buff.tear or 0))
			end
			if cacheFlag == CacheFlag.CACHE_RANGE then
				player.TearRange = player.TearRange + (buff.range or 0) * 40 * 2.5
			end
			if cacheFlag == CacheFlag.CACHE_SPEED then
				player.MoveSpeed = player.MoveSpeed + (buff.speed or 0) * 0.5
			end
			if cacheFlag == CacheFlag.CACHE_LUCK then
				player.Luck = player.Luck + (buff.luck or 0) * 5
			end
			if cacheFlag == CacheFlag.CACHE_SHOTSPEED then
				player.ShotSpeed = player.ShotSpeed + (buff.shotspeed or 0)
			end
end,
})

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_INPUT_ACTION, params = nil,
Function = function(_,ent,hook,button)
	if ent ~= nil then
		local player = ent:ToPlayer()
		if player then
			if player:GetData()[item.own_key.."effect"] and selection_holder.check_select(player,item.own_key) then
				for u,i in pairs({4,5,6,7,9,11}) do
					if button == i and (hook == InputHook.IS_ACTION_TRIGGERED or hook == InputHook.IS_ACTION_PRESSED) then
						return false
					end
				end
			end
		end
	end
end,
})

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_POST_PLAYER_UPDATE, params = nil,
Function = function(_,player)
	local d = player:GetData()
	if d[item.own_key.."lift"] and player:IsExtraAnimationFinished() then
		player:AnimateCollectible(item.entity,"LiftItem","PlayerPickup")
		selection_holder.check_and_try_select(player,item.own_key)
		d[item.own_key.."lift"] = nil
		--reflush_selector(player)
	end
	if d[item.own_key.."effect"] and not d[item.own_key.."lift"] then
		if player:IsHoldingItem() == false then	d[item.own_key.."effect"] = nil selection_holder.remove_select(player,item.own_key)	else
			if selection_holder.check_select(player,item.own_key) and Game():IsPaused() == false then
				local dir = nil
				local ctrlid = player.ControllerIndex
				for u,i in pairs({4,5,6,7,9,11}) do if (Input.IsActionTriggered(i,ctrlid) or Input.IsActionPressed(i,ctrlid)) then dir = i end end
				local should_count = false
				if dir then
					if dir == 11 then
						local slot = auxi.check_slot_with_item(player,item.entity)
						player:UseActiveItem(item.entity,slot >= 0 and UseFlag.USE_OWNED or UseFlag.USE_MIMIC,slot)
					end
					if dir == item.last_open_dir then
						item.last_open_dir_counter = (item.last_open_dir_counter or 0) + 1
						if item.last_open_dir_counter > item.dir_time_limit and item.last_open_dir_counter % 8 == 1 then should_count = true end
					else
						item.last_open_dir_counter = 0
						should_count = true
					end
				end
				item.last_open_dir = dir
				if should_count then
					local succ = move(player,dir)
					if succ == -1 then sound_tracker.PlayStackedSound(187,1,1,false,0,2) else
						if dir == 5 or dir == 6 then sound_tracker.PlayStackedSound(195,1,1,false,0,2)
						elseif dir == 4 or dir == 7 then sound_tracker.PlayStackedSound(194,1,1,false,0,2)
						elseif dir == 9 then sound_tracker.PlayStackedSound(285,1,1,false,0,2) end
					end
				end
			end
		end
	end
end,
})

local ffont = Font()
ffont:Load("font/luaminioutlined.fnt")

table.insert(item.myToCall,#item.myToCall + 1,{CallBack = enums.Callbacks.POST_SLOT_RENDER, params = "Active",
Function = function(_,player,tp,cid,slot)
	if cid == item.entity then
		local pos = ui.PlayerActiveUIPos(player,slot,auxi.GetPlayerOrder(player),cid)
		local c = slot_render_holder.get_alpha()
		local col = Color(0.5 * c,c,c,1)
		local st = get_player_state(player)
		local counter = 10 - ((st and st.effect[st.idx]) or 0)
		local str = "*"..tostring(counter)
		gui.draw_ch(pos + Vector(-16,-16),str,1,1,auxi.Color_2_KColor(col),true,ffont)
	end
end,
})

return item
