local statusline = require("dockyard.ui.statusline")

local M = {}

local WIN_WIDTH = 52
local RIGHT_PADDING = 4
local MAX_LINES = 5
local RESULT_DELAY_MS = 3000
local AUTO_CLOSE_MS = 3000

local ns = vim.api.nvim_create_namespace("dockyard.executor")

local current_win = nil
local current_spinner = nil

local function close_current()
	if current_spinner then
		current_spinner:stop()
		current_spinner = nil
	end
	if current_win and vim.api.nvim_win_is_valid(current_win) then
		pcall(vim.api.nvim_win_close, current_win, true)
	end
	current_win = nil
end

vim.api.nvim_create_autocmd("VimLeavePre", { callback = close_current })

local function open_notice(title)
	local source_win = vim.api.nvim_get_current_win()
	local buf = vim.api.nvim_create_buf(false, true)
	vim.api.nvim_set_option_value("bufhidden", "wipe", { buf = buf })
	vim.api.nvim_set_option_value("modifiable", false, { buf = buf })

	local win = vim.api.nvim_open_win(buf, false, {
		relative = "editor",
		width = WIN_WIDTH,
		height = 1,
		row = 1,
		col = vim.o.columns - WIN_WIDTH - RIGHT_PADDING,
		style = "minimal",
		border = "rounded",
		title = title,
		title_pos = "center",
		zindex = 260,
		focusable = true,
	})
	vim.api.nvim_set_option_value("wrap", false, { win = win })
	vim.api.nvim_set_option_value("cursorline", false, { win = win })
	statusline.inherit(win, source_win)

	vim.keymap.set("n", "q", close_current, { buffer = buf, silent = true, nowait = true })

	return win, buf
end

local function set_lines(buf, win, lines)
	if not vim.api.nvim_buf_is_valid(buf) then
		return
	end
	vim.api.nvim_set_option_value("modifiable", true, { buf = buf })
	vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
	vim.api.nvim_set_option_value("modifiable", false, { buf = buf })
	if vim.api.nvim_win_is_valid(win) then
		local h = math.max(1, math.min(#lines, MAX_LINES))
		pcall(vim.api.nvim_win_set_config, win, { height = h })
		pcall(vim.api.nvim_win_set_cursor, win, { #lines, 0 })
	end
end

local function set_title(win, title)
	if vim.api.nvim_win_is_valid(win) then
		pcall(vim.api.nvim_win_set_config, win, { title = title, title_pos = "center" })
	end
end

---@param args string[]
---@param opts? { cwd?: string, title?: string }
function M.run(args, opts)
	opts = opts or {}
	if not args or #args == 0 then
		vim.notify("Dockyard: no command to run", vim.log.levels.WARN)
		return
	end

	local title = opts.title or table.concat(args, " ")

	close_current()
	local win, buf = open_notice("  " .. title .. " ")
	current_win = win
	local output = {}

	local spinner = require("dockyard.ui.components.spinner").create({
		on_tick = function(frame)
			set_title(win, " " .. frame .. " " .. title .. " ")
		end,
	})
	spinner:start()
	current_spinner = spinner

	local function on_output(_, data)
		for line in (data or ""):gmatch("[^\r\n]+") do
			line = vim.trim(line)
			if line ~= "" then
				table.insert(output, " " .. line)
				vim.schedule(function()
					set_lines(buf, win, output)
				end)
			end
		end
	end

	local function finish(ok, message)
		vim.defer_fn(function()
			spinner:stop()
			current_spinner = nil
			local icon = ok and "✔" or "✖"
			table.insert(output, " " .. icon .. " " .. (ok and "Done." or message))
			set_lines(buf, win, output)
			set_title(win, " " .. icon .. " " .. title .. " ")
			if vim.api.nvim_buf_is_valid(buf) then
				local last = #output - 1
				vim.api.nvim_buf_set_extmark(buf, ns, last, 0, {
					end_row = last,
					end_col = #output[#output],
					hl_group = ok and "DiagnosticOk" or "DiagnosticError",
					hl_eol = true,
				})
			end
			vim.defer_fn(function()
				if current_win == win then
					close_current()
				end
			end, AUTO_CLOSE_MS)
		end, RESULT_DELAY_MS)
	end

	local ok, err = pcall(vim.system, args, {
		cwd = opts.cwd,
		text = true,
		stdout = on_output,
		stderr = on_output,
	}, function(result)
		vim.schedule(function()
			finish(result.code == 0, "Failed (exit " .. result.code .. ").")
		end)
	end)

	if not ok then
		finish(false, "Failed: " .. tostring(err))
	end
end

return M
