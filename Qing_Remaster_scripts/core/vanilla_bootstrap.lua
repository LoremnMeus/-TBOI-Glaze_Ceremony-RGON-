-- Vanilla-only minimal bootstrap (no REPENTOGON).
-- No project requires: keep this free of auxi / enums / globals / savedata.

local M = {}

local ZERO = { 0, 0, 0, 0 }

local function neutral_params(count)
	local params = {}
	for i = 1, count do
		params["P" .. i] = ZERO
	end
	return params
end

-- Keep in sync with content/shaders.xml (audit: scripts/dev/audit_vanilla_shader_bootstrap.py).
-- Qing_HelpfulShader is parameter-free passthrough and must not be listed.
local SHADER_PARAMS = {
	Squiresaga = {
		info1 = ZERO,
		info2 = ZERO,
		should_work = 0,
	},
	Qing_Torsion_1 = neutral_params(6),
	Qing_Torsion_2 = neutral_params(6),
	Qing_DVF_Squash = neutral_params(2),
	Qing_DynamicLighting = neutral_params(3),
	Qing_Mental_Desync = neutral_params(3),
	Qing_Remaster_Portal = neutral_params(2),
	Qing_Minimal_Zoom = neutral_params(2),
}

function M.Init(mod)
	local is_zh = Options.Language == "zh"
	local message = is_zh and {
		"[琉璃圣典：应许之地]",
		"请安装 REPENTOGON 后重新启动游戏。",
	} or {
		"[Glaze Ceremony: Promised Land]",
		"Please install REPENTOGON and restart the game.",
	}

	local font = Font()
	font:Load("font/cjk/lanapixel.fnt")

	local notice_frames = 0
	local notice_duration = 15 * 30

	mod:AddCallback(ModCallbacks.MC_GET_SHADER_PARAMS, function(_, shader_name)
		-- Only Qing shaders; never return params for unrelated mod shaders.
		return SHADER_PARAMS[shader_name]
	end)

	mod:AddCallback(ModCallbacks.MC_POST_GAME_STARTED, function()
		notice_frames = notice_duration
	end)

	mod:AddCallback(ModCallbacks.MC_POST_RENDER, function()
		if notice_frames <= 0 then
			return
		end
		local width = Isaac.GetScreenWidth()
		local y = Isaac.GetScreenHeight() * 0.5 - 12
		local color = KColor(1, 0.35, 0.25, 1)
		for i, line in ipairs(message) do
			font:DrawStringUTF8(line, 0, y + (i - 1) * 18, color, width, true)
		end
		notice_frames = notice_frames - 1
	end)

	print(table.concat(message, " "))
end

return M
