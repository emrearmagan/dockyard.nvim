local docker = require("dockyard.core.docker")

local M = {}

---@param item Container
---@param action string
---@param ctx DockyardViewContext
local function run_action(item, action, ctx)
	ctx.notify("Docker " .. action .. "...", "info")
	docker.container_action(item.id, action, function(res)
		if not res.ok then
			ctx.notify("Docker " .. action .. " failed: " .. tostring(res.error), "error")
			return
		end

		ctx.reload()
		ctx.notify("Docker " .. action .. " succeeded", "success")
	end)
end

---@param item Container
---@param ctx DockyardViewContext
function M.toggle_start_stop(item, ctx)
	run_action(item, item.status == "running" and "stop" or "start", ctx)
end

---@param item Container
---@param ctx DockyardViewContext
function M.stop(item, ctx)
	run_action(item, "stop", ctx)
end

---@param item Container
---@param ctx DockyardViewContext
function M.restart(item, ctx)
	run_action(item, "restart", ctx)
end

---@param item Container
---@param ctx DockyardViewContext
function M.remove(item, ctx)
	vim.ui.input({ prompt = "Remove container " .. tostring(item.name or item.id) .. "? (y/n)" }, function(input)
		if input == "y" or input == "Y" then
			run_action(item, "rm", ctx)
		end
	end)
end

return M
