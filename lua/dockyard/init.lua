local M = {}

---@param opts? DockyardConfig
function M.setup(opts)
	require("dockyard.config").setup(opts)
	require("dockyard.commands").setup()
end

function M.refresh()
	require("dockyard.ui").refresh()
end

return M
