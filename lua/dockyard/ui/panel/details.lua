local table_view = require("dockyard.ui.components.table")

local M = {}

---@param text string
---@return string[] lines, table[] spans
function M.message(text)
	local line = "  " .. text
	return { "", line }, { { line = 1, start_col = 2, end_col = #line, hl_group = "DockyardMuted" } }
end

---@param value any
---@return string
function M.time(value)
	if type(value) ~= "string" then
		return "-"
	end
	return (value:sub(1, 19):gsub("T", " "))
end

---@param value string[]|string|nil
---@return string
function M.command(value)
	local text = type(value) == "table" and table.concat(value, " ") or tostring(value or "")
	return text ~= "" and text or "-"
end

---@param map table|nil
---@return table[] rows
function M.sorted_rows(map)
	local rows = {}
	for key, value in pairs(type(map) == "table" and map or {}) do
		table.insert(rows, { key, value })
	end
	table.sort(rows, function(a, b)
		return a[1] < b[1]
	end)
	return rows
end

---@param lines string[]
---@param spans table[]
---@param title string
---@param rows table[] { label, value, hl? }
function M.section(lines, spans, title, rows)
	if #rows == 0 then
		return
	end
	if #lines > 0 then
		table.insert(lines, "")
	end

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

---@param data table
---@param width integer
---@return string[] lines, table[] spans
function M.env(data, width)
	local env = (data.Config and data.Config.Env) or {}
	if #env == 0 then
		return M.message("No environment variables")
	end

	local rows = {}
	for _, entry in ipairs(env) do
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
