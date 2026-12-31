local builder = require("dockyard.commands.builder")

describe("commands.builder", function()
	it("tags images after the directory name", function()
		local function tag(dir)
			return builder.build_cmd({ type = "dockerfile", file = dir .. "/Dockerfile", dir = dir })[6]
		end

		assert.equal("my-app_2", tag("/src/My-App_2"))
		assert.equal("myapp", tag("/src/My App!"))
		assert.equal("dockyard-build", tag("/src/!!!"))
	end)

	it("starts the selected compose services", function()
		stub(vim.fn, "executable", function()
			return 1
		end)

		local args = builder.run_cmd({ type = "compose", file = "/src/compose.yaml", dir = "/src" }, { "web", "db" })
		assert.same(
			{ "docker", "compose", "-f", "/src/compose.yaml", "up", "-d", "--force-recreate", "web", "db" },
			args
		)
	end)
end)
