local docker = require("dockyard.core.docker")

local M = {}

---@class StatsSnapshot
---@field cpu number
---@field mem number

---@param value string|nil
---@return number
local function percent(value)
	return tonumber((value or ""):match("([%d%.]+)")) or 0
end

---@param history StatsSnapshot[]
---@param key "cpu"|"mem"
---@return number[]
local function values(history, key)
	local out = {}
	for _, snapshot in ipairs(history) do
		table.insert(out, snapshot[key])
	end
	return out
end

---@param history StatsSnapshot[]
---@param key "cpu"|"mem"
---@return number
local function peak(history, key)
	local max = 0
	for _, snapshot in ipairs(history) do
		max = math.max(max, snapshot[key])
	end
	return max
end

---@param opts? { on_update?: fun(), max_history?: number }
---@return StatsStreamInstance
function M.create(opts)
	opts = opts or {}

	---@class StatsStreamInstance
	---@field container_id string|nil
	---@field history StatsSnapshot[]
	---@field latest ContainerStats|nil
	---@field max_history number
	---@field _stop_fn fun()|nil
	local instance = {
		container_id = nil,
		history = {},
		latest = nil,
		max_history = opts.max_history or 60,
		_stop_fn = nil,
	}

	---@param container_id string
	function instance:start(container_id)
		self:stop()
		self.container_id = container_id
		self.history = {}
		self.latest = nil

		self._stop_fn = docker.stream_stats(container_id, function(data)
			self.latest = data
			table.insert(self.history, { cpu = percent(data.cpu_perc), mem = percent(data.mem_perc) })
			while #self.history > self.max_history do
				table.remove(self.history, 1)
			end
			if opts.on_update then
				opts.on_update()
			end
		end)
	end

	function instance:stop()
		if self._stop_fn then
			self._stop_fn()
			self._stop_fn = nil
		end
		self.container_id = nil
	end

	---@return number[]
	function instance:cpu_data()
		return values(self.history, "cpu")
	end

	---@return number[]
	function instance:mem_data()
		return values(self.history, "mem")
	end

	---@return number
	function instance:cpu_avg()
		if #self.history == 0 then
			return 0
		end
		local sum = 0
		for _, snapshot in ipairs(self.history) do
			sum = sum + snapshot.cpu
		end
		return sum / #self.history
	end

	---@return number
	function instance:cpu_peak()
		return peak(self.history, "cpu")
	end

	---@return number
	function instance:mem_peak()
		return peak(self.history, "mem")
	end

	return instance
end

return M
