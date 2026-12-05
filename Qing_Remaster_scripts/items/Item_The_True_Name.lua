local g = require("Qing_Remaster_scripts.core.globals")
local save = require("Qing_Remaster_scripts.core.savedata")
local enums = require("Qing_Remaster_scripts.core.enums")
local auxi = require("Qing_Remaster_scripts.auxiliary.functions")
local sound_tracker = require("Qing_Remaster_scripts.auxiliary.sound_tracker")
local delay_buffer = require("Qing_Remaster_scripts.auxiliary.delay_buffer")
local selection_holder = require("Qing_Remaster_scripts.others.selection_holder")
local Imitate_item_holder = require("Qing_Remaster_scripts.callbacks.imitate_item_holder")
local unique_holder = require("Qing_Remaster_scripts.others.Unique_holder")
local grid_layout = require("Qing_Remaster_scripts.auxiliary.selection_grid_layout")

local item = {
	ToCall = {},
	myToCall = {},
	post_ToCall = {},
	entity = enums.Items.The_True_Name,
	own_key = "Item_TT_Name_",
	start_pos = Vector(0,-50),
	limit = 100,
	page_cols = 10,
	page_rows = 10,
	dir_time_limit = 20,
	-- half-size icons: layout uses 16px visual size; sprite Scale starts at 0.5
	base_icon_scale = 0.5,
}

if true then
	item.Item_list = {}
	local config = Isaac:GetItemConfig()
	local sz = config:GetCollectibles().Size
	for i = 1,sz do
		local col = config:GetCollectible(i)
		if col and (col.Hidden ~= true) and (col.Tags & ItemConfig.TAG_QUEST ~= ItemConfig.TAG_QUEST) then
			table.insert(item.Item_list,#item.Item_list + 1,i)
		end
	end
end

local function page_capacity()
	return item.page_cols * item.page_rows
end

local function page_valid_count(startid)
	local remain = #item.Item_list - startid
	if remain < 0 then remain = 0 end
	return math.min(page_capacity(), remain)
end

local function page_layout(player, startid, local_index, valid_count)
	return grid_layout.compute({
		count = math.max(1, valid_count),
		columns = item.page_cols,
		preferred_anchor = Isaac.WorldToScreen(player.Position) + item.start_pos,
		selected_index = local_index,
		icon_size = 16,
		spacing = 17,
		min_scale = 0.6,
	})
end

local function get_render_sprite(list_index0, scale)
	local ret = grid_layout.make_icon_sprite(nil)
	local config = Isaac:GetItemConfig()
	local id = item.Item_list[list_index0 + 1]
	if id and config:GetCollectible(id) then
		local col = config:GetCollectible(id)
		if id == enums.Items.It_s_a_trick then
			col = config:GetCollectible(save.elses.glazed_trick or 32) or config:GetCollectible(32)
		end
		ret:ReplaceSpritesheet(0, col.GfxFileName)
		ret:LoadGraphics()
	end
	grid_layout.apply_scale(ret, (item.base_icon_scale or 0.5) * (scale or 1))
	return ret
end

local function render_selector(player)
	local d = player:GetData()
	local cnt = page_capacity()
	local counter = d[item.own_key.."counter"] or 0
	local startid = counter - (counter % cnt)
	local valid = page_valid_count(startid)
	if valid <= 0 then return end
	local local_index = counter - startid
	if local_index >= valid then
		local_index = valid - 1
		d[item.own_key.."counter"] = startid + local_index
	end
	local layout = page_layout(player, startid, local_index, valid)
	local scale = layout.scale or 1
	local spr_scale = (item.base_icon_scale or 0.5) * scale
	for i = 0, valid - 1 do
		local tpos = grid_layout.cell_pos(layout, i)
		if tpos then
			local s = get_render_sprite(startid + i, scale)
			s:Render(tpos, Vector(0, 0), Vector(0, 0))
			if counter == startid + i and (d[item.own_key.."tp"] or 0) == 0 then
				local s2 = grid_layout.make_icon_sprite("gfx/ui/math/catch_mark.png")
				grid_layout.apply_scale(s2, spr_scale)
				s2:Render(tpos, Vector(0, 0), Vector(0, 0))
			end
		end
	end
	-- 翻页按钮：贴在已钳制网格的左右
	local mid_y = layout.origin.Y + (math.min(layout.visible_rows, layout.rows) - 1) * layout.spacing * 0.45
	local page_pos = {
		[1] = Vector(layout.origin.X - layout.spacing, mid_y),
		[2] = Vector(layout.origin.X + (layout.columns - 1) * layout.spacing + layout.spacing, mid_y),
	}
	local sheets = {
		[1] = "gfx/ui/math/pre_mark.png",
		[2] = "gfx/ui/math/next_mark.png",
	}
	for i = 1, 2 do
		local tpos = page_pos[i]
		local s = grid_layout.make_icon_sprite(sheets[i])
		grid_layout.apply_scale(s, spr_scale)
		s:Render(tpos, Vector(0, 0), Vector(0, 0))
		if (d[item.own_key.."tp"] or 0) == i then
			local s2 = grid_layout.make_icon_sprite("gfx/ui/math/catch_mark.png")
			grid_layout.apply_scale(s2, spr_scale)
			s2:Render(tpos, Vector(0, 0), Vector(0, 0))
		end
	end
end

local function move(player,dir)
	local cols = item.page_cols
	local rows = item.page_rows
	local cnt = page_capacity()
	local page_span = math.max(cnt, math.ceil(#item.Item_list / cnt) * cnt)
	local d = player:GetData()
	local counter = d[item.own_key.."counter"] or 0
	local local_index = counter % cnt
	local startid = counter - local_index
	local valid = page_valid_count(startid)
	if valid <= 0 then return 0 end
	if local_index >= valid then
		local_index = valid - 1
	end
	local layout = page_layout(player, startid, local_index, valid)
	local x = local_index % cols
	local y = math.floor(local_index / cols)
	if (d[item.own_key.."tp"] or 0) == 0 then
		if dir == 4 then
			if x == 0 then d[item.own_key.."tp"] = 1
			else
				local_index = grid_layout.move_index(layout, local_index, 4, valid)
			end
		elseif dir == 5 then
			local max_x = math.min(cols - 1, valid - 1 - y * cols)
			if x >= max_x then d[item.own_key.."tp"] = 2
			else
				local_index = grid_layout.move_index(layout, local_index, 5, valid)
			end
		elseif dir == 6 or dir == 7 then
			local_index = grid_layout.move_index(layout, local_index, dir, valid)
		elseif dir == 9 then
			local slot = auxi.check_slot_with_item(player,item.entity)
			local adder = false
			if auxi.have_player_has_collectible(CollectibleType.COLLECTIBLE_CHAOS) then
			elseif not auxi.should_do_belial(player) then
				adder = true
				Imitate_item_holder.assign_fake_item(player,CollectibleType.COLLECTIBLE_CHAOS,true)
			end
			local rng = player:GetCollectibleRNG(item.entity)
			local pid = 0
			if auxi.should_do_belial(player) then pid = 3 end
			local colid = auxi.get_item_from_pool(pid,true,rng)
			rng:Next()
			local room = Game():GetRoom()
			if colid == item.Item_list[(d[item.own_key.."counter"] or 0) + 1] then
				player:AnimateHappy()
				unique_holder.with_missing(33, function()
					local q = Isaac.Spawn(5,100,colid,room:FindFreePickupSpawnPosition(player.Position,10,true),Vector(0,0),player):ToPickup()
					auxi.self_morph(q,{5,100,colid,})
					local q2 = Isaac.Spawn(5,100,CollectibleType.COLLECTIBLE_DEATH_CERTIFICATE,room:FindFreePickupSpawnPosition(player.Position,10,true),Vector(0,0),player):ToPickup()
					auxi.self_morph(q2,{5,100,CollectibleType.COLLECTIBLE_DEATH_CERTIFICATE,})
				end)
				if d[item.own_key.."wisp"] then
					d[item.own_key.."wisp"] = nil
					player:AddItemWisp(colid,player.Position,true)
				end
			else
				player:AnimateSad()
				local q = auxi.spawn_item_dust(player,player.Position,colid,nil,Color(0.5,0.5,0.5,1,0.1,0.1,0.1))
				if auxi.should_do_belial(player) then q:GetSprite().Color = Color(0,0,0,1) end
			end
			if adder then Imitate_item_holder.re_assign_fake_item() end
			player:UseActiveItem(item.entity,UseFlag.USE_OWNED,slot)
			player:SetActiveCharge(player:GetBatteryCharge(slot), slot)
		end
	elseif (d[item.own_key.."tp"] or 0) == 1 then
		if dir == 9 then
			startid = (startid + page_span - cnt) % page_span
			valid = page_valid_count(startid)
			local_index = math.min(local_index, math.max(0, valid - 1))
		elseif dir == 4 then
			d[item.own_key.."tp"] = 2
			local_index = math.min(valid - 1, (cols - 1) + y * cols)
		elseif dir == 6 then
			d[item.own_key.."tp"] = 0
			local_index = math.min(valid - 1, 0)
		elseif dir == 7 then
			d[item.own_key.."tp"] = 0
			local_index = math.min(valid - 1, (rows - 1) * cols)
		elseif dir == 5 then
			d[item.own_key.."tp"] = 0
		end
	elseif (d[item.own_key.."tp"] or 0) == 2 then
		if dir == 9 then
			startid = (startid + cnt) % page_span
			valid = page_valid_count(startid)
			local_index = math.min(local_index, math.max(0, valid - 1))
		elseif dir == 5 then
			d[item.own_key.."tp"] = 1
			local_index = math.min(valid - 1, y * cols)
		elseif dir == 6 then
			d[item.own_key.."tp"] = 0
			local_index = math.min(valid - 1, 0)
		elseif dir == 7 then
			d[item.own_key.."tp"] = 0
			local_index = math.min(valid - 1, (rows - 1) * cols)
		elseif dir == 4 then
			d[item.own_key.."tp"] = 0
		end
	end
	if local_index < 0 then local_index = 0 end
	if valid > 0 and local_index >= valid then local_index = valid - 1 end
	d[item.own_key.."counter"] = startid + local_index
	return 0
end

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_USE_ITEM, params = item.entity,
Function = function(_,coltyp,rng,player,useFlags,activeSlot,customVarData)
	if useFlags & UseFlag.USE_CARBATTERY == UseFlag.USE_CARBATTERY then
	else
		local d = player:GetData()
		if d[item.own_key.."effect"] ~= true then
			d[item.own_key.."effect"] = true
			d[item.own_key.."lift"] = true
			item.last_open_dir = 9
			d[item.own_key.."wisp"] = auxi.should_spawn_wisp(player,useFlags)
			return {Discharge = false}
		else
			player:AnimateCollectible(item.entity,"HideItem","PlayerPickup")
			selection_holder.remove_select(player,item.own_key)
			d[item.own_key.."effect"] = false
			d[item.own_key.."wisp"] = nil
			return {Discharge = false}
		end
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
	local ctrlid = player.ControllerIndex
	local d = player:GetData()
	local room = Game():GetRoom()
	if d[item.own_key.."lift"] and player:IsExtraAnimationFinished() then
		player:AnimateCollectible(item.entity,"LiftItem","PlayerPickup")
		selection_holder.check_and_try_select(player,item.own_key)
		d[item.own_key.."lift"] = nil
	end
	if d[item.own_key.."effect"] and not d[item.own_key.."lift"] then
		if player:IsHoldingItem() == false then
			d[item.own_key.."effect"] = false
			selection_holder.remove_select(player,item.own_key)
		else
			if selection_holder.check_select(player,item.own_key) and Game():IsPaused() == false then
				local dir = nil
				for u,i in pairs({4,5,6,7,9,11}) do
					if (Input.IsActionTriggered(i,ctrlid) or Input.IsActionPressed(i,ctrlid)) then dir = i end
				end
				local should_count = false
				if dir then
					if dir == 11 then
						local slot = auxi.check_slot_with_item(player,item.entity)
						player:UseActiveItem(item.entity,UseFlag.USE_OWNED,slot)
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
					if succ == -1 then
						sound_tracker.PlayStackedSound(187,1,1,false,0,2)
					else
						if dir == 5 or dir == 6 then
							sound_tracker.PlayStackedSound(195,1,1,false,0,2)
						elseif dir == 4 or dir == 7 then
							sound_tracker.PlayStackedSound(194,1,1,false,0,2)
						elseif dir == 9 then
							sound_tracker.PlayStackedSound(285,1,1,false,0,2)
						end
					end
				end
			end
		end
	end
end,
})

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_POST_PLAYER_RENDER, params = nil,
Function = function(_,player,offset)
	local room = Game():GetRoom()
	local s = player:GetSprite()
	local d = player:GetData()
	if (Game():GetRoom():GetRenderMode() ~= RenderMode.RENDER_WATER_REFLECT) then
		if d[item.own_key.."effect"] == true and player:IsHoldingItem() then
			if selection_holder.check_select(player,item.own_key) then
				render_selector(player)
			end
		end
	end
end,
})

return item