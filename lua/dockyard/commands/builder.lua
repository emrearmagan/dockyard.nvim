local M = {}

---@return string[]
local function compose_base()
	if vim.fn.executable("docker") == 1 then
		return { "docker", "compose" }
	end
	return { "docker-compose" }
end

---@param ctx DockyardContext
---@return string[]
function M.build_cmd(ctx)
	local tag = vim.fn.fnamemodify(ctx.dir, ":t"):lower():gsub("[^%w%-_]", "")
	if tag == "" then
		tag = "dockyard-build"
	end
	return { "docker", "build", "-f", ctx.file, "-t", tag, ctx.dir }
end

---@param ctx DockyardContext
---@param services? string[]
---@return string[]
function M.run_cmd(ctx, services)
	local args = compose_base()
	vim.list_extend(args, { "-f", ctx.file, "up", "-d", "--force-recreate" })
	return vim.list_extend(args, services or {})
end

return M
