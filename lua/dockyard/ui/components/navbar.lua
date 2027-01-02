local icons = require("dockyard.ui.icons")
local keymaps = require("dockyard.core.keymaps")

local M = {}

local MARGIN = 2

---@param opts { current_view: string, views: string[] }
---@param short boolean
---@return string line
---@return table[] highlights
local function tabs(opts, short)
	local line = string.rep(" ", MARGIN)
	local highlights = {}

	for _, view in ipairs(opts.views) do
		local active = view == opts.current_view
		local label = (" %s "):format(icons.view_icon(view))
		if active or not short then
			label = (" %s %s "):format(icons.view_icon(view), (view:gsub("^%l", string.upper)))
		end

		table.insert(highlights, {
			line = 0,
			start_col = #line,
			end_col = #line + #label,
			hl_group = active and "DockyardTabActive" or "DockyardTabInactive",
		})
		line = line .. label .. "  "
	end

	return line, highlights
end

---@param opts { current_view: string, views: string[], width: number }
---@return { lines: string[], highlights: table[] }
function M.render(opts)
	local keys = keymaps.resolve("ui.refresh")
	local refresh = keys and (" Refresh (%s) "):format(keys[1]) or ""
	local room = opts.width - MARGIN

	local line, highlights = tabs(opts, false)
	if vim.fn.strdisplaywidth(line .. refresh) > room then
		refresh = ""
	end
	if vim.fn.strdisplaywidth(line) > room then
		line, highlights = tabs(opts, true)
	end

	line = line .. string.rep(" ", room - vim.fn.strdisplaywidth(line .. refresh))
	if refresh ~= "" then
		table.insert(highlights, {
			line = 0,
			start_col = #line,
			end_col = #line + #refresh,
			hl_group = "DockyardActionRefresh",
		})
	end

	return {
		lines = { line .. refresh },
		highlights = highlights,
	}
end

return M
