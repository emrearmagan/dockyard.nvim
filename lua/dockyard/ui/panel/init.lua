local chips = require("dockyard.ui.panel.components.chips")
local details = require("dockyard.ui.panel.details")
local docker = require("dockyard.core.docker")
local generic_popup = require("dockyard.ui.popups.popup")
local help = require("dockyard.ui.popups.help")
local resolver = require("dockyard.core.keymaps")
local tabs = require("dockyard.ui.panel.components.tabs")
local ui_utils = require("dockyard.ui.utils")

local M = {}

---@alias DockyardPanelNode
---| { kind: "container", item: Container }
---| { kind: "image", item: Image }
---| { kind: "network", item: Network }
---| { kind: "volume", item: Volume }

---@class DockyardPanelTab
---@field key string
---@field label string
---@field render? fun(item: table, width: integer, height: integer): string[], table[]
---@field inspect? fun(data: table, width: integer): string[], table[] Renders docker inspect data
---@field stop? fun() Stops the tab's stream while it is hidden

---@class DockyardPanelController
---@field chips fun(item: table): DockyardChipItem[]
---@field tabs DockyardPanelTab[]

local PANEL_GROUP = "Panel"
local PANEL_INDEX = 100

---@type table<string, DockyardPanelController>
local CONTROLLERS = {
	container = require("dockyard.ui.panel.controllers.container"),
	image = require("dockyard.ui.panel.controllers.image"),
	network = require("dockyard.ui.panel.controllers.network"),
	volume = require("dockyard.ui.panel.controllers.volume"),
}

local popup = nil
---@type DockyardPanelNode|nil
local current_node = nil
---@type { buf: integer, items: table[] }|nil
local mapped = nil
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
		return tab.render(node.item, width, height)
	end

	local data = inspect_data(node)
	if not data then
		return details.message("Loading...")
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
	if not current_node then
		return
	end

	local kind = current_node.kind
	tab_index[kind] = ((tab_index[kind] or 1) - 1 + step) % #CONTROLLERS[kind].tabs + 1
	M.render()
end

local function ensure_popup()
	if popup then
		return popup
	end

	popup = generic_popup.create({
		title = " Detail ",
		on_resize = function()
			M.render()
		end,
		on_close = function()
			stop_streams()
			inspect.key = nil
			inspect.data = nil
			current_node = nil
			if mapped then
				help.remove(PANEL_GROUP, mapped.items, { buffer = mapped.buf })
			end
			mapped = nil
		end,
	})
	return popup
end

local function register_keys(buf)
	if mapped and mapped.buf == buf then
		return
	end

	local items = {}
	local function add(id, index, desc, callback)
		resolver.push(items, resolver.item(id, { desc = desc, index = index, callback = callback }))
	end
	add("ui.next_view", 1, "Next tab", function()
		cycle_tab(1)
	end)
	add("ui.prev_view", 2, "Previous tab", function()
		cycle_tab(-1)
	end)
	add("ui.help", 99, "Toggle this help popup", function()
		help.toggle({ buffer = buf })
	end)
	help.register(PANEL_GROUP, items, { buffer = buf, index = PANEL_INDEX })

	mapped = { buf = buf, items = items }
end

---@param node table|nil
function M.open(node)
	if not node or not node.item then
		vim.notify("Dockyard: no item selected", vim.log.levels.WARN)
		return
	end

	if not CONTROLLERS[node.kind] then
		vim.notify("Dockyard: no detail panel for " .. tostring(node.kind), vim.log.levels.ERROR)
		return
	end

	local p = ensure_popup()
	current_node = node

	local kind_label = node.kind:sub(1, 1):upper() .. node.kind:sub(2)
	local item_name = node.item.name or node.item.repository or node.item.id or "-"
	local _, buf = p.open({
		title = string.format(" %s: %s ", kind_label, item_name),
		footer = " Tab/S-Tab: switch tabs ",
	})

	register_keys(buf)
	M.render()
end

function M.render()
	if not popup or not current_node then
		return
	end
	local win = popup.get_win()
	if not win or not vim.api.nvim_win_is_valid(win) then
		return
	end

	local lines, spans = build(current_node, vim.api.nvim_win_get_width(win), vim.api.nvim_win_get_height(win))
	popup.set_content(lines, spans)
end

return M
