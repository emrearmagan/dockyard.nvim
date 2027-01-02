local highlights = require("dockyard.ui.highlights")
local ui_utils = require("dockyard.ui.utils")

local M = {}

local LABEL_WIDTH = 14

local win

local function or_dash(x)
	if x == nil or x == vim.NIL then
		return "-"
	end
	local s = tostring(x)
	return s ~= "" and s or "-"
end

---@param item Image
---@return string
local function image_name(item)
	local repo = or_dash(item.repository)
	local tag = or_dash(item.tag)
	return tag ~= "-" and (repo .. ":" .. tag) or repo
end

---@param lines string[]
---@param spans table[]
---@param label string
---@param value string
---@param value_hl string|nil
local function add_row(lines, spans, label, value, value_hl)
	local lbl = label .. ":"
	local pad = math.max(1, LABEL_WIDTH - #lbl)
	local line_idx = #lines
	table.insert(lines, "  " .. lbl .. string.rep(" ", pad) .. value)
	table.insert(spans, { line = line_idx, start_col = 2, end_col = 2 + #lbl, hl_group = "DockyardColumnHeader" })
	local val_start = 2 + #lbl + pad
	table.insert(
		spans,
		{ line = line_idx, start_col = val_start, end_col = val_start + #value, hl_group = value_hl or "DockyardName" }
	)
end

---@param item Container
---@return string[], table[]
local function build_container(item)
	local lines, spans = {}, {}
	add_row(lines, spans, "Status", or_dash(item.status):upper(), highlights.status_hl(item.status))
	add_row(lines, spans, "Image", or_dash(item.image), "DockyardImage")
	if item.ports and item.ports ~= "" and item.ports ~= "-" then
		add_row(lines, spans, "Ports", or_dash(item.ports), "DockyardPorts")
	end
	if item.networks and item.networks ~= "" then
		add_row(lines, spans, "Networks", or_dash(item.networks), "DockyardMuted")
	end
	add_row(lines, spans, "Created", or_dash(item.created_since), "DockyardMuted")
	if item.compose_project then
		table.insert(lines, "")
		add_row(lines, spans, "Project", or_dash(item.compose_project), "DockyardMuted")
		if item.compose_service then
			add_row(lines, spans, "Service", or_dash(item.compose_service), "DockyardMuted")
		end
	end
	return lines, spans
end

---@param item Image
---@return string[], table[]
local function build_image(item)
	local lines, spans = {}, {}
	add_row(lines, spans, "Repository", image_name(item), "DockyardImage")
	add_row(lines, spans, "ID", or_dash(item.id):sub(1, 12), "DockyardMuted")
	add_row(lines, spans, "Size", or_dash(item.size), "DockyardPorts")
	add_row(lines, spans, "Created", or_dash(item.created_since), "DockyardMuted")
	return lines, spans
end

---@param item Network
---@return string[], table[]
local function build_network(item)
	local lines, spans = {}, {}
	add_row(lines, spans, "Driver", or_dash(item.driver), "DockyardName")
	add_row(lines, spans, "Scope", or_dash(item.scope), "DockyardMuted")
	add_row(lines, spans, "ID", or_dash(item.id):sub(1, 12), "DockyardMuted")
	add_row(lines, spans, "Created", or_dash(item.created), "DockyardMuted")
	return lines, spans
end

---@param item Volume
---@return string[], table[]
local function build_volume(item)
	local lines, spans = {}, {}
	add_row(lines, spans, "Driver", or_dash(item.driver), "DockyardName")
	add_row(lines, spans, "Scope", or_dash(item.scope), "DockyardMuted")
	add_row(lines, spans, "Mountpoint", or_dash(item.mountpoint), "DockyardMuted")
	return lines, spans
end

local BUILDERS = {
	container = build_container,
	image = build_image,
	network = build_network,
	volume = build_volume,
}

local function close()
	if win and vim.api.nvim_win_is_valid(win) then
		vim.api.nvim_win_close(win, true)
	end
	win = nil
end

---@param title string
---@param lines string[]
---@param spans table[]
local function show(title, lines, spans)
	close()

	local buf = vim.api.nvim_create_buf(false, true)
	vim.api.nvim_set_option_value("bufhidden", "wipe", { buf = buf })
	vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
	vim.api.nvim_set_option_value("modifiable", false, { buf = buf })
	ui_utils.apply_spans(buf, spans)

	local width = #title + 4
	for _, line in ipairs(lines) do
		width = math.max(width, #line)
	end

	local source_buf = vim.api.nvim_get_current_buf()
	win = vim.api.nvim_open_win(buf, false, {
		relative = "cursor",
		row = 1,
		col = 0,
		width = width + 2,
		height = #lines,
		style = "minimal",
		border = "rounded",
		title = " " .. title .. " ",
		title_pos = "center",
		focusable = false,
		zindex = 260,
	})
	vim.api.nvim_set_option_value("wrap", false, { win = win })

	vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI", "BufLeave" }, {
		buffer = source_buf,
		once = true,
		callback = close,
	})
end

---@param node DockyardPanelNode
function M.open(node)
	local build = node and node.item and BUILDERS[node.kind]
	if not build then
		return
	end

	local title = node.kind == "image" and image_name(node.item --[[@as Image]]) or or_dash(node.item.name)
	show(title, build(node.item))
end

return M
