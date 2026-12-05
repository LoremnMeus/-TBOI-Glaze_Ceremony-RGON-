-- 开发树 vs 正式 Release 包。正式包由 builder 写入 release_channel.lua。
-- 探针默认只在开发树工作；正式包即使用 ImGui 打开开关也不会采样或写盘。
-- REPENTOGON ≠ --luadebug：正式玩法不得依赖 package / debug / io / os / loadfile。
local env = {}

local public_release = false
do
	local ok, channel = pcall(require, "Qing_Remaster_scripts.core.release_channel")
	if ok and type(channel) == "table" and channel.public == true then
		public_release = true
	end
end

local function has_function(lib, name)
	return type(lib) == "table" and type(lib[name]) == "function"
end

-- Capability probe only: never fabricate globals for other mods.
local debug_lib = rawget(_G, "debug")
local io_lib = rawget(_G, "io")
local os_lib = rawget(_G, "os")

local loadfile_fn = rawget(_G, "loadfile")
local dofile_fn = rawget(_G, "dofile")

local capabilities = {
	traceback = has_function(debug_lib, "traceback"),
	source_info = has_function(debug_lib, "getinfo"),
	file_open = has_function(io_lib, "open"),
	file_remove = has_function(os_lib, "remove"),
	file_rename = has_function(os_lib, "rename"),
	clock = has_function(os_lib, "clock"),
	wall_time = has_function(os_lib, "time"),
	date = has_function(os_lib, "date"),
	loadfile = type(loadfile_fn) == "function",
	dofile = type(dofile_fn) == "function",
}

local traceback_fn = capabilities.traceback and debug_lib.traceback or nil

function env.is_public_release()
	return public_release
end

--- Dev-tree probes / save invariant checks. Independent of --luadebug.
function env.probes_allowed()
	return public_release ~= true
end

function env.has_capability(name)
	return capabilities[name] == true
end

function env.get_capabilities()
	local out = {}
	for k, v in pairs(capabilities) do
		out[k] = v == true
	end
	return out
end

--- Disk export for probes: never on public release; also needs io/os file APIs.
function env.file_export_allowed()
	return public_release ~= true
		and capabilities.file_open
		and capabilities.file_remove
		and capabilities.file_rename
end

--- xpcall error handler: full traceback when --luadebug provides debug.traceback.
function env.error_handler(err)
	if traceback_fn then
		return traceback_fn(err, 2)
	end
	return err
end

function env.xpcall(fn, ...)
	return xpcall(fn, env.error_handler, ...)
end

function env.safe_io_open(path, mode)
	if not env.file_export_allowed() then
		return nil, "file export disabled"
	end
	return io_lib.open(path, mode)
end

function env.safe_os_remove(path)
	-- Hard gate: public release never mutates disk via these helpers.
	if public_release or not env.file_export_allowed() then
		return false, "file export disabled"
	end
	if not capabilities.file_remove then
		return false, "os.remove unavailable"
	end
	return os_lib.remove(path)
end

function env.safe_os_rename(from_path, to_path)
	if public_release or not env.file_export_allowed() then
		return false, "file export disabled"
	end
	if not capabilities.file_rename then
		return false, "os.rename unavailable"
	end
	return os_lib.rename(from_path, to_path)
end

function env.safe_getinfo(...)
	if not capabilities.source_info then
		return nil
	end
	return debug_lib.getinfo(...)
end

--- Dev-only disk chunk load (--luadebug). Never for formal gameplay / public release.
function env.safe_loadfile(path)
	if public_release or not env.probes_allowed() then
		return nil, "loadfile disabled on public release"
	end
	if not capabilities.loadfile then
		return nil, "loadfile unavailable"
	end
	return loadfile_fn(path)
end

env.last_probe_error = env.last_probe_error or {}
local loaded_probes = {}

function env.require_probe(module_path)
	if public_release then return nil end
	local registry = require("Qing_Remaster_scripts.debug.probe_registry")
	if not registry.is_runtime_active(module_path) then
		env.last_probe_error[module_path] = "runtime inactive / not registered"
		return nil
	end
	local ok, mod = pcall(require, module_path)
	if ok then
		env.last_probe_error[module_path] = nil
		if type(mod) == "table" then
			loaded_probes[module_path] = mod
		end
		return mod
	end
	local err = tostring(mod)
	env.last_probe_error[module_path] = err
	-- Dev tree: surface the first real require error (do not wait for ImGui "module not found").
	print("[Probe preload failed] " .. tostring(module_path) .. "\n" .. err)
	return nil
end

--- Read-only lookup of a probe already loaded by require_probe. Never require / never touch package.
function env.get_loaded_probe(module_path)
	if public_release or type(module_path) ~= "string" then
		return nil
	end
	return loaded_probes[module_path]
end

function env.get_probe_error(module_path)
	if not module_path then
		return nil
	end
	return env.last_probe_error and env.last_probe_error[module_path] or nil
end

function env.format_probe_unavailable(module_path, fallback)
	local err = env.get_probe_error(module_path)
	if err and err ~= "" then
		return "探针加载失败：\n" .. tostring(module_path) .. "\n" .. tostring(err)
	end
	return fallback or "开发探针不可用。"
end

function env.disabled_probe_stub()
	return {
		ToCall = {},
		pre_ToCall = {},
		post_ToCall = {},
		myToCall = {},
		set_enabled = function() end,
		set_overlay = function() end,
		set_recording = function() end,
		set_capture = function() end,
		set_focus_id = function() end,
		set_flag = function() end,
		disable_all = function() end,
		get_config = function() return {enabled = false, overlay = false, recording = false} end,
		get_summary = function() return "public release: probes disabled" end,
		get_summary_payload = function() return {header = {disabled = true}, events = {}} end,
		get_full_payload = function() return {header = {disabled = true}, events = {}} end,
		copy_summary = function() return false, "public release: probes disabled" end,
		copy_full_report = function() return false, "public release: probes disabled" end,
		export_jsonl = function() return false, "public release: probes disabled" end,
		export_summary = function() end,
		export_and_disable = function() end,
		export = function() return false, "public release: probes disabled" end,
		get_output_status = function() return "public release: probes disabled" end,
		clear = function() end,
	}
end

return env
