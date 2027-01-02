local containers = require("dockyard.ui.views.containers")
local data_state = require("dockyard.state")
local icons = require("dockyard.ui.icons")
local table_view = require("dockyard.ui.components.table")
local view = require("dockyard.ui.views.view")

local PROJECT_HL = { name = "DockyardName" }
local CONTAINER_HL = { image = "DockyardImage", ports = "DockyardPorts" }

---@param c Container
---@param name string
---@param state DockyardViewState
local function container_row(c, name, state)
	return {
		name = view.container_icon(c, state) .. " " .. name,
		image = c.image or "-",
		status = c.status_message or "-",
		ports = c.ports or "-",
		created = c.created_since or "-",
		_item = {
			kind = "container",
			item = c,
		},
	}
end

---@param items Container[]
---@param state DockyardViewState
local function build_rows(items, state)
	local projects = {}
	local project_order = {}
	local standalone = {}

	for _, c in ipairs(items) do
		if c.compose_project then
			if not projects[c.compose_project] then
				projects[c.compose_project] = {}
				table.insert(project_order, c.compose_project)
			end
			table.insert(projects[c.compose_project], c)
		else
			table.insert(standalone, c)
		end
	end

	table.sort(project_order)

	local rows = {}
	for _, project_name in ipairs(project_order) do
		local members = projects[project_name]
		table.sort(members, function(a, b)
			return (a.compose_service or a.name or "") < (b.compose_service or b.name or "")
		end)

		local key = "compose:" .. project_name
		local children = {}
		for _, c in ipairs(members) do
			table.insert(children, container_row(c, c.compose_service or c.name or "-", state))
		end

		table.insert(rows, {
			kind = "compose_project",
			key = key,
			name = icons.view_icon("containers") .. " " .. project_name,
			expanded = state.expanded[key],
			children = children,
			_item = {
				kind = "compose_project",
				key = key,
			},
		})
	end

	for _, c in ipairs(standalone) do
		table.insert(rows, container_row(c, c.name or "-", state))
	end

	return rows
end

local function cell_hl(row, col)
	local hl = row.kind == "compose_project" and PROJECT_HL or CONTAINER_HL
	return hl[col.key] or "DockyardMuted"
end

---@param width number
---@param state DockyardViewState
---@return string[] lines, table line_map, table spans
local function body(width, state)
	local lines, line_map, spans = table_view.render({
		columns = {
			{ key = "name", name = "Name / Service" },
			{ key = "image", name = "Image" },
			{ key = "status", name = "Status" },
			{ key = "ports", name = "Ports" },
			{ key = "created", name = "Created" },
		},
		rows = build_rows(data_state.containers.get_items(), state),
		width = width,
		margin = 1,
		tree = { default_expanded = true },
		cell_hl = cell_hl,
	})

	view.highlight_icons(lines, line_map, spans, state, { compose_project = icons.view_icon("containers") })

	return lines, line_map, spans
end

local toggle = {
	id = "ui.toggle_node",
	desc = "Expand / Collapse compose project",
	run = function(node, ctx)
		ctx.toggle(node)
	end,
	kind = "compose_project",
}

return view.new(vim.tbl_extend("force", containers.def, {
	name = "compose",
	body = body,
	keys = vim.list_extend({ toggle }, containers.def.keys),
}))
