local actions = require("dockyard.ui.actions.volumes")
local data_state = require("dockyard.state")
local icons = require("dockyard.ui.icons")
local table_view = require("dockyard.ui.components.table")
local view = require("dockyard.ui.views.view")

local function build_rows(volumes)
	local rows = {}
	local sorted = vim.deepcopy(volumes or {})

	table.sort(sorted, function(a, b)
		return tostring(a.name or "") < tostring(b.name or "")
	end)

	for _, vol in ipairs(sorted) do
		table.insert(rows, {
			name = icons.volume_icon("default") .. " " .. (vol.name or "-"),
			driver = vol.driver or "-",
			scope = vol.scope or "-",
			mountpoint = vol.mountpoint or "-",
			_item = {
				kind = "volume",
				item = vol,
			},
		})
	end

	return rows
end

---@return table[]
local function status()
	local volumes = data_state.volumes.get_items()
	return {
		{
			text = string.format("%s %d", icons.volume_icon("default"), #volumes),
			hl_group = "DockyardFooterAccent",
		},
	}
end

local CELL_HL = { name = "DockyardName", driver = "DockyardImage", scope = "DockyardPorts" }

local function cell_hl(_, col)
	return CELL_HL[col.key] or "DockyardMuted"
end

---@param width number
---@param state DockyardViewState
---@return string[] lines, table line_map, table spans
local function body(width, state)
	local rows = build_rows(data_state.volumes.get_items())

	local lines, line_map, spans = table_view.render({
		width = width,
		margin = 1,
		columns = {
			{ key = "name", name = "Volume", min_width = 30 },
			{ key = "driver", name = "Driver", min_width = 10 },
			{ key = "scope", name = "Scope", min_width = 10 },
			{ key = "mountpoint", name = "Mountpoint", min_width = 20 },
		},
		rows = rows,
		cell_hl = cell_hl,
	})

	view.highlight_icons(lines, line_map, spans, state, { volume = icons.volume_icon("default") })

	return lines, line_map, spans
end

return view.new({
	name = "volumes",
	data = data_state.volumes,
	group = "Volumes",
	index = 50,
	keys = {
		{
			id = "volumes.remove",
			desc = "Remove selected volume",
			run = function(node, ctx)
				actions.remove(node.item, ctx.reload, ctx.notify)
			end,
			kind = "volume",
		},
		view.details,
		view.panel,
	},
	body = body,
	status = status,
})
