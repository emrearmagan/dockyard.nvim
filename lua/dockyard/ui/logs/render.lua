local config = require("dockyard.config")
local highlight = require("lens.core.logs.highlight")
local highlights = require("lens.ui.highlights")
local record = require("lens.core.logs.record")
local table_renderer = require("dockyard.ui.components.table")

local M = {}

---@param value any
---@return string
local function stringify(value)
	if value == vim.NIL then
		return "null"
	end
	return type(value) == "table" and vim.json.encode(value) or tostring(value)
end

---@param ms integer
---@return string
local function timestamp(ms)
	return os.date("%Y-%m-%d %H:%M:%S", math.floor(ms / 1000)) --[[@as string]]
end

---One line of text for a column, and whether the log has no value for it.
---@param rec table
---@param column string
---@return string
---@return boolean missing
local function cell(rec, column)
	local value
	if column == "time" then
		value = rec.time and timestamp(rec.time)
	elseif column == "raw" or column == "document" then
		value = rec.raw
	else
		value = rec.fields[column]
	end
	if value == nil or value == vim.NIL then
		return "-", true
	end
	return (stringify(value):gsub("%s*\n%s*", " ")), false
end

---The logs as a table, with lens colors.
---@param records table[]|nil Newest first, nil while loading
---@param query string
---@param width integer
---@param opts? { raw?: boolean, source?: fun(rec: table): string } raw shows the original lines, source adds a column
---@return string[] lines
---@return table[] spans
---@return table<integer, table> rows logs by line
function M.lines(records, query, width, opts)
	opts = opts or {}
	if not records or #records == 0 then
		local text = records and "  No logs" or "  Loading logs..."
		return { "", text }, { { line = 1, start_col = 0, end_col = #text, hl_group = "DockyardMuted" } }, {}
	end

	local names = opts.raw and { "raw" } or record.columns(records)
	local columns = {}
	for i, name in ipairs(names) do
		columns[i] = { key = name, name = name:gsub("^%l", string.upper) }
	end
	if opts.source then
		table.insert(columns, 1, { key = "_source", name = "Source" })
	end
	local rows = {}
	for r, rec in ipairs(records) do
		local row = { _item = rec, _missing = {}, _source = opts.source and opts.source(rec) }
		for _, name in ipairs(names) do
			row[name], row._missing[name] = cell(rec, name)
		end
		rows[r] = row
	end

	local rules = {}
	local lines, line_map, spans = table_renderer.render({
		columns = columns,
		rows = rows,
		width = width,
		margin = 1,
		fill = false,
		cell_spans = not opts.raw and function(row, col, text)
			if row._missing[col.key] or col.key == "time" then
				return { { from = 0, to = #text, group = "DockyardMuted" } }
			end
			rules[col.key] = rules[col.key] or highlight.rules(query, "kql", col.key, config.options.logs.highlights)
			local out = highlight.spans(text, rules[col.key])
			for _, s in ipairs(out) do
				s.group = s.group or highlights.color(s.color)
			end
			return out
		end or nil,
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
		fields[#fields + 1] = { label = name, text = stringify(rec.fields[name]) }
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
