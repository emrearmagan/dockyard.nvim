---FIX: Holy please cleanup this mess, but works for now :))
local details = require("dockyard.ui.panel.details")
local panel_state = require("dockyard.ui.panel.state")
local icons = require("dockyard.ui.icons")
local highlights = require("dockyard.ui.highlights")
local log_core = require("dockyard.core.stream.loglens.core")
local table_renderer = require("dockyard.ui.components.table")
local highlighter = require("dockyard.ui.loglens.highlight")
local chart = require("dockyard.ui.components.chart")
local stats_stream = require("dockyard.core.stream.stats.stream")
local top_stream = require("dockyard.core.stream.top.stream")

local state = {
	stream_instance = nil,
	stats_instance = nil,
	stats_container_id = nil,
	top_instance = nil,
}

-- Log stream

local function stop_log_stream()
	if state.stream_instance then
		state.stream_instance:stop()
		state.stream_instance = nil
	end
end

local function ensure_log_stream(container)
	if
		state.stream_instance
		and state.stream_instance.container
		and state.stream_instance.container.id == container.id
	then
		return state.stream_instance
	end

	stop_log_stream()

	state.stream_instance = log_core.create({
		max_lines = 100,
		on_entries = function(_)
			require("dockyard.ui.panel").render()
		end,
	})

	local ok, err = state.stream_instance:start(container)
	if not ok then
		vim.notify("Panel: " .. tostring(err), vim.log.levels.ERROR)
		state.stream_instance = nil
		return nil
	end

	return state.stream_instance
end

-- Top stream

local function stop_top_stream()
	if state.top_instance then
		state.top_instance:stop()
		state.top_instance = nil
	end
end

local function ensure_top_stream(container_id)
	if state.top_instance and state.top_instance.container_id == container_id then
		return state.top_instance
	end

	stop_top_stream()

	state.top_instance = top_stream.create({
		on_update = function()
			require("dockyard.ui.panel").render()
		end,
	})

	state.top_instance:start(container_id)
	return state.top_instance
end

-- Stats stream

local function stop_stats_stream()
	if state.stats_instance then
		state.stats_instance:stop()
		state.stats_instance = nil
	end
end

local function ensure_stats_stream(container_id)
	if state.stats_instance and state.stats_container_id == container_id then
		return state.stats_instance
	end

	stop_stats_stream()

	state.stats_instance = stats_stream.create({
		max_history = 300,
		on_update = function()
			require("dockyard.ui.panel").render()
		end,
	})

	state.stats_container_id = container_id
	state.stats_instance:start(container_id)
	return state.stats_instance
end

-- Logs tab rendering

---@param rows table[]
---@param order string[]|nil
---@return table[]
local function infer_columns(rows, order)
	local first = rows[1]
	if type(first) ~= "table" then
		return {}
	end

	local cols = {}
	if type(order) == "table" then
		for _, key in ipairs(order) do
			if type(key) == "string" and first[key] ~= nil then
				table.insert(cols, { key = key, name = key:gsub("^%l", string.upper) })
			end
		end
	else
		for key, _ in pairs(first) do
			table.insert(cols, { key = key, name = key:gsub("^%l", string.upper) })
		end
	end

	return cols
end

---@param entries LogLensEntry[]
---@return table[] rows
local function entries_to_rows(entries)
	local rows = {}
	for _, entry in ipairs(entries) do
		if type(entry) == "table" and type(entry.data) == "table" then
			table.insert(rows, entry.data)
		end
	end
	return rows
end

---@param width number
---@param height number|nil
---@return string[] lines, table[] spans
local function render_logs(width, height)
	local node = panel_state.current_node
	if not node or not node.item then
		return { "", "  No container selected" }, {}
	end

	local inst = ensure_log_stream(node.item)
	if not inst then
		return { "", "  Failed to start log stream" }, {}
	end

	if #inst.entries == 0 then
		local lines = { "", "  Waiting for logs..." }
		local spans = {
			{ line = 1, start_col = 2, end_col = #lines[2], hl_group = "DockyardMuted" },
		}
		return lines, spans
	end

	-- chips(1) + blank(1) + tabs(2) + table header+divider(2) = 6 fixed lines
	local entries = inst.entries
	if height and height > 6 then
		local max_rows = height - 6
		if #entries > max_rows then
			local sliced = {}
			for i = #entries - max_rows + 1, #entries do
				table.insert(sliced, entries[i])
			end
			entries = sliced
		end
	end

	local source = inst.active_source or {}
	local rows = entries_to_rows(entries)
	local columns = infer_columns(rows, source._order)
	if #columns == 0 then
		return { "", "  No log data" }, {}
	end

	local tbl_lines, _, tbl_spans = table_renderer.render({
		columns = columns,
		rows = rows,
		width = width,
		margin = 1,
		fill = false,
	})

	local rules = highlighter.normalize_rules(source.highlights)
	if #rules > 0 then
		for i = 3, #tbl_lines do
			local hl_spans = highlighter.find_spans(tbl_lines[i], rules, i - 1, 0)
			for _, s in ipairs(hl_spans) do
				table.insert(tbl_spans, s)
			end
		end
	end

	return tbl_lines, tbl_spans
end

-- Stats tab rendering

---@param width number
---@return string[] lines, table[] spans
local function render_stats(width)
	local node = panel_state.current_node
	if not node or not node.item then
		return { "", "  No container selected" }, {}
	end

	local inst = ensure_stats_stream(node.item.id)
	if not inst then
		return { "", "  Failed to start stats stream" }, {}
	end

	if not inst.latest then
		local lines = { "", "  Waiting for stats..." }
		local spans = {
			{ line = 1, start_col = 2, end_col = #lines[2], hl_group = "DockyardMuted" },
		}
		return lines, spans
	end

	local lines = {}
	local spans = {}
	local latest = inst.latest

	-- CPU chart
	local cpu_lines, cpu_spans = chart.render({
		data = inst:cpu_data(),
		width = width,
		height = 6,
		title = "CPU",
		value = latest.cpu_perc or "-",
		hl_group = "DockyardChartCPU",
		title_hl = "DockyardChartCPU",
		value_hl = "DockyardChartCPU",
		margin = 1,
	})

	local cpu_start = #lines
	for _, l in ipairs(cpu_lines) do
		table.insert(lines, l)
	end
	for _, s in ipairs(cpu_spans) do
		s.line = s.line + cpu_start
		table.insert(spans, s)
	end

	table.insert(lines, "")

	-- Memory chart
	local mem_lines, mem_spans = chart.render({
		data = inst:mem_data(),
		width = width,
		height = 6,
		title = "Memory",
		value = latest.mem_perc or "-",
		hl_group = "DockyardChartMemory",
		title_hl = "DockyardChartMemory",
		value_hl = "DockyardChartMemory",
		margin = 1,
	})

	local mem_start = #lines
	for _, l in ipairs(mem_lines) do
		table.insert(lines, l)
	end
	for _, s in ipairs(mem_spans) do
		s.line = s.line + mem_start
		table.insert(spans, s)
	end

	table.insert(lines, "")

	-- Detail sections
	details.section(lines, spans, "CPU Stats", {
		{ "Current", latest.cpu_perc or "-", "DockyardPorts" },
		{ "Average", string.format("%.2f%%", inst:cpu_avg()), "DockyardPorts" },
		{ "Peak", string.format("%.2f%%", inst:cpu_peak()), "DockyardPorts" },
	})

	table.insert(lines, "")

	details.section(lines, spans, "Memory Stats", {
		{ "Usage", latest.mem_usage or "-", "DockyardPorts" },
		{ "Percentage", latest.mem_perc or "-", "DockyardPorts" },
		{ "Peak", string.format("%.2f%%", inst:mem_peak()), "DockyardPorts" },
	})

	table.insert(lines, "")

	details.section(lines, spans, "I/O Stats", {
		{ "Network", latest.net_io or "-", "DockyardName" },
		{ "Block", latest.block_io or "-", "DockyardName" },
	})

	table.insert(lines, "")

	details.section(lines, spans, "Processes", {
		{ "PIDs", latest.pids or "-", "DockyardImage" },
	})

	return lines, spans
end

-- Top tab rendering

---@param width number
---@return string[] lines, table[] spans
local function render_top(width)
	local node = panel_state.current_node
	if not node or not node.item then
		return { "", "  No container selected" }, {}
	end

	local inst = ensure_top_stream(node.item.id)
	if not inst then
		return { "", "  Failed to start top stream" }, {}
	end

	if #inst.rows == 0 then
		local lines = { "", "  Waiting for processes..." }
		local spans = {
			{ line = 1, start_col = 2, end_col = #lines[2], hl_group = "DockyardMuted" },
		}
		return lines, spans
	end

	local tbl_lines, _, tbl_spans = table_renderer.render({
		columns = inst.columns,
		rows = inst.rows,
		width = width,
		margin = 1,
		fill = false,
	})

	return tbl_lines, tbl_spans
end

-- Config tab rendering

---@param data table
---@return string[] lines, table[] spans
local function render_config(data)
	local lines = {}
	local spans = {}
	local cfg = data.Config or {}
	local hc = data.HostConfig or {}
	local container_state = data.State or {}
	local net_settings = data.NetworkSettings or {}

	-- General
	local cmd = type(cfg.Cmd) == "table" and table.concat(cfg.Cmd, " ") or tostring(cfg.Cmd or "-")
	local entrypoint = type(cfg.Entrypoint) == "table" and table.concat(cfg.Entrypoint, " ")
		or tostring(cfg.Entrypoint or "")
	details.section(lines, spans, "General", {
		{ "Image", cfg.Image or "-" },
		{ "Cmd", cmd ~= "" and cmd or "-" },
		{ "Entrypoint", entrypoint ~= "" and entrypoint or "-" },
		{ "Working Dir", (cfg.WorkingDir ~= "") and cfg.WorkingDir or "-" },
		{ "User", (cfg.User and cfg.User ~= "") and cfg.User or "root" },
	})

	-- State
	table.insert(lines, "")
	local started = type(container_state.StartedAt) == "string" and container_state.StartedAt:sub(1, 19):gsub("T", " ")
		or "-"
	local health = container_state.Health and container_state.Health.Status or "-"
	local state_rows = {
		{ "Started", started },
		{ "Exit Code", tostring(container_state.ExitCode or 0) },
		{ "Health", health },
	}
	if container_state.RestartCount and container_state.RestartCount > 0 then
		table.insert(state_rows, { "Restarts", tostring(container_state.RestartCount) })
	end
	details.section(lines, spans, "State", state_rows)

	-- Runtime
	table.insert(lines, "")
	local memory = (hc.Memory and hc.Memory > 0) and string.format("%.0f MB", hc.Memory / 1024 / 1024) or "unlimited"
	local cpu = (hc.CpuShares and hc.CpuShares > 0) and tostring(hc.CpuShares) or "default"
	local restart = (hc.RestartPolicy and hc.RestartPolicy.Name ~= "") and hc.RestartPolicy.Name or "no"
	details.section(lines, spans, "Runtime", {
		{ "Restart Policy", restart },
		{ "Memory", memory },
		{ "CPU Shares", cpu },
	})

	-- Network
	table.insert(lines, "")
	local net_rows = { { "Mode", hc.NetworkMode or "-" } }
	local networks = type(net_settings.Networks) == "table" and net_settings.Networks or {}
	for name, net in pairs(networks) do
		local ip = (net.IPAddress and net.IPAddress ~= "") and net.IPAddress or "-"
		table.insert(net_rows, { name, ip })
	end
	local ports = type(net_settings.Ports) == "table" and net_settings.Ports or {}
	for port, mapping in pairs(ports) do
		if type(mapping) == "table" and #mapping > 0 then
			local parts = {}
			for _, m in ipairs(mapping) do
				table.insert(parts, (m.HostIp or "0.0.0.0") .. ":" .. (m.HostPort or ""))
			end
			table.insert(net_rows, { port, table.concat(parts, ", ") })
		end
	end
	details.section(lines, spans, "Network", net_rows)

	-- Mounts
	local mounts = data.Mounts or {}
	if #mounts > 0 then
		table.insert(lines, "")
		local mount_rows = {}
		for _, mount in ipairs(mounts) do
			local src = mount.Source or ""
			local dst = mount.Destination or ""
			table.insert(mount_rows, { dst, src })
		end
		details.section(lines, spans, "Mounts", mount_rows)
	end

	-- Labels
	local labels = type(cfg.Labels) == "table" and cfg.Labels or {}
	if next(labels) then
		table.insert(lines, "")
		local label_rows = {}
		for k, v in pairs(labels) do
			table.insert(label_rows, { k, v })
		end
		table.sort(label_rows, function(a, b)
			return a[1] < b[1]
		end)
		details.section(lines, spans, "Labels", label_rows)
	end

	return lines, spans
end

---@type DockyardPanelController
return {
	chips = function(item)
		local items = {
			{
				text = string.format("%s %s", icons.container_icon(item.status), (item.status or "unknown"):upper()),
				hl_group = highlights.status_hl(item.status),
			},
			{
				text = string.format("%s %s", icons.image_icon("image"), item.image or "-"),
				hl_group = "DockyardImage",
			},
		}
		if item.ports and item.ports ~= "" then
			table.insert(items, {
				text = string.format("%s %s", icons.view_icon("networks"), item.ports),
				hl_group = "DockyardPorts",
			})
		end
		return items
	end,
	tabs = {
		{ key = "logs", label = "Logs", render = render_logs, stop = stop_log_stream },
		{ key = "stats", label = "Stats", render = render_stats, stop = stop_stats_stream },
		{ key = "env", label = "Env", inspect = details.env },
		{ key = "config", label = "Configuration", inspect = render_config },
		{ key = "top", label = "Top", render = render_top, stop = stop_top_stream },
	},
}
