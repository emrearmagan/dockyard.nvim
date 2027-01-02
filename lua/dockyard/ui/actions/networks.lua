local docker = require("dockyard.core.docker")

local M = {}

---@param item Network
---@param ctx DockyardViewContext
function M.remove(item, ctx)
	local name = tostring(item.name or item.id)
	vim.ui.input({ prompt = "Remove network " .. name .. "? (y/n)" }, function(input)
		if input ~= "y" and input ~= "Y" then
			return
		end

		ctx.notify("Removing network " .. name .. "...", "info")
		docker.network_remove(item.id, function(res)
			if not res.ok then
				ctx.notify("Network remove failed: " .. tostring(res.error), "error")
				return
			end

			ctx.reload()
			ctx.notify("Network removed", "success")
		end)
	end)
end

return M
