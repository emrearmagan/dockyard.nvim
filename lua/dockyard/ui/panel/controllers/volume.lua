local details = require("dockyard.ui.panel.details")

---@param data table
---@return string[] lines, table[] spans
local function render_config(data)
	local lines = {}
	local spans = {}
	details.section(lines, spans, "General", {
		{ "Driver", data.Driver or "-" },
		{ "Scope", data.Scope or "-" },
		{ "Created", details.time(data.CreatedAt) },
		{ "Mountpoint", data.Mountpoint or "-" },
	})
	details.section(lines, spans, "Labels", details.sorted_rows(data.Labels))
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
