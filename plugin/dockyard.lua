if vim.g.loaded_dockyard then
	return
end
vim.g.loaded_dockyard = true

local highlights = require("dockyard.ui.highlights")
highlights.setup()
vim.api.nvim_create_autocmd("ColorScheme", {
	group = vim.api.nvim_create_augroup("DockyardHighlights", { clear = true }),
	callback = highlights.setup,
})
