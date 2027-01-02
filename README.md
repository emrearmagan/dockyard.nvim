[![Neovim](https://img.shields.io/badge/Neovim-0.10+-blue.svg)](https://neovim.io/)
[![Version](https://img.shields.io/github/v/tag/emrearmagan/dockyard.nvim.svg)](https://github.com/emrearmagan/dockyard.nvim/tags)
[![CI](https://github.com/emrearmagan/dockyard.nvim/actions/workflows/ci.yml/badge.svg)](https://github.com/emrearmagan/dockyard.nvim/actions/workflows/ci.yml)
[![License](https://img.shields.io/github/license/emrearmagan/dockyard.nvim?style=flat-square&color=blue)](LICENSE)

# Dockyard.nvim

Interactive Docker dashboard directly in your editor. It lets you view and manage containers, images, networks, and logs

> [!CAUTION]
> **Still in early development, will have breaking changes!**

<table>
  <thead>
    <tr>
      <th width="50%" align="center">Dockyard</th>
      <th width="50%" align="center">Detail Panel</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td width="50%"><img alt="Dockyard" src="https://github.com/user-attachments/assets/06291218-02b6-4733-96a6-27d8ac7dd7b7"></td>
      <td width="50%"><img alt="Detail panel" src="https://github.com/user-attachments/assets/1ed7f58d-b407-4b0b-ba8e-ad719e226702"></td>
    </tr>
  </tbody>
</table>

## Introduction

Dockyard provides a single Docker workspace inside Neovim. You can inspect containers, images, and networks, run common container actions, open shell sessions, and read container logs with [lens.nvim](https://github.com/emrearmagan/lens.nvim) without leaving the editor.

## Features

- [x] Inspect and manage containers
- [x] Inspect and manage images
- [x] Inspect and manage networks
- [x] Docker Compose grouping via the `compose` view
- [x] Open shell sessions inside containers
- [x] Stream and inspect logs
- [x] Run Docker build commands from Dockyard
- [ ] Navigate and search the file tree inside a container
- [ ] Copy, modify, and manage files inside a container

## Requirements

- Neovim `>= 0.10`
- Docker CLI available in `$PATH`
- [`emrearmagan/lens.nvim`](https://github.com/emrearmagan/lens.nvim) `>= 0.3.0` for container logs

## Installation

### lazy.nvim

```lua
{
  "emrearmagan/dockyard.nvim",
  dependencies = {
    "emrearmagan/lens.nvim", -- container logs
  },
  config = function()
    require("dockyard").setup({})
  end,
}
```

<p align="center">
  <img width="49%" alt="Docker stats" src="https://github.com/user-attachments/assets/1aeb9163-a0e9-4f4a-9243-305f4ba9f5f0" />
  <img width="49%" alt="Networks" src="https://github.com/user-attachments/assets/b0d76760-a09c-432b-899b-47119069caaa" />
</p>

## Configuration

> [!tip]
> It's a good idea to run `:checkhealth dockyard` to see if everything is set up correctly.

```lua
require("dockyard").setup({
  display = {
    -- Available views: "containers", "compose", "images", "networks", "volumes"
    -- "compose" shows containers grouped by Docker Compose project
    views = { "containers", "images", "networks", "volumes" },
    -- "tab", "left" or "right"
    layout = "tab",
    -- Sidebar width, in columns or as a share of the screen below 1
    width = 0.4,
  },
  -- How `T` opens a shell, cmd is "docker exec -it <id> sh".
  -- Use your own terminal plugin here, like `Snacks.terminal(cmd)`.
  terminal = function(cmd)
    vim.cmd("15split | terminal " .. cmd)
    vim.cmd.startinsert()
  end,
})
```

## Logs

Press `L` on a container, or run `:DockyardLogs <container>`. Logs open in a split below. The container panel has a Logs tab too.

> [!NOTE]
> Logs need [lens.nvim](https://github.com/emrearmagan/lens.nvim). It reads, parses, filters and colors them.

Read files inside a container, transform its logs or add colors under `logs`:

```lua
require("dockyard").setup({
  logs = {
    -- Every container shows its docker logs. Give it sources for more, a tab each.
    -- They're lens docker sources (:h lens-docker).
    containers = {
      api = {
        { name = "stdout" }, -- this container's logs
        { name = "db", container = "postgres" }, -- another container's logs
        {
          name = "app",
          path = "/var/log/app.json", -- a log file inside the container
          max_lines = 2000, -- default 5000
          columns = { "time", "level", "user", "message" }, -- :h lens-views
          transform = { -- :h lens-transform
            function(rec)
              return rec.fields.level ~= "debug" and rec or nil
            end,
          },
        },
      },
    },
    -- On top of the colors for levels, times, 4xx and 5xx and the words you filter for
    highlights = { -- :h lens-highlight-rules
      { pattern = "user=%w+", group = "Identifier" },
      { pattern = "cache hit", color = "#50fa7b" },
    },
  },
})
```

## Commands

- `:Dockyard [tab|left|right]` - open the UI. Without an argument it uses `display.layout`.
- `:DockyardBuild` - build a Docker image from the nearest `Dockerfile`. Tags the image after the parent directory name.
- `:DockyardRun` - runs Docker Compose services (`docker compose up -d --force-recreate`). SUpports visual selection.
- `:DockyardFiles <container> [path]` - browse a container's filesystem at `path` (defaults to `/`).
- `:DockyardLogs <container>` - open the logs of a container

## Keymaps

Press `g?` inside any Dockyard buffer to see all bindings for the current view.

Set an action to `false` to disable it, or set it to a list to add aliases.

```lua
require("dockyard").setup({
  keymaps = {
    ui = {
      help = "g?",
      close = "q", -- false would disable it
      refresh = "R",
      next_view = { "<Tab>", "]" }, -- list adds aliases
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
})
```

## Contributing

Contributions are welcome! If you'd like to contribute, please open an [issue](https://github.com/emrearmagan/dockyard.nvim/issues) or [pull request](https://github.com/emrearmagan/dockyard.nvim/pulls) on GitHub. See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

MIT License - see [LICENSE](LICENSE) for details.
