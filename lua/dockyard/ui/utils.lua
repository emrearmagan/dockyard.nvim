local M = {}
local ns = vim.api.nvim_create_namespace("dockyard.ui")

function M.append_block(lines, spans, block)
	M.append_body(lines, spans, block.lines, block.highlights)
end

function M.append_body(lines, spans, body_lines, body_spans)
	local body_start = #lines

	for _, line in ipairs(body_lines or {}) do
		table.insert(lines, line)
	end

	for _, span in ipairs(body_spans or {}) do
		table.insert(spans, {
			line = body_start + span.line,
			start_col = span.start_col,
			end_col = span.end_col,
			hl_group = span.hl_group,
		})
	end

	return body_start
end

function M.apply_spans(buf, spans)
	vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)

	for _, span in ipairs(spans) do
		vim.api.nvim_buf_set_extmark(buf, ns, span.line, span.start_col, {
			end_row = span.line,
			end_col = span.end_col,
			hl_group = span.hl_group,
		})
	end
end

---@param text string
---@param width integer
---@return string
function M.truncate(text, width)
	if width <= 1 then
		return vim.fn.strcharpart(text, 0, width)
	end
	if vim.fn.strdisplaywidth(text) <= width then
		return text
	end

	for chars = vim.fn.strchars(text) - 1, 0, -1 do
		local head = vim.fn.strcharpart(text, 0, chars)
		if vim.fn.strdisplaywidth(head) <= width - 2 then
			return head .. ".."
		end
	end
	return ".."
end

function M.create_buf()
	local buf = vim.api.nvim_create_buf(false, true)
	vim.api.nvim_buf_set_name(buf, "Dockyard")
	vim.api.nvim_set_option_value("filetype", "dockyard", { buf = buf })
	vim.api.nvim_set_option_value("modifiable", false, { buf = buf })
	return buf
end

function M.apply_win_config(win)
	for name, value in pairs({
		number = false,
		relativenumber = false,
		signcolumn = "no",
		statuscolumn = "",
		foldcolumn = "0",
		list = false,
		spell = false,
		wrap = false,
		cursorline = true,
	}) do
		vim.api.nvim_set_option_value(name, value, { win = win, scope = "local" })
	end
end

return M
