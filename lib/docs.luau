--!strict
-- What a plugin says of itself, read from its repository when its page opens: its README, its manifest and its
-- palette commands. Kept until Tern's daemon ends.
local Catalog = require("./catalog")
local Manifest = require("./manifest")
local Readme = require("./readme")
local Source = require("./source")

type Plugin = Catalog.Plugin

local Docs = {}

export type Docs = {
	--- Set once the README arrived or did not; until then it is on its way.
	settled: boolean,
	readme: string?,
	manifest: Manifest.Manifest?,
	commands: { Manifest.Command },
}

local known: { [string]: Docs } = {}

-- Reads one file of a plugin's repository, or of its folder when it has none; nil when it is not there.
local function file(plugin: Plugin, path: string, done: (string?) -> ())
	local repo = plugin.repo
	if not repo then
		local ok, text = pcall(tern.fs.read, `{plugin.folder}/{path}`)
		done(if ok then text else nil)
		return
	end
	if Source.folder then
		local ok, text = pcall(tern.fs.read, `{Source.folder}/repos/{repo}/{path}`)
		done(if ok then text else nil)
		return
	end
	local address = string.gsub(path, "[^%w%-%._~/]", function(char: string)
		return string.format("%%%02X", string.byte(char))
	end)
	tern.fetch(`https://raw.githubusercontent.com/{repo}/HEAD/{address}`, nil, function(answer: FetchResult)
		done(if not answer.error and answer.status == 200 then answer.body else nil)
	end)
end

local function inside(folder: string, name: string): string
	return if folder ~= "" then `{folder}/{name}` else name
end

--- Lets the next `Docs.of` ask again for a README that did not arrive.
function Docs.retry(id: string)
	local docs = known[id]
	if docs and docs.settled and not docs.readme then
		known[id] = nil
	end
end

--- What is known of a plugin so far. The first call asks for the rest; `changed` runs as it arrives, not for what
--- is there before the call returns.
function Docs.of(plugin: Plugin, changed: () -> ()): Docs
	local got = known[plugin.id]
	if got then
		return got
	end
	local docs: Docs = { settled = false, commands = {} }
	known[plugin.id] = docs
	local folder = plugin.path
	local returned = false
	local function tell()
		if returned then
			changed()
		end
	end

	local function show(text: string?, from: string)
		docs.settled = true
		docs.readme = if text then Readme.portable(text, plugin.repo or "", from) else nil
		tell()
	end
	file(plugin, inside(folder, "README.md"), function(text)
		if text or folder == "" then
			show(text, folder)
		else
			file(plugin, "README.md", function(root)
				show(root, "")
			end)
		end
	end)

	file(plugin, inside(folder, "plugin.toml"), function(toml)
		if not toml then
			return
		end
		local manifest = Manifest.parse(toml)
		docs.manifest = manifest
		tell()
		if manifest.window then
			file(plugin, inside(folder, manifest.window), function(source)
				docs.commands = Manifest.commands(source or "")
				tell()
			end)
		end
	end)
	returned = true
	return docs
end

return Docs
