local M = {}

---@class DockyardContext
---@field type "dockerfile"|"compose"|"project"|nil
---@field file string|nil
---@field dir string
---@field service string|nil

local COMPOSE_FILENAMES = {
	"docker-compose.yml",
	"docker-compose.yaml",
	"compose.yml",
	"compose.yaml",
}

---@param file string
---@return boolean
local function is_dockerfile(file)
	local name = vim.fn.fnamemodify(file, ":t")
	return name == "Dockerfile" or name:match("^Dockerfile%.") ~= nil
end

---@param line string
---@return boolean
local function is_top_level_key(line)
	return line:match("^[^%s#]") ~= nil
end

---@param line string
---@return string|nil
local function service_name(line)
	return line:match("^  ([%w_%-]+):%s*$") or line:match("^  ([%w_%-]+):%s+")
end

---@param lines string[]
---@param fn fun(lnum: integer, service: string|nil, header: string|nil)
local function walk_services(lines, fn)
	local in_services = false
	local service = nil
	for i, line in ipairs(lines) do
		local header = nil
		if line:match("^services:") then
			in_services = true
			service = nil
		elseif in_services and is_top_level_key(line) then
			in_services = false
			service = nil
		elseif in_services then
			header = service_name(line)
			service = header or service
		end
		fn(i, service, header)
	end
end

---@return string|nil
function M.current_file()
	local name = vim.api.nvim_buf_get_name(0)
	return name ~= "" and name or nil
end

---@param file string
---@return boolean
function M.is_compose_file(file)
	return vim.tbl_contains(COMPOSE_FILENAMES, vim.fn.fnamemodify(file, ":t"))
end

---@return string|nil
function M.service_at_cursor()
	local file = M.current_file()
	if not file or not M.is_compose_file(file) then
		return nil
	end

	local cursor_line = vim.api.nvim_win_get_cursor(0)[1]
	local service = nil
	walk_services(vim.api.nvim_buf_get_lines(0, 0, cursor_line, false), function(_, s)
		service = s
	end)
	return service
end

---@param line1 integer 1-based start line
---@param line2 integer 1-based end line
---@return string[]
function M.services_in_range(line1, line2)
	local file = M.current_file()
	if not file or not M.is_compose_file(file) then
		return {}
	end

	local services = {}
	walk_services(vim.api.nvim_buf_get_lines(0, 0, -1, false), function(i, _, header)
		if header and i >= line1 and i <= line2 then
			table.insert(services, header)
		end
	end)
	return services
end

---@return DockyardContext
function M.detect()
	local file = M.current_file()
	local dir = file and vim.fn.fnamemodify(file, ":h") or vim.fn.getcwd()

	if file and is_dockerfile(file) then
		return { type = "dockerfile", file = file, dir = dir }
	end

	if file and M.is_compose_file(file) then
		return { type = "compose", file = file, dir = dir, service = M.service_at_cursor() }
	end

	local compose = vim.fs.find(COMPOSE_FILENAMES, { upward = true, path = dir, stop = vim.uv.os_homedir() })[1]
	if compose then
		return { type = "project", file = compose, dir = vim.fn.fnamemodify(compose, ":h") }
	end

	return { dir = dir }
end

return M
