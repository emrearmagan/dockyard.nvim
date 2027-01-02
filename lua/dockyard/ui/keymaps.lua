local navigation = require("dockyard.ui.navigation")
local help = require("dockyard.ui.popups.help")
local resolver = require("dockyard.core.keymaps")

local M = {}

local GROUP = "General"
local INDEX = 10

local ACTIONS = {
	{ id = "ui.close", desc = "Close Dockyard", handler = "close" },
	{ id = "ui.refresh", desc = "Refresh current view", handler = "refresh" },
	{ id = "ui.next_view", desc = "Next tab", handler = "next_view" },
	{ id = "ui.prev_view", desc = "Previous tab", handler = "prev_view" },
}

---@param buf number
---@param handlers { close: fun(), refresh: fun(), next_view: fun(), prev_view: fun() }
function M.register_global(buf, handlers)
	local items = {
		{ key = "j", desc = "Move down", callback = navigation.down, hidden = true },
		{ key = "k", desc = "Move up", callback = navigation.up, hidden = true },
	}
	for i, action in ipairs(ACTIONS) do
		resolver.push(
			items,
			resolver.item(action.id, { desc = action.desc, callback = handlers[action.handler], index = i })
		)
	end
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

	help.register(GROUP, items, { buffer = buf, index = INDEX })
end

---@param buf number
function M.unregister_global(buf)
	local items = { { key = "j" }, { key = "k" } }
	for _, action in ipairs(ACTIONS) do
		resolver.push(items, resolver.removal(action.id))
	end
	resolver.push(items, resolver.removal("ui.help"))
	help.remove(GROUP, items, { buffer = buf })
end

return M
