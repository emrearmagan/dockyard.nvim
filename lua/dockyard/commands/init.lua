local M = {}

local context = require("dockyard.commands.context")
local builder = require("dockyard.commands.builder")
local executor = require("dockyard.commands.executor")

local function save_if_modified()
	if vim.bo.modified then
		vim.cmd("silent! write")
	end
end

---@param arg_lead string
---@return string[]
local function container_names(arg_lead)
	return vim.tbl_filter(function(name)
		return name:find(arg_lead, 1, true) == 1
	end, vim.fn.systemlist({ "docker", "ps", "--format", "{{.Names}}" }))
end

function M.build()
	save_if_modified()
	local ctx = context.detect()

	if ctx.type ~= "dockerfile" then
		vim.notify("Dockyard: not in a Dockerfile context", vim.log.levels.WARN)
		return
	end

	local args, err = builder.build_cmd(ctx)
	if not args then
		vim.notify("Dockyard: " .. tostring(err), vim.log.levels.ERROR)
		return
	end

	executor.run(args, { cwd = ctx.dir, title = "docker build" })
end

---@param line1 integer 1-based start line
---@param line2 integer 1-based end line
function M.run_visual(line1, line2)
	save_if_modified()
	local file = context.current_file()
	if not file or not context.is_compose_file(file) then
		vim.notify("Dockyard: not in a compose file", vim.log.levels.WARN)
		return
	end

	local ctx = {
		type = "compose",
		file = file,
		dir = vim.fn.fnamemodify(file, ":h"),
	}

	local services = context.services_in_range(line1, line2)
	if #services == 0 then
		vim.notify("Dockyard: no services found in selection", vim.log.levels.WARN)
		return
	end

	local args, err = builder.run_cmd(ctx, services)
	if not args then
		vim.notify("Dockyard: " .. tostring(err), vim.log.levels.ERROR)
		return
	end

	executor.run(args, { cwd = ctx.dir, title = "compose up " .. table.concat(services, ", ") })
end

function M.run_all()
	save_if_modified()
	local ctx = context.detect()

	if ctx.type ~= "compose" and ctx.type ~= "project" then
		vim.notify("Dockyard: no compose file found", vim.log.levels.WARN)
		return
	end

	local args, err = builder.run_all_cmd(ctx)
	if not args then
		vim.notify("Dockyard: " .. tostring(err), vim.log.levels.ERROR)
		return
	end

	executor.run(args, { cwd = ctx.dir, title = "compose up" })
end

function M.setup()
	vim.api.nvim_create_user_command("Dockyard", function()
		require("dockyard.ui").open_full()
	end, { desc = "Open Dockyard UI" })

	vim.api.nvim_create_user_command("DockyardFloat", function()
		require("dockyard.ui").open()
	end, { desc = "Open Dockyard Floating UI" })

	vim.api.nvim_create_user_command("DockyardBuild", M.build, { desc = "Build Docker image from current Dockerfile" })

	vim.api.nvim_create_user_command("DockyardRun", function(opts)
		if opts.range == 2 then
			M.run_visual(opts.line1, opts.line2)
		else
			M.run_all()
		end
	end, { desc = "Run Docker Compose services", range = true })

	vim.api.nvim_create_user_command("DockyardLogs", function(opts)
		local name = opts.fargs[1]
		require("dockyard.core.docker").list_containers(function(result)
			if not result.ok or type(result.data) ~= "table" then
				vim.schedule(function()
					vim.notify("DockyardLogs: failed to list containers", vim.log.levels.ERROR)
				end)
				return
			end
			local match
			for _, c in ipairs(result.data) do
				if c.name == name or (c.name and c.name:gsub("^/", "") == name) then
					match = c
					break
				end
			end
			vim.schedule(function()
				if not match then
					vim.notify("DockyardLogs: container '" .. name .. "' not found", vim.log.levels.ERROR)
					return
				end
				require("dockyard.ui.loglens").open(match, { mode = "split" })
			end)
		end)
	end, { desc = "Open LogLens for a container", nargs = 1, complete = container_names })

	vim.api.nvim_create_user_command("DockyardFiles", function(opts)
		require("dockyard.files").open(opts.fargs[1], opts.fargs[2] or "/")
	end, { desc = "Browse a container's filesystem", nargs = "+", complete = container_names })
end

return M
