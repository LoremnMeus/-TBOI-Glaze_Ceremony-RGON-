local g = require("Qing_Remaster_scripts.core.globals")
local save = require("Qing_Remaster_scripts.core.savedata")
local enums = require("Qing_Remaster_scripts.core.enums")

local modReference
local player_manager = {
	items = {},
}

function player_manager.Init(mod)
	modReference = mod
	-- 启动期绑定攻击列表计算模块（正式环境无 package；避免回调中首次 require 失败）
	local attack_list_calculator = require("Qing_Remaster_scripts.player.attack_list_calculator")
	local auxi = require("Qing_Remaster_scripts.auxiliary.functions")
	if auxi.bind_attack_list_calculator then
		auxi.bind_attack_list_calculator(attack_list_calculator)
	end
	table.insert(player_manager.items,#player_manager.items + 1,require("Qing_Remaster_scripts.player.custom_attack_manager"))
	table.insert(player_manager.items,#player_manager.items + 1,require("Qing_Remaster_scripts.player.player_All"))
	table.insert(player_manager.items,#player_manager.items + 1,require("Qing_Remaster_scripts.player.player_wq"))
	table.insert(player_manager.items,#player_manager.items + 1,require("Qing_Remaster_scripts.player.player_Spwq"))
	table.insert(player_manager.items,#player_manager.items + 1,require("Qing_Remaster_scripts.player.player_Tecro"))
	table.insert(player_manager.items,#player_manager.items + 1,require("Qing_Remaster_scripts.player.player_Anna"))
	table.insert(player_manager.items,#player_manager.items + 1,require("Qing_Remaster_scripts.player.player_Autio"))
	table.insert(player_manager.items,#player_manager.items + 1,require("Qing_Remaster_scripts.player.player_Zeis"))
	table.insert(player_manager.items,#player_manager.items + 1,require("Qing_Remaster_scripts.player.player_Zeiz"))
	table.insert(player_manager.items,#player_manager.items + 1,require("Qing_Remaster_scripts.player.player_Tecrorun"))
	table.insert(player_manager.items,#player_manager.items + 1,require("Qing_Remaster_scripts.player.player_Anna2"))
end

return player_manager
