local g = require("Qing_Remaster_scripts.core.globals")
local save = require("Qing_Remaster_scripts.core.savedata")
local enums = require("Qing_Remaster_scripts.core.enums")

local modReference
local item = {
	items = {},
}

local initialized = false

local THREADS = {
	{id = "glaze", scope = "floor", enabled = true, path = "Qing_Remaster_scripts.threads.thread_Glaze"},
	{id = "coin", scope = "run", enabled = true, path = "Qing_Remaster_scripts.threads.thread_Coin"},
	{id = "bank_hq", scope = "run", enabled = true, path = "Qing_Remaster_scripts.threads.bank.bank_rooms"},
	{id = "meat", scope = "floor", enabled = true, path = "Qing_Remaster_scripts.threads.thread_Meat"},
	{id = "stone", scope = "floor", enabled = true, path = "Qing_Remaster_scripts.threads.thread_Stone"},
	{id = "phase_lab", scope = "run", enabled = true, path = "Qing_Remaster_scripts.story.phase_lab.controller"},
	{id = "prologue", scope = "run", enabled = true, path = "Qing_Remaster_scripts.story.prologue.controller"},
	{id = "prologue_home", scope = "run", enabled = true, path = "Qing_Remaster_scripts.story.prologue.home_encounter"},
	{id = "prologue_ending", scope = "run", enabled = true, path = "Qing_Remaster_scripts.story.prologue.ending_scene"},
	{id = "chapter1_story", scope = "run", enabled = true, path = "Qing_Remaster_scripts.story.chapter1.controller"},
	{id = "wind", scope = "floor", enabled = true, path = "Qing_Remaster_scripts.threads.thread_Wind"},
	{id = "ending1", scope = "run", enabled = true, path = "Qing_Remaster_scripts.threads.thread_End1"},
	{id = "ending2", scope = "run", enabled = true, path = "Qing_Remaster_scripts.threads.thread_End2"},
	{id = "ending2_display", scope = "run", enabled = true, path = "Qing_Remaster_scripts.threads.thread_End2_2"},
	{id = "start", scope = "floor", enabled = false, path = "Qing_Remaster_scripts.threads.thread_Start"},
	{id = "shaddoll", scope = "run", enabled = false, path = "Qing_Remaster_scripts.threads.thread_Shaddoll"},
	{id = "zeis", scope = "run", enabled = false, path = "Qing_Remaster_scripts.threads.thread_Zeis"},
	{id = "ending3", scope = "run", enabled = false, path = "Qing_Remaster_scripts.threads.thread_End3"},
}

function item.Init(mod)
	if initialized then return end
	initialized = true
	modReference = mod
	local runtime = require("Qing_Remaster_scripts.core.thread_runtime")
	table.insert(item.items, runtime)
	for _, definition in ipairs(THREADS) do
		local module = nil
		if definition.enabled then
			module = require(definition.path)
			table.insert(item.items, module)
			if definition.id == "wind" then
				-- Load after thread_Wind returns (avoids circular require / mid-load pin).
				local ok_test, err_test = pcall(require, "Qing_Remaster_scripts.threads.wind.wind_test_runner")
				if not ok_test then
					print("[Qing Wind] wind_test_runner load failed: " .. tostring(err_test))
				end
			end
		end
		runtime.register({
			id = definition.id,
			version = 1,
			scope = definition.scope,
			enabled = definition.enabled,
			module = module,
			module_path = definition.path,
		})
	end
end

return item
