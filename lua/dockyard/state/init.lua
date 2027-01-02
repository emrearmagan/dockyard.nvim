local docker = require("dockyard.core.docker")

local M = {}

local function create_state(fetch)
	local items = {}
	local S = {}

	---@param opts? { silent?: boolean, on_success?: fun(items: table[]), on_error?: fun(err: string) }
	function S.refresh(opts)
		opts = opts or {}

		fetch(function(result)
			if result.ok then
				items = result.data or {}
				if opts.on_success then
					opts.on_success(items)
				end
				return
			end

			items = {}
			local err = tostring(result.error)
			if not opts.silent then
				vim.notify("Dockyard: " .. err, vim.log.levels.ERROR)
			end
			if opts.on_error then
				opts.on_error(err)
			end
		end)
	end

	function S.get_items()
		return items
	end

	return S
end

M.containers = create_state(docker.list_containers)
M.images = create_state(docker.list_images)
M.networks = create_state(docker.list_networks)
M.volumes = create_state(docker.list_volumes)

return M
