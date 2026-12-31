local state = require("dockyard.ui.state")
local statusline = require("dockyard.ui.statusline")
local keymaps = require("dockyard.ui.keymaps")
local ui_utils = require("dockyard.ui.utils")
local config = require("dockyard.config")

local M = {}

local augroup = vim.api.nvim_create_augroup("DockyardUI", { clear = true })

local view_modules = {
	containers = require("dockyard.ui.views.containers"),
	compose = require("dockyard.ui.views.compose"),
	images = require("dockyard.ui.views.images"),
	networks = require("dockyard.ui.views.networks"),
	volumes = require("dockyard.ui.views.volumes"),
}

local function current_view()
	return view_modules[state.current_view]
end

local function is_open()
	return state.win_id ~= nil and vim.api.nvim_win_is_valid(state.win_id)
end

---@param msg string
---@param level? "success"|"warn"|"error"|"info"|"loading"
local function notify(msg, level)
	if level == "error" then
		vim.notify(msg, vim.log.levels.ERROR)
	end
	if is_open() then
		statusline.notify(level or "info", msg)
	end
end

---@param step integer
local function cycle_view(step)
	local views = config.options.display.views
	local index = vim.fn.index(views, state.current_view)
	current_view().teardown(state.buf_id)
	state.current_view = views[(index + step) % #views + 1]
	current_view().setup(state.buf_id, notify)
	current_view().update()
end

---@return integer
local function sidebar_width()
	local width = config.options.display.width
	return math.floor(width < 1 and vim.o.columns * width or width)
end

local function resize()
	if not state.tab_id then
		vim.api.nvim_win_set_config(state.win_id, { width = sidebar_width() })
	end
	current_view().update()
end

---@param layout DockyardLayout
---@return integer win
local function open_window(layout)
	if layout == "tab" then
		vim.cmd("tab sbuffer " .. state.buf_id)
		state.tab_id = vim.api.nvim_get_current_tabpage()
	else
		vim.cmd((layout == "left" and "topleft" or "botright") .. " vertical sbuffer " .. state.buf_id)
	end
	local win = vim.api.nvim_get_current_win()
	ui_utils.apply_win_config(win)
	-- The buffer keeps the options of the last window it was in, so set both ways.
	vim.api.nvim_set_option_value("winfixwidth", layout ~= "tab", { win = win, scope = "local" })
	if layout == "tab" then
		statusline.attach(win)
	else
		vim.api.nvim_set_option_value("statusline", "", { win = win, scope = "local" })
		vim.api.nvim_win_set_config(win, { width = sidebar_width() })
	end
	return win
end

---@param layout? DockyardLayout Defaults to display.layout
function M.open(layout)
	layout = layout or config.options.display.layout
	if not vim.tbl_contains(config.LAYOUTS, layout) then
		vim.notify("Dockyard: unknown layout " .. layout, vim.log.levels.ERROR)
		return
	end
	if is_open() then
		vim.api.nvim_set_current_win(state.win_id)
		current_view().update()
		return
	end

	local views = config.options.display.views
	if not vim.tbl_contains(views, state.current_view) then
		state.current_view = views[1]
	end
	if not (state.buf_id and vim.api.nvim_buf_is_valid(state.buf_id)) then
		state.buf_id = ui_utils.create_buf()
	end

	state.prev_win = vim.api.nvim_get_current_win()
	state.win_id = open_window(layout)
	vim.api.nvim_create_autocmd("WinClosed", {
		group = augroup,
		pattern = tostring(state.win_id),
		once = true,
		callback = vim.schedule_wrap(M.close),
	})
	vim.api.nvim_create_autocmd("VimResized", { group = augroup, callback = resize })
	keymaps.register_global(state.buf_id, {
		close = M.close,
		refresh = M.refresh,
		next_view = function()
			cycle_view(1)
		end,
		prev_view = function()
			cycle_view(-1)
		end,
	})
	current_view().setup(state.buf_id, notify)
	current_view().update(nil, { force_update = true })
end

function M.close()
	local win = state.win_id
	if not win then
		return
	end
	local tab = state.tab_id
	state.win_id = nil
	state.tab_id = nil
	vim.api.nvim_clear_autocmds({ group = augroup })
	current_view().teardown(state.buf_id)
	keymaps.unregister_global(state.buf_id)
	statusline.reset()

	if tab and vim.api.nvim_tabpage_is_valid(tab) then
		-- The last tab can't close.
		if #vim.api.nvim_list_tabpages() == 1 then
			vim.cmd("tabnew")
		end
		vim.cmd.tabclose({ range = { vim.api.nvim_tabpage_get_number(tab) }, bang = true })
	elseif vim.api.nvim_win_is_valid(win) and not pcall(vim.api.nvim_win_close, win, true) then
		-- The last window can't close.
		vim.api.nvim_win_call(win, vim.cmd.enew)
	end

	if state.prev_win and vim.api.nvim_win_is_valid(state.prev_win) then
		vim.api.nvim_set_current_win(state.prev_win)
	end
	state.prev_win = nil
end

function M.refresh()
	if is_open() then
		current_view().update(nil, { force_update = true })
	end
end

return M
