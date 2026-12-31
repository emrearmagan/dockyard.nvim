local details = require("dockyard.ui.panel.details")

---@param data table
---@return string[] lines, table[] spans
local function render_config(data)
	local lines = {}
	local spans = {}
	local cfg = data.Config or {}

	local cmd = type(cfg.Cmd) == "table" and table.concat(cfg.Cmd, " ") or tostring(cfg.Cmd or "-")
	local entrypoint = type(cfg.Entrypoint) == "table" and table.concat(cfg.Entrypoint, " ")
		or tostring(cfg.Entrypoint or "")
	local created = type(data.Created) == "string" and data.Created:sub(1, 19):gsub("T", " ") or "-"

	local function join_list(t)
		if type(t) ~= "table" or #t == 0 then
			return "-"
		end
		return table.concat(t, ", ")
	end

	details.section(lines, spans, "General", {
		{ "Architecture", data.Architecture or "-" },
		{ "OS", data.Os or "-" },
		{ "Created", created },
		{ "Author", (data.Author and data.Author ~= "") and data.Author or "-" },
		{ "Docker Version", data.DockerVersion or "-" },
		{ "Repo Tags", join_list(data.RepoTags) },
		{ "Repo Digests", join_list(data.RepoDigests) },
	})

	table.insert(lines, "")

	details.section(lines, spans, "Config", {
		{ "Cmd", cmd ~= "" and cmd or "-" },
		{ "Entrypoint", entrypoint ~= "" and entrypoint or "-" },
		{ "Working Dir", (cfg.WorkingDir and cfg.WorkingDir ~= "") and cfg.WorkingDir or "-" },
		{ "User", (cfg.User and cfg.User ~= "") and cfg.User or "root" },
	})

	table.insert(lines, "")

	local exposed = {}
	for port, _ in pairs(cfg.ExposedPorts or {}) do
		table.insert(exposed, port)
	end
	table.sort(exposed)

	local layers = data.RootFS and data.RootFS.Layers and #data.RootFS.Layers or 0

	details.section(lines, spans, "Details", {
		{ "Exposed Ports", #exposed > 0 and table.concat(exposed, ", ") or "-" },
		{ "Layers", tostring(layers) },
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
