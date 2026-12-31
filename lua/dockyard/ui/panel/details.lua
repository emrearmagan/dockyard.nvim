local table_view = require("dockyard.ui.components.table")

local M = {}

---Appends a title and its label/value rows. A row is { label, value, hl? }.
---@param lines string[]
---@param spans table[]
---@param title string
---@param rows table[]
function M.section(lines, spans, title, rows)
	table.insert(lines, " " .. title)
	table.insert(spans, {
		line = #lines - 1,
		start_col = 1,
		end_col = 1 + #title,
		hl_group = "DockyardColumnHeader",
	})

	for _, row in ipairs(rows) do
		local label = row[1]
		local value = tostring(row[2] or "-")
		local gap = math.max(16 - #label, 2)
		local value_col = 3 + #label + gap

		table.insert(lines, "   " .. label .. string.rep(" ", gap) .. value)
		table.insert(spans, {
			line = #lines - 1,
			start_col = 3,
			end_col = 3 + #label,
			hl_group = "DockyardMuted",
		})
		if row[3] then
			table.insert(spans, {
				line = #lines - 1,
				start_col = value_col,
				end_col = value_col + #value,
				hl_group = row[3],
			})
		end
	end
end

---Lists the environment variables from docker inspect data.
---@param data table
---@param width integer
---@return string[] lines, table[] spans
function M.env(data, width)
	local env_array = (data.Config and data.Config.Env) or {}
	if #env_array == 0 then
		local lines = { "", "  No environment variables" }
		return lines, { { line = 1, start_col = 2, end_col = #lines[2], hl_group = "DockyardMuted" } }
	end

	local rows = {}
	for _, entry in ipairs(env_array) do
		local key, value = entry:match("^([^=]+)=(.*)")
		if key then
			table.insert(rows, { key = key, value = value })
		end
	end

	local lines, _, spans = table_view.render({
		columns = {
			{ key = "key", name = "Key", max_width = 40 },
			{ key = "value", name = "Value" },
		},
		rows = rows,
		width = width,
		margin = 1,
		fill = false,
	})

	return lines, spans
end

return M
