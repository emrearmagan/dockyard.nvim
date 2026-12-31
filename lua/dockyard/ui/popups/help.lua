local ui_utils = require("dockyard.ui.utils")

local M = {}

---@class DockyardHelpKeyItem
---@field key string|string[]
---@field desc string
---@field callback function
---@field hidden? boolean Maps the key without listing it
---@field index? number

---@class DockyardHelpCommandItem
---@field name string
---@field desc string

---@class DockyardHelpGroupOpts
---@field buffer integer
---@field index? number

local DEFAULT_INDEX = 100
local KEY_SEPARATOR = " / "
local ITEM_MARKER = " ▸ "
local NUM_COLUMNS = 4
local on_key_ns = vim.api.nvim_create_namespace("dockyard_help_onkey")
local resize_group = vim.api.nvim_create_augroup("DockyardHelpPopupResize", { clear = true })

local buffers = {}
local ui = { win_id = nil, autocmd = nil }

---@param bufnr integer
local function buffer_state(bufnr)
	if not buffers[bufnr] then
		buffers[bufnr] = { keys = {}, commands = {}, group_index = {} }
		vim.api.nvim_create_autocmd("BufWipeout", {
			buffer = bufnr,
			callback = function()
				buffers[bufnr] = nil
			end,
			once = true,
		})
	end
	return buffers[bufnr]
end

---@param opts table?
---@param source string
---@return integer
local function require_buffer(opts, source)
	local bufnr = opts and opts.buffer
	if not bufnr or type(bufnr) ~= "number" then
		error(source .. ": opts.buffer is required")
	end
	return bufnr
end

---@param key string|string[]
---@return string[]
local function normalize_keys(key)
	if type(key) == "table" then
		return key
	end
	return { key }
end

---Returns the entry list of a group, creating it when needed.
---@param bstate table
---@param field "keys"|"commands"
---@param group string
---@param index number|nil
---@return table[]
local function group_entries(bstate, field, group, index)
	bstate[field][group] = bstate[field][group] or {}
	bstate.group_index[group] = index or bstate.group_index[group]
	return bstate[field][group]
end

---Adds an entry, replacing one with the same left label.
---@param list table[]
---@param entry { left: string, desc: string, index: number }
local function put_entry(list, entry)
	for i, existing in ipairs(list) do
		if existing.left == entry.left then
			table.remove(list, i)
			break
		end
	end
	table.insert(list, entry)
end

---@param bstate table
---@return table[] groups Non-empty groups and their items, both in display order
local function sorted_groups(bstate)
	local groups = {}
	for _, field in ipairs({ "keys", "commands" }) do
		for name, items in pairs(bstate[field]) do
			if #items > 0 then
				table.sort(items, function(a, b)
					if a.index == b.index then
						return a.left < b.left
					end
					return a.index < b.index
				end)
				table.insert(groups, { name = name, items = items, index = bstate.group_index[name] or DEFAULT_INDEX })
			end
		end
	end

	table.sort(groups, function(a, b)
		if a.index == b.index then
			return a.name < b.name
		end
		return a.index < b.index
	end)
	return groups
end

---Packs the groups into a bottom strip with up to NUM_COLUMNS items per line.
---@param groups table[]
---@param max_width integer
---@return string[] lines, table[] spans
local function layout(groups, max_width)
	local widest = 0
	for _, group in ipairs(groups) do
		group.max_left = 0
		for _, item in ipairs(group.items) do
			group.max_left = math.max(group.max_left, #item.left)
		end
		for _, item in ipairs(group.items) do
			widest = math.max(widest, group.max_left + #ITEM_MARKER + #item.desc)
		end
	end

	local num_cols = math.max(1, math.min(NUM_COLUMNS, math.floor(max_width / (widest + 4))))
	local col_width = math.floor(max_width / num_cols)

	local lines = { "" }
	local spans = {}
	for gi, group in ipairs(groups) do
		table.insert(spans, {
			line = #lines,
			start_col = 2,
			end_col = 2 + #group.name,
			hl_group = "DockyardColumnHeader",
		})
		table.insert(lines, "  " .. group.name)

		local line = ""
		for i, item in ipairs(group.items) do
			if i > 1 and (i - 1) % num_cols == 0 then
				table.insert(lines, line)
				line = ""
			end

			local left = item.left .. string.rep(" ", group.max_left - #item.left)
			local right = ITEM_MARKER .. item.desc
			local start_col = #line + 2
			table.insert(spans, {
				line = #lines,
				start_col = start_col,
				end_col = start_col + #item.left,
				hl_group = "DockyardHelpKey",
			})
			table.insert(spans, {
				line = #lines,
				start_col = start_col + #left,
				end_col = start_col + #left + #right,
				hl_group = "DockyardMuted",
			})

			local pad = col_width - #left - #right - 2
			if pad < 0 then
				pad = 1
			end
			line = line .. "  " .. left .. right .. string.rep(" ", pad)
		end
		table.insert(lines, line)

		if gi < #groups then
			table.insert(lines, "")
		end
	end

	table.insert(lines, "")
	return lines, spans
end

local function close()
	if ui.win_id and vim.api.nvim_win_is_valid(ui.win_id) then
		pcall(vim.api.nvim_win_close, ui.win_id, true)
	end
	if ui.autocmd then
		pcall(vim.api.nvim_del_autocmd, ui.autocmd)
	end
	vim.on_key(nil, on_key_ns)
	ui.win_id = nil
	ui.autocmd = nil
end

---@param bufnr integer
local function open(bufnr)
	local lines, spans = { "  No bindings registered  " }, {}
	local groups = buffers[bufnr] and sorted_groups(buffers[bufnr]) or {}
	if #groups > 0 then
		lines, spans = layout(groups, vim.o.columns)
	end

	local buf_id = vim.api.nvim_create_buf(false, true)
	vim.api.nvim_set_option_value("bufhidden", "wipe", { buf = buf_id })
	vim.api.nvim_buf_set_lines(buf_id, 0, -1, false, lines)
	vim.api.nvim_set_option_value("modifiable", false, { buf = buf_id })
	ui_utils.apply_spans(buf_id, spans)

	ui.win_id = vim.api.nvim_open_win(buf_id, false, {
		relative = "editor",
		width = vim.o.columns,
		height = #lines,
		col = 0,
		row = vim.o.lines - #lines,
		style = "minimal",
		border = "none",
		zindex = 250,
		focusable = false,
	})
	vim.api.nvim_set_option_value("winhighlight", "Normal:NormalFloat", { win = ui.win_id })

	-- Any keypress in the parent window dismisses the help strip.
	vim.on_key(function()
		if ui.win_id then
			vim.schedule(close)
		end
	end, on_key_ns)

	ui.autocmd = vim.api.nvim_create_autocmd({ "CursorMoved", "InsertEnter", "BufLeave" }, {
		group = vim.api.nvim_create_augroup("DockyardHelpUI", { clear = true }),
		callback = function()
			if vim.api.nvim_get_current_win() ~= ui.win_id then
				close()
			end
		end,
	})
end

---@param group string
---@param items DockyardHelpKeyItem[]
---@param opts DockyardHelpGroupOpts
function M.register(group, items, opts)
	local bufnr = require_buffer(opts, "help.register")
	local entries = group_entries(buffer_state(bufnr), "keys", group, opts.index)

	for _, item in ipairs(items) do
		local keys = normalize_keys(item.key)
		for _, k in ipairs(keys) do
			vim.keymap.set("n", k, item.callback, { buffer = bufnr, desc = item.desc, silent = true, nowait = true })
		end

		if not item.hidden then
			put_entry(entries, {
				left = table.concat(keys, KEY_SEPARATOR),
				desc = item.desc,
				index = item.index or DEFAULT_INDEX,
			})
		end
	end
end

---Lists commands in the help popup. It does not create them.
---@param group string
---@param items DockyardHelpCommandItem[]
---@param opts DockyardHelpGroupOpts
function M.register_command(group, items, opts)
	local bufnr = require_buffer(opts, "help.register_command")
	local entries = group_entries(buffer_state(bufnr), "commands", group, opts.index)

	for _, item in ipairs(items) do
		put_entry(entries, { left = item.name, desc = item.desc, index = DEFAULT_INDEX })
	end
end

---@param group string
---@param items { key: string|string[] }[]
---@param opts DockyardHelpGroupOpts
function M.remove(group, items, opts)
	local bufnr = require_buffer(opts, "help.remove")
	local bstate = buffers[bufnr]
	local entries = bstate and bstate.keys[group]
	if not entries then
		return
	end

	for _, item in ipairs(items) do
		local keys = normalize_keys(item.key)
		for _, key in ipairs(keys) do
			pcall(vim.keymap.del, "n", key, { buffer = bufnr })
		end

		local left = table.concat(keys, KEY_SEPARATOR)
		for i, existing in ipairs(entries) do
			if existing.left == left then
				table.remove(entries, i)
				break
			end
		end
	end

	if #entries == 0 then
		bstate.keys[group] = nil
		if not bstate.commands[group] then
			bstate.group_index[group] = nil
		end
	end
end

---@param opts { buffer: integer }
function M.toggle(opts)
	if ui.win_id then
		close()
	else
		open(opts.buffer)
	end
end

vim.api.nvim_create_autocmd("VimResized", {
	group = resize_group,
	callback = function()
		if ui.win_id then
			close()
		end
	end,
})

return M
