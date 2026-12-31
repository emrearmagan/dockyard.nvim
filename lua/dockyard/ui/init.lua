local M = {}
local state = require("dockyard.ui.state")
local statusline = require("dockyard.ui.statusline")
local keymaps = require("dockyard.ui.keymaps")
local ui_utils = require("dockyard.ui.utils")
local config = require("dockyard.config")
local view_modules = {
	containers = require("dockyard.ui.views.containers"),
	compose = require("dockyard.ui.views.compose"),
	images = require("dockyard.ui.views.images"),
	networks = require("dockyard.ui.views.networks"),
	volumes = require("dockyard.ui.views.volumes"),
}

---@param on_done fun()|nil
---@param opts { force_update?: boolean }|nil
local function update_active_view(on_done, opts)
	local module = view_modules[state.current_view]
	if module and type(module.update) == "function" then
		module.update(on_done, opts)
	elseif on_done then
		on_done()
	end
end

local function teardown_active_view()
	if state.buf_id == nil then
		return
	end
	local module = view_modules[state.current_view]
	if module and type(module.teardown) == "function" then
		module.teardown(state.buf_id)
	end
end

local function setup_active_view()
	if state.buf_id == nil then
		return
	end
	local module = view_modules[state.current_view]
	if module and type(module.setup) == "function" then
		module.setup(state.buf_id, function(msg, level)
			if level == "error" then
				vim.notify(msg, vim.log.levels.ERROR)
			end

			if M.is_open() then
				statusline.notify(level or "info", msg)
			end
		end)
	end
end

---Runs however the window closes, so `:q` cleans up like `q`.
---@param win integer
local function on_close(win)
	if state.win_id ~= win then
		return
	end
	teardown_active_view()
	keymaps.unregister_global(state.buf_id)
	statusline.reset()
	if state.prev_win and vim.api.nvim_win_is_valid(state.prev_win) then
		vim.api.nvim_set_current_win(state.prev_win)
	end
	state.win_id = nil
	state.tab_id = nil
	state.prev_win = nil
end

local function open_tab()
	local views = config.options.display.views
	if #views > 0 and not vim.tbl_contains(views, state.current_view) then
		state.current_view = views[1]
	end

	state.prev_win = vim.api.nvim_get_current_win()
	statusline.reset()

	if state.buf_id == nil or not vim.api.nvim_buf_is_valid(state.buf_id) then
		state.buf_id = ui_utils.create_buf()
		require("dockyard.ui.popups.help").register_command("Commands", {
			{ name = "Dockyard", desc = "Open Dockyard UI" },
			{ name = "DockyardBuild", desc = "Build Docker image from current Dockerfile" },
			{ name = "DockyardRun", desc = "Run Docker Compose services" },
			{ name = "DockyardFiles", desc = "Browse a container's filesystem" },
		}, { buffer = state.buf_id, index = 999 })
	end

	vim.cmd("tab sbuffer " .. state.buf_id)
	state.tab_id = vim.api.nvim_get_current_tabpage()
	state.win_id = vim.api.nvim_get_current_win()
	ui_utils.apply_win_config(state.win_id)
	statusline.attach(state.win_id)
	local win = state.win_id
	vim.api.nvim_create_autocmd("WinClosed", {
		pattern = tostring(win),
		once = true,
		callback = function()
			vim.schedule(function()
				on_close(win)
			end)
		end,
	})
	keymaps.register_global(state.buf_id, {
		close = M.close,
		refresh = M.refresh,
		next_view = M.next_view,
		prev_view = M.prev_view,
	})

	return state.win_id
end

local function cycle_view(step)
	local views = config.options.display.views
	if #views == 0 then
		return
	end

	local idx = 1
	for i, view in ipairs(views) do
		if view == state.current_view then
			idx = i
			break
		end
	end

	local next_idx = ((idx - 1 + step) % #views) + 1
	teardown_active_view()
	state.current_view = views[next_idx]
	setup_active_view()
	update_active_view(nil)
end

M.resize = function()
	if M.is_open() then
		update_active_view(nil)
	end
end

M.is_open = function()
	return state.win_id ~= nil and vim.api.nvim_win_is_valid(state.win_id)
end

M.open = function()
	if M.is_open() then
		vim.api.nvim_set_current_win(state.win_id)
		update_active_view(nil)
		return state.win_id
	end

	local win_id = open_tab()
	setup_active_view()
	update_active_view(nil, { force_update = true })
	return win_id
end

M.close = function()
	if not M.is_open() then
		return
	end
	-- The last tab can't close, so open an empty one first.
	if #vim.api.nvim_list_tabpages() == 1 then
		vim.cmd("tabnew")
	end
	vim.cmd.tabclose(vim.api.nvim_tabpage_get_number(state.tab_id))
end

M.refresh = function()
	if not M.is_open() then
		return
	end

	update_active_view(nil, { force_update = true })
end

M.next_view = function()
	cycle_view(1)
end

M.prev_view = function()
	cycle_view(-1)
end

local resize_group = vim.api.nvim_create_augroup("DockyardUIResize", { clear = true })
vim.api.nvim_create_autocmd("VimResized", {
	group = resize_group,
	callback = function()
		M.resize()
	end,
})

return M
