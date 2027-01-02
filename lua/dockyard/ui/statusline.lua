local icons = require("dockyard.ui.icons")
local keymaps = require("dockyard.core.keymaps")
local spinner = require("dockyard.ui.components.spinner")
local ui_utils = require("dockyard.ui.utils")

local M = {}

local BACKGROUND_HL = "DockyardFooterBackground"
local EXPRESSION = "%!v:lua.require'dockyard.ui.statusline'.current()"
local NOTICE_HL = {
	success = "DockyardFooterSuccess",
	warn = "DockyardFooterWarning",
	error = "DockyardFooterError",
	info = "DockyardFooterInfo",
	loading = "DockyardFooterInfo",
}

---@class DockyardStatuslineSegment
---@field text string
---@field hl_group string|nil
---@field align "right"|nil

---@type DockyardStatuslineSegment[]
local items = {}

---@class DockyardStatuslineNotice
---@field text string
---@field hl_group string
---@field token integer
local notice = {
	text = "",
	hl_group = "DockyardFooterText",
	token = 0,
}

---@type SpinnerInstance|nil
local loading_spinner

---@type table<integer, true>
local windows = {}
local lualine_paused = false

local function redraw()
	vim.cmd("redrawstatus")
end

---@param text any
---@return string
local function normalize(text)
	return tostring(text or ""):gsub("[\r\n]+", " | "):match("^%s*(.-)%s*$") or ""
end

---@param segment DockyardStatuslineSegment
---@return integer
local function segment_width(segment)
	return segment.text == "" and 0 or vim.api.nvim_strwidth(segment.text) + 1
end

---@return integer
local function current_width()
	local win = tonumber(vim.g.statusline_winid)
	if vim.o.laststatus == 3 or not win then
		return vim.o.columns
	end
	return vim.api.nvim_win_get_width(win)
end

---@param output string[]
---@param segment DockyardStatuslineSegment
local function add(output, segment)
	if segment.text == "" then
		return
	end
	local text = segment.text:gsub("%%", "%%%%")
	output[#output + 1] =
		string.format("%%#%s# %s%%#%s#", segment.hl_group or "DockyardFooterText", text, BACKGROUND_HL)
end

local function stop_loading()
	if loading_spinner then
		loading_spinner:stop()
		loading_spinner = nil
	end
end

---@param token integer
---@param message string
---@return SpinnerInstance
local function start_loading(token, message)
	loading_spinner = spinner.create({
		on_tick = function(frame)
			if notice.token ~= token then
				return
			end

			notice.text = string.format("%s %s", frame, message)
			redraw()
		end,
	})
	loading_spinner:start()
	return loading_spinner
end

local function clear_notice()
	notice.token = notice.token + 1
	stop_loading()
	notice.text = ""
	notice.hl_group = "DockyardFooterText"
	redraw()
end

---@return boolean
local function current_tab_attached()
	for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
		if windows[win] then
			return true
		end
	end
	return false
end

-- lualine overwrites window statuslines, so it sleeps while a Dockyard window is in the current tab.
local function sync_lualine()
	local lualine = package.loaded["lualine"]
	local pause = current_tab_attached()
	if not lualine or pause == lualine_paused then
		return
	end

	lualine_paused = pause
	-- hide resets laststatus, keep the user's.
	local laststatus = vim.o.laststatus
	lualine.hide({ place = { "statusline" }, unhide = not pause })
	if pause then
		vim.o.laststatus = laststatus
		for win in pairs(windows) do
			vim.api.nvim_set_option_value("statusline", EXPRESSION, { win = win, scope = "local" })
		end
	end
end

---@param target_win integer|nil
---@param source_win integer|nil
function M.inherit(target_win, source_win)
	if vim.o.laststatus == 3 and windows[source_win] and target_win and vim.api.nvim_win_is_valid(target_win) then
		M.attach(target_win)
	end
end

---@param win integer
function M.attach(win)
	windows[win] = true
	vim.api.nvim_set_option_value("statusline", EXPRESSION, { win = win, scope = "local" })
	sync_lualine()
end

---@param new_items DockyardStatuslineSegment[]|nil
function M.set_items(new_items)
	items = vim.deepcopy(new_items or {})
	redraw()
end

---@param level "success"|"warn"|"error"|"info"|"loading"
---@param text string
---@param duration_ms number|nil
function M.notify(level, text, duration_ms)
	local message = ui_utils.truncate(normalize(text), 70)
	notice.token = notice.token + 1
	local token = notice.token
	stop_loading()

	notice.hl_group = NOTICE_HL[level] or "DockyardFooterText"
	if level == "loading" then
		notice.text = start_loading(token, message):text(message)
		redraw()
		return
	end

	notice.text = icons.icon(level) .. " " .. message
	redraw()
	vim.defer_fn(function()
		if notice.token == token then
			clear_notice()
		end
	end, duration_ms or 2500)
end

---@return string
function M.current()
	local left, right = {}, {}
	local remaining = current_width()
	for _, item in ipairs(items) do
		local segment = { text = normalize(item.text), hl_group = item.hl_group }
		add(item.align == "right" and right or left, segment)
		remaining = remaining - segment_width(segment)
	end

	local notice_segment = { text = normalize(notice.text), hl_group = notice.hl_group }
	add(right, notice_segment)
	remaining = remaining - segment_width(notice_segment)

	local version = { text = string.format("dockyard (%s)", require("dockyard.version")) }
	local keys = keymaps.resolve("ui.help")
	local help = keys and { { text = keys[1], hl_group = BACKGROUND_HL }, { text = "help" } } or {}
	local help_width = 0
	for _, segment in ipairs(help) do
		help_width = help_width + segment_width(segment)
	end

	-- Hide the version first, then help, when space runs out.
	if segment_width(version) + help_width <= remaining then
		add(right, version)
	end
	if help_width <= remaining then
		for _, segment in ipairs(help) do
			add(right, segment)
		end
	end

	return "%#" .. BACKGROUND_HL .. "#%<" .. table.concat(left) .. "%=" .. table.concat(right)
end

function M.reset()
	items = {}
	clear_notice()
end

local group = vim.api.nvim_create_augroup("DockyardStatusline", { clear = true })

vim.api.nvim_create_autocmd("TabEnter", {
	group = group,
	callback = sync_lualine,
})

vim.api.nvim_create_autocmd("WinClosed", {
	group = group,
	callback = function(event)
		windows[tonumber(event.match)] = nil
		vim.schedule(sync_lualine)
	end,
})

return M
