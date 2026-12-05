local enums = require("Qing_Remaster_scripts.core.enums")
local g = require("Qing_Remaster_scripts.core.globals")
local config = require("Qing_Remaster_scripts.items.minimal_mushroom.config")
local scale_progress = require("Qing_Remaster_scripts.items.minimal_mushroom.scale_progress")
local spores = require("Qing_Remaster_scripts.items.minimal_mushroom.spores")
local entity_ai = require("Qing_Remaster_scripts.items.minimal_mushroom.entity_ai")
local population = require("Qing_Remaster_scripts.items.minimal_mushroom.population")
local runtime = require("Qing_Remaster_scripts.items.minimal_mushroom.runtime")
local scale_transition = require("Qing_Remaster_scripts.items.minimal_mushroom.scale_transition")
local fog_visual = require("Qing_Remaster_scripts.items.minimal_mushroom.fog_visual")
local consistance_holder = require("Qing_Remaster_scripts.others.Consistance_holder")

local item = {
	ToCall = {},
	myToCall = {},
	entity = enums.Items.Minimal_Mushroom,
	own_key = config.OWN_KEY,
}

local function gameplay_ok()
	return g.is_gameplay_world_active and g.is_gameplay_world_active()
end

table.insert(item.ToCall, #item.ToCall + 1, {
	CallBack = ModCallbacks.MC_EVALUATE_CACHE,
	params = CacheFlag.CACHE_SIZE,
	Function = function(_, player, cacheFlag)
		if cacheFlag ~= CacheFlag.CACHE_SIZE then return end
		if not player or not item.entity or item.entity < 0 then return end
		local mul = scale_progress.get_size_multiplier(player)
		if mul ~= 1 then
			player.SpriteScale = player.SpriteScale * mul
		end
	end,
})

table.insert(item.ToCall, #item.ToCall + 1, {
	CallBack = ModCallbacks.MC_USE_ITEM,
	params = item.entity,
	Function = function(_, collectible, rng, player, use_flags, slot)
		if not player or collectible ~= item.entity then
			return { Discharge = false, ShowAnim = false }
		end
		if use_flags & UseFlag.USE_CARBATTERY == UseFlag.USE_CARBATTERY then
			return true
		end
		runtime.use_item(player, item.entity)
		return true
	end,
})

table.insert(item.ToCall, #item.ToCall + 1, {
	CallBack = ModCallbacks.MC_POST_UPDATE,
	params = nil,
	Function = function(_)
		if not gameplay_ok() then return end
		if not item.entity or item.entity < 0 then return end
		if not runtime.should_run(item.entity) then return end
		runtime.update(item.entity)
	end,
})

table.insert(item.ToCall, #item.ToCall + 1, {
	CallBack = ModCallbacks.MC_POST_RENDER,
	params = nil,
	Function = function(_)
		if not gameplay_ok() then return end
		if not item.entity or item.entity < 0 then return end
		runtime.render()
	end,
})

table.insert(item.ToCall, #item.ToCall + 1, {
	CallBack = ModCallbacks.MC_GET_SHADER_PARAMS,
	params = nil,
	Function = function(_, name)
		if name ~= config.ZOOM_SHADER then
			return
		end
		-- Heaven's Call Ouroboros pattern: Sprite:Render inside this shader's
		-- GET_SHADER_PARAMS, then return params. Draw only; no timeline advance.
		local params = runtime.get_shader_params()
		runtime.render_zoom_shader_layer()
		return params
	end,
})

table.insert(item.ToCall, #item.ToCall + 1, {
	CallBack = ModCallbacks.MC_POST_NEW_ROOM,
	params = nil,
	Function = function(_)
		if not item.entity or item.entity < 0 then return end
		runtime.on_new_room(item.entity)
	end,
})

table.insert(item.myToCall, #item.myToCall + 1, {
	CallBack = enums.Callbacks.POST_REWIND,
	params = nil,
	Function = function(_)
		runtime.on_rewind()
	end,
})

table.insert(item.ToCall, #item.ToCall + 1, {
	CallBack = ModCallbacks.MC_PRE_GAME_EXIT,
	params = nil,
	Function = function(_)
		runtime.on_game_exit()
	end,
})

table.insert(item.ToCall, #item.ToCall + 1, {
	CallBack = ModCallbacks.MC_POST_GAME_STARTED,
	params = nil,
	Function = function(_, is_continued)
		if not is_continued then
			runtime.on_game_exit()
			scale_progress.clear_runtime()
		else
			runtime.on_rewind()
		end
	end,
})

table.insert(item.ToCall, #item.ToCall + 1, {
	CallBack = ModCallbacks.MC_ENTITY_TAKE_DMG,
	params = EntityType.ENTITY_PLAYER,
	Function = function(_, ent, amount, flags, source, countdown)
		local spawner = source and source.Entity
		if not spawner then return nil end
		if spawner.Type == 996 and spawner.Variant == enums.Entities.Minimal_Micro then
			return false
		end
		return nil
	end,
})

table.insert(item.ToCall, #item.ToCall + 1, {
	CallBack = ModCallbacks.MC_POST_NPC_DEATH,
	params = 996,
	Function = function(_, npc)
		if not npc or npc.Variant ~= enums.Entities.Minimal_Micro then return end
		consistance_holder.try_remove_entity(npc, config.OWN_KEY)
		entity_ai.unregister(npc)
	end,
})

table.insert(item.ToCall, #item.ToCall + 1, {
	CallBack = ModCallbacks.MC_POST_ENTITY_REMOVE,
	params = 996,
	Function = function(_, ent)
		if not ent or ent.Variant ~= enums.Entities.Minimal_Micro then return end
		entity_ai.unregister(ent)
	end,
})

table.insert(item.ToCall, #item.ToCall + 1, {
	CallBack = ModCallbacks.MC_POST_NPC_INIT,
	params = 996,
	Function = function(_, npc)
		if not npc or npc.Variant ~= enums.Entities.Minimal_Micro then return end
		npc:AddEntityFlags(EntityFlag.FLAG_FRIENDLY | EntityFlag.FLAG_NO_TARGET | EntityFlag.FLAG_NO_REWARD)
		npc.CanShutDoors = false
		local data = npc:GetData()[config.DATA_KEY]
		if data then
			entity_ai.register(npc)
			local anim = config.SPECIES_ANIM[data.species or npc.SubType]
			if anim then
				npc:GetSprite():Play(anim, true)
			end
		else
			entity_ai.try_restore(npc)
		end
	end,
})

item.debug = {
	set_world_scale = function(level)
		scale_progress.set_world_scale(level)
		population.debug_clear()
	end,
	get_world_scale = function()
		return scale_progress.get_world_scale()
	end,
	set_shrink = function(player, value)
		player = player or Isaac.GetPlayer(0)
		scale_progress.set_shrink_progress(player, value)
		player:AddCacheFlags(CacheFlag.CACHE_SIZE)
		player:EvaluateItems()
		scale_progress.note_cache_eval()
	end,
	get_shrink = function(player)
		player = player or Isaac.GetPlayer(0)
		return scale_progress.get_shrink_progress(player)
	end,
	spawn_species = function(species)
		local player = Isaac.GetPlayer(0)
		local rng = player:GetCollectibleRNG(item.entity)
		return population.debug_spawn_species(species, rng, player:GetData().__Index)
	end,
	spawn_spores = function(n)
		local player = Isaac.GetPlayer(0)
		fog_visual.burst_at(player.Position, n or 8)
	end,
	directional_burst = function()
		local player = Isaac.GetPlayer(0)
		return fog_visual.directional_burst(player.Position)
	end,
	set_probe_zoom = function(zoom)
		local player = Isaac.GetPlayer(0)
		scale_transition.set_probe_zoom(zoom, player and player.Position or nil)
	end,
	clear_probe_zoom = function()
		scale_transition.clear_probe()
	end,
	replay_scale_fx = function()
		local player = Isaac.GetPlayer(0)
		if not player then return end
		scale_transition.start(player, item.entity, { presentation_only = true })
	end,
	seek_scale_fx_frame = function(frame)
		return scale_transition.debug_seek_frame(frame)
	end,
	pause_scale_fx = function(paused)
		return scale_transition.debug_set_paused(paused)
	end,
	stop_scale_fx = function()
		scale_transition.force_release({ skip_spawn = false })
		scale_transition.clear_probe()
	end,
	clear = function()
		scale_transition.force_release({ skip_spawn = true })
		scale_transition.clear_probe()
		population.debug_clear()
		spores.clear_all()
	end,
	status = function()
		return runtime.debug_status(item.entity)
	end,
	force_populate = function()
		local player = Isaac.GetPlayer(0)
		local rng = population.make_rng()
		if scale_progress.get_world_scale() <= 0 then
			scale_progress.set_world_scale(1)
		end
		population.ensure_room_population(rng, player and player:GetData().__Index or nil, true)
	end,
}

return item
