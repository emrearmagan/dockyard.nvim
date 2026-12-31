---@alias DockyardPanelNode
---| { kind: "container", item: Container }
---| { kind: "image", item: Image }
---| { kind: "network", item: Network }
---| { kind: "volume", item: Volume }

---@class DockyardPanelState
---@field current_node DockyardPanelNode|nil
local M = {
	current_node = nil,
}

return M
