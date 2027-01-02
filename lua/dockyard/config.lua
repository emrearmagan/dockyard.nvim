-- Example:
--   require("dockyard").setup({
--     display = {
--       views = { "containers", "compose", "images", "networks", "volumes" },
--       layout = "right", -- "tab", "left" or "right"
--       width = 0.4, -- sidebar width, in columns or as a share of the screen below 1
--     },
--     -- How `T` opens a shell, cmd is "docker exec -it <id> sh". A split by default.
--     terminal = function(cmd)
--       Snacks.terminal(cmd)
--     end,
--     logs = {
--       -- Every container shows its docker logs. Give it sources for more, a tab each.
--       -- They're lens docker sources (:h lens-docker).
--       containers = {
--         api = {
--           { name = "stdout" }, -- this container's logs
--           { name = "db", container = "postgres" }, -- another container's logs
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
--       logs = { toggle_follow = "F", open_detail = { "<CR>", "o" } },
--     },
--   })

--- @alias DockyardView "containers"|"compose"|"images"|"networks"|"volumes"

--- @alias DockyardLayout "tab"|"left"|"right"

--- @class DisplayConfig
--- @field views? DockyardView[] Ordered list of views shown in the navbar
--- @field layout? DockyardLayout "tab", "left" or "right"
--- @field width? number Sidebar width, in columns or as a share of the screen below 1

--- @class DockyardLogsConfig
--- @field containers? table<string, LensSource[]> Sources by container name, a tab for each. `container` defaults to the container, `columns` picks the columns
--- @field highlights? LensHighlightRule[] Colors on top of the built-in ones

--- @class DockyardConfig
--- @field display? DisplayConfig Display settings
--- @field terminal? fun(cmd: string) Opens a container shell, cmd is "docker exec -it <id> sh"
--- @field logs? DockyardLogsConfig Container logs
--- @field keymaps? DockyardKeymapsConfig Keybindings (see core/keymaps.lua for type)

local M = {}

---@type DockyardLayout[]
M.LAYOUTS = { "tab", "left", "right" }

M.options = {
	display = {
		views = { "containers", "images", "networks", "volumes" },
		---@type DockyardLayout
		layout = "tab",
		width = 0.4,
	},
	terminal = function(cmd)
		vim.cmd("15split | terminal " .. cmd)
		vim.cmd.startinsert()
	end,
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
			toggle_follow = "F",
			filter = "i",
			clear_filter = "X",
			next_source = "<Tab>",
			prev_source = "<S-Tab>",
			open_detail = { "<CR>", "o" },
			help = "g?",
		},
	},
}

---@param opts? DockyardConfig
function M.setup(opts)
	M.options = vim.tbl_deep_extend("force", M.options, opts or {})
end

return M
