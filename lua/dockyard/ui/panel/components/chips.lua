local M = {}

---@class DockyardChipItem
---@field text string
---@field hl_group string

---@param items DockyardChipItem[]
---@param padding_x number|nil
---@return string line
---@return table[] spans
function M.render(items, padding_x)
	local line = string.rep(" ", padding_x or 0)
	local spans = {}
	for _, item in ipairs(items) do
		if type(item.text) == "string" and item.text ~= "" then
			if #spans > 0 then
				line = line .. " "
			end
			local chip = " " .. item.text .. " "
			table.insert(spans, { line = 0, start_col = #line, end_col = #line + #chip, hl_group = item.hl_group })
			line = line .. chip
		end
	end

	if #spans == 0 then
		return "", {}
	end
	return line, spans
end

return M
