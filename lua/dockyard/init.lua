local M = {}

---@param opts? DockyardConfig
function M.setup(opts)
	require("dockyard.config").setup(opts)
	require("dockyard.commands").setup()
	require("dockyard.ui.highlights").setup()
end

function M.refresh()
	require("dockyard.ui").refresh()
end

return M
