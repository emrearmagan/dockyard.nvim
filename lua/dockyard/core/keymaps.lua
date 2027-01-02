local M = {}

---@alias DockyardKeymapValue string|string[]|false|nil

---@class DockyardUIKeymaps
---@field help? DockyardKeymapValue
---@field close? DockyardKeymapValue
---@field refresh? DockyardKeymapValue
---@field next_view? DockyardKeymapValue
---@field prev_view? DockyardKeymapValue
---@field toggle_node? DockyardKeymapValue
---@field open_details? DockyardKeymapValue
---@field open_panel? DockyardKeymapValue

---@class DockyardContainersKeymaps
---@field toggle_start_stop? DockyardKeymapValue
---@field stop? DockyardKeymapValue
---@field restart? DockyardKeymapValue
---@field remove? DockyardKeymapValue
---@field open_terminal? DockyardKeymapValue
---@field open_logs? DockyardKeymapValue
---@field open_files? DockyardKeymapValue

---@class DockyardImagesKeymaps
---@field remove? DockyardKeymapValue
---@field prune? DockyardKeymapValue

---@class DockyardNetworksKeymaps
---@field remove? DockyardKeymapValue

---@class DockyardVolumesKeymaps
---@field remove? DockyardKeymapValue

---@class DockyardLogsKeymaps
---@field close? DockyardKeymapValue
---@field toggle_follow? DockyardKeymapValue
---@field filter? DockyardKeymapValue
---@field clear_filter? DockyardKeymapValue
---@field next_source? DockyardKeymapValue
---@field prev_source? DockyardKeymapValue
---@field open_detail? DockyardKeymapValue
---@field help? DockyardKeymapValue

---@class DockyardKeymapsConfig
---@field ui? DockyardUIKeymaps
---@field containers? DockyardContainersKeymaps
---@field images? DockyardImagesKeymaps
---@field networks? DockyardNetworksKeymaps
---@field volumes? DockyardVolumesKeymaps
---@field logs? DockyardLogsKeymaps

local UI_IDS = {
	"ui.help",
	"ui.close",
	"ui.refresh",
	"ui.next_view",
	"ui.prev_view",
	"ui.toggle_node",
	"ui.open_details",
	"ui.open_panel",
}

local CONTAINERS_IDS = {
	"containers.toggle_start_stop",
	"containers.stop",
	"containers.restart",
	"containers.remove",
	"containers.open_terminal",
	"containers.open_logs",
	"containers.open_files",
}

local IMAGES_IDS = {
	"images.remove",
	"images.prune",
}

local NETWORKS_IDS = {
	"networks.remove",
}

local VOLUMES_IDS = {
	"volumes.remove",
}

local LOGS_IDS = {
	"logs.close",
	"logs.toggle_follow",
	"logs.filter",
	"logs.clear_filter",
	"logs.next_source",
	"logs.prev_source",
	"logs.open_detail",
	"logs.help",
}

---@param value DockyardKeymapValue
---@return string[]|nil
local function normalize(value)
	if type(value) == "string" then
		value = { value }
	elseif type(value) ~= "table" then
		return nil
	end
	local keys = {}
	for _, key in ipairs(value) do
		if type(key) == "string" and key ~= "" then
			table.insert(keys, key)
		end
	end
	return #keys > 0 and keys or nil
end

---@param action_id string
---@return DockyardKeymapValue
local function from_config(action_id)
	local group, key = action_id:match("^([^.]+)%.(.+)$")
	if not group then
		return nil
	end
	local keymaps = require("dockyard.config").options.keymaps
	if type(keymaps) ~= "table" then
		return nil
	end
	local section = keymaps[group]
	if type(section) ~= "table" then
		return nil
	end
	return section[key]
end

---@param action_id string
---@return string|string[]|nil
local function key_of(action_id)
	local keys = M.resolve(action_id)
	if keys and #keys == 1 then
		return keys[1]
	end
	return keys
end

---@param action_ids string[]
---@return table<string, string[]>
local function conflicts_for(action_ids)
	local ids_by_key = {}
	for _, action_id in ipairs(action_ids) do
		for _, key in ipairs(M.resolve(action_id) or {}) do
			ids_by_key[key] = ids_by_key[key] or {}
			ids_by_key[key][action_id] = true
		end
	end

	local conflicts = {}
	for key, set in pairs(ids_by_key) do
		local ids = vim.tbl_keys(set)
		if #ids > 1 then
			table.sort(ids)
			conflicts[key] = ids
		end
	end
	return conflicts
end

local function concat(...)
	local out = {}
	for _, t in ipairs({ ... }) do
		vim.list_extend(out, t)
	end
	return out
end

---@param action_id string
---@return string[]|nil
function M.resolve(action_id)
	return normalize(from_config(action_id))
end

---@param action_id string
---@param base table
---@return table|nil
function M.item(action_id, base)
	local key = key_of(action_id)
	if key == nil then
		return nil
	end
	return vim.tbl_extend("force", base, { key = key })
end

---@param action_id string
---@return table|nil
function M.removal(action_id)
	local key = key_of(action_id)
	if key == nil then
		return nil
	end
	return { key = key }
end

---@param list table
---@param entry table|nil
function M.push(list, entry)
	if entry ~= nil then
		table.insert(list, entry)
	end
end

---@return table<string, table<string, string[]>>
function M.validate()
	return {
		ui = conflicts_for(UI_IDS),
		containers = conflicts_for(concat(UI_IDS, CONTAINERS_IDS)),
		images = conflicts_for(concat(UI_IDS, IMAGES_IDS)),
		networks = conflicts_for(concat(UI_IDS, NETWORKS_IDS)),
		volumes = conflicts_for(concat(UI_IDS, VOLUMES_IDS)),
		logs = conflicts_for(LOGS_IDS),
	}
end

return M
