local actions = require("dockyard.ui.actions.containers")
local data_state = require("dockyard.state")
local highlights = require("dockyard.ui.highlights")
local icons = require("dockyard.ui.icons")
local table_view = require("dockyard.ui.components.table")
local ui_state = require("dockyard.ui.state")
local view = require("dockyard.ui.views.view")

---@return table[]
local function status()
	local items = data_state.containers.get_items()
	local stats = {
		running = 0,
		paused = 0,
		restarting = 0,
		exited = 0,
	}

	for _, item in ipairs(items) do
		local st = item and item.status
		if st == "running" then
			stats.running = stats.running + 1
		elseif st == "paused" then
			stats.paused = stats.paused + 1
		elseif st == "restarting" or st == "starting" or st == "removing" then
			stats.restarting = stats.restarting + 1
		elseif st == "exited" then
			stats.exited = stats.exited + 1
		end
	end

	local segments = {}
	if stats.running > 0 then
		table.insert(segments, {
			text = string.format("%s %d", icons.container_icon("running"), stats.running),
			hl_group = "DockyardFooterSuccess",
		})
	end
	if stats.paused > 0 then
		table.insert(segments, {
			text = string.format("%s %d", icons.container_icon("paused"), stats.paused),
			hl_group = "DockyardFooterWarning",
		})
	end
	if stats.restarting > 0 then
		table.insert(segments, {
			text = string.format("%s %d", icons.container_icon("restarting"), stats.restarting),
			hl_group = "DockyardFooterPending",
		})
	end
	if stats.exited > 0 then
		table.insert(segments, {
			text = string.format("%s %d", icons.container_icon("exited"), stats.exited),
			hl_group = "DockyardFooterError",
		})
	end

	return segments
end

---@param width number
---@param state DockyardViewState
---@return string[] lines, table line_map, table spans
local function body(width, state)
	local rows = {}
	for _, c in ipairs(data_state.containers.get_items()) do
		table.insert(rows, {
			icon = view.container_icon(c, state),
			name = c.name or "-",
			image = c.image or "-",
			status = c.status_message or "-",
			ports = c.ports or "-",
			created = c.created_since or "-",
			_item = {
				kind = "container",
				item = c,
			},
		})
	end

	return table_view.render({
		columns = {
			{ key = "icon", name = " ", width = 2, min_width = 2, max_width = 2, gap_after = 0 },
			{ key = "name", name = "Name", min_width = 18, hl = "DockyardName" },
			{ key = "image", name = "Image", min_width = 20, hl = "DockyardImage" },
			{ key = "status", name = "Status", min_width = 14, hl = "DockyardMuted" },
			{ key = "ports", name = "Ports", min_width = 12, hl = "DockyardPorts" },
			{ key = "created", name = "Created", min_width = 10, hl = "DockyardMuted" },
		},
		rows = rows,
		width = width,
		margin = 1,
		cell_hl = function(row, col)
			if col.key == "icon" then
				return highlights.status_hl(row._item.item.status)
			end
			return nil
		end,
	})
end

return view.new({
	name = "containers",
	data = data_state.containers,
	group = "Containers",
	index = 20,
	poll = true,
	keys = {
		{
			id = "ui.toggle_node",
			desc = "Expand / Collapse compose project",
			run = function(node, ctx)
				ctx.toggle(node)
			end,
			kind = "compose_project",
		},
		{
			id = "containers.toggle_start_stop",
			desc = "Toggle Start / Stop",
			run = function(node, ctx)
				actions.toggle_start_stop(node.item, ctx.reload, ctx.notify)
			end,
			kind = "container",
		},
		{
			id = "containers.stop",
			desc = "Stop container",
			run = function(node, ctx)
				actions.stop(node.item, ctx.reload, ctx.notify)
			end,
			kind = "container",
		},
		{
			id = "containers.restart",
			desc = "Restart container",
			run = function(node, ctx)
				actions.restart(node.item, ctx.reload, ctx.notify)
			end,
			kind = "container",
		},
		{
			id = "containers.remove",
			desc = "Remove container",
			run = function(node, ctx)
				actions.remove(node.item, ctx.reload, ctx.notify)
			end,
			kind = "container",
		},
		{
			id = "containers.open_terminal",
			desc = "Open terminal",
			run = function(node)
				require("dockyard.ui.views.terminal").open(node.item.id, "sh", {
					mode = ui_state.mode,
					win = ui_state.win_id,
				})
			end,
			kind = "container",
		},
		{
			id = "containers.open_logs",
			desc = "Open logs",
			run = function(node)
				require("dockyard.ui.loglens").open(node.item)
			end,
			kind = "container",
		},
		view.details,
		view.panel,
		{
			id = "containers.open_files",
			desc = "Browse container filesystem",
			run = function(node)
				require("dockyard.files").open(node.item.name, "/")
			end,
			kind = "container",
		},
	},
	body = body,
	status = status,
})
