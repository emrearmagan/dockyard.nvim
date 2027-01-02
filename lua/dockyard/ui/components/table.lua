local ui_utils = require("dockyard.ui.utils")

local M = {}

local GAP = 2

---@class TableColumn
---@field key string|integer
---@field name string
---@field width? integer
---@field max_width? integer
---@field grow_last? boolean
---@field gap_after? integer
---@field hl? string

---@class TableRenderOpts
---@field columns TableColumn[]
---@field rows table[]
---@field width? integer
---@field margin? integer
---@field fill? boolean
---@field cell_hl? fun(row:table, col:TableColumn):string|nil
---@field cell_spans? fun(row:table, col:TableColumn, text:string):{ from: integer, to: integer, group: string }[] Highlights inside a body cell, by byte.
---@field tree? { default_expanded?: boolean }

local function display_width(text)
	return vim.fn.strdisplaywidth(text or "")
end

local function pad_right(text, width)
	local w = display_width(text)
	if w >= width then
		return text
	end
	return text .. string.rep(" ", width - w)
end

local function single_line(text)
	return (tostring(text or ""):gsub("\r\n", " "):gsub("[\r\n]", " "))
end

---@param columns TableColumn[]
---@param i integer
---@return string
local function gap_after(columns, i)
	if i == #columns then
		return ""
	end
	return string.rep(" ", columns[i].gap_after or GAP)
end

local function is_expanded(row, tree)
	if row.expanded == nil then
		return tree.default_expanded == true
	end
	return row.expanded == true
end

local function flatten_rows(rows, tree)
	if tree == nil then
		return rows
	end

	local out = {}
	local function walk(list, depth)
		for _, row in ipairs(list) do
			local has_children = type(row.children) == "table" and #row.children > 0
			local expanded = has_children and is_expanded(row, tree)
			table.insert(
				out,
				vim.tbl_extend("force", row, {
					_tree_level = depth,
					_tree_has_children = has_children,
					_tree_expanded = expanded,
				})
			)
			if expanded then
				walk(row.children, depth + 1)
			end
		end
	end

	walk(rows, 0)
	return out
end

local function tree_prefix(row)
	local indent = string.rep("  ", row._tree_level)
	if row._tree_has_children then
		return indent .. (row._tree_expanded and "▾ " or "▸ ")
	end
	if row._tree_level == 0 then
		return "  "
	end
	return indent .. "└─ "
end

local function cell_text(row, column, col_index, tree)
	local prefix = (tree and col_index == 1) and tree_prefix(row) or ""
	return prefix .. single_line(row[column.key])
end

local function natural_width(column, rows, col_index, tree)
	if column.width then
		return column.width
	end

	local w = display_width(column.name)
	for _, row in ipairs(rows) do
		w = math.max(w, display_width(cell_text(row, column, col_index, tree)))
	end
	return w
end

---Shrinks the widest column first, which keeps narrow columns readable.
---@param columns TableColumn[]
---@param rows table[]
---@param available integer
---@param tree table|nil
---@param fill boolean
---@return integer[]
local function compute_widths(columns, rows, available, tree, fill)
	local widths, natural = {}, {}
	local used = 0
	for i, col in ipairs(columns) do
		widths[i] = natural_width(col, rows, i, tree)
		natural[i] = widths[i]
		used = used + widths[i] + #gap_after(columns, i)
	end

	while used > available do
		local widest
		for i, col in ipairs(columns) do
			if not col.width and widths[i] > 1 and (not widest or widths[i] > widths[widest]) then
				widest = i
			end
		end
		if not widest then
			break
		end
		widths[widest] = widths[widest] - 1
		used = used - 1
	end

	while fill and used < available do
		local smallest
		for i, col in ipairs(columns) do
			local capped = col.width
				or (col.max_width and widths[i] >= col.max_width)
				or (i == #columns and not col.grow_last and widths[i] >= natural[i])
			if not capped and (not smallest or widths[i] < widths[smallest]) then
				smallest = i
			end
		end
		if not smallest then
			break
		end
		widths[smallest] = widths[smallest] + 1
		used = used + 1
	end

	return widths
end

---@param opts TableRenderOpts
---@return string[] lines
---@return table<integer, table> line_map 1-based body line to `row._item`, or the row
---@return table[] spans
function M.render(opts)
	local columns = opts.columns or {}
	local tree = opts.tree
	local rows = flatten_rows(opts.rows or {}, tree)
	local margin = opts.margin or 2

	-- Keep both left and right padding so table aligns with navbar framing.
	local available = math.max((opts.width or vim.o.columns) - (margin * 2) - 1, 1)
	local widths = compute_widths(columns, rows, available, tree, opts.fill ~= false)

	local lines = {}
	local line_map = {}
	local spans = {}

	local function add_span(from, to, group)
		table.insert(spans, { line = #lines, start_col = from, end_col = to, hl_group = group })
	end

	local header = string.rep(" ", margin)
	for i, col in ipairs(columns) do
		local padded = pad_right(ui_utils.truncate(col.name or "", widths[i]), widths[i])
		add_span(#header, #header + #padded, "DockyardColumnHeader")
		header = header .. padded .. gap_after(columns, i)
	end
	table.insert(lines, header)
	table.insert(lines, "")

	for _, row in ipairs(rows) do
		local line = string.rep(" ", margin)
		for i, col in ipairs(columns) do
			local cell = ui_utils.truncate(cell_text(row, col, i, tree), widths[i])
			local padded = pad_right(cell, widths[i])
			local hl = opts.cell_hl and opts.cell_hl(row, col) or col.hl
			if hl then
				add_span(#line, #line + #padded, hl)
			end
			if opts.cell_spans then
				for _, s in ipairs(opts.cell_spans(row, col, cell)) do
					add_span(#line + s.from, #line + s.to, s.group)
				end
			end
			line = line .. padded .. gap_after(columns, i)
		end
		table.insert(lines, line)
		line_map[#lines] = row._item or row
	end

	return lines, line_map, spans
end

return M
