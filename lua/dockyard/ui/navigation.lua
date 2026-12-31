local M = {}

local ui_state = require("dockyard.ui.state")

---@return integer[]
local function sorted_row_lines()
	---@type integer[]
	local lines = {}
	for lnum, _ in pairs(ui_state.line_map or {}) do
		if type(lnum) == "number" then
			table.insert(lines, lnum)
		end
	end
	table.sort(lines)
	return lines
end

---Ties go to the row above.
---@param lines integer[]
---@param current_line integer
---@return integer
local function nearest_row_index(lines, current_line)
	local best = 1
	for i, l in ipairs(lines) do
		if math.abs(l - current_line) < math.abs(lines[best] - current_line) then
			best = i
		end
	end
	return best
end

---@param step integer
local function move(step)
	local lines = sorted_row_lines()
	if #lines == 0 then
		return
	end

	local cursor = vim.api.nvim_win_get_cursor(ui_state.win_id)
	local target_idx = nearest_row_index(lines, cursor[1]) + step
	if target_idx < 1 then
		target_idx = 1
	elseif target_idx > #lines then
		target_idx = #lines
	end

	vim.api.nvim_win_set_cursor(ui_state.win_id, { lines[target_idx], 0 })
end

function M.down()
	move(1)
end

function M.up()
	move(-1)
end

function M.first()
	local lines = sorted_row_lines()
	if #lines == 0 then
		return
	end
	vim.api.nvim_win_set_cursor(ui_state.win_id, { lines[1], 0 })
end

function M.last()
	local lines = sorted_row_lines()
	if #lines == 0 then
		return
	end
	vim.api.nvim_win_set_cursor(ui_state.win_id, { lines[#lines], 0 })
end

return M
