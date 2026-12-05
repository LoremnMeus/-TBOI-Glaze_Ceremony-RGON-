-- 公共事件分发。订阅表放在全局，两个模组只注册一次、只派发一次。
-- 这里不接管各模组自己的 callback_manager 业务表。

local item = {
	ToCall = {},
	protocol = 2,
}

local SERVICE_NAME = "Callback_dispatcher"
local SERVICE_PROTOCOL = 2
local SERVICE_PROVIDER = "Glaze_Ceremony"
local STATE_KEY = "Assemble_callback_dispatcher_v2"
local MANAGER_KEY = "Assemble_callback_dispatcher_v2_managers"
local ROOT = "Qing_Remaster_scripts"

local function state()
	local s = rawget(_G, STATE_KEY)
	if type(s) ~= "table" then
		s = {subs = {}, next_id = 0}
		rawset(_G, STATE_KEY, s)
	end
	s.subs = s.subs or {}
	s.next_id = s.next_id or 0
	return s
end

local assemble_mod
local function service_assemble()
	if not assemble_mod then assemble_mod = require(ROOT .. ".others.Assemble_holder") end
	return assemble_mod
end

function item.subscribe(provider, event, callback, options)
	if type(callback) ~= "function" or event == nil then return nil end
	provider = tostring(provider or "")
	local s = state()
	for i = 1, #s.subs do
		local sub = s.subs[i]
		if sub.provider == provider and sub.event == event and sub.Function == callback then
			return sub.token
		end
	end
	s.next_id = s.next_id + 1
	local token = s.next_id
	s.subs[#s.subs + 1] = {
		token = token,
		provider = provider,
		event = event,
		Function = callback,
		priority = options and tonumber(options.priority) or 0,
	}
	return token
end

function item.unsubscribe(token)
	local s = state()
	for i = #s.subs, 1, -1 do
		if s.subs[i].token == token then
			table.remove(s.subs, i)
			return true
		end
	end
	return false
end

function item.work(event, ...)
	local list = {}
	local subs = state().subs
	for i = 1, #subs do
		if subs[i].event == event then list[#list + 1] = subs[i] end
	end
	table.sort(list, function(a, b)
		if a.priority ~= b.priority then return a.priority > b.priority end
		return a.token < b.token
	end)
	for i = 1, #list do
		local ok, err = pcall(list[i].Function, ...)
		if not ok then
			print("[CallbackDispatcher] " .. tostring(list[i].provider) .. " " .. tostring(event) .. " " .. tostring(err))
		end
	end
end

local function managers()
	local listed = rawget(_G, MANAGER_KEY)
	if type(listed) ~= "table" then
		listed = {}
		rawset(_G, MANAGER_KEY, listed)
	end
	return listed
end

function item.bind_manager(provider, work_fn, alias)
	if type(work_fn) ~= "function" then return false end
	managers()[tostring(provider)] = {work = work_fn, alias = type(alias) == "table" and alias or {}}
	return true
end

local function owner_provider(service_name)
	local ok, asm = pcall(service_assemble)
	if not ok or asm == nil or asm.owner_provider == nil then return nil end
	return asm.owner_provider(service_name, 2)
end

--- 跨模组广播。每个模组先跑完自己的 pre / normal / post，再轮到下一个模组。
--- 这里不会把所有模组的同一阶段合并成一次全局优先级调度。
--- checkout 原样交给 callback_manager.work；某个模组返回该值时，后面的模组不再收到这次事件。
function item.broadcast(event, runner, opts)
	if type(runner) ~= "function" then return end
	opts = opts or {}
	local entries = {}
	for provider, entry in pairs(managers()) do
		entries[#entries + 1] = {provider = provider, entry = entry}
	end
	local preferred = opts.owner_service and owner_provider(opts.owner_service) or nil
	local checkout = opts.checkout
	table.sort(entries, function(a, b)
		if preferred then
			if a.provider == preferred and b.provider ~= preferred then return true end
			if b.provider == preferred and a.provider ~= preferred then return false end
		end
		return a.provider < b.provider
	end)
	for i = 1, #entries do
		local entry = entries[i].entry
		local name = entry.alias[event] or event
		local ok, result = pcall(entry.work, name, runner, checkout, true)
		if not ok then
			print("[CallbackDispatcher] " .. entries[i].provider .. " " .. tostring(name) .. " " .. tostring(result))
		elseif checkout ~= nil and result == checkout then
			return checkout
		end
	end
end

function item.dispatch(event, ...)
	local n = select("#", ...)
	local a, b, c = ...
	item.broadcast(event, function(funct)
		if n <= 0 then return funct(nil) end
		if n == 1 then return funct(nil, a) end
		if n == 2 then return funct(nil, a, b) end
		return funct(nil, a, b, c)
	end)
end

function item.Init()
	service_assemble().register({
		name = SERVICE_NAME,
		provider = SERVICE_PROVIDER,
		protocol = SERVICE_PROTOCOL,
		version = {2, 0, 0},
		implementation = item,
		requires = {"subscribe", "unsubscribe", "work"},
		compatible = function() return true end,
	})
end

item.Init()

return item
