local details = require("dockyard.ui.panel.details")

---@param data table
---@return string[] lines, table[] spans
local function render_config(data)
	local lines = {}
	local spans = {}

	local created = type(data.CreatedAt) == "string" and data.CreatedAt:sub(1, 19):gsub("T", " ") or "-"

	details.section(lines, spans, "General", {
		{ "Driver", data.Driver or "-" },
		{ "Scope", data.Scope or "-" },
		{ "Created", created },
		{ "Mountpoint", data.Mountpoint or "-" },
	})

	local labels = type(data.Labels) == "table" and data.Labels or {}
	if next(labels) then
		table.insert(lines, "")
		local label_rows = {}
		for k, v in pairs(labels) do
			table.insert(label_rows, { k, v })
		end
		table.sort(label_rows, function(a, b)
			return a[1] < b[1]
		end)
		details.section(lines, spans, "Labels", label_rows)
	end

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
