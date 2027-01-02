local chart = require("dockyard.ui.components.chart")
local details = require("dockyard.ui.panel.details")
local highlights = require("dockyard.ui.highlights")
local icons = require("dockyard.ui.icons")
local log_render = require("dockyard.ui.logs.render")
local log_stream = require("dockyard.core.stream.logs.stream")
local stats_stream = require("dockyard.core.stream.stats.stream")
local table_view = require("dockyard.ui.components.table")
local top_stream = require("dockyard.core.stream.top.stream")
local ui_utils = require("dockyard.ui.utils")

---@type StatsStreamInstance|nil
local stats = nil
---@type TopStreamInstance|nil
local top = nil
---@type { name?: string, records?: table[], err?: string, stop?: fun() }
local logs = {}

local function render_panel()
	require("dockyard.ui.panel").render()
end

local function stop_stats()
	if stats then
		stats:stop()
		stats = nil
	end
end

---@param container_id string
---@return StatsStreamInstance
local function watch_stats(container_id)
	if stats and stats.container_id == container_id then
		return stats
	end

	stop_stats()
	stats = stats_stream.create({ max_history = 300, on_update = render_panel })
	stats:start(container_id)
	return stats
end

local function stop_top()
	if top then
		top:stop()
		top = nil
	end
end

---@param container_id string
---@return TopStreamInstance
local function watch_top(container_id)
	if top and top.container_id == container_id then
		return top
	end

	stop_top()
	top = top_stream.create({ on_update = render_panel })
	top:start(container_id)
	return top
end

local function stop_logs()
	if logs.stop then
		logs.stop()
	end
	logs = {}
end

---@param item Container
---@param width integer
---@return string[] lines, table[] spans
local function render_stats(item, width)
	local inst = watch_stats(item.id)
	local latest = inst.latest
	if not latest then
		return details.message("Waiting for stats...")
	end

	local lines = {}
	local spans = {}
	ui_utils.append_body(
		lines,
		spans,
		chart.render({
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
	)
	table.insert(lines, "")
	ui_utils.append_body(
		lines,
		spans,
		chart.render({
			data = inst:mem_data(),
			width = width,
			height = 6,
			title = "Memory",
			value = latest.mem_perc or "-",
			max = 100,
			hl_group = "DockyardChartMemory",
			title_hl = "DockyardChartMemory",
			value_hl = "DockyardChartMemory",
			margin = 1,
		})
	)

	details.section(lines, spans, "CPU Stats", {
		{ "Current", latest.cpu_perc or "-", "DockyardPorts" },
		{ "Average", string.format("%.2f%%", inst:cpu_avg()), "DockyardPorts" },
		{ "Peak", string.format("%.2f%%", inst:cpu_peak()), "DockyardPorts" },
	})
	details.section(lines, spans, "Memory Stats", {
		{ "Usage", latest.mem_usage or "-", "DockyardPorts" },
		{ "Percentage", latest.mem_perc or "-", "DockyardPorts" },
		{ "Peak", string.format("%.2f%%", inst:mem_peak()), "DockyardPorts" },
	})
	details.section(lines, spans, "I/O Stats", {
		{ "Network", latest.net_io or "-", "DockyardName" },
		{ "Block", latest.block_io or "-", "DockyardName" },
	})
	details.section(lines, spans, "Processes", {
		{ "PIDs", latest.pids or "-", "DockyardImage" },
	})
	return lines, spans
end

---@param item Container
---@param width integer
---@return string[] lines, table[] spans
local function render_top(item, width)
	local inst = watch_top(item.id)
	if #inst.rows == 0 then
		return details.message("Waiting for processes...")
	end

	local lines, _, spans = table_view.render({
		columns = inst.columns,
		rows = inst.rows,
		width = width,
		margin = 1,
		fill = false,
	})
	return lines, spans
end

---@param item Container
---@param width integer
---@param height integer
---@return string[] lines, table[] spans
local function render_logs(item, width, height)
	local name = log_stream.name(item)
	local source = log_stream.sources(name)[1]
	if logs.name ~= name then
		stop_logs()
		logs.name = name
		logs.stop = log_stream.watch(source, "", 100, function(records, err)
			logs.records = records
			logs.err = err
			render_panel()
		end)
	end

	if logs.err then
		return { "", "  " .. logs.err }, {}
	end

	-- chips(1) + blank(1) + tabs(2) + table header and spacer(2)
	local records = logs.records
	if records and height > 6 then
		records = vim.list_slice(records, 1, height - 6)
	end
	local lines, spans = log_render.lines(records, "", width, { columns = source.columns })
	return lines, spans
end

---@param data table
---@return string[] lines, table[] spans
local function render_config(data)
	local lines = {}
	local spans = {}
	local cfg = data.Config or {}
	local hc = data.HostConfig or {}
	local container_state = data.State or {}
	local net_settings = data.NetworkSettings or {}

	details.section(lines, spans, "General", {
		{ "Image", cfg.Image or "-" },
		{ "Cmd", details.command(cfg.Cmd) },
		{ "Entrypoint", details.command(cfg.Entrypoint) },
		{ "Working Dir", cfg.WorkingDir ~= "" and cfg.WorkingDir or "-" },
		{ "User", cfg.User ~= "" and cfg.User or "root" },
	})

	local state_rows = {
		{ "Started", details.time(container_state.StartedAt) },
		{ "Exit Code", tostring(container_state.ExitCode or 0) },
		{ "Health", container_state.Health and container_state.Health.Status or "-" },
	}
	if container_state.RestartCount and container_state.RestartCount > 0 then
		table.insert(state_rows, { "Restarts", tostring(container_state.RestartCount) })
	end
	details.section(lines, spans, "State", state_rows)

	local memory = (hc.Memory and hc.Memory > 0) and string.format("%.0f MB", hc.Memory / 1024 / 1024) or "unlimited"
	details.section(lines, spans, "Runtime", {
		{ "Restart Policy", (hc.RestartPolicy and hc.RestartPolicy.Name ~= "") and hc.RestartPolicy.Name or "no" },
		{ "Memory", memory },
		{ "CPU Shares", (hc.CpuShares and hc.CpuShares > 0) and tostring(hc.CpuShares) or "default" },
	})

	local net_rows = { { "Mode", hc.NetworkMode or "-" } }
	local networks = type(net_settings.Networks) == "table" and net_settings.Networks or {}
	for name, net in pairs(networks) do
		table.insert(net_rows, { name, (net.IPAddress and net.IPAddress ~= "") and net.IPAddress or "-" })
	end
	local ports = type(net_settings.Ports) == "table" and net_settings.Ports or {}
	for port, mapping in pairs(ports) do
		if type(mapping) == "table" and #mapping > 0 then
			local hosts = {}
			for _, m in ipairs(mapping) do
				table.insert(hosts, (m.HostIp or "0.0.0.0") .. ":" .. (m.HostPort or ""))
			end
			table.insert(net_rows, { port, table.concat(hosts, ", ") })
		end
	end
	details.section(lines, spans, "Network", net_rows)

	local mount_rows = {}
	for _, mount in ipairs(data.Mounts or {}) do
		table.insert(mount_rows, { mount.Destination or "", mount.Source or "" })
	end
	details.section(lines, spans, "Mounts", mount_rows)

	details.section(lines, spans, "Labels", details.sorted_rows(cfg.Labels))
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
		{ key = "stats", label = "Stats", render = render_stats, stop = stop_stats },
		{ key = "env", label = "Env", inspect = details.env },
		{ key = "config", label = "Configuration", inspect = render_config },
		{ key = "top", label = "Top", render = render_top, stop = stop_top },
		{ key = "logs", label = "Logs", render = render_logs, stop = stop_logs },
	},
}
