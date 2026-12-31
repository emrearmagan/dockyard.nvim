local actions = require("dockyard.ui.actions.images")
local data_state = require("dockyard.state")
local icons = require("dockyard.ui.icons")
local table_view = require("dockyard.ui.components.table")
local view = require("dockyard.ui.views.view")

local function normalize_image_ref(ref)
	local s = tostring(ref or "")
	if s == "" then
		return "<unknown>"
	end

	local digest_pos = s:find("@", 1, true)
	if digest_pos then
		s = s:sub(1, digest_pos - 1)
	end

	return s
end

local function containers_for_image(img, containers)
	local out = {}
	local image_ref = normalize_image_ref((img.repository or "<none>") .. ":" .. (img.tag or "<none>"))
	local image_id = tostring(img.id or "")

	for _, c in ipairs(containers or {}) do
		local c_ref = normalize_image_ref(c.image or c.image_id)
		local c_image = tostring(c.image or "")
		if c_ref == image_ref or c_image == image_id or image_id:find(c_image, 1, true) == 1 then
			table.insert(out, c)
		end
	end

	return out
end

local function image_key(img)
	if img and img.id and img.id ~= "" then
		return "img:" .. tostring(img.id)
	end
	return "img:"
		.. normalize_image_ref((img and img.repository) or "<none>")
		.. ":"
		.. tostring((img and img.tag) or "<none>")
end

---@param state DockyardViewState
local function build_image_parent_row(img, containers, state)
	local children_src = containers_for_image(img, containers)
	local key = image_key(img)

	table.sort(children_src, function(a, b)
		return tostring(a.name or "") < tostring(b.name or "")
	end)

	local row = {
		kind = "image",
		key = key,
		name = icons.image_icon("default") .. " " .. (img.repository or "<none>"),
		tag = img.tag or "<none>",
		image_id = tostring(img.id or ""):sub(1, 12),
		size = img.size_human or img.size or "-",
		created = img.created_since or img.created_at or "-",
		expanded = state.expanded[key],
		children = {},
		_item = {
			kind = "image",
			item = img,
			key = key,
		},
	}

	for _, c in ipairs(children_src) do
		table.insert(row.children, {
			name = view.container_icon(c, state) .. " " .. (c.name or c.id or "-"),
			_item = {
				kind = "container",
				item = c,
			},
		})
	end

	return row
end

---@param state DockyardViewState
local function to_tree_rows(images, containers, state)
	local rows = {}
	local sorted = vim.deepcopy(images or {})

	table.sort(sorted, function(a, b)
		local a_ref = tostring(a.repository or "-")
		local b_ref = tostring(b.repository or "-")
		if a_ref == b_ref then
			return tostring(a.tag or "") < tostring(b.tag or "")
		end

		return a_ref < b_ref
	end)

	for _, img in ipairs(sorted) do
		table.insert(rows, build_image_parent_row(img, containers, state))
	end

	return rows
end

---@return table[]
local function status()
	local images = data_state.images.get_items()
	local containers = data_state.containers.get_items()
	local attached = 0
	for _, c in ipairs(containers) do
		if c.image and c.image ~= "" then
			attached = attached + 1
		end
	end

	return {
		{
			text = string.format("%s %d", icons.image_icon("default"), #images),
			hl_group = "DockyardFooterAccent",
		},
		{
			text = string.format("%s %d", icons.view_icon("containers"), attached),
			hl_group = "DockyardFooterSuccess",
		},
	}
end

local IMAGE_HL = { name = "DockyardName", tag = "DockyardImage", image_id = "DockyardRunning" }
local CONTAINER_HL = { tag = "DockyardPorts" }

local function cell_hl(row, col)
	local hl = row.kind == "image" and IMAGE_HL or CONTAINER_HL
	return hl[col.key] or "DockyardMuted"
end

---@param width number
---@param state DockyardViewState
---@return string[] lines, table line_map, table spans
local function body(width, state)
	local rows = to_tree_rows(data_state.images.get_items(), data_state.containers.get_items(), state)

	local lines, line_map, spans = table_view.render({
		width = width,
		margin = 1,
		columns = {
			{ key = "name", name = "Image / Container", min_width = 28 },
			{ key = "tag", name = "Tag", min_width = 16 },
			{ key = "image_id", name = "ID", min_width = 14 },
			{ key = "size", name = "Size", min_width = 14 },
			{ key = "created", name = "Created", min_width = 14 },
		},
		rows = rows,
		tree = { default_expanded = true },
		cell_hl = cell_hl,
	})

	view.highlight_icons(lines, line_map, spans, state, { image = icons.image_icon("default") })

	return lines, line_map, spans
end

return view.new({
	name = "images",
	data = data_state.images,
	group = "Images",
	index = 30,
	poll = true,
	keys = {
		{
			id = "ui.toggle_node",
			desc = "Expand / Collapse image",
			run = function(node, ctx)
				ctx.toggle(node)
			end,
			kind = "image",
		},
		{
			id = "images.remove",
			desc = "Remove selected image",
			run = function(node, ctx)
				actions.remove(node.item, ctx.reload, ctx.notify)
			end,
			kind = "image",
		},
		{
			id = "images.prune",
			desc = "Prune dangling images",
			run = function(_, ctx)
				actions.prune(ctx.reload, ctx.notify)
			end,
		},
		view.details,
		view.panel,
	},
	body = body,
	status = status,
})
