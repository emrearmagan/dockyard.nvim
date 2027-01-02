local M = {}

local FRAMES = { "⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏" }
local DEFAULT_INTERVAL_MS = 120

---@param opts? { interval_ms?: integer, on_tick?: fun(frame: string) }
---@return SpinnerInstance
function M.create(opts)
	opts = opts or {}

	---@class SpinnerInstance
	---@field frame_index integer
	---@field interval_ms integer
	---@field timer uv.uv_timer_t|nil
	---@field on_tick fun(frame: string)|nil
	local instance = {
		frame_index = 1,
		interval_ms = opts.interval_ms or DEFAULT_INTERVAL_MS,
		on_tick = opts.on_tick,
	}

	---@return string
	function instance:current_frame()
		return FRAMES[self.frame_index]
	end

	---@param text string|nil
	---@return string
	function instance:text(text)
		return string.format("%s %s", self:current_frame(), text or "Loading...")
	end

	function instance:start()
		if self.timer ~= nil then
			return
		end

		self.timer = vim.uv.new_timer()
		if self.timer == nil then
			return
		end

		self.timer:start(
			0,
			self.interval_ms,
			vim.schedule_wrap(function()
				self.frame_index = (self.frame_index % #FRAMES) + 1
				if self.on_tick then
					self.on_tick(self:current_frame())
				end
			end)
		)
	end

	function instance:stop()
		if self.timer ~= nil then
			self.timer:stop()
			self.timer:close()
			self.timer = nil
		end
	end

	return instance
end

return M
