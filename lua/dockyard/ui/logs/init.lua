-- Container logs, read and colored with lens.nvim.
local help = require("dockyard.ui.popups.help")
local icons = require("dockyard.ui.icons")
local record = require("lens.core.logs.record")
local render = require("dockyard.ui.logs.render")
local resolver = require("dockyard.core.keymaps")
local statusline = require("dockyard.ui.statusline")
local stream = require("dockyard.core.stream.logs.stream")
local utils = require("dockyard.ui.utils")

local M = {}

local MAX = 1000
-- The newest log, under the header and a blank line.
local TOP = 3

---@class DockyardLogsState
---@field win integer|nil
---@field from integer|nil The window the logs were opened from
---@field buf integer|nil
---@field name string
---@field query string
---@field follow boolean
---@field sources table[] The container's lens sources
---@field tab integer The source shown, 0 for all of them
---@field lists table<integer, table[]> Records by source, missing while loading
---@field stops fun()[]
---@field rows table<integer, table>
local state = {
	name = "",
	query = "",
	follow = true,
	sources = {},
	tab = 0,
	lists = {},
	stops = {},
	rows = {},
}

local popup

---@return boolean
local function is_open()
	return state.win ~= nil and vim.api.nvim_win_is_valid(state.win)
end

---@param group string
---@param text string
---@return string
local function hl(group, text)
	return "%#" .. group .. "#" .. text .. "%*"
end

---A tab label with the number key that opens it.
---@param i integer 0 for all sources
---@param name string
---@return string
local function tab(i, name)
	local label = i < 9 and ((i + 1) .. " " .. name) or name
	return hl(state.tab == i and "DockyardTitle" or "DockyardMuted", label)
end

---@return string
local function header()
	local left = { " " .. hl("DockyardTitle", icons.icon("docker") .. " " .. state.name) }
	if #state.sources > 1 then
		left[#left + 1] = tab(0, "All")
		for i, s in ipairs(state.sources) do
			left[#left + 1] = tab(i, s.name)
		end
	end

	local right = {}
	if state.query ~= "" then
		right[#right + 1] = hl("DockyardMuted", "/ ") .. state.query:gsub("%%", "%%%%")
	end
	right[#right + 1] = state.follow and hl("DockyardRunning", "● Live") or hl("DockyardMuted", "● Paused")
	return table.concat(left, "   ") .. "%=" .. table.concat(right, "   ") .. " "
end

---The records of the tab, nil while loading, and the source of each when it shows all of them.
---@return table[]|nil
---@return table<table, integer>|nil
local function shown()
	if state.tab > 0 or #state.sources == 1 then
		return state.lists[math.max(state.tab, 1)]
	end

	local all
	local source_of = {}
	for i = 1, #state.sources do
		local list = state.lists[i]
		if list then
			all = all or {}
			-- record.sort wants them in the order they were written, oldest first.
			for j = #list, 1, -1 do
				all[#all + 1] = list[j]
				source_of[list[j]] = i
			end
		end
	end
	if all then
		record.sort(all, "desc")
	end
	return all, source_of
end

local function draw()
	if not is_open() then
		return
	end

	local view = vim.api.nvim_win_call(state.win, vim.fn.winsaveview)
	local current = state.rows[view.lnum]
	local records, source_of = shown()
	local source = source_of and function(rec)
		return state.sources[source_of[rec]].name
	end
	local lines, spans, rows =
		render.lines(records, state.query, vim.api.nvim_win_get_width(state.win), { source = source })
	vim.bo[state.buf].modifiable = true
	vim.api.nvim_buf_set_lines(state.buf, 0, -1, false, lines)
	vim.bo[state.buf].modifiable = false
	utils.apply_spans(state.buf, spans)
	state.rows = rows
	vim.wo[state.win].winbar = header()

	vim.api.nvim_win_call(state.win, function()
		if state.follow then
			vim.fn.winrestview({ lnum = math.min(TOP, #lines), topline = 1 })
			return
		end
		-- New logs come in above, so keep the same log under the cursor.
		for lnum, rec in pairs(rows) do
			if rec == current then
				vim.fn.winrestview({ lnum = lnum, topline = view.topline + lnum - view.lnum })
				return
			end
		end
	end)
end

local function stop()
	for _, s in ipairs(state.stops) do
		s()
	end
	state.stops = {}
end

local function restart()
	stop()
	state.lists = {}
	for i, source in ipairs(state.sources) do
		state.stops[i] = stream.watch(source, state.query, MAX, function(records, err)
			if err then
				vim.notify("Dockyard: " .. err, vim.log.levels.ERROR)
			end
			state.lists[i] = records
			draw()
		end)
	end
	draw()
end

local function filter()
	vim.ui.input({ prompt = "Filter logs (KQL): ", default = state.query }, function(input)
		if input then
			state.query = vim.trim(input)
			restart()
		end
	end)
end

local function clear_filter()
	if state.query ~= "" then
		state.query = ""
		restart()
	end
end

---@param i integer 0 for all sources
local function select_source(i)
	if i <= #state.sources then
		state.tab = i
		draw()
	end
end

---@param step integer
local function cycle_source(step)
	if #state.sources > 1 then
		select_source((state.tab + step) % (#state.sources + 1))
	end
end

---@param rec table
---@param raw boolean Shows the original line instead of the fields
local function show_details(rec, raw)
	popup = popup or require("dockyard.ui.popups.popup").create({ view = "log" })
	local win, buf = popup.open({
		title = {
			{ " " },
			{ "Fields", raw and "DockyardMuted" or "DockyardTitle" },
			{ "  " },
			{ "Raw", raw and "DockyardTitle" or "DockyardMuted" },
			{ " " },
		},
		footer = " <Tab> switch   q close ",
		view = "log",
	})
	vim.wo[win].wrap = raw
	popup.set_content(raw and vim.split(rec.raw or "", "\n", { plain = true }) or render.details(rec), {})
	vim.keymap.set("n", "<Tab>", function()
		show_details(rec, not raw)
	end, { buffer = buf, nowait = true, silent = true })
end

local function details()
	local rec = state.rows[vim.api.nvim_win_get_cursor(state.win)[1]]
	if rec then
		show_details(rec, false)
	end
end

---@return table
local function float_config()
	local width = math.max(60, math.floor(vim.o.columns * 0.7))
	local height = math.max(12, math.floor(vim.o.lines * 0.5))
	return {
		relative = "editor",
		width = width,
		height = height,
		row = math.floor((vim.o.lines - height) / 2),
		col = math.floor((vim.o.columns - width) / 2),
		style = "minimal",
		border = "rounded",
		-- Above the floating Dockyard UI, below its popups.
		zindex = 150,
	}
end

---A float over the floating UI, else a split below the current window.
local function open_window()
	local source_win = vim.api.nvim_get_current_win()
	local float = vim.api.nvim_win_get_config(source_win).relative ~= ""
	state.from = source_win
	state.buf = vim.api.nvim_create_buf(false, true)
	vim.bo[state.buf].filetype = "dockyard-logs"
	vim.bo[state.buf].modifiable = false
	if float then
		state.win = vim.api.nvim_open_win(state.buf, true, float_config())
	else
		local height = math.max(8, math.floor(vim.api.nvim_win_get_height(source_win) * 0.4))
		state.win = vim.api.nvim_open_win(state.buf, true, { split = "below", win = source_win, height = height })
		vim.wo[state.win].winfixheight = true
	end
	utils.apply_win_config(state.win, float and "panel" or "full")
	statusline.inherit(state.win, source_win)

	local items = {}
	for i, item in ipairs({
		{ "logs.close", "Close logs", M.close },
		{
			"logs.toggle_follow",
			"Toggle follow mode",
			function()
				state.follow = not state.follow
				draw()
			end,
		},
		{ "logs.filter", "Filter logs", filter },
		{ "logs.clear_filter", "Clear filter", clear_filter },
		{ "logs.open_detail", "Open log entry detail", details },
		{
			"logs.next_source",
			"Next source",
			function()
				cycle_source(1)
			end,
		},
		{
			"logs.prev_source",
			"Previous source",
			function()
				cycle_source(-1)
			end,
		},
	}) do
		resolver.push(items, resolver.item(item[1], { desc = item[2], callback = item[3], index = i }))
	end
	resolver.push(
		items,
		resolver.item("logs.help", {
			desc = "Toggle this help popup",
			callback = function()
				help.toggle({ buffer = state.buf })
			end,
			index = 99,
		})
	)
	for i = 1, 9 do
		items[#items + 1] = {
			key = tostring(i),
			desc = ("Select source %d"):format(i),
			hidden = true,
			callback = function()
				select_source(i - 1)
			end,
		}
	end
	help.register("Logs", items, { buffer = state.buf, index = 10 })

	local group = vim.api.nvim_create_augroup("DockyardLogs", { clear = true })
	vim.api.nvim_create_autocmd("CursorMoved", {
		group = group,
		buffer = state.buf,
		callback = function()
			if state.follow and vim.api.nvim_win_get_cursor(state.win)[1] > TOP then
				state.follow = false
				vim.wo[state.win].winbar = header()
			end
		end,
	})
	vim.api.nvim_create_autocmd("VimResized", {
		group = group,
		callback = function()
			if not is_open() then
				return
			end
			if vim.api.nvim_win_get_config(state.win).relative ~= "" then
				vim.api.nvim_win_set_config(state.win, float_config())
			end
			draw()
		end,
	})
	vim.api.nvim_create_autocmd("WinClosed", {
		group = group,
		pattern = tostring(state.win),
		once = true,
		callback = M.close,
	})
end

---@param container Container|{ name: string }
function M.open(container)
	if not is_open() then
		open_window()
	end

	state.name = stream.name(container)
	state.query = ""
	state.follow = true
	state.tab = 0
	state.sources = stream.sources(state.name)
	vim.api.nvim_set_current_win(state.win)
	restart()
end

function M.close()
	stop()
	if is_open() then
		vim.api.nvim_win_close(state.win, true)
	end
	-- Closing a float sends focus to the previous window, which can be a closed popup.
	if state.from and vim.api.nvim_win_is_valid(state.from) then
		vim.api.nvim_set_current_win(state.from)
	end
	if state.buf and vim.api.nvim_buf_is_valid(state.buf) then
		vim.api.nvim_buf_delete(state.buf, { force = true })
	end
	state.win = nil
	state.from = nil
	state.buf = nil
	state.lists = {}
end

return M
