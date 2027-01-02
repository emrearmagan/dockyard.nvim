local browser = require("dockyard.files.browser")

local M = {}

---@param container string
---@param path string|nil
function M.open(container, path)
	browser.open(container, path or "/")
end

return M
