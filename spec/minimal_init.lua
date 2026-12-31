-- Point stdpath() at .tests so specs never touch your real Neovim config, data, state or cache.
local root = vim.fn.getcwd() .. "/.tests"
for _, name in ipairs({ "config", "data", "state", "cache" }) do
	vim.env[("XDG_%s_HOME"):format(name:upper())] = root .. "/" .. name
end

-- Revert every stub after each test, like luassert's snapshot example but for all specs.
local busted = require("busted")
local luassert = require("luassert")
local snapshot
busted.before_each(function()
	snapshot = luassert:snapshot()
end)
busted.after_each(function()
	snapshot:revert()
end)
