local M = {}

local DOCKER_ICON = "󰡨"

local KIND_ICONS = {
	container = {
		running = "●",
		paused = "◐",
		starting = "◍",
		restarting = "◍",
		removing = "◍",
		created = "○",
		exited = "○",
		dead = "○",
		unknown = "○",
		fallback = "○",
	},
	image = {
		default = "󰆼",
		fallback = "󰆼",
	},
	network = {
		default = "󱂇",
		fallback = "󱂇",
	},
	volume = {
		default = "󰋊",
		fallback = "󰋊",
	},
	view = {
		containers = "󰏗",
		compose = DOCKER_ICON,
		images = "󰆼",
		networks = "󰖩",
		volumes = "󰋊",
		fallback = "•",
	},
}

local ICONS = {
	docker = DOCKER_ICON,
	file = "󰈙",
	link = "",
	directory = "󰉋",
	success = "✔",
	warn = "⚠",
	error = "✖",
	info = "ℹ",
	fallback = "•",
}

---@param name string|nil
---@return string
local function normalize(name)
	return (tostring(name or ""):lower():gsub("[-%s_]", ""))
end

---@param icons table<string, string>
---@param name string|nil
---@return string
local function lookup(icons, name)
	return icons[normalize(name)] or icons.fallback
end

---@param name string|nil
---@return string
function M.container_icon(name)
	return lookup(KIND_ICONS.container, name)
end

---@param name string|nil
---@return string
function M.image_icon(name)
	return lookup(KIND_ICONS.image, name)
end

---@param name string|nil
---@return string
function M.network_icon(name)
	return lookup(KIND_ICONS.network, name)
end

---@param name string|nil
---@return string
function M.volume_icon(name)
	return lookup(KIND_ICONS.volume, name)
end

---@param name string|nil
---@return string
function M.view_icon(name)
	return lookup(KIND_ICONS.view, name)
end

---@param name string|nil
---@return string
function M.icon(name)
	return lookup(ICONS, name)
end

return M
