local M = {}

---@alias ContainerStatus
---| "created"
---| "running"
---| "paused"
---| "starting"
---| "restarting"
---| "removing"
---| "exited"
---| "dead"
---| "unknown"

---@class Container
---@field id string
---@field name string
---@field image string
---@field command string
---@field status ContainerStatus
---@field status_message string
---@field ports string
---@field networks string
---@field created string
---@field created_since string
---@field labels string
---@field compose_project string|nil
---@field compose_service string|nil

---@class Image
---@field id string
---@field repository string
---@field tag string
---@field created string
---@field created_since string
---@field size string

---@class Network
---@field id string
---@field name string
---@field driver string
---@field scope string
---@field created string

---@class Volume
---@field name string
---@field driver string
---@field mountpoint string
---@field scope string
---@field labels string

---@class ContainerStats
---@field cpu_perc string
---@field mem_usage string
---@field mem_perc string
---@field net_io string
---@field block_io string
---@field pids string

local DOCKER_STATES = {
	created = true,
	running = true,
	paused = true,
	restarting = true,
	removing = true,
	exited = true,
	dead = true,
}

---@param labels string|nil
---@param key string
---@return string|nil
local function label_value(labels, key)
	if type(labels) ~= "string" then
		return nil
	end
	for pair in labels:gmatch("([^,]+)") do
		local k, val = pair:match("^(.-)=(.*)$")
		if k == key and val ~= "" then
			return val
		end
	end
	return nil
end

---@param ports string|nil
---@return string
local function format_ports(ports)
	local seen = {}
	local result = {}
	for part in (ports or ""):gmatch("[^,]+") do
		local host, container = part:match(":(%d+%-?%d*)%->(%d+%-?%d*)")
		local port = host and (host .. "→" .. container) or part:match("^%s*(%d+%-?%d*)/tcp")
		if port and not seen[port] then
			seen[port] = true
			table.insert(result, port)
		end
	end
	return table.concat(result, ", ")
end

---@param state string
---@param message string|nil
---@return string
local function normalize_status(state, message)
	if state ~= "running" then
		return DOCKER_STATES[state] and state or "unknown"
	end
	message = message or ""
	if message:find("(health: starting)", 1, true) or message:find("(starting)", 1, true) then
		return "starting"
	end
	if message:find("(unhealthy)", 1, true) then
		return "dead"
	end
	return "running"
end

---@param args string[]
---@param callback fun(result: { ok: boolean, data?: table[], error?: string })
local function list(args, callback)
	M.run(args, function(result)
		if not result.ok then
			return callback({ ok = false, error = result.error })
		end
		local items = {}
		for line in result.data:gmatch("[^\r\n]+") do
			local ok, item = pcall(vim.json.decode, line)
			if ok and item then
				table.insert(items, item)
			end
		end
		callback({ ok = true, data = items })
	end)
end

---@param container Container|nil
---@return boolean
function M.is_transitional_status(container)
	if not container or not container.status_message then
		return false
	end
	return container.status == "restarting" or container.status == "starting" or container.status == "removing"
end

---@param containers Container[]|nil
---@return boolean
function M.has_transitional_status(containers)
	for _, container in ipairs(containers or {}) do
		if M.is_transitional_status(container) then
			return true
		end
	end
	return false
end

---@param args string[]
---@param callback fun(result: { ok: boolean, data?: string, error?: string })
function M.run(args, callback)
	local cmd = vim.list_extend({ "docker" }, args)
	local ok, err = pcall(vim.system, cmd, { text = true }, function(result)
		vim.schedule(function()
			if result.code == 0 then
				callback({ ok = true, data = result.stdout or "" })
			else
				local stderr = vim.trim(result.stderr or "")
				callback({ ok = false, error = stderr ~= "" and stderr or "Docker command failed" })
			end
		end)
	end)

	if not ok then
		vim.schedule(function()
			callback({ ok = false, error = tostring(err) })
		end)
	end
end

---@param callback fun(result: { ok: boolean, data?: Container[], error?: string })
function M.list_containers(callback)
	local format = table.concat({
		"{",
		'  "id": {{json .ID}},',
		'  "name": {{json .Names}},',
		'  "image": {{json .Image}},',
		'  "command": {{json .Command}},',
		'  "status": {{json .State}},',
		'  "status_message": {{json .Status}},',
		'  "ports": {{json .Ports}},',
		'  "networks": {{json .Networks}},',
		'  "created": {{json .CreatedAt}},',
		'  "created_since": {{json .RunningFor}},',
		'  "labels": {{json .Labels}}',
		"}",
	}, "")

	M.run({ "ps", "-a", "--format", format }, function(result)
		if not result.ok then
			return callback({ ok = false, error = result.error })
		end

		---@type Container[]
		local containers = {}
		for line in result.data:gmatch("[^\r\n]+") do
			local ok, container = pcall(vim.json.decode, line)
			if ok and container then
				container.status = normalize_status(container.status, container.status_message)
				container.compose_project = label_value(container.labels, "com.docker.compose.project")
				container.compose_service = label_value(container.labels, "com.docker.compose.service")
				container.ports = format_ports(container.ports)
				table.insert(containers, container)
			else
				vim.notify("Failed to parse container line: " .. line, vim.log.levels.WARN)
			end
		end

		callback({ ok = true, data = containers })
	end)
end

---@param callback fun(result: { ok: boolean, data?: Image[], error?: string })
function M.list_images(callback)
	local format = table.concat({
		"{",
		'  "id": {{json .ID}},',
		'  "repository": {{json .Repository}},',
		'  "tag": {{json .Tag}},',
		'  "created": {{json .CreatedAt}},',
		'  "created_since": {{json .CreatedSince}},',
		'  "size": {{json .Size}}',
		"}",
	}, "")
	list({ "images", "--format", format }, callback)
end

---@param callback fun(result: { ok: boolean, data?: Network[], error?: string })
function M.list_networks(callback)
	local format = table.concat({
		"{",
		'  "id": {{json .ID}},',
		'  "name": {{json .Name}},',
		'  "driver": {{json .Driver}},',
		'  "scope": {{json .Scope}},',
		'  "created": {{json .CreatedAt}}',
		"}",
	}, "")
	list({ "network", "ls", "--format", format }, callback)
end

---@param callback fun(result: { ok: boolean, data?: Volume[], error?: string })
function M.list_volumes(callback)
	local format = table.concat({
		"{",
		'  "name": {{json .Name}},',
		'  "driver": {{json .Driver}},',
		'  "mountpoint": {{json .Mountpoint}},',
		'  "scope": {{json .Scope}},',
		'  "labels": {{json .Labels}}',
		"}",
	}, "")
	list({ "volume", "ls", "--format", format }, callback)
end

---@param volume_name string
---@param callback fun(result: { ok: boolean, error?: string })
function M.volume_remove(volume_name, callback)
	M.run({ "volume", "rm", volume_name }, callback)
end

---@param container_id string
---@param action "start"|"stop"|"restart"|"rm"
---@param callback fun(result: { ok: boolean, error?: string })
function M.container_action(container_id, action, callback)
	M.run({ action, container_id }, callback)
end

---@param image_id string
---@param callback fun(result: { ok: boolean, error?: string })
function M.image_remove(image_id, callback)
	M.run({ "image", "rm", image_id }, callback)
end

---@param callback fun(result: { ok: boolean, error?: string })
function M.image_prune(callback)
	M.run({ "image", "prune", "-f", "-a" }, callback)
end

---@param network_id string
---@param callback fun(result: { ok: boolean, error?: string })
function M.network_remove(network_id, callback)
	M.run({ "network", "rm", network_id }, callback)
end

---@param container_id string
---@param on_stats fun(data: ContainerStats)
---@return fun() stop
function M.stream_stats(container_id, on_stats)
	local format = table.concat({
		"{",
		'  "cpu_perc": {{json .CPUPerc}},',
		'  "mem_usage": {{json .MemUsage}},',
		'  "mem_perc": {{json .MemPerc}},',
		'  "net_io": {{json .NetIO}},',
		'  "block_io": {{json .BlockIO}},',
		'  "pids": {{json .PIDs}}',
		"}",
	}, "")

	local job_id = vim.fn.jobstart({ "docker", "stats", "--format", format, container_id }, {
		on_stdout = function(_, data)
			for _, line in ipairs(data) do
				-- Strip ANSI escape sequences (Docker uses ESC[H / ESC[K for terminal refresh)
				line = line:gsub("\027%[[%d;]*[A-Za-z]", ""):gsub("\r", ""):match("^%s*(.-)%s*$")
				if line ~= "" then
					local ok, parsed = pcall(vim.json.decode, line)
					if ok and parsed then
						on_stats(parsed)
					end
				end
			end
		end,
	})

	return function()
		if job_id and job_id > 0 then
			pcall(vim.fn.jobstop, job_id)
		end
	end
end

---@param container_id string
---@param callback fun(result: { ok: boolean, data?: string, error?: string })
function M.container_top(container_id, callback)
	M.run({ "top", container_id }, callback)
end

---@param kind "container"|"image"|"network"|"volume"
---@param id string
---@param callback fun(result: { ok: boolean, data?: table, error?: string })
function M.inspect(kind, id, callback)
	M.run({ "inspect", "--type", kind, id }, function(result)
		if not result.ok then
			return callback({ ok = false, error = result.error })
		end

		local ok, parsed = pcall(vim.json.decode, result.data)
		if ok and parsed and #parsed > 0 then
			callback({ ok = true, data = parsed[1] })
		else
			callback({ ok = false, error = "Failed to parse inspect data" })
		end
	end)
end

return M
