local docker = require("dockyard.core.docker")

local M = {}

---@class DockyardFileEntry
---@field name string
---@field type "file"|"directory"|"link"
---@field kind "f"|"d"|"l"|"o"
---@field size integer
---@field mtime string|nil
---@field target string|nil

local LIST_SCRIPT = [[
cd "$1" 2>/dev/null || exit 0
for f in .[!.]* ..?* *; do
  [ -e "$f" ] || [ -L "$f" ] || continue
  case "$f" in .|..) continue ;; esac
  if [ -L "$f" ]; then
    kind=l; target=$(readlink -- "$f" 2>/dev/null)
  elif [ -d "$f" ]; then
    kind=d; target=
  elif [ -f "$f" ]; then
    kind=f; target=
  else
    kind=o; target=
  fi
  size=$(stat -c %s -- "$f" 2>/dev/null) || size=0
  mtime=$(stat -c %y -- "$f" 2>/dev/null); mtime=${mtime%%.*}
  printf '%s|%s|%s|%s|%s\n' "$kind" "$size" "$mtime" "$target" "$f"
done
]]

---@param s string|nil
---@return string[]
local function split_lines(s)
	local lines = vim.split(s or "", "\n", { plain = true })
	if lines[#lines] == "" then
		table.remove(lines)
	end
	return lines
end

---@param container string
---@param argv string[]
---@param cb fun(res: { ok: boolean, stdout: string[], error?: string })
local function exec(container, argv, cb)
	docker.run(vim.list_extend({ "exec", container }, argv), function(res)
		cb({
			ok = res.ok,
			stdout = res.ok and split_lines(res.data) or {},
			error = res.error,
		})
	end)
end

---@param container string
---@param path string
---@param cb fun(res: { ok: boolean, entries?: DockyardFileEntry[], error?: string })
function M.list(container, path, cb)
	docker.run({ "exec", container, "sh", "-c", LIST_SCRIPT, "sh", path }, function(res)
		if not res.ok then
			return cb({ ok = false, error = res.error })
		end
		local entries = {}
		for line in res.data:gmatch("[^\n]+") do
			local kind, size, mtime, target, name = line:match("^([fdlo])|([^|]*)|([^|]*)|([^|]*)|(.+)$")
			if kind then
				table.insert(entries, {
					name = name,
					kind = kind,
					type = kind == "d" and "directory" or kind == "l" and "link" or "file",
					size = tonumber(size) or 0,
					mtime = mtime ~= "" and mtime or nil,
					target = target ~= "" and target or nil,
				})
			end
		end
		table.sort(entries, function(a, b)
			if a.type ~= b.type then
				return a.type == "directory"
			end
			return a.name:lower() < b.name:lower()
		end)
		cb({ ok = true, entries = entries })
	end)
end

---@param cb fun(res: { ok: boolean, lines?: string[], error?: string })
function M.read(container, path, cb)
	exec(container, { "cat", "--", path }, function(res)
		if not res.ok then
			return cb({ ok = false, error = res.error })
		end
		cb({ ok = true, lines = res.stdout })
	end)
end

---@param cb fun(res: { ok: boolean, error?: string })
function M.write(container, path, lines, cb)
	local tmp = vim.fn.tempname()
	local fh, ferr = io.open(tmp, "wb")
	if not fh then
		return cb({ ok = false, error = ferr })
	end
	fh:write(table.concat(lines, "\n"))
	if #lines > 0 then
		fh:write("\n")
	end
	fh:close()

	docker.run({ "cp", tmp, container .. ":" .. path }, function(res)
		os.remove(tmp)
		cb({ ok = res.ok, error = res.error })
	end)
end

function M.mkdir(container, path, cb)
	exec(container, { "mkdir", "-p", "--", path }, cb)
end

function M.rm(container, path, cb)
	exec(container, { "rm", "-rf", "--", path }, cb)
end

function M.mv(container, src, dst, cb)
	exec(container, { "mv", "--", src, dst }, cb)
end

---@param cb fun(res: { ok: boolean, paths?: string[], error?: string })
function M.find(container, path, pattern, cb)
	exec(container, { "find", path, "-name", pattern }, function(res)
		if not res.ok then
			return cb({ ok = false, error = res.error })
		end
		cb({ ok = true, paths = res.stdout })
	end)
end

---@param path string|nil
---@return string
function M.normalize(path)
	if path == nil or path == "" then
		return "/"
	end
	local parts = {}
	for part in path:gmatch("[^/]+") do
		if part == ".." then
			table.remove(parts)
		elseif part ~= "." then
			table.insert(parts, part)
		end
	end
	return "/" .. table.concat(parts, "/")
end

---@param path string
---@return string
function M.dirname(path)
	path = M.normalize(path)
	if path == "/" then
		return "/"
	end
	local parent = path:gsub("/[^/]+$", "")
	if parent == "" then
		return "/"
	end
	return parent
end

return M
