--!strict
-- Where the list comes from: Awesome Tern on GitHub, kept on disk so that the store opens at once and offline.
-- `GOOD_TERN_CATALOG` names a folder to read the two files from instead; the scenarios use it.
local Catalog = require("./catalog")

local Source = {}

local BASE = "https://raw.githubusercontent.com/theblazehen/awesome-tern/main/"
local FILES = { "list.yml", "metadata.json" }
local CACHE = tern.plugin.data .. "/catalog"

--- The folder that stands in for GitHub in a test.
Source.folder = tern.getenv("GOOD_TERN_CATALOG")

--- Where the list's keepers say how to add a plugin to it.
Source.ADDING = "https://github.com/theblazehen/awesome-tern/blob/main/CONTRIBUTING.md#adding-an-entry"

--- Tern's own command line.
Source.tern = tern.getenv("TERN_EXE") or "tern"

--- The kept list is read again from GitHub after this many seconds.
Source.STALE = 3600

local function parse(texts: { string }): { Catalog.Plugin }
	local plugins = Catalog.plugins(texts[1], tern.json.decode(texts[2]))
	assert(#plugins > 0, "the list has no plugins")
	return plugins
end

local function read(folder: string): { Catalog.Plugin }
	local texts = {}
	for i, name in FILES do
		texts[i] = tern.fs.read(`{folder}/{name}`)
	end
	return parse(texts)
end

--- The kept list and when it was read; nil when there is none that reads.
function Source.kept(): ({ Catalog.Plugin }?, number)
	if Source.folder then
		return nil, 0
	end
	local ok, plugins = pcall(read, CACHE)
	return if ok then plugins else nil, tonumber(tern.kv.get("fetched")) or 0
end

local function keep(texts: { string })
	tern.fs.mkdir(CACHE)
	for i, name in FILES do
		tern.fs.write(`{CACHE}/{name}`, texts[i])
	end
	tern.kv.set("fetched", os.time())
end

--- Reads the list anew. `done` gets the plugins, or nil and why not.
function Source.fetch(done: ({ Catalog.Plugin }?, string?) -> ())
	if Source.folder then
		local ok, result = pcall(read, Source.folder)
		if ok then
			done(result, nil)
		else
			done(nil, tostring(result))
		end
		return
	end
	local texts: { string } = {}
	local left = #FILES
	local failed: string? = nil
	for i, name in FILES do
		tern.fetch(BASE .. name, nil, function(answer: FetchResult)
			left -= 1
			if answer.error or answer.status ~= 200 then
				failed = failed or answer.error or `GitHub answered {answer.status} for {name}`
			else
				texts[i] = answer.body
			end
			if left > 0 then
				return
			elseif failed then
				done(nil, failed)
				return
			end
			local ok, plugins = pcall(parse, texts)
			if not ok then
				done(nil, `The list could not be read: {plugins}`)
				return
			end
			keep(texts)
			done(plugins, nil)
		end)
	end
end

return Source
