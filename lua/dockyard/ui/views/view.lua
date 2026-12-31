local config = require("dockyard.config")
local data_state = require("dockyard.state")
local docker = require("dockyard.core.docker")
local header = require("dockyard.ui.components.header")
local help = require("dockyard.ui.popups.help")
local highlights = require("dockyard.ui.highlights")
local icons = require("dockyard.ui.icons")
local navbar = require("dockyard.ui.components.navbar")
local navigation = require("dockyard.ui.navigation")
local resolver = require("dockyard.core.keymaps")
local spinner = require("dockyard.ui.components.spinner")
local statusline = require("dockyard.ui.statusline")
local ui_state = require("dockyard.ui.state")
local ui_utils = require("dockyard.ui.utils")

local M = {}

local POLL_INTERVAL_MS = 100

---@class DockyardViewState
---@field expanded table<string, boolean>
---@field spinner_frame string|nil
---@field poller SpinnerInstance|nil

---@class DockyardViewContext
---@field notify fun(msg: string, level?: "success"|"warn"|"error"|"info"|"loading")
---@field toggle fun(node: table)
---@field reload fun(res: table|nil, ok: boolean)

---@class DockyardViewKey
---@field id string Action id, like "images.remove"
---@field desc string
---@field run fun(node: table, ctx: DockyardViewContext)
---@field kind? string Kind of the node under the cursor, "*" for any row with an item. Without it the node can be nil

---@class DockyardViewDef
---@field name "containers"|"compose"|"images"|"networks"|"volumes" Navbar tab
---@field data { refresh: fun(opts?: table), get_items: fun(): table[] }
---@field group string Help group
---@field index integer Help group position
---@field poll? boolean
---@field keys DockyardViewKey[]
---@field body fun(width: integer, state: DockyardViewState): string[], table, table
---@field status fun(): table[]

---@type DockyardViewKey
M.details = {
	id = "ui.open_details",
	desc = "Open inspect popup",
	run = function(node)
		require("dockyard.ui.popups.hover").open(node)
	end,
	kind = "*",
}

---@type DockyardViewKey
M.panel = {
	id = "ui.open_panel",
	desc = "Open detail panel",
	run = function(node)
		require("dockyard.ui.panel").open(node)
	end,
	kind = "*",
}

---@return integer
local function current_width()
	if ui_state.win_id ~= nil and vim.api.nvim_win_is_valid(ui_state.win_id) then
		return vim.api.nvim_win_get_width(ui_state.win_id)
	end
	return vim.o.columns
end

---@param def DockyardViewDef
---@param state DockyardViewState
local function draw(def, state)
	local buf = ui_state.buf_id
	if buf == nil or not vim.api.nvim_buf_is_valid(buf) then
		return
	end

	local lines = {}
	local spans = {}
	local width = current_width()

	ui_utils.append_block(lines, spans, header.render(width))
	ui_utils.append_block(
		lines,
		spans,
		navbar.render({
			width = width,
			current_view = ui_state.current_view,
			views = config.options.display.views,
		})
	)
	table.insert(lines, "")

	local ok, body_lines, body_line_map, body_spans = pcall(def.body, width, state)
	if not ok then
		local msg = "Dockyard render error: " .. tostring(body_lines)
		vim.notify(msg, vim.log.levels.ERROR)
		body_lines = { msg }
		body_line_map = {}
		body_spans = {
			{ line = 0, start_col = 0, end_col = #msg, hl_group = "DockyardStopped" },
		}
	end

	local body_start = ui_utils.append_body(lines, spans, body_lines, body_spans)
	ui_state.line_map = {}
	for lnum, item in pairs(body_line_map) do
		ui_state.line_map[body_start + lnum] = item
	end

	vim.api.nvim_set_option_value("modifiable", true, { buf = buf })
	vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
	ui_utils.apply_spans(buf, spans)
	vim.api.nvim_set_option_value("modifiable", false, { buf = buf })
	statusline.set_items(def.status())
end

---@param c Container
---@param state DockyardViewState
---@return string
function M.container_icon(c, state)
	if state.spinner_frame and docker.is_transitional_status(c) then
		return state.spinner_frame
	end
	return icons.container_icon(c.status)
end

---Colors row icons: containers by status, other kinds with the icon from icon_by_kind.
---@param lines string[]
---@param line_map table
---@param spans table[]
---@param state DockyardViewState
---@param icon_by_kind table<string, string>
function M.highlight_icons(lines, line_map, spans, state, icon_by_kind)
	for lnum, node in pairs(line_map) do
		local icon = icon_by_kind[node.kind]
		local hl = "DockyardImage"
		if node.kind == "container" then
			icon = M.container_icon(node.item, state)
			hl = highlights.status_hl(node.item.status)
		end

		local s = icon and lines[lnum]:find(icon, 1, true)
		if s then
			table.insert(spans, {
				line = lnum - 1,
				start_col = s - 1,
				end_col = s - 1 + #icon,
				hl_group = hl,
			})
		end
	end
end

---@param def DockyardViewDef
function M.new(def)
	---@type DockyardViewState
	local state = { expanded = {} }
	local view = { def = def }

	---@return boolean
	local function active()
		return ui_state.current_view == def.name
			and ui_state.win_id ~= nil
			and vim.api.nvim_win_is_valid(ui_state.win_id)
	end

	local function stop_polling()
		if state.poller then
			state.poller:stop()
			state.poller = nil
			state.spinner_frame = nil
		end
	end

	local function start_polling()
		if state.poller then
			return
		end

		state.poller = spinner.create({
			interval_ms = POLL_INTERVAL_MS,
			on_tick = function(frame)
				state.spinner_frame = frame
				if not active() then
					return stop_polling()
				end

				data_state.containers.refresh({
					silent = true,
					on_success = function(items)
						draw(def, state)
						if not docker.has_transitional_status(items) then
							stop_polling()
						end
					end,
					on_error = function()
						draw(def, state)
					end,
				})
			end,
		})
		state.spinner_frame = state.poller:current_frame()
		state.poller:start()
	end

	-- Images and networks list containers too, so they poll the containers as well.
	local function poll()
		if not def.poll then
			return
		elseif docker.has_transitional_status(data_state.containers.get_items()) then
			start_polling()
		else
			stop_polling()
		end
	end

	---@param focus_first? boolean
	local function render(focus_first)
		if active() then
			draw(def, state)
			if focus_first then
				navigation.first()
			end
		end
	end

	---@param on_done fun()|nil
	---@param opts { force_update?: boolean }|nil
	function view.update(on_done, opts)
		local data = def.data
		if not (opts and opts.force_update) and #data.get_items() > 0 then
			render()
			poll()
			if on_done then
				on_done()
			end
			return
		end

		data.refresh({
			silent = false,
			on_success = function()
				render(true)
				poll()
				if on_done then
					on_done()
				end
			end,
			on_error = function()
				render(true)
				if on_done then
					on_done()
				end
			end,
		})
	end

	---@param buf integer
	---@param notify fun(msg: string, level?: "success"|"warn"|"error"|"info"|"loading")
	function view.setup(buf, notify)
		---@type DockyardViewContext
		local ctx = {
			notify = notify,
			toggle = function(node)
				local expanded = state.expanded[node.key] ~= false
				state.expanded[node.key] = not expanded
				view.update()
			end,
			reload = function(_, ok)
				if ok then
					view.update(nil, { force_update = true })
				end
			end,
		}

		local items = {}
		for i, key in ipairs(def.keys) do
			resolver.push(
				items,
				resolver.item(key.id, {
					desc = key.desc,
					index = i,
					callback = function()
						local node = ui_state.line_map[vim.api.nvim_win_get_cursor(0)[1]]
						if key.kind and not (node and (key.kind == node.kind or (key.kind == "*" and node.item))) then
							return
						end
						key.run(node, ctx)
					end,
				})
			)
		end
		help.register(def.group, items, { buffer = buf, index = def.index })
	end

	---@param buf integer
	function view.teardown(buf)
		stop_polling()
		local items = {}
		for _, key in ipairs(def.keys) do
			resolver.push(items, resolver.removal(key.id))
		end
		help.remove(def.group, items, { buffer = buf })
	end

	return view
end

return M
