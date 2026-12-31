-- Example:
--   require("dockyard").setup({
--     display = {
--       views = { "containers", "compose", "images", "networks", "volumes" },
--     },
--     logs = {
--       -- Every container shows its docker logs. Give it sources for more, a tab each.
--       -- They're lens sources (:h lens-docker). Leave out `type` and `container`
--       -- to read this container's docker logs.
--       containers = {
--         api = {
--           { name = "stdout" },
--           {
--             name = "app",
--             path = "/var/log/app.json", -- a log file inside the container
--             max_lines = 2000, -- default 5000
--             transform = { -- :h lens-transform
--               function(rec)
--                 return rec.fields.level ~= "debug" and rec or nil
--               end,
--             },
--           },
--         },
--       },
--       -- On top of the colors for levels, times, 4xx and 5xx and the words you filter for
--       highlights = { -- :h lens-highlight-rules
--         { pattern = "user=%w+", group = "Identifier" },
--         { pattern = "cache hit", color = "#50fa7b" },
--       },
--     },
--     -- A key, a list of keys, or false to turn it off. All of them are in M.options below.
--     keymaps = {
--       containers = { open_logs = "L" },
--       logs = { toggle_follow = "f", open_detail = { "<CR>", "K" } },
--     },
--   })

--- @alias DockyardView "containers"|"compose"|"images"|"networks"|"volumes"

--- @class DisplayConfig
--- @field views? DockyardView[] Ordered list of views shown in the navbar

--- @class DockyardLogsConfig
--- @field containers? table<string, LensSource[]> Sources by container name, a tab for each. `type` defaults to "docker" and `container` to the container
--- @field highlights? LensHighlightRule[] Colors on top of the built-in ones

--- @class DockyardConfig
--- @field display? DisplayConfig Display settings
--- @field logs? DockyardLogsConfig Container logs
--- @field keymaps? DockyardKeymapsConfig Keybindings (see core/keymaps.lua for type)

local M = {}

---@type DockyardConfig
M.options = {
	display = {
		views = { "containers", "images", "networks", "volumes" },
	},
	logs = {
		containers = {},
		highlights = {},
	},
	keymaps = {
		ui = {
			help = "g?",
			close = "q",
			refresh = "R",
			next_view = { "<Tab>", "]" },
			prev_view = { "<S-Tab>", "[" },
			toggle_node = "<CR>",
			open_details = "K",
			open_panel = "p",
		},
		containers = {
			toggle_start_stop = "s",
			stop = "x",
			restart = "r",
			remove = "d",
			open_terminal = "T",
			open_logs = "L",
			open_files = "f",
		},
		images = {
			remove = "d",
			prune = "P",
		},
		networks = {
			remove = "d",
		},
		volumes = {
			remove = "d",
		},
		logs = {
			close = "q",
			toggle_follow = "f",
			toggle_raw = "r",
			filter = "/",
			clear_filter = "c",
			next_source = "<Tab>",
			prev_source = "<S-Tab>",
			open_detail = { "<CR>", "K" },
			help = "g?",
		},
	},
}

---@param opts? DockyardConfig
function M.setup(opts)
	M.options = vim.tbl_deep_extend("force", M.options, opts or {})
end

return M
