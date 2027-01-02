local M = {}

---@param value integer|nil
---@return string|nil
local function color(value)
	if value then
		return string.format("#%06x", value)
	end
end

---@param name string
---@return string|nil
local function fg(name)
	return color(vim.api.nvim_get_hl(0, { name = name, link = false }).fg)
end

---@param name string
---@return string|nil
local function bg(name)
	return color(vim.api.nvim_get_hl(0, { name = name, link = false }).bg)
end

---@return table<string, table>
local function groups()
	local text = fg("Normal")
	local muted = fg("Comment") or fg("NonText")
	local accent = fg("Function") or fg("Identifier")
	local info = fg("DiagnosticInfo") or accent
	local warn = fg("DiagnosticWarn") or fg("WarningMsg")
	local err = fg("DiagnosticError") or fg("ErrorMsg")
	local ok = fg("DiagnosticOk") or fg("String")
	local bar = bg("StatusLine") or bg("Pmenu")

	return {
		DockyardRunning = { fg = ok, bold = true },
		DockyardStopped = { fg = err, bold = true },
		DockyardPaused = { fg = warn, bold = true },
		DockyardDead = { fg = muted, bold = true },
		DockyardPending = { fg = info, bold = true },

		DockyardHeader = { fg = accent, bg = bar, bold = true },
		DockyardTitle = { fg = accent, bold = true },
		DockyardTabActive = { link = "TabLineSel" },
		DockyardTabInactive = { link = "TabLine" },
		DockyardActionRefresh = { fg = accent, bold = true },
		DockyardHelpKey = { fg = fg("Special") or accent, bold = true },
		DockyardColumnHeader = { fg = muted, bold = true },
		DockyardName = { fg = accent },
		DockyardImage = { fg = fg("Keyword") or fg("Statement") },
		DockyardPorts = { fg = fg("Number") },
		DockyardMuted = { fg = muted },

		DockyardFooterBackground = { fg = text, bg = bar },
		DockyardFooterText = { fg = muted, bg = bar },
		DockyardFooterInfo = { fg = info, bg = bar, bold = true },
		DockyardFooterWarning = { fg = warn, bg = bar, bold = true },
		DockyardFooterError = { fg = err, bg = bar, bold = true },
		DockyardFooterSuccess = { fg = ok, bg = bar, bold = true },
		DockyardFooterPending = { fg = info, bg = bar, bold = true },
		DockyardFooterAccent = { fg = accent, bg = bar, bold = true },

		DockyardChartCPU = { fg = accent },
		DockyardChartMemory = { fg = ok },
	}
end

function M.setup()
	for name, opts in pairs(groups()) do
		opts.default = true
		vim.api.nvim_set_hl(0, name, opts)
	end
end

---@param status ContainerStatus|nil
---@return string
function M.status_hl(status)
	if status == "restarting" or status == "starting" or status == "removing" then
		return "DockyardPending"
	elseif status == "running" then
		return "DockyardRunning"
	elseif status == "paused" then
		return "DockyardPaused"
	elseif status == "dead" then
		return "DockyardDead"
	end

	return "DockyardStopped"
end

return M
