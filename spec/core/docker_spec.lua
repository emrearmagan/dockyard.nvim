local docker = require("dockyard.core.docker")

describe("core.docker", function()
	it("parses docker ps output into containers", function()
		local line = vim.json.encode({
			id = "abc",
			name = "web",
			status = "running",
			status_message = "Up 5 seconds (health: starting)",
			ports = "0.0.0.0:8080->80/tcp, :::8080->80/tcp, 443/tcp",
			labels = "com.docker.compose.project=shop,com.docker.compose.service=web",
		})
		stub(docker, "run", function(_, callback)
			callback({ ok = true, data = line .. "\n" })
		end)

		local containers
		docker.list_containers(function(result)
			containers = result.data
		end)

		assert.equal(1, #containers)
		assert.equal("starting", containers[1].status)
		assert.equal("8080→80, 443", containers[1].ports)
		assert.equal("shop", containers[1].compose_project)
		assert.equal("web", containers[1].compose_service)
	end)
end)
