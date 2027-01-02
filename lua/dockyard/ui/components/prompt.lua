local M = {}

---@class DockyardPromptOpts
---@field prompt string
---@field default string
---@field complete fun(arglead: string, before: string): string[]
---@field on_submit fun(text: string)

---Plain input() replaces the whole text on Tab, so this goes through the cmdline as a short-lived user command.
---@param opts DockyardPromptOpts
function M.open(opts)
	local name = "Dockyard" .. opts.prompt:gsub("%W", "")
	local function cleanup()
		pcall(vim.api.nvim_del_user_command, name)
	end

	cleanup()
	vim.api.nvim_create_user_command(name, function(cmd)
		cleanup()
		opts.on_submit(cmd.args)
	end, {
		nargs = "*",
		complete = function(arglead, line, pos)
			local before = line:sub(1, pos):gsub("^%s*" .. name .. "%s?", "")
			return opts.complete(arglead, before)
		end,
	})
	vim.api.nvim_create_autocmd("CmdlineLeave", {
		once = true,
		callback = function()
			vim.schedule(cleanup)
		end,
	})

	local text = ":" .. name .. " " .. opts.default:gsub("<", "<lt>")
	vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(text, true, true, true), "n", false)
end

return M
