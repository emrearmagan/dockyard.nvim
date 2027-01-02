local actions = require("dockyard.ui.actions.networks")
local data_state = require("dockyard.state")
local icons = require("dockyard.ui.icons")
local table_view = require("dockyard.ui.components.table")
local view = require("dockyard.ui.views.view")

local NETWORK_HL = { name = "DockyardName", driver = "DockyardImage", scope = "DockyardPorts" }

---@param created string|nil
---@return string
local function format_created(created)
	local s = tostring(created or "")
	if s == "" then
		return "-"
	end

	s = s:gsub("T", " ")
	s = s:gsub("Z$", "")
	s = s:gsub("%.[0-9]+", "")
	s = s:gsub(" %+%d%d%d%d.*$", "")
	return s:sub(1, 19)
end

---@param net Network
---@return string
local function network_key(net)
	if net.id and net.id ~= "" then
		return "net:" .. tostring(net.id)
	end
	return "net:" .. tostring(net.name or "<none>")
end

---@param container Container
---@param network_name string
---@return boolean
local function container_on_network(container, network_name)
	for name in tostring(container.networks or ""):gmatch("([^,]+)") do
		if vim.trim(name) == network_name then
			return true
		end
	end
	return false
end

---@param net Network
---@param containers Container[]
---@return Container[]
local function containers_for_network(net, containers)
	local out = {}
	for _, c in ipairs(containers) do
		if container_on_network(c, net.name) then
			table.insert(out, c)
		end
	end

	table.sort(out, function(a, b)
		return tostring(a.name or "") < tostring(b.name or "")
	end)
	return out
end

---@param net Network
---@param containers Container[]
---@param state DockyardViewState
local function network_row(net, containers, state)
	local key = network_key(net)
	local children = {}
	for _, c in ipairs(containers_for_network(net, containers)) do
		table.insert(children, {
			name = view.container_icon(c, state) .. " " .. (c.name or c.id or "-"),
			network_id = tostring(c.id or ""):sub(1, 12),
			_item = {
				kind = "container",
				item = c,
			},
		})
	end

	return {
		kind = "network",
		key = key,
		name = icons.network_icon("default") .. " " .. (net.name or "-"),
		driver = net.driver or "-",
		scope = net.scope or "-",
		network_id = tostring(net.id or ""):sub(1, 12),
		created = format_created(net.created),
		expanded = state.expanded[key],
		children = children,
		_item = {
			kind = "network",
			item = net,
			key = key,
		},
	}
end

---@param state DockyardViewState
local function build_rows(state)
	local networks = vim.list_extend({}, data_state.networks.get_items())
	table.sort(networks, function(a, b)
		return tostring(a.name or "") < tostring(b.name or "")
	end)

	local containers = data_state.containers.get_items()
	local rows = {}
	for _, net in ipairs(networks) do
		table.insert(rows, network_row(net, containers, state))
	end
	return rows
end

---@return table[]
local function status()
	local attached = 0
	for _, c in ipairs(data_state.containers.get_items()) do
		if c.networks and c.networks ~= "" then
			attached = attached + 1
		end
	end

	return {
		{
			text = string.format("%s %d", icons.network_icon("default"), #data_state.networks.get_items()),
			hl_group = "DockyardFooterAccent",
		},
		{
			text = string.format("%s %d", icons.view_icon("containers"), attached),
			hl_group = "DockyardFooterSuccess",
		},
	}
end

local function cell_hl(row, col)
	return row.kind == "network" and NETWORK_HL[col.key] or "DockyardMuted"
end

---@param width number
---@param state DockyardViewState
---@return string[] lines, table line_map, table spans
local function body(width, state)
	local lines, line_map, spans = table_view.render({
		width = width,
		margin = 1,
		columns = {
			{ key = "name", name = "Network / Container" },
			{ key = "driver", name = "Driver" },
			{ key = "scope", name = "Scope" },
			{ key = "network_id", name = "ID" },
			{ key = "created", name = "Created" },
		},
		rows = build_rows(state),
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
				actions.remove(node.item, ctx)
			end,
			kind = "network",
		},
		view.details,
		view.panel,
	},
	body = body,
	status = status,
})
