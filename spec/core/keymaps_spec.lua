local keymaps = require("dockyard.core.keymaps")

describe("core.keymaps", function()
	local config

	before_each(function()
		package.loaded["dockyard.config"] = nil
		config = require("dockyard.config")
	end)

	it("uses the configured keys and drops disabled ones", function()
		config.setup({ keymaps = { ui = { close = { "q", "<Esc>" }, refresh = false } } })

		assert.same({ "q", "<Esc>" }, keymaps.resolve("ui.close"))
		assert.is_nil(keymaps.item("ui.refresh", { desc = "Refresh" }))
	end)

	it("reports keys used by two actions in the same view", function()
		config.setup({ keymaps = { containers = { stop = "s" } } })

		assert.same({ "containers.stop", "containers.toggle_start_stop" }, keymaps.validate().containers.s)
		assert.same({}, keymaps.validate().images)
	end)
end)
