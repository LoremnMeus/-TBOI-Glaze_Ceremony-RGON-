-- Assemble V2
-- 跨模组公共服务注册器。不依赖 globals / enums / auxiliary。
-- 两个模组通过全局表 Assemble_holder_v2_registry 协商唯一 Owner。
-- 同名不再等于可组装：必须协议一致、接口齐全、引擎能力满足，再按版本选择。
-- 版本相同时按 provider 名字的固定顺序决定，与模组加载顺序无关。
-- Owner 在全部模组脚本加载完成、首次游戏回调调用 seal() 之后封印。
-- 封印后保持到当前 Lua 环境结束。新局、R 键重开、退出本局都不重新协商。
-- 模组启用集合变化后需要新的 Lua 环境，才会重新建立 Provider。
-- 封印前 lock_service 只返回当前候选，不把 Owner 写死。
-- 契约：Owner 只决定公共逻辑由谁执行。每个参与模组都保存一份可独立恢复的公共数据，
-- 并自己保存、恢复业务数据。历史记录对不上时可以重新初始化，但不得因此禁止保存。

local item = {
	ToCall = {},
	protocol = 2,
}

local REGISTRY_KEY = "Assemble_holder_v2_registry"

local function registry()
	local reg = rawget(_G, REGISTRY_KEY)
	if type(reg) ~= "table" then
		reg = {services = {}}
		rawset(_G, REGISTRY_KEY, reg)
	end
	reg.services = reg.services or {}
	return reg
end

local function service_key(name, protocol)
	return tostring(name) .. "#" .. tostring(protocol)
end

local function version_of(v)
	if type(v) ~= "table" then return {0, 0, 0} end
	return {tonumber(v[1]) or 0, tonumber(v[2]) or 0, tonumber(v[3]) or 0}
end

local function version_cmp(a, b)
	a, b = version_of(a), version_of(b)
	for i = 1, 3 do
		if a[i] ~= b[i] then
			if a[i] > b[i] then return 1 end
			return -1
		end
	end
	return 0
end

local function version_text(v)
	v = version_of(v)
	return tostring(v[1]) .. "." .. tostring(v[2]) .. "." .. tostring(v[3])
end

local function engine_name()
	if rawget(_G, "REPENTOGON") then return "REPENTOGON" end
	return "vanilla"
end

local function interfaces_ready(implementation, requires)
	if type(requires) ~= "table" then return true end
	if type(implementation) ~= "table" then return false end
	for i = 1, #requires do
		if type(implementation[requires[i]]) ~= "function" then return false end
	end
	return true
end

local function provider_eligible(entry)
	if type(entry.implementation) ~= "table" then return false end
	if not interfaces_ready(entry.implementation, entry.requires) then return false end
	if entry.compatible ~= nil then
		local ok, allowed = pcall(entry.compatible, entry)
		if not ok or allowed ~= true then return false end
	end
	return true
end

local function better(candidate, current)
	if current == nil then return true end
	local cmp = version_cmp(candidate.version, current.version)
	if cmp > 0 then return true end
	if cmp < 0 then return false end
	return tostring(candidate.provider) < tostring(current.provider)
end

local function select_owner(svc)
	local best
	for _, entry in pairs(svc.providers) do
		if entry.eligible and better(entry, best) then best = entry end
	end
	return best
end

local function get_service_record(name, protocol, create)
	local reg = registry()
	local key = service_key(name, protocol)
	local svc = reg.services[key]
	if svc == nil and create then
		svc = {name = name, protocol = protocol, providers = {}, locked = false, owner = nil}
		reg.services[key] = svc
	end
	return svc
end

local function current_owner(name, protocol)
	local svc = get_service_record(name, protocol, false)
	if svc == nil then return nil, nil end
	if svc.locked then return svc, svc.owner end
	return svc, select_owner(svc)
end

function item.register(spec)
	if type(spec) ~= "table" then return false, "bad_spec" end
	if spec.name == nil or spec.provider == nil or spec.protocol == nil then return false, "missing_field" end
	if type(spec.implementation) ~= "table" then return false, "missing_implementation" end
	local svc = get_service_record(spec.name, spec.protocol, true)
	local entry = {
		name = spec.name,
		provider = tostring(spec.provider),
		protocol = spec.protocol,
		version = version_of(spec.version),
		implementation = spec.implementation,
		requires = spec.requires or {},
		compatible = spec.compatible,
	}
	entry.eligible = provider_eligible(entry)
	local prev = svc.providers[entry.provider]
	if prev
		and prev.implementation == entry.implementation
		and version_cmp(prev.version, entry.version) == 0
		and prev.eligible == entry.eligible then
		return true, "idempotent"
	end
	if svc.locked and prev and prev.implementation ~= entry.implementation then
		return false, "locked"
	end
	svc.providers[entry.provider] = entry
	if not svc.locked then svc.owner = nil end
	return true, entry.eligible and "registered" or "ineligible"
end

function item.is_sealed()
	return registry().sealed == true
end

--- 本轮模组加载后的首次公共游戏初始化入口调用一次。同一进程内重开当局不再重新协商。
function item.seal()
	local reg = registry()
	if reg.sealed then return end
	reg.sealed = true
	for _, svc in pairs(reg.services) do
		svc.owner = select_owner(svc)
		svc.locked = true
	end
end

function item.lock_service(name, protocol)
	local svc = get_service_record(name, protocol, false)
	if svc == nil then return nil end
	if not registry().sealed then
		return select_owner(svc)
	end
	if not svc.locked then
		svc.owner = select_owner(svc)
		svc.locked = true
	end
	return svc.owner
end

function item.is_owner(name, protocol, implementation)
	local _, owner = current_owner(name, protocol)
	return owner ~= nil and owner.implementation == implementation
end

function item.peek_implementation(name, protocol)
	local _, owner = current_owner(name, protocol)
	return owner and owner.implementation or nil
end

function item.owner_provider(name, protocol)
	local _, owner = current_owner(name, protocol)
	return owner and owner.provider or nil
end

function item.provider_count(name, protocol)
	local svc = get_service_record(name, protocol, false)
	if svc == nil then return 0 end
	local count = 0
	for _, entry in pairs(svc.providers) do
		if entry.eligible ~= false then count = count + 1 end
	end
	return count
end

function item.owner_implementation(name, protocol)
	if not registry().sealed then
		return item.peek_implementation(name, protocol)
	end
	item.lock_service(name, protocol)
	local svc = get_service_record(name, protocol, false)
	local owner = svc and svc.owner
	return owner and owner.implementation or nil
end

function item.has_providers(name, protocol)
	local svc = get_service_record(name, protocol, false)
	return svc ~= nil and next(svc.providers) ~= nil
end

function item.get_status(name, protocol)
	local lines = {"[Assemble V2]"}
	local function append(svc)
		local owner = svc.locked and svc.owner or select_owner(svc)
		local count = 0
		for _ in pairs(svc.providers) do count = count + 1 end
		lines[#lines + 1] = "Service: " .. tostring(svc.name)
		lines[#lines + 1] = "Protocol: " .. tostring(svc.protocol)
		lines[#lines + 1] = "Provider count: " .. tostring(count)
		lines[#lines + 1] = "Owner: " .. (owner and owner.provider or "none")
		lines[#lines + 1] = "Version: " .. (owner and version_text(owner.version) or "none")
		lines[#lines + 1] = "Engine: " .. engine_name()
		lines[#lines + 1] = "Active providers: " .. (owner and "1" or "0")
		lines[#lines + 1] = "Lock: " .. (registry().sealed and "process" or "open")
		lines[#lines + 1] = "Status: " .. (owner and "OK" or "NO_OWNER")
	end
	if name ~= nil then
		local svc = get_service_record(name, protocol or 2, false)
		if svc then append(svc) else lines[#lines + 1] = "Service: " .. tostring(name) .. " Status: MISSING" end
	else
		local any = false
		for _, svc in pairs(registry().services) do
			any = true
			append(svc)
		end
		if not any then lines[#lines + 1] = "Status: EMPTY" end
	end
	return table.concat(lines, "\n")
end

local proxies = {}
function item.get_service(name, protocol)
	local key = service_key(name, protocol)
	if proxies[key] then return proxies[key] end
	local proxy = {}
	setmetatable(proxy, {
		__index = function(_, method)
			local impl = item.owner_implementation(name, protocol)
			if impl == nil then return nil end
			local value = impl[method]
			if type(value) ~= "function" then return value end
			return function(...)
				local current = item.owner_implementation(name, protocol)
				if current == nil then return nil end
				return current[method](...)
			end
		end,
	})
	proxies[key] = proxy
	return proxy
end

--- 旧入口。只做协议 1 的本地登记，不再抢占、不再替换函数。
--- Attribute_holder 必须改走 item.register 的协议 2，不要再用这里跨模组共享。
function item.register_on(name, implementation, params)
	params = params or {}
	return item.register({
		name = name,
		provider = params.provider or "legacy",
		protocol = 1,
		version = {1, 0, 0},
		implementation = implementation,
		requires = {},
		compatible = function() return true end,
	})
end

return item
