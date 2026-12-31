local config = require("dockyard.config")
local providers = require("lens.providers")

local M = {}

---@param container Container|{ name: string }
---@return string
function M.name(container)
	return (tostring(container.name or ""):gsub("^/", ""))
end

---The container's sources from `logs.containers`, or its docker logs.
---@param name string
---@return table[]
function M.sources(name)
	local out = {}
	for i, s in ipairs(config.options.logs.containers[name] or { {} }) do
		out[i] = vim.tbl_extend("keep", s, { type = "docker", container = name, name = name })
	end
	return out
end

---Reads the newest `size` logs that match the query, then adds new ones on top as they come.
---@param source table A lens source
---@param query string KQL
---@param size integer
---@param on_change fun(records: table[], err: string|nil) Gets all of them every time, newest first
---@return fun() stop
function M.watch(source, query, size, on_change)
	local provider = providers.get(source.type)
	local req = {
		query = query,
		language = provider.languages[1].name,
		filters = {},
		range = {},
		sort = "desc",
		size = size,
	}
	local stopped = false
	local stop_follow

	local cancel = provider.search(source, req, function(err, result)
		if stopped then
			return
		elseif not result then
			return on_change({}, err)
		end

		local records = result.records
		on_change(records)

		if provider.follow then
			stop_follow = provider.follow(source, req, function(new)
				if stopped or #new == 0 then
					return
				end
				local newest = {}
				for i = #new, 1, -1 do
					newest[#newest + 1] = new[i]
				end
				records = vim.list_slice(vim.list_extend(newest, records), 1, size)
				on_change(records)
			end, function(_, follow_err)
				if follow_err and not stopped then
					on_change(records, follow_err)
				end
			end)
		end
	end)

	return function()
		stopped = true
		if cancel then
			cancel()
		end
		if stop_follow then
			stop_follow()
		end
	end
end

return M
