local actions = require("dockyard.ui.actions.networks")
local data_state = require("dockyard.state")
local icons = require("dockyard.ui.icons")
local table_view = require("dockyard.ui.components.table")
local view = require("dockyard.ui.views.view")

local function ts(x)
	local s = tostring(x or "")
	if s == "" then
		return "-"
	end

	s = s:gsub("T", " ")
	s = s:gsub("Z$", "")
	s = s:gsub("%.[0-9]+", "")
	s = s:gsub(" %+%d%d%d%d.*$", "")

	if #s >= 19 then
		return s:sub(1, 19)
	end

	return s
end

local function network_key(net)
	if net and net.id and net.id ~= "" then
		return "net:" .. tostring(net.id)
	end
	return "net:" .. tostring((net and net.name) or "<none>")
end

local function container_on_network(container, network_name)
	local value = tostring(container.networks or "")
	if value == "" then
		return false
	end

	for name in value:gmatch("([^,]+)") do
		if vim.trim(name) == network_name then
			return true
		end
	end

	return false
end

local function containers_for_network(net, containers)
	local out = {}
	for _, c in ipairs(containers or {}) do
		if container_on_network(c, net.name) then
			table.insert(out, c)
		end
	end

	table.sort(out, function(a, b)
		return tostring(a.name or "") < tostring(b.name or "")
	end)

	return out
end

---@param state DockyardViewState
local function build_network_parent_row(net, containers, state)
	local key = network_key(net)
	local children_src = containers_for_network(net, containers)

	local row = {
		kind = "network",
		key = key,
		name = icons.network_icon("default") .. " " .. (net.name or "-"),
		driver = net.driver or "-",
		scope = net.scope or "-",
		network_id = tostring(net.id or ""):sub(1, 12),
		created = ts(net.created),
		expanded = state.expanded[key],
		children = {},
		_item = {
			kind = "network",
			item = net,
			key = key,
		},
	}

	for _, c in ipairs(children_src) do
		table.insert(row.children, {
			name = view.container_icon(c, state) .. " " .. (c.name or c.id or "-"),
			network_id = tostring(c.id or ""):sub(1, 12),
			_item = {
				kind = "container",
				item = c,
			},
		})
	end

	return row
end

---@param state DockyardViewState
local function to_tree_rows(networks, containers, state)
	local rows = {}
	local sorted = vim.deepcopy(networks or {})

	table.sort(sorted, function(a, b)
		return tostring(a.name or "") < tostring(b.name or "")
	end)

	for _, net in ipairs(sorted) do
		table.insert(rows, build_network_parent_row(net, containers, state))
	end

	return rows
end

---@return table[]
local function status()
	local networks = data_state.networks.get_items()
	local containers = data_state.containers.get_items()
	local attached = 0
	for _, c in ipairs(containers) do
		if c.networks and c.networks ~= "" then
			attached = attached + 1
		end
	end

	return {
		{
			text = string.format("%s %d", icons.network_icon("default"), #networks),
			hl_group = "DockyardFooterAccent",
		},
		{
			text = string.format("%s %d", icons.view_icon("containers"), attached),
			hl_group = "DockyardFooterSuccess",
		},
	}
end

local NETWORK_HL = { name = "DockyardName", driver = "DockyardImage", scope = "DockyardPorts" }

local function cell_hl(row, col)
	return row.kind == "network" and NETWORK_HL[col.key] or "DockyardMuted"
end

---@param width number
---@param state DockyardViewState
---@return string[] lines, table line_map, table spans
local function body(width, state)
	local rows = to_tree_rows(data_state.networks.get_items(), data_state.containers.get_items(), state)

	local lines, line_map, spans = table_view.render({
		width = width,
		margin = 1,
		columns = {
			{ key = "name", name = "Network / Container", min_width = 30 },
			{ key = "driver", name = "Driver", min_width = 14 },
			{ key = "scope", name = "Scope", min_width = 10 },
			{ key = "network_id", name = "ID", min_width = 14 },
			{ key = "created", name = "Created", min_width = 14 },
		},
		rows = rows,
		tree = { default_expanded = true },
		cell_hl = cell_hl,
	})

	view.highlight_icons(lines, line_map, spans, state, { network = icons.network_icon("default") })

	return lines, line_map, spans
end

return view.new({
	name = "networks",
	data = data_state.networks,
	group = "Networks",
	index = 40,
	poll = true,
	keys = {
		{
			id = "ui.toggle_node",
			desc = "Expand / Collapse network",
			run = function(node, ctx)
				ctx.toggle(node)
			end,
			kind = "network",
		},
		{
			id = "networks.remove",
			desc = "Remove selected network",
			run = function(node, ctx)
				actions.remove(node.item, ctx.reload, ctx.notify)
			end,
			kind = "network",
		},
		view.details,
		view.panel,
	},
	body = body,
	status = status,
})
