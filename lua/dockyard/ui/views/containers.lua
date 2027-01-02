local actions = require("dockyard.ui.actions.containers")
local config = require("dockyard.config")
local data_state = require("dockyard.state")
local highlights = require("dockyard.ui.highlights")
local icons = require("dockyard.ui.icons")
local table_view = require("dockyard.ui.components.table")
local view = require("dockyard.ui.views.view")

local STATUS_HL = {
	{ status = "running", hl = "DockyardFooterSuccess" },
	{ status = "paused", hl = "DockyardFooterWarning" },
	{ status = "restarting", hl = "DockyardFooterPending" },
	{ status = "exited", hl = "DockyardFooterError" },
}

---@return table[]
local function status()
	local counts = {}
	for _, c in ipairs(data_state.containers.get_items()) do
		local st = (c.status == "starting" or c.status == "removing") and "restarting" or c.status
		if st then
			counts[st] = (counts[st] or 0) + 1
		end
	end

	local segments = {}
	for _, s in ipairs(STATUS_HL) do
		if counts[s.status] then
			table.insert(segments, {
				text = string.format("%s %d", icons.container_icon(s.status), counts[s.status]),
				hl_group = s.hl,
			})
		end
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
			{ key = "icon", name = " ", width = 2, gap_after = 0 },
			{ key = "name", name = "Name", hl = "DockyardName" },
			{ key = "image", name = "Image", hl = "DockyardImage" },
			{ key = "status", name = "Status", hl = "DockyardMuted" },
			{ key = "ports", name = "Ports", hl = "DockyardPorts" },
			{ key = "created", name = "Created", hl = "DockyardMuted" },
		},
		rows = rows,
		width = width,
		margin = 1,
		cell_hl = function(row, col)
			if col.key == "icon" then
				return highlights.status_hl(row._item.item.status)
			end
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
			id = "containers.toggle_start_stop",
			desc = "Toggle Start / Stop",
			run = function(node, ctx)
				actions.toggle_start_stop(node.item, ctx)
			end,
			kind = "container",
		},
		{
			id = "containers.stop",
			desc = "Stop container",
			run = function(node, ctx)
				actions.stop(node.item, ctx)
			end,
			kind = "container",
		},
		{
			id = "containers.restart",
			desc = "Restart container",
			run = function(node, ctx)
				actions.restart(node.item, ctx)
			end,
			kind = "container",
		},
		{
			id = "containers.remove",
			desc = "Remove container",
			run = function(node, ctx)
				actions.remove(node.item, ctx)
			end,
			kind = "container",
		},
		{
			id = "containers.open_terminal",
			desc = "Open terminal",
			run = function(node)
				config.options.terminal("docker exec -it " .. node.item.id .. " sh")
			end,
			kind = "container",
		},
		{
			id = "containers.open_logs",
			desc = "Open logs",
			run = function(node)
				require("dockyard.ui.logs").open(node.item)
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
