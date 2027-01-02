local actions = require("dockyard.ui.actions.volumes")
local data_state = require("dockyard.state")
local icons = require("dockyard.ui.icons")
local table_view = require("dockyard.ui.components.table")
local view = require("dockyard.ui.views.view")

local CELL_HL = { name = "DockyardName", driver = "DockyardImage", scope = "DockyardPorts" }

local function build_rows()
	local volumes = vim.list_extend({}, data_state.volumes.get_items())
	table.sort(volumes, function(a, b)
		return tostring(a.name or "") < tostring(b.name or "")
	end)

	local rows = {}
	for _, vol in ipairs(volumes) do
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
	return {
		{
			text = string.format("%s %d", icons.volume_icon("default"), #data_state.volumes.get_items()),
			hl_group = "DockyardFooterAccent",
		},
	}
end

local function cell_hl(_, col)
	return CELL_HL[col.key] or "DockyardMuted"
end

---@param width number
---@param state DockyardViewState
---@return string[] lines, table line_map, table spans
local function body(width, state)
	local lines, line_map, spans = table_view.render({
		width = width,
		margin = 1,
		columns = {
			{ key = "name", name = "Volume" },
			{ key = "driver", name = "Driver" },
			{ key = "scope", name = "Scope" },
			{ key = "mountpoint", name = "Mountpoint" },
		},
		rows = build_rows(),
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
				actions.remove(node.item, ctx)
			end,
			kind = "volume",
		},
		view.details,
		view.panel,
	},
	body = body,
	status = status,
})
