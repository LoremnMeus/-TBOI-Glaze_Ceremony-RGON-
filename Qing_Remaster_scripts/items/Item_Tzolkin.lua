local save = require("Qing_Remaster_scripts.core.savedata")
local enums = require("Qing_Remaster_scripts.core.enums")
local auxi = require("Qing_Remaster_scripts.auxiliary.functions")
local sound_tracker = require("Qing_Remaster_scripts.auxiliary.sound_tracker")
local selection_holder = require("Qing_Remaster_scripts.others.selection_holder")
local Imitate_item_holder = require("Qing_Remaster_scripts.callbacks.imitate_item_holder")
local consistance_holder = require("Qing_Remaster_scripts.others.Consistance_holder")
local grid_layout = require("Qing_Remaster_scripts.auxiliary.selection_grid_layout")

local item = {
	pre_ToCall = {},
	ToCall = {},
	myToCall = {},
	post_ToCall = {},
	entity = enums.Items.Tzolkin,
	own_key = "Item_Tzolkin_",
	button_list = {4,5,6,7,9,11},
	dir_time_limit = 20,
	-- 与命运相同：公共布局把 preferred_anchor 当末行中心，整体再上移一行默认间距
	start_pos = Vector(0,-70),
	-- 三选一虚影：玩家距离 / 三角半径各约 1.5 格（60）
	option_spawn_min_dist = 60,
	option_radius = 60,
	option_occupy_dist = 32,
	option_touch_dist = 28,
	phantom_variant = enums.Entities.Tzolkin_Option_Phantom,
	phantom_anm2 = "gfx/005.100_collectible.anm2",
	-- 原版 005.100：Empty=仅底座默认层；Idle 的 head 为道具；body/shadow/altar 为底座
	phantom_item_hide_layers = {"body","shadow","altar"},
	phantom_pedestal_hide_layers = {"head","sparkle","itemshadow"},
	-- Tint 近白 + Colorize 血红（临时道具 / 三选一虚影）
	hud_tint = Color(1,1,1,0.62,0,0,0,2.65,0.65,0.5,1),
	option_key = "tzolkin_option",
	quality_anm2 = "gfx/ui/EID/eid_quality.anm2",
	-- 品质图标相对道具格子中心的偏移（贴图 pivot 在左上）
	quality_icon_offset = Vector(6,6),
}

-- Quality 动画：0-4 = 品质 0-4；5 = 负品质（含 -1）；6 = 5 及以上
local function quality_to_frame(quality)
	local q = tonumber(quality)
	if q == nil then return 5 end
	if q >= 0 and q <= 4 then return math.floor(q) end
	if q < 0 then return 5 end
	return 6
end

local quality_sprite
local function get_quality_sprite()
	if quality_sprite then return quality_sprite end
	quality_sprite = Sprite()
	quality_sprite:Load(item.quality_anm2,true)
	quality_sprite:Play("Quality",true)
	return quality_sprite
end

local function render_quality_icon(pos,quality,scale)
	scale = tonumber(scale) or 1
	local s = get_quality_sprite()
	s:SetFrame("Quality",quality_to_frame(quality))
	s.Scale = Vector(scale, scale)
	s:Render(pos + item.quality_icon_offset * scale,Vector.Zero,Vector.Zero)
	s.Scale = Vector(1, 1)
end

local function layout_for(player)
	local d = player:GetData()
	local list = d[item.own_key.."list"] or {}
	return grid_layout.compute({
		count = #list,
		preferred_anchor = Isaac.WorldToScreen(player.Position) + item.start_pos,
		selected_index = d[item.own_key.."select"] or 0,
	})
end

local assoc_key = item.own_key.."assoc"
local pending_key = item.own_key.."pending_restore"
-- Continue 兼容旧键名 pool_force：现表示「受伤遗失后向新底座追加神历轮换」
local reclaim_cycle_key = item.own_key.."pool_force"
-- 受伤封存标记：进 save.elses，供延迟的 POST_LOSE 幂等跳过；禁止依赖 GetData
local hit_seal_key = item.own_key.."hit_sealed"
local pending_options_key = item.own_key.."pending_options"
local next_group_key = item.own_key.."next_option_group"

local function copy_counts(src)
	local out = {}
	if not src then return out end
	for id,count in pairs(src) do
		local cid = tonumber(id)
		local n = tonumber(count) or 0
		if cid and cid > 0 and n > 0 then out[cid] = n end
	end
	return out
end

local function get_assoc(idx,create)
	save.elses[assoc_key] = save.elses[assoc_key] or {}
	if create then
		save.elses[assoc_key][idx] = save.elses[assoc_key][idx] or {}
	end
	return save.elses[assoc_key][idx]
end

local function add_assoc(idx,collectible,amount)
	amount = amount or 1
	local bag = get_assoc(idx,true)
	bag[collectible] = (bag[collectible] or 0) + amount
end

local function refresh_imitate(player)
	Imitate_item_holder.Evaluate_Imitate_Items(player)
end

function item.get_hud_draw_color(alpha_mul)
	local t = auxi.color2table(item.hud_tint)
	t.A = (alpha_mul or 1) * (t.A or 0.62)
	return auxi.table2color(t)
end

local function get_pending_root(create)
	if create then
		save.elses[pending_options_key] = save.elses[pending_options_key] or {}
	end
	return save.elses[pending_options_key]
end

local function alloc_group_id()
	local n = (tonumber(save.elses[next_group_key]) or 0) + 1
	save.elses[next_group_key] = n
	return n
end

local function current_floor_identity()
	local level = Game():GetLevel()
	local stage = level:GetStage()
	return {
		stage = stage,
		stage_type = level:GetStageType(),
		seed = Game():GetSeeds():GetStageSeed(stage),
	}
end

local function current_room_identity()
	local desc = Game():GetLevel():GetCurrentRoomDesc()
	return {
		safe_index = desc.SafeGridIndex,
		list_index = desc.ListIndex,
		dimension = auxi.GetDimension(desc) or 0,
	}
end

local function group_matches_current(group)
	if not group or not group.choices then return false end
	local floor = current_floor_identity()
	local room = current_room_identity()
	return group.floor_stage == floor.stage
		and group.floor_stage_type == floor.stage_type
		and group.floor_seed == floor.seed
		and group.room_safe_index == room.safe_index
		and group.room_dimension == room.dimension
end

local function is_option_phantom(ent)
	if not ent or not ent:Exists() then return false end
	if ent.Type ~= EntityType.ENTITY_EFFECT then return false end
	if ent.Variant ~= item.phantom_variant then return false end
	return ent:GetData()[item.option_key] == true
end

local function apply_phantom_tint(sprite,alpha_mul)
	if not sprite then return end
	sprite.Color = item.get_hud_draw_color(alpha_mul or 1)
end

local function set_layers_visible(sprite,names,visible)
	if not sprite or not sprite.GetLayer or not names then return end
	for _,name in ipairs(names) do
		local ok,layer = pcall(function()
			return sprite:GetLayer(name)
		end)
		if ok and layer and layer.SetVisible then
			layer:SetVisible(visible)
		end
	end
end

local function load_phantom_item_sprite(sprite,colid)
	sprite:Load(item.phantom_anm2,true)
	if EntityPickup.SetupCollectibleGraphics then
		EntityPickup.SetupCollectibleGraphics(sprite,1,colid,false,1,true)
	else
		local cfg = Isaac.GetItemConfig():GetCollectible(colid)
		if cfg and cfg.GfxFileName and cfg.GfxFileName ~= "" then
			sprite:ReplaceSpritesheet(1,cfg.GfxFileName)
			sprite:LoadGraphics()
		end
	end
	sprite:Play("Idle",true)
	sprite:SetFrame(0)
	-- 道具层留给实体 Sprite；底座由独立 Empty Sprite 绘制
	set_layers_visible(sprite,item.phantom_item_hide_layers,false)
	apply_phantom_tint(sprite,1)
end

local function make_pedestal_sprite()
	local sprite = Sprite()
	sprite:Load(item.phantom_anm2,true)
	-- 原版 Empty：底座默认层，无道具 head 帧
	sprite:Play("Empty",true)
	sprite:SetFrame(0)
	set_layers_visible(sprite,item.phantom_pedestal_hide_layers,false)
	apply_phantom_tint(sprite,1)
	return sprite
end

local function phantom_screen_pos(ent,callback_offset,world)
	local room = Game():GetRoom()
	world = world or (ent.Position + (ent.PositionOffset or Vector.Zero))
	return Isaac.WorldToScreen(world)
		+ (callback_offset or Vector.Zero)
		- room:GetRenderScrollOffset()
		+ (ent.SpriteOffset or Vector.Zero)
end

local function spawn_eid_anchor(pos,colid)
	if not EID or not colid then return nil end
	local q = Isaac.Spawn(1000,enums.Entities.EID_Descriptier,0,pos,Vector(0,0),nil)
	q.Visible = false
	q.Size = 22
	q.EntityCollisionClass = EntityCollisionClass.ENTCOLL_NONE
	q.GridCollisionClass = EntityGridCollisionClass.GRIDCOLL_NONE
	local d = q:GetData()
	d[item.own_key.."eid_anchor"] = true
	local desc = EID:getDescriptionObj(5,100,colid,nil,true)
	if desc then
		d.EID_Description = desc
	end
	return q
end

local function remove_eid_anchor(d)
	if not d then return end
	if auxi.check_all_exists(d[item.own_key.."eid"]) then
		d[item.own_key.."eid"]:Remove()
	end
	d[item.own_key.."eid"] = nil
end

local function remove_phantom(ent,fade)
	if not auxi.check_all_exists(ent) then return end
	local d = ent:GetData()
	if fade then
		d[item.own_key.."fading"] = true
		remove_eid_anchor(d)
		return
	end
	remove_eid_anchor(d)
	ent:Remove()
end

local function find_phantoms_for_group(group_id)
	local out = {}
	if not item.phantom_variant or item.phantom_variant < 0 then return out end
	for _,ent in ipairs(Isaac.FindByType(EntityType.ENTITY_EFFECT,item.phantom_variant,-1,false,false)) do
		if is_option_phantom(ent) then
			local d = ent:GetData()
			if d[item.own_key.."group_id"] == group_id then
				out[#out + 1] = ent
			end
		end
	end
	return out
end

local function find_phantom_for_choice(group_id,choice_index)
	for _,ent in ipairs(find_phantoms_for_group(group_id)) do
		local d = ent:GetData()
		if d[item.own_key.."choice_index"] == choice_index then
			return ent
		end
	end
	return nil
end

local function clear_option_group(group_id,except,fade_others)
	for _,ent in ipairs(find_phantoms_for_group(group_id)) do
		if except and GetPtrHash(ent) == GetPtrHash(except) then
			-- 选中体由调用方自行移除
		elseif fade_others then
			remove_phantom(ent,true)
		else
			remove_phantom(ent,false)
		end
	end
end

local function clear_owner_option_groups(owner_idx)
	local root = get_pending_root(true)
	local remove_ids = {}
	for gid,group in pairs(root) do
		if type(group) == "table" and group.owner_idx == owner_idx then
			remove_ids[#remove_ids + 1] = gid
		end
	end
	for _,gid in ipairs(remove_ids) do
		clear_option_group(gid,nil,false)
		root[gid] = nil
	end
end

local function clear_all_option_groups()
	local root = get_pending_root(true)
	local remove_ids = {}
	for gid,_ in pairs(root) do
		remove_ids[#remove_ids + 1] = gid
	end
	for _,gid in ipairs(remove_ids) do
		clear_option_group(gid,nil,false)
		root[gid] = nil
	end
end

-- LEGACY-SAVE-009: 旧版真实底座三选一（pending_options[idx]={ids,quality,options_index}）不可可靠迁移
local function purge_legacy_option_state()
	local root = get_pending_root(true)
	local drop = {}
	for key,group in pairs(root) do
		if type(group) ~= "table" then
			drop[#drop + 1] = key
		elseif group.ids and not group.choices then
			drop[#drop + 1] = key
		elseif not group.choices or #group.choices == 0 then
			drop[#drop + 1] = key
		end
	end
	for _,key in ipairs(drop) do
		root[key] = nil
	end
	-- 仅清理带卓尔金历 Consistance / Data 标记的旧底座，不碰普通道具
	for _,ent in ipairs(Isaac.FindByType(5,100,-1,false,false)) do
		local pickup = ent:ToPickup()
		if pickup then
			local d = pickup:GetData()
			local info = d._Data and d._Data[item.own_key]
			local marked = d[item.option_key] == true or (info and info.option)
			local held = consistance_holder.try_check_entity(pickup,item.own_key)
			if marked or held then
				consistance_holder.try_remove_entity(pickup,item.own_key)
				pickup:Remove()
			end
		end
	end
end

local function collect_quality_pool(quality,exclude)
	exclude = exclude or {}
	local pool = {}
	local config = Isaac.GetItemConfig()
	local sz = config:GetCollectibles().Size
	for id = 1,sz do
		if not exclude[id] and id ~= item.entity then
			local col = config:GetCollectible(id)
			if col and not col.Hidden
				and (col.Tags & ItemConfig.TAG_QUEST) ~= ItemConfig.TAG_QUEST
				and col.Quality == quality
				and (col.Type == ItemType.ITEM_PASSIVE or col.Type == ItemType.ITEM_FAMILIAR) then
				pool[#pool + 1] = id
			end
		end
	end
	return pool
end

-- 从指定品质池抽满 count；不足时向相邻品质扩张（±1、±2…），再扫常见品质表
local function pick_quality_ids(quality,count,rng,exclude)
	quality = tonumber(quality) or 0
	local out = {}
	local taken = {}
	for id,_ in pairs(exclude or {}) do
		local cid = tonumber(id)
		if cid then taken[cid] = true end
	end

	local function take_from_pool(pool)
		while #out < count and #pool > 0 do
			local idx = rng:RandomInt(#pool) + 1
			local id = pool[idx]
			out[#out + 1] = id
			taken[id] = true
			table.remove(pool,idx)
		end
	end

	local tried = {}
	local function try_quality(q)
		q = tonumber(q)
		if q == nil or tried[q] then return end
		tried[q] = true
		local pool = {}
		for _,id in ipairs(collect_quality_pool(q,taken)) do
			if not taken[id] then pool[#pool + 1] = id end
		end
		take_from_pool(pool)
	end

	try_quality(quality)
	for delta = 1,8 do
		if #out >= count then break end
		try_quality(quality + delta)
		if #out >= count then break end
		try_quality(quality - delta)
	end
	-- 仍不足时扫常见/扩展品质（含模组 -1 / 5）
	for _,q in ipairs({0,1,2,3,4,-1,5,6,-2,7}) do
		if #out >= count then break end
		try_quality(q)
	end
	return out
end

local function collect_occupied_positions(extra)
	local occupied = {}
	local occupy_dist = item.option_occupy_dist or 32
	if extra then
		for _,pos in ipairs(extra) do
			occupied[#occupied + 1] = pos
		end
	end
	if item.phantom_variant and item.phantom_variant >= 0 then
		for _,ent in ipairs(Isaac.FindByType(EntityType.ENTITY_EFFECT,item.phantom_variant,-1,false,false)) do
			if is_option_phantom(ent) then
				occupied[#occupied + 1] = Vector(ent.Position.X,ent.Position.Y)
			end
		end
	end
	for _,ent in ipairs(Isaac.FindByType(5,100,-1,false,false)) do
		occupied[#occupied + 1] = Vector(ent.Position.X,ent.Position.Y)
	end
	return occupied,occupy_dist
end

local function overlaps_occupied(pos,occupied,occupy_dist)
	for _,op in ipairs(occupied) do
		if op:Distance(pos) < occupy_dist then
			return true
		end
	end
	return false
end

local function is_option_spawn_tile(room,pos,player_pos,occupied,occupy_dist)
	if not room:IsPositionInRoom(pos,0) then return false end
	local gi = room:GetGridIndex(pos)
	if gi < 0 then return false end
	if room:GetGridCollision(gi) ~= GridCollisionClass.COLLISION_NONE then return false end
	if room.GetGridPath and room:GetGridPath(gi) >= 900 then return false end
	local min_clear = item.option_spawn_min_dist or 40
	if player_pos and pos:Distance(player_pos) < min_clear then return false end
	if overlaps_occupied(pos,occupied,occupy_dist or (item.option_occupy_dist or 32)) then
		return false
	end
	return true
end

local function build_triangle_positions(center,radius,rotation_deg)
	local positions = {}
	for i = 1,3 do
		local ang = -90 + rotation_deg + (i - 1) * 120
		positions[i] = center + auxi.MakeVector(ang) * radius
	end
	return positions
end

local function triangle_layout_ok(room,positions,player_pos,occupied,occupy_dist)
	for _,pos in ipairs(positions) do
		if not is_option_spawn_tile(room,pos,player_pos,occupied,occupy_dist) then
			return false
		end
	end
	-- 组内自检：三顶点彼此不得过近
	for i = 1,#positions do
		for j = i + 1,#positions do
			if positions[i]:Distance(positions[j]) < occupy_dist then
				return false
			end
		end
	end
	return true
end

local function enumerate_distinct_free_positions(room,player_pos,occupied,occupy_dist,count)
	local candidates = {}
	local width = room:GetGridWidth()
	local height = room:GetGridHeight()
	for y = 0,height - 1 do
		for x = 0,width - 1 do
			local pos = room:GetGridPosition(x + y * width)
			if is_option_spawn_tile(room,pos,player_pos,occupied,occupy_dist) then
				candidates[#candidates + 1] = {
					pos = pos,
					score = pos:Distance(player_pos),
				}
			end
		end
	end
	table.sort(candidates,function(a,b)
		return a.score < b.score
	end)
	local positions = {}
	local reserved = {}
	for _,c in ipairs(candidates) do
		if #positions >= count then break end
		if not overlaps_occupied(c.pos,reserved,occupy_dist) then
			positions[#positions + 1] = c.pos
			reserved[#reserved + 1] = c.pos
		end
	end
	if #positions < count then
		return nil
	end
	return positions
end

-- 优先对称三角：旋转 → 平移 → 扩半径；失败再枚举房间合法空地并去重预留
local function find_triangle_option_positions(room,center,player_pos,count)
	count = count or 3
	local occupied,occupy_dist = collect_occupied_positions(nil)
	local base_r = item.option_radius or 40
	local radii = {
		base_r,
		base_r + 10,
		base_r + 20,
		base_r + 30,
		base_r + 40,
		math.max(40,base_r - 10),
	}
	local shifts = {Vector(0,0)}
	for i = 0,7 do
		shifts[#shifts + 1] = auxi.MakeVector(i * 45) * 40
	end
	if count == 3 then
		for _,shift in ipairs(shifts) do
			local c = center + shift
			for _,radius in ipairs(radii) do
				if radius >= 40 then
					for rot = 0,11 do
						local positions = build_triangle_positions(c,radius,rot * 30)
						if triangle_layout_ok(room,positions,player_pos,occupied,occupy_dist) then
							return positions
						end
					end
				end
			end
		end
	end
	return enumerate_distinct_free_positions(room,player_pos,occupied,occupy_dist,count)
end

local function spawn_option_phantom(player,group,choice_index,choice)
	local pos = Vector(choice.x,choice.y)
	local q = Isaac.Spawn(
		EntityType.ENTITY_EFFECT,
		item.phantom_variant,
		0,
		pos,
		Vector(0,0),
		player
	):ToEffect()
	q.EntityCollisionClass = EntityCollisionClass.ENTCOLL_NONE
	q.GridCollisionClass = EntityGridCollisionClass.GRIDCOLL_NONE
	q.Position = pos
	q.Velocity = Vector(0,0)
	local s = q:GetSprite()
	load_phantom_item_sprite(s,choice.id)
	local d = q:GetData()
	d[item.option_key] = true
	d[item.own_key.."group_id"] = group.group_id
	d[item.own_key.."choice_index"] = choice_index
	d[item.own_key.."colid"] = choice.id
	d[item.own_key.."owner_idx"] = group.owner_idx
	d[item.own_key.."home"] = Vector(pos.X,pos.Y)
	d[item.own_key.."fading"] = false
	d[item.own_key.."pedestal"] = make_pedestal_sprite()
	d.EID_Hide = true
	d[item.own_key.."eid"] = spawn_eid_anchor(pos,choice.id)
	return q
end

local function materialize_option_group(group,player)
	if not group or not group.choices or #group.choices == 0 then return end
	if not group_matches_current(group) then return end
	for i,choice in ipairs(group.choices) do
		if choice and choice.id and choice.x and choice.y then
			if not find_phantom_for_choice(group.group_id,i) then
				spawn_option_phantom(player,group,i,choice)
			end
		end
	end
end

local function plan_option_choices(player,quality,exclude)
	local idx = player:GetData().__Index
	if not idx then return nil end
	if not item.phantom_variant or item.phantom_variant < 0 then return nil end
	local rng = player:GetCollectibleRNG(item.entity)
	local ids = pick_quality_ids(quality,3,rng,exclude)
	if #ids == 0 then return nil end
	local room = Game():GetRoom()
	local positions = find_triangle_option_positions(room,player.Position,player.Position,#ids)
	if not positions or #positions < #ids then
		return nil
	end
	local floor = current_floor_identity()
	local room_id = current_room_identity()
	local choices = {}
	for i,colid in ipairs(ids) do
		local pos = positions[i]
		if not pos or not room:IsPositionInRoom(pos,0) then
			return nil
		end
		choices[i] = {id = colid,x = pos.X,y = pos.Y}
	end
	return {
		owner_idx = idx,
		quality = quality,
		floor = floor,
		room_id = room_id,
		choices = choices,
	}
end

local function commit_option_plan(player,plan)
	if not plan or not plan.choices or #plan.choices == 0 then return false end
	local group_id = alloc_group_id()
	local group = {
		group_id = group_id,
		owner_idx = plan.owner_idx,
		quality = plan.quality,
		floor_stage = plan.floor.stage,
		floor_stage_type = plan.floor.stage_type,
		floor_seed = plan.floor.seed,
		room_safe_index = plan.room_id.safe_index,
		room_list_index = plan.room_id.list_index,
		room_dimension = plan.room_id.dimension,
		choices = plan.choices,
	}
	local root = get_pending_root(true)
	root[group_id] = group
	materialize_option_group(group,player)
	return true
end

local function spawn_option_choices(player,quality,exclude)
	local plan = plan_option_choices(player,quality,exclude)
	if not plan then return false end
	return commit_option_plan(player,plan)
end

local function settle_option_choice(player,ent)
	local d = ent:GetData()
	if d[item.own_key.."settling"] then return end
	local idx = player:GetData().__Index
	local owner_idx = d[item.own_key.."owner_idx"]
	local group_id = d[item.own_key.."group_id"]
	local colid = tonumber(d[item.own_key.."colid"])
	if not idx or owner_idx ~= idx or not group_id or not colid or colid <= 0 then return end
	local root = get_pending_root(true)
	local group = root[group_id]
	if not group or group.owner_idx ~= idx then return end
	d[item.own_key.."settling"] = true
	root[group_id] = nil
	add_assoc(idx,colid,1)
	refresh_imitate(player)
	clear_option_group(group_id,ent,true)
	remove_phantom(ent,false)
	sound_tracker.PlayStackedSound(SoundEffect.SOUND_POWERUP1,1,1,false,0,2)
	player:AnimateCollectible(colid,"Pickup","PlayerPickupSparkle")
	auxi.spawn_item_dust(player,player.Position,colid,item.hud_tint,nil,true)
end

local function makeitemlist(player)
	local d = player:GetData()
	d[item.own_key.."list"] = {}
	local config = Isaac.GetItemConfig()
	local sz = config:GetCollectibles().Size
	for i = 1,sz do
		local col = config:GetCollectible(i)
		if col and not col.Hidden
			and (col.Tags & ItemConfig.TAG_QUEST) ~= ItemConfig.TAG_QUEST
			and i ~= item.entity
			and (col.Type == ItemType.ITEM_PASSIVE or col.Type == ItemType.ITEM_FAMILIAR) then
			local num = player:GetCollectibleNum(i,true)
			if num > 0 then
				if i == enums.Items.It_s_a_trick then
					col = config:GetCollectible(save.elses.glazed_trick or 32) or config:GetCollectible(32)
				end
				if col then
					for _ = 1,num do
						d[item.own_key.."list"][#d[item.own_key.."list"] + 1] = {
							id = i,
							spritename = col.GfxFileName,
							quality = col.Quality or 0,
						}
					end
				end
			end
		end
	end
end

local function render_selector(player)
	local d = player:GetData()
	if d[item.own_key.."list"] == nil then makeitemlist(player) end
	local list = d[item.own_key.."list"]
	local sl = d[item.own_key.."select"] or 0
	-- 无可选道具：单独画一个红叉作视觉反馈，不加入候选列表
	if #list == 0 then
		local layout = grid_layout.compute({
			count = 1,
			preferred_anchor = Isaac.WorldToScreen(player.Position) + item.start_pos,
			selected_index = 0,
		})
		local tpos = grid_layout.cell_pos(layout, 0)
			or (Isaac.WorldToScreen(player.Position) + item.start_pos)
		local s = grid_layout.make_icon_sprite("gfx/ui/math/exclude_mark.png")
		grid_layout.apply_scale(s, layout.scale or 1)
		s:Render(tpos, Vector(0, 0), Vector(0, 0))
		return
	end
	if sl < 0 then sl = 0 end
	if sl >= #list then sl = #list - 1 end
	d[item.own_key.."select"] = sl
	local layout = layout_for(player)
	local scale = layout.scale or 1
	for ii = 1,#list do
		local info = list[ii]
		local tpos = grid_layout.cell_pos(layout, ii - 1)
		if info and info.spritename and tpos then
			local s = grid_layout.make_icon_sprite(info.spritename)
			grid_layout.apply_scale(s, scale)
			s:Render(tpos,Vector(0,0),Vector(0,0))
			-- 框选在道具之上、品质角标之下，避免遮住角标
			if (ii - 1) == sl then
				local s2 = grid_layout.make_icon_sprite("gfx/ui/math/catch_mark.png")
				grid_layout.apply_scale(s2, scale)
				s2:Render(tpos,Vector(0,0),Vector(0,0))
			end
			if info.id and info.id > 0 then
				render_quality_icon(tpos,info.quality,scale)
			end
		end
	end
end

local function move(player,dir)
	local d = player:GetData()
	if d[item.own_key.."list"] == nil then makeitemlist(player) end
	local layout = layout_for(player)
	d[item.own_key.."select"] = grid_layout.move_index(layout, d[item.own_key.."select"] or 0, dir, #d[item.own_key.."list"])
	makeitemlist(player)
	return 0
end

local function close_selector(player,discharge)
	local d = player:GetData()
	d[item.own_key.."effect"] = nil
	d[item.own_key.."lift"] = nil
	selection_holder.remove_select(player,item.own_key)
	if player:IsHoldingItem() then
		player:AnimateCollectible(item.entity,"HideItem","PlayerPickup")
	end
	if discharge then
		local slot = auxi.check_slot_with_item(player,item.entity,true)
		if slot ~= nil and slot >= 0 then
			player:DischargeActiveItem(slot)
		end
	end
end

local function player_holds_tzolkin(player)
	return player and player:GetCollectibleNum(item.entity,true) > 0
end

local function confirm_selection(player)
	local d = player:GetData()
	local idx = d.__Index
	if not idx then return false end
	if d[item.own_key.."list"] == nil then makeitemlist(player) end
	local info = d[item.own_key.."list"][(d[item.own_key.."select"] or 0) + 1]
	if not info or not info.id or info.id <= 0 then
		sound_tracker.PlayStackedSound(187,1,1,false,0,2)
		return false
	end
	local colid = info.id
	if player:GetCollectibleNum(colid,true) <= 0 then
		sound_tracker.PlayStackedSound(187,1,1,false,0,2)
		makeitemlist(player)
		return false
	end
	local cfg = Isaac.GetItemConfig():GetCollectible(colid)
	local quality = (cfg and cfg.Quality) or 0
	-- 先规划三选一位置；失败则不消耗原道具 / 充能
	local plan = plan_option_choices(player,quality,{[colid] = true})
	if not plan then
		sound_tracker.PlayStackedSound(187,1,1,false,0,2)
		return false
	end
	player:RemoveCollectible(colid)
	add_assoc(idx,colid,1)
	refresh_imitate(player)
	if not commit_option_plan(player,plan) then
		-- 理论上 plan 已校验；若提交仍失败则回滚 assoc，避免白丢道具
		local bag = get_assoc(idx,true)
		bag[colid] = (bag[colid] or 1) - 1
		if bag[colid] <= 0 then bag[colid] = nil end
		refresh_imitate(player)
		player:AddCollectible(colid,0,false)
		sound_tracker.PlayStackedSound(187,1,1,false,0,2)
		return false
	end
	sound_tracker.PlayStackedSound(SoundEffect.SOUND_SATAN_BLAST,0.85,1.2,false,0,2)
	auxi.spawn_item_dust(player,player.Position,colid,item.hud_tint,nil,true)
	close_selector(player,true)
	return true
end

local function strip_assoc_temps(player,idx)
	local bag = get_assoc(idx,false)
	if not bag then return end
	-- 清空申报表后 Evaluate 会去掉 imitate
	save.elses[assoc_key][idx] = {}
	refresh_imitate(player)
end

local function merge_counts_into(dest,src)
	dest = dest or {}
	for id,count in pairs(src or {}) do
		local cid = tonumber(id)
		local n = tonumber(count) or 0
		if cid and cid > 0 and n > 0 then
			dest[cid] = (dest[cid] or 0) + n
		end
	end
	return dest
end

local function has_hit_seal(idx)
	local root = save.elses[hit_seal_key]
	return type(root) == "table" and root[idx] == true
end

local function set_hit_seal(idx,enabled)
	save.elses[hit_seal_key] = save.elses[hit_seal_key] or {}
	if enabled then
		save.elses[hit_seal_key][idx] = true
	else
		save.elses[hit_seal_key][idx] = nil
	end
end

-- 将 assoc 并入 pending；空 assoc 不得覆盖已有封存
local function seal_assoc_to_pending(idx)
	save.elses[pending_key] = save.elses[pending_key] or {}
	local bag = copy_counts(get_assoc(idx,false))
	if next(bag) == nil then
		return
	end
	local pending = save.elses[pending_key][idx]
	if type(pending) ~= "table" then
		save.elses[pending_key][idx] = bag
	else
		save.elses[pending_key][idx] = merge_counts_into(pending,bag)
	end
end

local function restore_assoc_from_pending(player,idx)
	save.elses[pending_key] = save.elses[pending_key] or {}
	local pending = save.elses[pending_key][idx]
	if not pending then return end
	-- 并入当前 assoc，避免覆盖期间新积累的生效记录
	local bag = get_assoc(idx,true)
	merge_counts_into(bag,pending)
	save.elses[pending_key][idx] = nil
	set_hit_seal(idx,false)
	refresh_imitate(player)
end

-- 通用失去清理：临时道具、未结算虚影、选择面板。不碰 pending_restore / 回收开关。
local function clear_tzolkin_runtime(player,idx)
	if player and player:GetData()[item.own_key.."effect"] then
		close_selector(player,false)
	end
	strip_assoc_temps(player,idx)
	clear_owner_option_groups(idx)
end

-- 受伤：仍有其他神历 → 只移除一份并保留临时道具；失去最后一份 → 封存并开启回收
local function on_hit_lose(player)
	local idx = player:GetData().__Index
	if not idx then return end
	local held = player:GetCollectibleNum(item.entity,true)
	if held <= 0 then return end

	auxi.spawn_item_dust(player,player.Position,item.entity,nil,nil,true)
	player:AnimateSad()

	if held > 1 then
		player:RemoveCollectible(item.entity)
		return
	end

	seal_assoc_to_pending(idx)
	set_hit_seal(idx,true)
	clear_tzolkin_runtime(player,idx)
	player:RemoveCollectible(item.entity)
	save.elses[reclaim_cycle_key] = true
end

-- 最后一份神历失去后的延迟回调：已受伤封存则幂等跳过；否则按非受伤失去清理
local function on_other_lose_last(player)
	local idx = player:GetData().__Index
	if not idx then return end
	if has_hit_seal(idx) then
		-- 受伤路径已封存；只消费一次性标记，保留 pending_restore / reclaim_cycle
		set_hit_seal(idx,false)
		if player:GetData()[item.own_key.."effect"] then
			close_selector(player,false)
		end
		return
	end
	-- D4 / 献祭 / 替换等：清临时效果、封存与回收
	save.elses[pending_key] = save.elses[pending_key] or {}
	save.elses[pending_key][idx] = nil
	save.elses[reclaim_cycle_key] = nil
	set_hit_seal(idx,false)
	clear_tzolkin_runtime(player,idx)
end

local function pedestal_already_has_tzolkin(pickup)
	if not pickup then return false end
	if pickup.SubType == item.entity then return true end
	if not pickup.GetCollectibleCycle then return false end
	local ok,cycle = pcall(function()
		return pickup:GetCollectibleCycle()
	end)
	if not ok or type(cycle) ~= "table" then return false end
	for _,id in ipairs(cycle) do
		if id == item.entity then return true end
	end
	return false
end

local function try_append_reclaim_cycle(pickup)
	if not save.elses[reclaim_cycle_key] then return end
	if not pickup or not pickup:Exists() then return end
	if pickup.Variant ~= PickupVariant.PICKUP_COLLECTIBLE then return end
	if (tonumber(pickup.SubType) or 0) <= 0 then return end
	if pedestal_already_has_tzolkin(pickup) then return end
	if not pickup.AddCollectibleCycle then return end
	pcall(function()
		pickup:AddCollectibleCycle(item.entity)
	end)
end

table.insert(item.myToCall,#item.myToCall + 1,{CallBack = enums.Callbacks.PRE_GAME_STARTED, params = nil,
Function = function(_,continue)
	if not continue then
		save.elses[assoc_key] = {}
		save.elses[pending_key] = {}
		save.elses[hit_seal_key] = {}
		save.elses[reclaim_cycle_key] = nil
		save.elses[pending_options_key] = {}
		save.elses[next_group_key] = 0
		save.elses.Tzolikn_respawn = nil
		save.elses[item.own_key.."buff"] = nil
	else
		-- LEGACY-SAVE-009：Continue 时丢弃无法定位的旧版三选一记录，并清理旧真实底座
		purge_legacy_option_state()
	end
	save.elses[assoc_key] = save.elses[assoc_key] or {}
	save.elses[pending_key] = save.elses[pending_key] or {}
	save.elses[hit_seal_key] = save.elses[hit_seal_key] or {}
	save.elses[pending_options_key] = save.elses[pending_options_key] or {}
	save.elses[next_group_key] = save.elses[next_group_key] or 0
	save.elses[item.own_key.."last_open_dir"] = {}
	save.elses[item.own_key.."last_open_dir_counter"] = {}
end,
})

table.insert(item.myToCall,#item.myToCall + 1,{CallBack = enums.Callbacks.MC_EVALUATE_IMITATE_ITEM, params = nil,
Function = function(_,player,colid,value)
	if not player_holds_tzolkin(player) then return end
	local idx = player:GetData().__Index
	if not idx then return end
	local bag = get_assoc(idx,false)
	if not bag then return end
	for id,count in pairs(bag) do
		local cid = tonumber(id)
		local n = tonumber(count) or 0
		if cid and n > 0 then value[cid] = (value[cid] or 0) + n end
	end
end,
})

table.insert(item.myToCall,#item.myToCall + 1,{CallBack = enums.Callbacks.POST_LOSE_COLLECTIBLE, params = item.entity,
Function = function(_,player,collid,cnt,curNum)
	-- curNum 是失去前的旧数量，不能当剩余持有数
	if not player then return end
	if player:GetCollectibleNum(item.entity,true) > 0 then
		return
	end
	on_other_lose_last(player)
end,
})

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_USE_ITEM, params = item.entity,
Function = function(_,coltyp,rng,player,flags,slot,vardata)
	if flags & UseFlag.USE_CARBATTERY == UseFlag.USE_CARBATTERY then return end
	local d = player:GetData()
	if d[item.own_key.."effect"] then
		close_selector(player,false)
		return {Discharge = false}
	end
	d[item.own_key.."effect"] = true
	d[item.own_key.."lift"] = true
	d[item.own_key.."select"] = 0
	-- 打开时预置 last_open_dir=射击键，避免举起瞬间仍按着射击被当成确认
	save.elses[item.own_key.."last_open_dir"] = save.elses[item.own_key.."last_open_dir"] or {}
	save.elses[item.own_key.."last_open_dir_counter"] = save.elses[item.own_key.."last_open_dir_counter"] or {}
	save.elses[item.own_key.."last_open_dir"][player.ControllerIndex] = 9
	save.elses[item.own_key.."last_open_dir_counter"][player.ControllerIndex] = 0
	makeitemlist(player)
	return {Discharge = false,ShowAnim = false}
end,
})

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_INPUT_ACTION, params = nil,
Function = function(_,ent,hook,button)
	if not ent then return end
	local player = ent:ToPlayer()
	if not player then return end
	if player:GetData()[item.own_key.."effect"] and selection_holder.check_select(player,item.own_key) then
		for _,i in ipairs(item.button_list) do
			if button == i and (hook == InputHook.IS_ACTION_TRIGGERED or hook == InputHook.IS_ACTION_PRESSED) then
				return false
			end
		end
	end
end,
})

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_POST_PLAYER_UPDATE, params = nil,
Function = function(_,player)
	local d = player:GetData()
	local ctrlid = player.ControllerIndex
	if d[item.own_key.."lift"] and player:IsExtraAnimationFinished() then
		player:AnimateCollectible(item.entity,"LiftItem","PlayerPickup")
		selection_holder.check_and_try_select(player,item.own_key)
		d[item.own_key.."lift"] = nil
		makeitemlist(player)
		d[item.own_key.."select"] = 0
		-- 举起完成时再钉一次，防止 lift 期间 last_open_dir 被清掉
		save.elses[item.own_key.."last_open_dir"][ctrlid] = 9
		save.elses[item.own_key.."last_open_dir_counter"][ctrlid] = 0
	end
	if not d[item.own_key.."effect"] or d[item.own_key.."lift"] then return end
	if not player:IsHoldingItem() then
		d[item.own_key.."effect"] = false
		selection_holder.remove_select(player,item.own_key)
		return
	end
	if not selection_holder.check_select(player,item.own_key) or Game():IsPaused() then return end
	local dir = nil
	for _,i in ipairs(item.button_list) do
		if Input.IsActionTriggered(i,ctrlid) or Input.IsActionPressed(i,ctrlid) then
			dir = i
		end
	end
	local should_count = false
	save.elses[item.own_key.."last_open_dir"] = save.elses[item.own_key.."last_open_dir"] or {}
	save.elses[item.own_key.."last_open_dir_counter"] = save.elses[item.own_key.."last_open_dir_counter"] or {}
	local last = save.elses[item.own_key.."last_open_dir"][ctrlid]
	local counter = save.elses[item.own_key.."last_open_dir_counter"]
	counter[ctrlid] = counter[ctrlid] or 0
	if dir then
		if dir == 11 then
			close_selector(player,false)
			return
		end
		-- 与 Alchemy 相同：同键需超过 dir_time_limit 才连发；换键立刻生效
		if dir == last then
			counter[ctrlid] = counter[ctrlid] + 1
			if counter[ctrlid] > item.dir_time_limit and counter[ctrlid] % 8 == 1 then
				should_count = true
			end
		else
			counter[ctrlid] = 0
			should_count = true
		end
	end
	save.elses[item.own_key.."last_open_dir"][ctrlid] = dir
	if not should_count then return end
	if dir == 9 then
		confirm_selection(player)
		return
	end
	move(player,dir)
	if dir == 5 or dir == 6 then
		sound_tracker.PlayStackedSound(195,1,1,false,0,2)
	elseif dir == 4 or dir == 7 then
		sound_tracker.PlayStackedSound(194,1,1,false,0,2)
	end
end,
})

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_POST_PLAYER_RENDER, params = nil,
Function = function(_,player,offset)
	if Game():GetRoom():GetRenderMode() == RenderMode.RENDER_WATER_REFLECT then return end
	local d = player:GetData()
	if d[item.own_key.."effect"] and player:IsHoldingItem() and selection_holder.check_select(player,item.own_key) then
		render_selector(player)
	end
end,
})

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_POST_EFFECT_UPDATE, params = item.phantom_variant,
Function = function(_,ent)
	if not is_option_phantom(ent) then return end
	local d = ent:GetData()
	local home = d[item.own_key.."home"] or ent.Position
	ent.Position = home
	ent.Velocity = Vector(0,0)
	local s = ent:GetSprite()
	local ped = d[item.own_key.."pedestal"]
	if d[item.own_key.."fading"] then
		remove_eid_anchor(d)
		s.Color = auxi.AddColor(s.Color,Color(1,1,1,0),0.82,0.18)
		if ped then
			ped.Color = auxi.AddColor(ped.Color,Color(1,1,1,0),0.82,0.18)
		end
		if s.Color.A < 0.06 then
			d[item.own_key.."pedestal"] = nil
			ent:Remove()
		end
		return
	end
	if not ped then
		d[item.own_key.."pedestal"] = make_pedestal_sprite()
		ped = d[item.own_key.."pedestal"]
	end
	apply_phantom_tint(s,1)
	apply_phantom_tint(ped,1)
	-- 轻微浮动只作用于道具 Sprite 的 PositionOffset；底座固定在 home
	local bob = math.sin((Game():GetFrameCount() + (d[item.own_key.."choice_index"] or 0) * 17) * 0.12) * 2
	ent.PositionOffset = Vector(0,bob)
	local eid = d[item.own_key.."eid"]
	if auxi.check_all_exists(eid) then
		eid.Position = home
		eid.Velocity = Vector(0,0)
	elseif EID and d[item.own_key.."colid"] then
		d[item.own_key.."eid"] = spawn_eid_anchor(home,d[item.own_key.."colid"])
	end
	local owner_idx = d[item.own_key.."owner_idx"]
	local player = nil
	for i = 0,Game():GetNumPlayers() - 1 do
		local pl = Game():GetPlayer(i)
		if pl and pl:GetData().__Index == owner_idx then
			player = pl
			break
		end
	end
	if not player or not player_holds_tzolkin(player) then return end
	if not player:IsExtraAnimationFinished() then return end
	local dist = (player.Position - home):Length()
	if dist <= (item.option_touch_dist or 28) then
		settle_option_choice(player,ent)
	end
end,
})

-- 底座画在引擎道具层之前，避免盖住悬浮道具
table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_PRE_EFFECT_RENDER, params = item.phantom_variant,
Function = function(_,ent,offset)
	if not is_option_phantom(ent) then return end
	if Game():GetRoom():GetRenderMode() == RenderMode.RENDER_WATER_REFLECT then return end
	local d = ent:GetData()
	local ped = d[item.own_key.."pedestal"]
	if not ped then
		d[item.own_key.."pedestal"] = make_pedestal_sprite()
		ped = d[item.own_key.."pedestal"]
	end
	local home = d[item.own_key.."home"] or ent.Position
	local screen = phantom_screen_pos(ent,offset,home)
	ped:Render(screen,Vector.Zero,Vector.Zero)
end,
})

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_POST_EFFECT_RENDER, params = item.phantom_variant,
Function = function(_,ent,_offset)
	if not is_option_phantom(ent) then return end
	if Game():GetRoom():GetRenderMode() == RenderMode.RENDER_WATER_REFLECT then return end
	local d = ent:GetData()
	if d[item.own_key.."fading"] then return end
	apply_phantom_tint(ent:GetSprite(),1)
	local ped = d[item.own_key.."pedestal"]
	if ped then
		apply_phantom_tint(ped,1)
	end
end,
})

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_ENTITY_TAKE_DMG, params = EntityType.ENTITY_PLAYER,
Function = function(_,ent,amt,flag,source,cooldown)
	local player = ent:ToPlayer()
	if not player then return end
	if not auxi.has_have_coll(player,item.entity) then return end
	if amt <= 0 or not auxi.is_damage_from_enemy(ent,amt,flag,source,cooldown) then return end
	on_hit_lose(player)
	player:SetMinDamageCooldown(math.max(cooldown or 0,30))
	return false
end,
})

-- 受伤遗失后：仅向新 Encounter 的普通道具底座追加神历轮换，不清空原有 cycle
table.insert(item.myToCall,#item.myToCall + 1,{CallBack = enums.Callbacks.POST_PEDESTAL_ENCOUNTER, params = nil,
Function = function(_,encounter)
	local pickup = encounter and encounter.pickup
	try_append_reclaim_cycle(pickup)
end,
})

table.insert(item.myToCall,#item.myToCall + 1,{CallBack = enums.Callbacks.POST_GAIN_COLLECTIBLE, params = item.entity,
Function = function(_,player,collid,cnt,touched)
	local idx = player:GetData().__Index
	-- 重新获得后停止向后续新底座追加；已追加过的旧底座保持原样
	save.elses[reclaim_cycle_key] = nil
	save.elses.Tzolikn_respawn = nil
	if idx then
		set_hit_seal(idx,false)
		restore_assoc_from_pending(player,idx)
	end
end,
})

table.insert(item.myToCall,#item.myToCall + 1,{CallBack = enums.Callbacks.PRE_NEW_LEVEL, params = nil,
Function = function(_)
	-- 换层清除上一层未选虚影记录（房间实体会随层卸载）
	clear_all_option_groups()
end,
})

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_POST_NEW_ROOM, params = nil,
Function = function(_)
	for i = 0,Game():GetNumPlayers() - 1 do
		local player = Game():GetPlayer(i)
		if player then refresh_imitate(player) end
	end
	-- LEGACY-SAVE-009：进房时再扫一次旧真实底座
	purge_legacy_option_state()
	local root = get_pending_root(true)
	for _,group in pairs(root) do
		if type(group) == "table" and group.choices and group_matches_current(group) then
			local player = nil
			for p = 0,Game():GetNumPlayers() - 1 do
				local pl = Game():GetPlayer(p)
				if pl and pl:GetData().__Index == group.owner_idx then
					player = pl
					break
				end
			end
			if player and auxi.has_have_coll(player,item.entity) then
				materialize_option_group(group,player)
			end
		end
	end
end,
})

do
	local temp_hud = require("Qing_Remaster_scripts.callbacks.temp_item_hud_holder")
	temp_hud.register_provider(function(player)
		if not player_holds_tzolkin(player) then return end
		local idx = player:GetData().__Index
		if not idx then return end
		return copy_counts(get_assoc(idx,false))
	end,{
		color = item.hud_tint,
		exclusive = true,
		source_item = item.entity,
	})
	-- 三选一虚影尚未结算时也标「临时道具」
	temp_hud.register_temp_entity_checker(function(entity)
		return is_option_phantom(entity)
	end)
end

return item
