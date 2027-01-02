local details = require("dockyard.ui.panel.details")

---@param data table
---@return string[] lines, table[] spans
local function render_config(data)
	local lines = {}
	local spans = {}
	local containers = type(data.Containers) == "table" and data.Containers or {}

	details.section(lines, spans, "General", {
		{ "Driver", data.Driver or "-" },
		{ "Scope", data.Scope or "-" },
		{ "Created", details.time(data.Created) },
		{ "Internal", tostring(data.Internal or false) },
		{ "Attachable", tostring(data.Attachable or false) },
		{ "Ingress", tostring(data.Ingress or false) },
		{ "Enable IPv6", tostring(data.EnableIPv6 or false) },
		{ "Containers", tostring(vim.tbl_count(containers)) },
	})

	local container_rows = {}
	for _, c in pairs(containers) do
		local name = type(c.Name) == "string" and c.Name or "-"
		local ip = type(c.IPv4Address) == "string" and c.IPv4Address or "-"
		table.insert(container_rows, { name, ip })
	end
	table.sort(container_rows, function(a, b)
		return a[1] < b[1]
	end)
	details.section(lines, spans, "Attached Containers", container_rows)

	local ipam = data.IPAM or {}
	local ipam_config = (ipam.Config or {})[1] or {}
	details.section(lines, spans, "IPAM", {
		{ "Driver", ipam.Driver or "-" },
		{ "Subnet", ipam_config.Subnet or "-" },
		{ "Gateway", ipam_config.Gateway or "-" },
	})

	details.section(lines, spans, "Options", details.sorted_rows(data.Options))
	return lines, spans
end

---@type DockyardPanelController
return {
	chips = function(item)
		return {
			{ text = string.format("Driver: %s", item.driver or "-"), hl_group = "DockyardImage" },
			{ text = string.format("Scope: %s", item.scope or "-"), hl_group = "DockyardPorts" },
		}
	end,
	tabs = {
		{ key = "config", label = "Configuration", inspect = render_config },
	},
}
