local details = require("dockyard.ui.panel.details")

---@param data table
---@return string[] lines, table[] spans
local function render_config(data)
	local lines = {}
	local spans = {}

	local created = type(data.Created) == "string" and data.Created:sub(1, 19):gsub("T", " ") or "-"
	local containers = type(data.Containers) == "table" and data.Containers or {}
	local container_count = vim.tbl_count(containers)

	details.section(lines, spans, "General", {
		{ "Driver", data.Driver or "-" },
		{ "Scope", data.Scope or "-" },
		{ "Created", created },
		{ "Internal", tostring(data.Internal or false) },
		{ "Attachable", tostring(data.Attachable or false) },
		{ "Ingress", tostring(data.Ingress or false) },
		{ "Enable IPv6", tostring(data.EnableIPv6 or false) },
		{ "Containers", tostring(container_count) },
	})

	if container_count > 0 then
		table.insert(lines, "")
		local ctr_rows = {}
		for _, c in pairs(containers) do
			local name = type(c.Name) == "string" and c.Name or "-"
			local ip = type(c.IPv4Address) == "string" and c.IPv4Address or "-"
			table.insert(ctr_rows, { name, ip })
		end
		table.sort(ctr_rows, function(a, b)
			return a[1] < b[1]
		end)
		details.section(lines, spans, "Attached Containers", ctr_rows)
	end

	local ipam = data.IPAM or {}
	local ipam_configs = ipam.Config or {}
	local ipam_config = ipam_configs[1] or {}

	table.insert(lines, "")

	details.section(lines, spans, "IPAM", {
		{ "Driver", ipam.Driver or "-" },
		{ "Subnet", ipam_config.Subnet or "-" },
		{ "Gateway", ipam_config.Gateway or "-" },
	})

	local options = type(data.Options) == "table" and data.Options or {}
	if next(options) then
		table.insert(lines, "")
		local opt_rows = {}
		for k, v in pairs(options) do
			table.insert(opt_rows, { k, v })
		end
		table.sort(opt_rows, function(a, b)
			return a[1] < b[1]
		end)
		details.section(lines, spans, "Options", opt_rows)
	end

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
