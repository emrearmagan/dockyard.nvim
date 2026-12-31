local M = {}

local statusline = require("dockyard.ui.statusline")

local popup_seq = 0

local function clamp_span(line, span)
	local line_len = #line
	local start_col = math.max(0, math.min(span.start_col or 0, line_len))
	local end_col = span.end_col
	if end_col == nil or end_col < 0 then
		end_col = line_len
	else
		end_col = math.max(start_col, math.min(end_col, line_len))
	end
	return start_col, end_col
end

function M.create(opts)
	opts = opts or {}
	popup_seq = popup_seq + 1

	local state = {
		id = popup_seq,
		title = opts.title or " Popup ",
		footer = opts.footer,
		view = opts.view or "default",
		buf = nil,
		win = nil,
		ns = vim.api.nvim_create_namespace("dockyard.popup." .. tostring(popup_seq)),
		on_resize = opts.on_resize,
		on_close = opts.on_close,
	}

	local resize_group = vim.api.nvim_create_augroup("DockyardPopupResize" .. tostring(state.id), { clear = true })

	local function is_open()
		return state.win ~= nil and vim.api.nvim_win_is_valid(state.win)
	end

	local function ensure_buf()
		if state.buf ~= nil and vim.api.nvim_buf_is_valid(state.buf) then
			return state.buf
		end

		state.buf = vim.api.nvim_create_buf(false, true)
		vim.api.nvim_set_option_value("buftype", "nofile", { buf = state.buf })
		vim.api.nvim_set_option_value("bufhidden", "wipe", { buf = state.buf })
		vim.api.nvim_set_option_value("swapfile", false, { buf = state.buf })
		vim.api.nvim_set_option_value("modifiable", false, { buf = state.buf })
		vim.api.nvim_set_option_value("filetype", "dockyard_popup", { buf = state.buf })
		vim.b[state.buf].dockyard_popup_view = state.view

		vim.api.nvim_create_autocmd("BufWipeout", {
			buffer = state.buf,
			once = true,
			callback = function()
				state.buf = nil
				state.win = nil
				if type(state.on_close) == "function" then
					state.on_close()
				end
			end,
		})

		return state.buf
	end

	local function win_config()
		local width = math.max(math.floor(vim.o.columns * 0.62), 72)
		local height = math.max(math.floor(vim.o.lines * 0.8), 20)
		return {
			relative = "editor",
			width = width,
			height = height,
			row = math.floor((vim.o.lines - height) / 2),
			col = math.floor((vim.o.columns - width) / 2),
			title = state.title,
			title_pos = "center",
			footer = state.footer,
			footer_pos = state.footer and "center" or nil,
			zindex = 250,
		}
	end

	local function apply_win_style(win)
		vim.api.nvim_set_option_value("winhighlight", "", { win = win })
		vim.api.nvim_set_option_value("wrap", false, { win = win })
		vim.api.nvim_set_option_value("cursorline", false, { win = win })
	end

	local function recenter()
		if not is_open() then
			return
		end
		vim.api.nvim_win_set_config(state.win, win_config())
		if type(state.on_resize) == "function" then
			state.on_resize(state.win, state.buf)
		end
	end

	-- on_close runs from BufWipeout, so closing with :q counts too.
	local function close()
		if is_open() then
			vim.api.nvim_win_close(state.win, true)
		end
		state.win = nil
	end

	local function open(open_opts)
		open_opts = open_opts or {}
		local source_win = vim.api.nvim_get_current_win()
		if open_opts.title ~= nil then
			state.title = open_opts.title
		end
		if open_opts.footer ~= nil then
			state.footer = open_opts.footer
		end
		if open_opts.view ~= nil then
			state.view = open_opts.view
		end

		local buf = ensure_buf()
		vim.b[buf].dockyard_popup_view = state.view
		if is_open() then
			vim.api.nvim_win_set_config(state.win, win_config())
			vim.api.nvim_set_current_win(state.win)
		else
			local float = vim.tbl_extend("force", win_config(), { style = "minimal", border = "rounded" })
			state.win = vim.api.nvim_open_win(buf, true, float)
		end

		apply_win_style(state.win)
		statusline.inherit(state.win, source_win)
		local map_opts = { buffer = buf, nowait = true, silent = true }
		vim.keymap.set("n", "q", close, map_opts)
		vim.keymap.set("n", "<Esc>", close, map_opts)
		return state.win, buf
	end

	local function set_content(lines, spans)
		if state.buf == nil or not vim.api.nvim_buf_is_valid(state.buf) then
			return
		end
		vim.api.nvim_set_option_value("modifiable", true, { buf = state.buf })
		vim.api.nvim_buf_set_lines(state.buf, 0, -1, false, lines or {})
		vim.api.nvim_set_option_value("modifiable", false, { buf = state.buf })

		vim.api.nvim_buf_clear_namespace(state.buf, state.ns, 0, -1)
		for _, span in ipairs(spans or {}) do
			local line = vim.api.nvim_buf_get_lines(state.buf, span.line, span.line + 1, false)[1] or ""
			local start_col, end_col = clamp_span(line, span)
			if end_col > start_col and span.hl_group then
				vim.api.nvim_buf_set_extmark(state.buf, state.ns, span.line, start_col, {
					end_row = span.line,
					end_col = end_col,
					hl_group = span.hl_group,
				})
			end
		end
	end

	vim.api.nvim_create_autocmd("VimResized", {
		group = resize_group,
		callback = recenter,
	})

	return {
		open = open,
		close = close,
		set_content = set_content,
		is_open = is_open,
		get_win = function()
			return state.win
		end,
		get_buf = function()
			return state.buf
		end,
	}
end

return M
