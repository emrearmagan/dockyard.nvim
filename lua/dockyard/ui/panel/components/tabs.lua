local M = {}

---@class DockyardTabDef
---@field key string
---@field label string

---@param tab_defs DockyardTabDef[]
---@param active_tab string
---@param width number
---@param padding_x number|nil
---@return string[] lines
---@return table[] spans
function M.render(tab_defs, active_tab, width, padding_x)
	local line = string.rep(" ", padding_x or 0)
	local spans = {}
	for i, tab in ipairs(tab_defs) do
		if i > 1 then
			line = line .. " "
		end
		local part = " " .. tab.label .. " "
		table.insert(spans, {
			line = 0,
			start_col = #line,
			end_col = #line + #part,
			hl_group = tab.key == active_tab and "DockyardTabActive" or "DockyardTabInactive",
		})
		line = line .. part
	end

	local divider = string.rep("─", math.max(1, width))
	table.insert(spans, { line = 1, start_col = 0, end_col = #divider, hl_group = "DockyardMuted" })
	return { line, divider }, spans
end

return M
