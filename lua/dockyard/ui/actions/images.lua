local docker = require("dockyard.core.docker")

local M = {}

---@param item Image
---@param ctx DockyardViewContext
function M.remove(item, ctx)
	local name = tostring(item.repository or item.id)
	vim.ui.input({ prompt = "Remove image " .. name .. "? (y/n)" }, function(input)
		if input ~= "y" and input ~= "Y" then
			return
		end

		ctx.notify("Removing image " .. name .. "...", "info")
		docker.image_remove(item.id, function(res)
			if not res.ok then
				ctx.notify("Image remove failed: " .. tostring(res.error), "error")
				return
			end

			ctx.reload()
			ctx.notify("Image removed", "success")
		end)
	end)
end

---@param ctx DockyardViewContext
function M.prune(ctx)
	vim.ui.input({ prompt = "Prune all unused images? [y/N] " }, function(input)
		if not input or input:lower() ~= "y" then
			return
		end

		ctx.notify("Pruning unused images...", "info")
		docker.image_prune(function(res)
			if not res.ok then
				ctx.notify("Image prune failed: " .. tostring(res.error), "error")
				return
			end

			ctx.notify("Pruned unused images", "success")
			ctx.reload()
		end)
	end)
end

return M
