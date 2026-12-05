local config = require("Qing_Remaster_scripts.items.minimal_mushroom.config")
local layout = require("Qing_Remaster_scripts.debug.imgui_debug_layout")
local live = require("Qing_Remaster_scripts.debug.probe_live_cache")

local ui = {}

local SPECIES_NAMES = {
	[1] = "孢子团",
	[2] = "菌丝爬虫",
	[3] = "变形虫",
	[4] = "草履虫",
	[5] = "分裂菌落",
	[6] = "刺球病毒",
	[7] = "链状病毒",
	[8] = "噬菌体",
	[9] = "水分子",
	[10] = "原子",
}

function ui.install(start_mod, page)
	local group = start_mod("item_minimal_mushroom", page, "超小蘑菇", "QingRemasterOptions_GroupMinimalMushroom", {
		path = {"Minimal Mushroom"}, kind = "tool",
	})
	if not group then return end

	local function mush()
		local ok, mod = pcall(require, "Qing_Remaster_scripts.items.Item_Minimal_Mushroom")
		if ok then return mod end
		return nil
	end

	local function in_game()
		return Isaac.IsInGame and Isaac.IsInGame()
	end

	layout.add_plain_text(group, "QingRemasterOptions_MinimalMushHelp",
		"V0.7.5：缩小/停顿期旧微观独立屏幕空间（不解 Zoom）；拉近仍透视放大离场。绘制入口同 V0.7.4。")

	local scale_val = 0
	local shrink_val = 0
	local species_val = 1
	local spore_n = 8
	local probe_zoom = 1.0
	local seek_frame = 48

	ImGui.AddDragFloat(group, "QingRemasterOptions_MinimalMushScale", "世界尺度 (0-5)", function(v)
		scale_val = math.floor((tonumber(v) or 0) + 0.5)
		if scale_val < 0 then scale_val = 0 end
		if scale_val > config.MAX_SCALE then scale_val = config.MAX_SCALE end
	end, 0, 1, 0, config.MAX_SCALE, "%.0f")

	ImGui.AddButton(group, "QingRemasterOptions_MinimalMushApplyScale", "应用世界尺度并清空实体", function()
		local mod = mush()
		if not mod or not mod.debug then return end
		mod.debug.set_world_scale(scale_val)
		if in_game() then
			mod.debug.force_populate()
		end
	end)

	ImGui.AddDragFloat(group, "QingRemasterOptions_MinimalMushShrink", "缩小进度 (0-1)", function(v)
		shrink_val = tonumber(v) or 0
	end, 0, 0.01, 0, 1, "%.2f")

	ImGui.AddButton(group, "QingRemasterOptions_MinimalMushApplyShrink", "应用到 P0", function()
		local mod = mush()
		if not mod or not mod.debug or not in_game() then return end
		mod.debug.set_shrink(Isaac.GetPlayer(0), shrink_val)
	end)

	ImGui.AddDragFloat(group, "QingRemasterOptions_MinimalMushSpecies", "物种 SubType (1-10)", function(v)
		species_val = math.floor((tonumber(v) or 1) + 0.5)
		if species_val < 1 then species_val = 1 end
		if species_val > 10 then species_val = 10 end
	end, 1, 1, 1, 10, "%.0f")

	ImGui.AddButton(group, "QingRemasterOptions_MinimalMushSpawnSpecies", "生成选中物种", function()
		local mod = mush()
		if not mod or not mod.debug or not in_game() then return end
		mod.debug.spawn_species(species_val)
	end)

	for id = 1, 10 do
		ImGui.AddButton(group, "QingRemasterOptions_MinimalMushSpawn_" .. id, "生成：" .. SPECIES_NAMES[id], function()
			local mod = mush()
			if not mod or not mod.debug or not in_game() then return end
			mod.debug.spawn_species(id)
		end)
	end

	ImGui.AddDragFloat(group, "QingRemasterOptions_MinimalMushSporeN", "孢子数量", function(v)
		spore_n = math.floor((tonumber(v) or 8) + 0.5)
	end, 8, 1, 1, 40, "%.0f")

	ImGui.AddButton(group, "QingRemasterOptions_MinimalMushSpawnSpores", "在 P0 处爆雾团", function()
		local mod = mush()
		if not mod or not mod.debug or not in_game() then return end
		mod.debug.spawn_spores(spore_n)
	end)

	ImGui.AddButton(group, "QingRemasterOptions_MinimalMushDirBurst", "测试四向孢子爆发", function()
		local mod = mush()
		if not mod or not mod.debug or not in_game() then return end
		mod.debug.directional_burst()
	end)

	ImGui.AddDragFloat(group, "QingRemasterOptions_MinimalMushProbeZoom", "画面缩放探针", function(v)
		probe_zoom = tonumber(v) or 1
	end, 1, 0.01, 0.15, 1.2, "%.2f")

	ImGui.AddButton(group, "QingRemasterOptions_MinimalMushApplyProbeZoom", "应用缩放探针", function()
		local mod = mush()
		if not mod or not mod.debug or not in_game() then return end
		mod.debug.set_probe_zoom(probe_zoom)
	end)

	ImGui.AddButton(group, "QingRemasterOptions_MinimalMushClearProbeZoom", "关闭缩放探针", function()
		local mod = mush()
		if not mod or not mod.debug then return end
		mod.debug.clear_probe_zoom()
	end)

	ImGui.AddButton(group, "QingRemasterOptions_MinimalMushReplayFx", "重播尺度切换演出(不推进世界)", function()
		local mod = mush()
		if not mod or not mod.debug or not in_game() then return end
		mod.debug.replay_scale_fx()
	end)

	ImGui.AddDragFloat(group, "QingRemasterOptions_MinimalMushSeekFrame", "演出帧预览 (0-144)", function(v)
		seek_frame = math.floor((tonumber(v) or 0) + 0.5)
		if seek_frame < 0 then seek_frame = 0 end
		if seek_frame > 144 then seek_frame = 144 end
	end, 48, 1, 0, 144, "%.0f")

	ImGui.AddButton(group, "QingRemasterOptions_MinimalMushSeekApply", "跳到该帧并暂停", function()
		local mod = mush()
		if not mod or not mod.debug or not in_game() then return end
		if not mod.debug.replay_scale_fx then return end
		mod.debug.replay_scale_fx()
		mod.debug.seek_scale_fx_frame(seek_frame)
	end)

	ImGui.AddButton(group, "QingRemasterOptions_MinimalMushFxPause", "暂停/继续演出", function()
		local mod = mush()
		if not mod or not mod.debug or not in_game() then return end
		local st = mod.debug.status()
		mod.debug.pause_scale_fx(not st.fx_paused)
	end)

	ImGui.AddButton(group, "QingRemasterOptions_MinimalMushStopFx", "停止演出/探针", function()
		local mod = mush()
		if not mod or not mod.debug then return end
		mod.debug.stop_scale_fx()
	end)

	ImGui.AddButton(group, "QingRemasterOptions_MinimalMushPopulate", "按当前尺度填充房间", function()
		local mod = mush()
		if not mod or not mod.debug or not in_game() then return end
		mod.debug.force_populate()
	end)

	ImGui.AddButton(group, "QingRemasterOptions_MinimalMushClear", "清理微观单位与孢子", function()
		local mod = mush()
		if not mod or not mod.debug then return end
		mod.debug.clear()
	end)

	local status_id = "QingRemasterOptions_MinimalMushStatus"
	layout.add_plain_text(group, status_id, "status")
	ImGui.AddCallback(status_id, ImGuiCallback.Render, function()
		local mod = mush()
		if not mod or not mod.debug or not in_game() then
			live.update_text_if_changed(status_id, "not in game")
			return
		end
		local st = mod.debug.status()
		local roles = st.roles or {}
		local attach = "-"
		if st.attaches and st.attaches[1] then
			local a = st.attaches[1]
			attach = string.format("%s/%s left=%s", tostring(a.species), tostring(a.host), tostring(a.left))
		end
		live.update_text_if_changed(status_id, string.format(
			"世界=%d shrink=%.2f mul=%.3f sprite=%.3f fullCharge=%s queued=%s\n" ..
			"cur/exit=%d/%d micros=%d 雾源=%d 雾团=%d inFog=%s\n" ..
			"FX %s%s phase=%s f=%d s0=%.3f zMin=%.3f hold=%.3f zoom=%.3f\n" ..
			"sizeT=%.3f sizeA=%.3f prodT=%.3f anchor=(%.0f,%.0f) visOld/New=%d/%d native=%d\n" ..
			"GFrame=%s RFrame=%s exit=%d grow=%d real=%s adv=%s 附着=%s",
			st.world_scale or 0,
			st.shrink or 0,
			st.size_mul or 1,
			st.sprite_scale or 0,
			tostring(st.full_charge),
			tostring(st.queued),
			roles.current or 0,
			roles.exit or 0,
			st.micros or 0,
			st.fog_sources or 0,
			st.fog_puffs or 0,
			tostring(st.in_fog),
			(st.fx_active and "ON") or (st.fx_probe and "PROBE") or "off",
			st.fx_paused and "[PAUSE]" or "",
			tostring(st.fx_phase),
			st.fx_frame or 0,
			st.fx_s0 or -1,
			st.fx_z_min or (config.SCALE_FX and config.SCALE_FX.min_zoom) or 0.15,
			st.fx_hold_size or -1,
			st.fx_zoom or 1,
			st.fx_size_target or st.fx_size or 1,
			st.fx_size_applied or st.fx_size or 1,
			st.fx_product or 1,
			st.fx_anchor_x or 0,
			st.fx_anchor_y or 0,
			st.fx_vis_old or 0,
			st.fx_vis_new or 0,
			st.fx_native_micros or st.micros or 0,
			tostring(st.fx_game_frame),
			tostring(st.fx_render_frame),
			st.fx_exit or 0,
			st.fx_grow or 0,
			tostring(st.fx_real),
			tostring(st.fx_advanced),
			attach
		))
	end)
end

return ui
