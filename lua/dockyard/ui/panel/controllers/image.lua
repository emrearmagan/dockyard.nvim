local details = require("dockyard.ui.panel.details")

---@param list any
---@return string
local function join_list(list)
	if type(list) ~= "table" or #list == 0 then
		return "-"
	end
	return table.concat(list, ", ")
end

---@param data table
---@return string[] lines, table[] spans
local function render_config(data)
	local lines = {}
	local spans = {}
	local cfg = data.Config or {}

	details.section(lines, spans, "General", {
		{ "Architecture", data.Architecture or "-" },
		{ "OS", data.Os or "-" },
		{ "Created", details.time(data.Created) },
		{ "Author", data.Author ~= "" and data.Author or "-" },
		{ "Docker Version", data.DockerVersion or "-" },
		{ "Repo Tags", join_list(data.RepoTags) },
		{ "Repo Digests", join_list(data.RepoDigests) },
	})

	details.section(lines, spans, "Config", {
		{ "Cmd", details.command(cfg.Cmd) },
		{ "Entrypoint", details.command(cfg.Entrypoint) },
		{ "Working Dir", cfg.WorkingDir ~= "" and cfg.WorkingDir or "-" },
		{ "User", cfg.User ~= "" and cfg.User or "root" },
	})

	local exposed = vim.tbl_keys(cfg.ExposedPorts or {})
	table.sort(exposed)
	details.section(lines, spans, "Details", {
		{ "Exposed Ports", join_list(exposed) },
		{ "Layers", tostring(data.RootFS and data.RootFS.Layers and #data.RootFS.Layers or 0) },
		{ "Env Vars", tostring(#(cfg.Env or {})) },
	})
	return lines, spans
end

---@type DockyardPanelController
return {
	chips = function(item)
		return {
			{ text = string.format("ID: %s", (item.id or "-"):sub(1, 12)), hl_group = "DockyardRunning" },
			{ text = item.size or "-", hl_group = "DockyardPorts" },
		}
	end,
	tabs = {
		{ key = "config", label = "Configuration", inspect = render_config },
		{ key = "env", label = "Env", inspect = details.env },
	},
}
