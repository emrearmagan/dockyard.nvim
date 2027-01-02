local M = {}

local BRAILLE_BASE = 0x2800
local AXIS = "│"

-- Braille dot bits for rows 0-3 of the left and the right column.
local LEFT_DOT = { 1, 2, 4, 64 }
local RIGHT_DOT = { 8, 16, 32, 128 }

---@class ChartRenderOpts
---@field data number[]
---@field width number
---@field height number
---@field title? string
---@field value? string
---@field max? number Top of the chart, the highest value by default
---@field hl_group string
---@field title_hl? string
---@field value_hl? string
---@field margin number

---@param v number
---@return string
local function y_label(v)
	local s
	if v >= 100 or v == 0 then
		s = tostring(math.floor(v))
	elseif v >= 10 then
		s = string.format("%.1f", v)
	elseif v >= 1 then
		s = string.format("%.2f", v)
	else
		s = string.format("%.3f", v)
	end
	return string.format("%4s", s:sub(1, 4))
end

---@param data number[]
---@param max? number
---@return number
local function top(data, max)
	if max then
		return max
	end

	local hi = 0
	for _, v in ipairs(data) do
		hi = math.max(hi, v)
	end
	return hi > 0 and hi or 1
end

---@param opts ChartRenderOpts
---@return string[] lines, table[] spans
function M.render(opts)
	local data = opts.data
	local height = opts.height
	local margin = opts.margin
	local hl = opts.hl_group
	local pad = string.rep(" ", margin)

	-- Layout: margin + 4 (y-label) + │ + chart columns
	local chart_cols = math.max(3, opts.width - (margin * 2) - 4 - 1)

	local max_val = top(data, opts.max)

	-- Two data points per terminal column (left and right side of each braille char)
	local data_width = chart_cols * 2
	local dot_height = height * 4
	local offset = #data - data_width
	local dots = {}
	for i = 1, data_width do
		local v = data[offset + i]
		if v then
			local norm = math.max(0, math.min(1, v / max_val))
			-- Dot row 0 is the top.
			dots[i] = math.floor((1 - norm) * (dot_height - 1) + 0.5)
		end
	end

	local grid = {}
	for col = 1, chart_cols do
		grid[col] = {}
		for row = 0, height - 1 do
			grid[col][row] = 0
		end
	end
	for i = 1, data_width do
		if dots[i] then
			local col = math.ceil(i / 2)
			local bits = i % 2 == 1 and LEFT_DOT or RIGHT_DOT
			local prev = dots[i - 1] or dots[i]
			for dot = math.min(prev, dots[i]), math.max(prev, dots[i]) do
				local row = math.floor(dot / 4)
				grid[col][row] = grid[col][row] + bits[dot % 4 + 1]
			end
		end
	end

	local lines = {}
	local spans = {}

	if opts.title or opts.value then
		local title = opts.title or ""
		local value = opts.value or ""
		local content_w = 4 + 1 + chart_cols
		local gap = math.max(2, content_w - vim.fn.strdisplaywidth(title) - vim.fn.strdisplaywidth(value))
		local line = pad .. title .. string.rep(" ", gap) .. value
		table.insert(lines, line)
		if opts.title_hl and title ~= "" then
			table.insert(spans, { line = 0, start_col = margin, end_col = margin + #title, hl_group = opts.title_hl })
		end
		if opts.value_hl and value ~= "" then
			table.insert(spans, { line = 0, start_col = #line - #value, end_col = #line, hl_group = opts.value_hl })
		end
	end

	for row = 0, height - 1 do
		local label = "    "
		if row == 0 then
			label = y_label(max_val)
		elseif row == height - 1 then
			label = y_label(0)
		end

		local chars = {}
		for col = 1, chart_cols do
			chars[col] = vim.fn.nr2char(BRAILLE_BASE + grid[col][row])
		end
		local chart = table.concat(chars)
		local lnum = #lines
		table.insert(lines, pad .. label .. AXIS .. chart)

		local axis_start = margin + #label
		local chart_start = axis_start + #AXIS
		if row == 0 or row == height - 1 then
			table.insert(spans, { line = lnum, start_col = margin, end_col = axis_start, hl_group = "DockyardMuted" })
		end
		table.insert(spans, { line = lnum, start_col = axis_start, end_col = chart_start, hl_group = "DockyardMuted" })
		table.insert(spans, { line = lnum, start_col = chart_start, end_col = chart_start + #chart, hl_group = hl })
	end

	local x_axis = pad .. "    └" .. string.rep("─", chart_cols)
	table.insert(spans, { line = #lines, start_col = margin, end_col = #x_axis, hl_group = "DockyardMuted" })
	table.insert(lines, x_axis)

	return lines, spans
end

return M
