local ui_state = require("dockyard.ui.state")

local M = {}

---@return integer[]
local function sorted_row_lines()
	local lines = vim.tbl_keys(ui_state.line_map)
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

---@param lnum integer|nil
local function jump(lnum)
	if lnum then
		vim.api.nvim_win_set_cursor(ui_state.win_id, { lnum, 0 })
	end
end

---@param step integer
local function move(step)
	local lines = sorted_row_lines()
	if #lines == 0 then
		return
	end

	local cursor = vim.api.nvim_win_get_cursor(ui_state.win_id)
	local index = nearest_row_index(lines, cursor[1]) + step
	jump(lines[math.max(1, math.min(index, #lines))])
end

function M.down()
	move(1)
end

function M.up()
	move(-1)
end

function M.first()
	local lines = sorted_row_lines()
	jump(lines[1])
end

function M.last()
	local lines = sorted_row_lines()
	jump(lines[#lines])
end

return M
