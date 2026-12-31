--!strict
-- The plugins this machine has, read from Tern's plugins folder: `<id>/` is a copy, `<id>.path` names a folder that
-- is linked.
local Manifest = require("./manifest")
local Origin = require("./origin")
local Source = require("./source")

local Installed = {}

export type Installed = {
	id: string,
	name: string,
	version: string,
	description: string,
	dir: string,
	linked: boolean,
	--- `owner/name` on GitHub and the folder in it, when it came from there.
	repo: string?,
	path: string,
}

local folder: string? = if Source.folder then Source.folder .. "/plugins" else nil

local function read(path: string): string?
	local ok, text = pcall(tern.fs.read, path, 1024 * 1024)
	return if ok then text else nil
end

-- Where a copy was installed from, as `tern plugin install` wrote it down.
local function copied_from(dir: string): (string?, string)
	local ok, origin = pcall(tern.json.decode, read(dir .. "/.tern-origin.json") or "")
	if not ok or type(origin) ~= "table" or type(origin.url) ~= "string" then
		return nil, ""
	end
	return Origin.repo(origin.url), if type(origin.path) == "string" then origin.path else ""
end

-- The repository a linked folder is in, up to four folders above it.
local function linked_from(dir: string): (string?, string)
	local at, path = string.gsub(string.gsub(dir, "\\", "/"), "/+$", ""), ""
	for _ = 1, 5 do
		local config = read(at .. "/.git/config")
		if config then
			local url = Origin.remote(config)
			return if url then Origin.repo(url) else nil, path
		end
		local above, name = string.match(at, "^(.+)/([^/]+)$")
		if not above or not name then
			break
		end
		at, path = above, if path == "" then name else `{name}/{path}`
	end
	return nil, ""
end

--- Every plugin of the folder. Empty until `Installed.find` found it.
function Installed.list(): { Installed }
	local out: { Installed } = {}
	if not folder then
		return out
	end
	local ok, found = pcall(tern.fs.list, folder)
	local names: { string } = if ok then found else {}
	for _, name in names do
		local linked = string.match(name, "^(.+)%.path$") ~= nil
		local dir = if linked then string.match(read(`{folder}/{name}`) or "", "^[^\r\n]+") else `{folder}/{name}`
		-- The loader skips names with a dot in front, such as a copy that is half done.
		local toml = if dir and string.sub(name, 1, 1) ~= "." then read(dir .. "/plugin.toml") else nil
		if dir and toml then
			local manifest = Manifest.parse(toml)
			local repo, path
			if linked then
				repo, path = linked_from(dir)
			else
				repo, path = copied_from(dir)
			end
			table.insert(out, {
				id = manifest.id,
				name = manifest.name,
				version = manifest.version,
				description = manifest.description,
				dir = dir,
				linked = linked,
				repo = repo,
				path = path,
			})
		end
	end
	return out
end

--- Asks Tern where the folder is, once; `done` runs when `list` can answer.
function Installed.find(done: () -> ())
	if folder then
		done()
		return
	end
	tern.process.run({ Source.tern, "plugin", "dir", "--json" }, { timeout_ms = 20000 }, function(result: ProcessResult)
		local ok, answer = pcall(tern.json.decode, result.stdout)
		if ok and type(answer) == "table" and type(answer.dir) == "string" then
			folder = answer.dir
		else
			tern.log.warn("could not find the plugins folder", result.stderr)
		end
		done()
	end)
end

return Installed
