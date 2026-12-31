--!strict
-- Screenshots: fetched a few at a time and kept on disk until their plugin is pushed to again.
local Catalog = require("./catalog")
local Source = require("./source")

type Plugin = Catalog.Plugin
type Done = (bytes: string?, mime: string?) -> ()

local Shots = {}

local CACHE = tern.plugin.data .. "/shots"
local AT_ONCE = 4
local MAX_BYTES = 8 * 1024 * 1024

local waiting: { { plugin: Plugin, file: string, done: Done } } = {}
local running = 0

-- The type of an image Tern draws, by its first bytes.
local function mime(bytes: string): string?
	if string.sub(bytes, 1, 8) == "\137PNG\r\n\26\n" then
		return "image/png"
	elseif string.sub(bytes, 1, 3) == "\255\216\255" then
		return "image/jpeg"
	elseif string.sub(bytes, 1, 4) == "GIF8" then
		return "image/gif"
	elseif string.sub(bytes, 1, 4) == "RIFF" and string.sub(bytes, 9, 12) == "WEBP" then
		return "image/webp"
	end
	return nil
end

-- The kept file's name. The day of the last push is part of it: a new screenshot comes with a push.
local function name(plugin: Plugin): string
	return tern.sha256(`{plugin.screenshot} {plugin.pushed}`)
end

local function read(path: string): (string?, string?)
	local ok, bytes = pcall(tern.fs.read, path, MAX_BYTES)
	local kind = if ok then mime(bytes) else nil
	return if kind then bytes else nil, kind
end

local function pump()
	while running < AT_ONCE and #waiting > 0 do
		local job = table.remove(waiting, 1) :: any
		running += 1
		local ok = pcall(tern.fetch, job.plugin.screenshot, nil, function(answer: FetchResult)
			running -= 1
			local body = answer.body
			local kind = if not answer.error and answer.status == 200 and #body <= MAX_BYTES then mime(body) else nil
			if kind then
				tern.fs.mkdir(CACHE)
				tern.fs.write(job.file, body)
			end
			job.done(if kind then body else nil, kind)
			pump()
		end)
		if not ok then
			-- An address that is none.
			running -= 1
			job.done(nil, nil)
		end
	end
end

--- Gives a plugin's screenshot and its type to `done`, now when it is kept; nil when there is none to show.
function Shots.get(plugin: Plugin, done: Done)
	local url = plugin.screenshot
	if not url then
		done(nil, nil)
	elseif string.sub(url, 1, 8) ~= "https://" then
		-- Only a test's list names files; one from GitHub does not get to read this machine's.
		if Source.folder then
			done(read(`{Source.folder}/{url}`))
		else
			done(nil, nil)
		end
	else
		local file = `{CACHE}/{name(plugin)}`
		local bytes, kind = read(file)
		if kind then
			done(bytes, kind)
			return
		end
		table.insert(waiting, { plugin = plugin, file = file, done = done })
		pump()
	end
end

--- Removes the kept files that belong to none of these plugins.
function Shots.prune(plugins: { Plugin })
	if not tern.fs.exists(CACHE) then
		return
	end
	local wanted: { [string]: boolean } = {}
	for _, plugin in plugins do
		if plugin.screenshot then
			wanted[name(plugin)] = true
		end
	end
	for _, file in tern.fs.list(CACHE) do
		if not wanted[file] then
			tern.fs.remove(`{CACHE}/{file}`)
		end
	end
end

return Shots
