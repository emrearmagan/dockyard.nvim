local config = require("dockyard.config")
local display = require("lens.ui.display")
local languages = require("lens.core.languages")
local record = require("lens.core.logs.record")
local table_renderer = require("dockyard.ui.components.table")

local M = {}

local TIME_FORMAT = "%Y-%m-%d %H:%M:%S"

---@param ms integer
---@return string
local function timestamp(ms)
	return os.date(TIME_FORMAT, math.floor(ms / 1000)) --[[@as string]]
end

---The logs as a table, with lens colors.
---@param records table[]|nil Newest first, nil while loading
---@param query string
---@param width integer
---@param opts? { columns?: string[], source?: fun(rec: table): string } Columns instead of time, level and message, source adds a column
---@return string[] lines
---@return table[] spans
---@return table<integer, table> rows logs by line
function M.lines(records, query, width, opts)
	opts = opts or {}
	if not records or #records == 0 then
		local text = records and "  No logs" or "  Loading logs..."
		return { "", text }, { { line = 1, start_col = 0, end_col = #text, hl_group = "DockyardMuted" } }, {}
	end

	local content = display.new(records, {
		columns = opts.columns,
		query = query,
		language = languages.kql,
		highlights = config.options.logs.highlights,
		time_format = TIME_FORMAT,
	})
	local columns = {}
	for i, name in ipairs(content.columns) do
		columns[i] = { key = i, name = name:gsub("^%l", string.upper) }
	end
	if opts.source then
		table.insert(columns, 1, { key = "_source", name = "Source" })
	end
	local rows = {}
	for r, rec in ipairs(records) do
		local row = { _item = rec, _source = opts.source and opts.source(rec) }
		for i, text in ipairs(content.rows[r]) do
			row[i] = text
		end
		rows[r] = row
	end

	local lines, line_map, spans = table_renderer.render({
		columns = columns,
		rows = rows,
		width = width,
		margin = 1,
		fill = false,
		cell_spans = function(_, col, text)
			if col.key == "_source" then
				return {}
			end
			return content.spans(col.key, text)
		end,
	})
	return lines, spans, line_map
end

---Every field of a log for the detail popup, values can span lines.
---@param rec table
---@return string[]
function M.details(rec)
	local fields = rec.time and { { label = "time", text = timestamp(rec.time) } } or {}
	local names = vim.tbl_keys(rec.fields)
	table.sort(names)
	for _, name in ipairs(names) do
		fields[#fields + 1] = { label = name, text = record.tostring(rec.fields[name]) }
	end
	local width = 0
	for _, field in ipairs(fields) do
		width = math.max(width, #field.label)
	end

	local lines = {}
	for _, field in ipairs(fields) do
		for i, part in ipairs(vim.split(field.text, "\n", { plain = true })) do
			local label = i == 1 and field.label or ""
			lines[#lines + 1] = " " .. label .. string.rep(" ", width - #label) .. "   " .. part
		end
	end

	return lines
end

return M
