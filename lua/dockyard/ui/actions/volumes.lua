local docker = require("dockyard.core.docker")

local M = {}

---@param item Volume
---@param ctx DockyardViewContext
function M.remove(item, ctx)
	local name = tostring(item.name)
	vim.ui.input({ prompt = "Remove volume " .. name .. "? (y/n)" }, function(input)
		if input ~= "y" and input ~= "Y" then
			return
		end

		ctx.notify("Removing volume " .. name .. "...", "info")
		docker.volume_remove(item.name, function(res)
			if not res.ok then
				ctx.notify("Volume remove failed: " .. tostring(res.error), "error")
				return
			end

			ctx.reload()
			ctx.notify("Volume removed", "success")
		end)
	end)
end

return M
