local M = {}

local chips = require("dockyard.ui.panel.components.chips")
local docker = require("dockyard.core.docker")
local generic_popup = require("dockyard.ui.popups.popup")
local help = require("dockyard.ui.popups.help")
local panel_state = require("dockyard.ui.panel.state")
local resolver = require("dockyard.core.keymaps")
local tabs = require("dockyard.ui.panel.components.tabs")
local ui_utils = require("dockyard.ui.utils")

---@class DockyardPanelTab
---@field key string
---@field label string
---@field render? fun(width: integer, height: integer): string[], table[]
---@field inspect? fun(data: table, width: integer): string[], table[] Renders docker inspect data
---@field stop? fun() Stops the tab's stream while it is hidden

---@class DockyardPanelController
---@field chips fun(item: table): DockyardChipItem[]
---@field tabs DockyardPanelTab[]

local PANEL_GROUP = "Panel"
local PANEL_INDEX = 100

local ns = vim.api.nvim_create_namespace("dockyard.panel")

---@type table<string, DockyardPanelController>
local CONTROLLERS = {
	container = require("dockyard.ui.panel.controllers.container"),
	image = require("dockyard.ui.panel.controllers.image"),
	network = require("dockyard.ui.panel.controllers.network"),
	volume = require("dockyard.ui.panel.controllers.volume"),
}

local popup = nil
local mapped_buf = nil
---@type table<string, integer>
local tab_index = {}
local inspect = { key = nil, data = nil }

---@param keep DockyardPanelTab|nil
local function stop_streams(keep)
	for _, ctrl in pairs(CONTROLLERS) do
		for _, tab in ipairs(ctrl.tabs) do
			if tab ~= keep and tab.stop then
				tab.stop()
			end
		end
	end
end

---@param node DockyardPanelNode
---@return table|nil data nil while it loads
local function inspect_data(node)
	local id = node.item.id or node.item.name
	local key = node.kind .. ":" .. id
	if inspect.key ~= key then
		inspect.key = key
		inspect.data = nil
		docker.inspect(node.kind, id, function(result)
			if inspect.key == key and result.ok and result.data then
				inspect.data = result.data
				M.render()
			end
		end)
	end
	return inspect.data
end

---@param node DockyardPanelNode
---@param tab DockyardPanelTab
---@param width integer
---@param height integer
---@return string[] lines, table[] spans
local function tab_content(node, tab, width, height)
	if not tab.inspect then
		return tab.render(width, height)
	end

	local data = inspect_data(node)
	if not data then
		local lines = { "", "  Loading..." }
		return lines, { { line = 1, start_col = 2, end_col = #lines[2], hl_group = "DockyardMuted" } }
	end
	return tab.inspect(data, width)
end

---@param node DockyardPanelNode
---@param width integer
---@param height integer
---@return string[] lines, table[] spans
local function build(node, width, height)
	local ctrl = CONTROLLERS[node.kind]
	local tab = ctrl.tabs[tab_index[node.kind] or 1]
	stop_streams(tab)

	local lines = {}
	local spans = {}
	local chip_line, chip_spans = chips.render(ctrl.chips(node.item), 1)
	ui_utils.append_body(lines, spans, { chip_line, "" }, chip_spans)
	ui_utils.append_body(lines, spans, tabs.render(ctrl.tabs, tab.key, width, 1))
	ui_utils.append_body(lines, spans, tab_content(node, tab, width, height))
	return lines, spans
end

---@param step integer
local function cycle_tab(step)
	local node = panel_state.current_node
	if not node then
		return
	end

	local count = #CONTROLLERS[node.kind].tabs
	tab_index[node.kind] = ((tab_index[node.kind] or 1) - 1 + step) % count + 1
	M.render()
end

local function ensure_popup()
	if popup then
		return popup
	end

	popup = generic_popup.create({
		title = " Detail ",
		view = "panel",
		on_resize = function()
			M.render()
		end,
		on_close = function()
			stop_streams()
			inspect.key = nil
			inspect.data = nil
			panel_state.current_node = nil
			if mapped_buf then
				local removal_items = {}
				resolver.push(removal_items, resolver.removal("ui.next_view"))
				resolver.push(removal_items, resolver.removal("ui.prev_view"))
				resolver.push(removal_items, resolver.removal("ui.help"))
				help.remove(PANEL_GROUP, removal_items, { buffer = mapped_buf })
			end
			mapped_buf = nil
		end,
	})

	return popup
end

local function register_panel_keys(buf)
	if mapped_buf == buf then
		return
	end

	local items = {}
	resolver.push(
		items,
		resolver.item("ui.next_view", {
			desc = "Next tab",
			callback = function()
				cycle_tab(1)
			end,
			index = 1,
		})
	)
	resolver.push(
		items,
		resolver.item("ui.prev_view", {
			desc = "Previous tab",
			callback = function()
				cycle_tab(-1)
			end,
			index = 2,
		})
	)
	resolver.push(
		items,
		resolver.item("ui.help", {
			desc = "Toggle this help popup",
			callback = function()
				help.toggle({ buffer = buf })
			end,
			index = 99,
		})
	)
	help.register(PANEL_GROUP, items, { buffer = buf, index = PANEL_INDEX })

	mapped_buf = buf
end

---@param node table|nil
function M.open(node)
	if not node or not node.item then
		--- TODO: Pass notify function like the rest of the code
		vim.notify("Dockyard: no item selected", vim.log.levels.WARN)
		return
	end

	if not CONTROLLERS[node.kind] then
		vim.notify("Dockyard: no detail panel for " .. tostring(node.kind), vim.log.levels.ERROR)
		return
	end

	local p = ensure_popup()
	panel_state.current_node = node

	local kind_label = (node.kind or ""):sub(1, 1):upper() .. (node.kind or ""):sub(2)
	local item_name = node.item.name or node.item.repository or node.item.id or "-"
	local title = string.format(" %s: %s ", kind_label, item_name)

	local _, buf = p.open({
		title = title,
		footer = " Tab/S-Tab: switch tabs ",
		view = "panel",
	})

	register_panel_keys(buf)

	M.render()
end

function M.render()
	if not popup or not popup.is_open() then
		return
	end

	local buf = popup.get_buf()
	local win = popup.get_win()
	if not buf or not vim.api.nvim_buf_is_valid(buf) then
		return
	end
	if not win or not vim.api.nvim_win_is_valid(win) then
		return
	end

	local width = vim.api.nvim_win_get_width(win)
	local height = vim.api.nvim_win_get_height(win)
	local lines = { "", "  Nothing selected..." }
	local spans = {}
	if panel_state.current_node then
		lines, spans = build(panel_state.current_node, width, height)
	end

	vim.api.nvim_set_option_value("modifiable", true, { buf = buf })
	vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
	vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
	for _, span in ipairs(spans or {}) do
		if
			type(span) == "table"
			and span.line ~= nil
			and span.start_col ~= nil
			and span.end_col ~= nil
			and span.hl_group ~= nil
		then
			local line_text = vim.api.nvim_buf_get_lines(buf, span.line, span.line + 1, false)[1] or ""
			local end_col = math.min(span.end_col, #line_text)
			local start_col = math.min(span.start_col, end_col)
			if end_col > start_col then
				vim.api.nvim_buf_set_extmark(buf, ns, span.line, start_col, {
					end_row = span.line,
					end_col = end_col,
					hl_group = span.hl_group,
				})
			end
		end
	end
	vim.api.nvim_set_option_value("modifiable", false, { buf = buf })
end

return M
