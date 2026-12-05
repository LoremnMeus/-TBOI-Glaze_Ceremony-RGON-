-- Snapped Twig / 折枝
-- Each copy rolls one of six stat boosts; rolls persist in save.elses and shrink LIFO on loss.

local save = require("Qing_Remaster_scripts.core.savedata")
local enums = require("Qing_Remaster_scripts.core.enums")
local auxi = require("Qing_Remaster_scripts.auxiliary.functions")

local item = {
	ToCall = {},
	myToCall = {},
	entity = enums.Items.Snapped_Twig,
	own_key = "Item_Snapped_Twig_",
	STAT_KEYS = {
		"speed",
		"tears",
		"damage",
		"range",
		"shotspeed",
		"luck",
	},
	STAT_BONUS = {
		speed = 0.20,
		tears = 0.50,
		damage = 1.00,
		range = 1.50,
		shotspeed = 0.20,
		luck = 1.00,
	},
}

local function player_index(player)
	if not player then return nil end
	local d = player:GetData()
	return d and d.__Index or nil
end

local function rolls_store()
	save.elses[item.own_key .. "rolls"] = save.elses[item.own_key .. "rolls"] or {}
	return save.elses[item.own_key .. "rolls"]
end

local function player_rolls(player)
	local idx = player_index(player)
	if idx == nil then return nil, nil end
	local store = rolls_store()
	store[idx] = store[idx] or {}
	return store[idx], idx
end

function item.count_stat(player, key)
	local rolls = player_rolls(player)
	if not rolls then return 0 end
	local n = 0
	for i = 1, #rolls do
		if rolls[i] == key then
			n = n + 1
		end
	end
	return n
end

local function roll_stat(player)
	local rng = player:GetCollectibleRNG(item.entity)
	local keys = item.STAT_KEYS
	local idx = rng:RandomInt(#keys) + 1
	return keys[idx]
end

table.insert(item.myToCall, #item.myToCall + 1, {
	CallBack = enums.Callbacks.PRE_GAME_STARTED,
	params = nil,
	Function = function(_, continue)
		if not continue then
			save.elses[item.own_key .. "rolls"] = {}
		end
		save.elses[item.own_key .. "rolls"] = save.elses[item.own_key .. "rolls"] or {}
	end,
})

-- POST_CHANGE_COLLECTIBLE(player, id, diff, curNum): curNum is the count before
-- the change; GetCollectibleNum(..., true) ignores temporary copies, so rolls
-- stay aligned with permanent holdings (same pattern as Risemara).
table.insert(item.myToCall, #item.myToCall + 1, {
	CallBack = enums.Callbacks.POST_CHANGE_COLLECTIBLE,
	params = item.entity,
	Function = function(_, player, _collid, count, curnum)
		local rolls = player_rolls(player)
		if not rolls then return end
		local target = curnum + count
		if target < 0 then target = 0 end
		if #rolls < target then
			for _ = #rolls + 1, target do
				rolls[#rolls + 1] = roll_stat(player)
			end
		elseif #rolls > target then
			-- LIFO: newest twigs lost first.
			for i = #rolls, target + 1, -1 do
				rolls[i] = nil
			end
		end
		player:AddCacheFlags(CacheFlag.CACHE_ALL)
		player:GetData().should_evaluate_on_update_once = true
	end,
})

table.insert(item.ToCall, #item.ToCall + 1, {
	CallBack = ModCallbacks.MC_EVALUATE_CACHE,
	params = nil,
	Function = function(_, player, cacheFlag)
		if not auxi.has_have_coll(player, item.entity) then return end
		local bonus = item.STAT_BONUS
		if cacheFlag == CacheFlag.CACHE_SPEED then
			player.MoveSpeed = player.MoveSpeed + item.count_stat(player, "speed") * bonus.speed
		end
		if cacheFlag == CacheFlag.CACHE_FIREDELAY then
			local n = item.count_stat(player, "tears")
			if n > 0 then
				player.MaxFireDelay = auxi.TearsUp(
					player.MaxFireDelay,
					auxi.get_mxdelay_multiplier(player) * n * bonus.tears
				)
			end
		end
		if cacheFlag == CacheFlag.CACHE_DAMAGE then
			player.Damage = player.Damage
				+ auxi.get_damage_multiplier(player) * item.count_stat(player, "damage") * bonus.damage
		end
		if cacheFlag == CacheFlag.CACHE_RANGE then
			player.TearRange = player.TearRange + item.count_stat(player, "range") * bonus.range * 40
		end
		if cacheFlag == CacheFlag.CACHE_SHOTSPEED then
			player.ShotSpeed = player.ShotSpeed + item.count_stat(player, "shotspeed") * bonus.shotspeed
		end
		if cacheFlag == CacheFlag.CACHE_LUCK then
			player.Luck = player.Luck + item.count_stat(player, "luck") * bonus.luck
		end
	end,
})

return item
