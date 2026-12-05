local callback_manager = require("Qing_Remaster_scripts.core.callback_manager")
local slot_render_holder = require("Qing_Remaster_scripts.callbacks.slot_render_holder")
local Pause_Screen_holder = require("Qing_Remaster_scripts.others.Pause_Screen_holder")
local time_holder = require("Qing_Remaster_scripts.others.Time_holder")
local ui = require("Qing_Remaster_scripts.auxiliary.ui")

local item = {
	ToCall = {},
}

-- 房间、格子、老虎机的公共事件由 next_level / every_entity 的 Owner 生产。
-- 这里只保留琉璃自己的口袋道具和主动道具 HUD。
local function work(name, runner, checkout)
	return callback_manager.work(name, runner, checkout, true)
end

local function dispatch_pocket(player, pickup, expected_variant)
	if not player or not pickup then return end
	work("POST_PICKUP_POCKET_ITEM", function(funct, params)
		if params == nil or params == pickup.SubType then funct(nil, player, pickup.Variant or expected_variant, pickup.SubType) end
	end)
	if player:GetPlayerType() == PlayerType.PLAYER_THESOUL_B then
		for playerNum = 1, Game():GetNumPlayers() do
			local other = Game():GetPlayer(playerNum - 1)
			if other:GetPlayerType() == PlayerType.PLAYER_THEFORGOTTEN_B then
				work("POST_PICKUP_POCKET_ITEM", function(funct, params)
					if params == nil or params == pickup.SubType then funct(nil, other, pickup.Variant or expected_variant, pickup.SubType) end
				end)
			end
		end
	end
end

table.insert(item.ToCall, #item.ToCall + 1, {CallBack = ModCallbacks.MC_POST_PLAYER_COLLECT_CARD, params = nil,
Function = function(_, player, pickup)
	dispatch_pocket(player, pickup, PickupVariant.PICKUP_TAROTCARD)
end,
})

table.insert(item.ToCall, #item.ToCall + 1, {CallBack = ModCallbacks.MC_POST_PLAYER_COLLECT_PILL, params = nil,
Function = function(_, player, pickup)
	dispatch_pocket(player, pickup, PickupVariant.PICKUP_PILL)
end,
})

local function dispatch_active_slot_render(name, player, slot)
	if not Game():GetHUD():IsVisible() then return end
	local cid = player:GetActiveItem(slot)
	if cid and cid ~= 0 and slot_render_holder.check_pocket(player, slot) then
		work(name, function(funct, params)
			if params == nil or params == "Active" then funct(nil, player, "Active", cid, slot) end
		end)
	end
end

table.insert(item.ToCall, #item.ToCall + 1, {CallBack = ModCallbacks.MC_PRE_PLAYERHUD_RENDER_ACTIVE_ITEM, params = nil,
Function = function(_, player, slot, offset, alpha, scale, chargeBarOffset)
	ui.SetActiveSlotRenderInfo(player, slot, offset, alpha, scale, chargeBarOffset)
	dispatch_active_slot_render("PRE_SLOT_RENDER", player, slot)
end,
})

table.insert(item.ToCall, #item.ToCall + 1, {CallBack = ModCallbacks.MC_POST_PLAYERHUD_RENDER_ACTIVE_ITEM, params = nil,
Function = function(_, player, slot, offset, alpha, scale, chargeBarOffset)
	ui.SetActiveSlotRenderInfo(player, slot, offset, alpha, scale, chargeBarOffset)
	if time_holder.IsUpper() ~= true then return end
	local no_update = Pause_Screen_holder.check_info("NoUpdate")
	if Pause_Screen_holder.check_info("Leave") then
		slot_render_holder.do_frame("Leave", no_update)
	elseif Pause_Screen_holder.check_info("Menu") then
		slot_render_holder.do_frame("Menu", no_update)
	end
	dispatch_active_slot_render("POST_SLOT_RENDER", player, slot)
end,
})

return item
