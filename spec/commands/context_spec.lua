local context = require("dockyard.commands.context")

local COMPOSE = {
	"services:",
	"  web:",
	"    image: nginx",
	"    ports:",
	'      - "8080:80"',
	"  db:",
	"    image: postgres",
	"volumes:",
	"  data:",
}

describe("commands.context", function()
	local dir

	---@param name string
	---@param lines string[]
	---@return string
	local function open(name, lines)
		local path = dir .. "/" .. name
		vim.fn.writefile(lines, path)
		vim.cmd.edit(vim.fn.fnameescape(path))
		return path
	end

	before_each(function()
		dir = vim.fn.tempname()
		vim.fn.mkdir(dir, "p")
		-- Buffer names resolve symlinks, like /var to /private/var on macOS.
		dir = vim.fn.resolve(dir)
	end)

	after_each(function()
		vim.cmd("silent! %bwipeout!")
	end)

	it("lists the services inside the selected lines", function()
		open("compose.yaml", COMPOSE)

		assert.same({ "web", "db" }, context.services_in_range(1, #COMPOSE))
		assert.same({ "db" }, context.services_in_range(6, 7))
	end)

	it("finds the service under the cursor", function()
		open("compose.yaml", COMPOSE)

		vim.api.nvim_win_set_cursor(0, { 5, 0 })
		assert.equal("web", context.service_at_cursor())
		vim.api.nvim_win_set_cursor(0, { 9, 0 })
		assert.is_nil(context.service_at_cursor())
	end)

	it("detects the docker context of the current file", function()
		open("Dockerfile", { "FROM alpine" })
		assert.equal("dockerfile", context.detect().type)

		local compose = open("compose.yaml", COMPOSE)
		vim.fn.mkdir(dir .. "/src")
		open("src/main.lua", {})
		assert.same({ type = "project", file = compose, dir = dir }, context.detect())
	end)

	it("does not search the home folder", function()
		open("compose.yaml", COMPOSE)
		vim.fn.mkdir(dir .. "/src")
		open("src/main.lua", {})
		stub(vim.uv, "os_homedir", function()
			return dir
		end)

		assert.is_nil(context.detect().type)
	end)
end)
