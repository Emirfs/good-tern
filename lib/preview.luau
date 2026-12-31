--!strict
-- Shows a plugin as it would look in the reader's Tern, without installing it: downloads it, runs it in a hidden
-- Tern dressed as theirs, and keeps the picture.
--
-- The plugin's code runs, with the same rights as an installed one. Only `Preview.start` does that, and only a
-- click on the button that says so calls it.
local Catalog = require("./catalog")
local Manifest = require("./manifest")
local Scene = require("./scene")
local Source = require("./source")

type Plugin = Catalog.Plugin

local Preview = {}

export type Phase = "download" | "draw" | "done" | "failed"
export type Preview = {
	phase: Phase,
	--- os.time() when it started.
	since: number,
	picture: string?,
	--- Whether the picture shows what the plugin opens, not only the window with it on.
	opened: boolean,
	why: string?,
}

local KEPT = tern.plugin.data .. "/previews"
local WORK = tern.plugin.data .. "/preview-work"
-- The plugins folder of the hidden Tern.
local LOAD = WORK .. "/plugins"
-- Where the hidden Tern's shell starts, as its prompt is in the picture: a path that names nobody.
local ROOT = (string.match(WORK, "^%a:") or "") .. "/"
local SIZE = "1280x800@1"
-- Tern takes 256 KiB of styles from one package.
local MOST_STYLES = 250 * 1024
-- Without a graphics card a hidden Tern takes over a minute.
local DRAW_MS, DOWNLOAD_MS = 5 * 60 * 1000, 90 * 1000

local known: { [string]: Preview } = {}
local busy = false

-- A picture belongs to a plugin as last pushed, in one look.
local function name(plugin: Plugin, look: Scene.Look): string
	return tern.sha256(`{Catalog.source(plugin)} {plugin.pushed} {tern.json.encode(look)}`)
end

local function read(path: string): string?
	local ok, bytes = pcall(tern.fs.read, path)
	return if ok then bytes else nil
end

-- The last line a program wrote, for people.
local function last_line(text: string): string
	local out = ""
	for line in string.gmatch(text, "[^\r\n]+") do
		if string.find(line, "%S") then
			out = line
		end
	end
	return string.sub(out, 1, 300)
end

--- Whether one is being drawn; only one is at a time.
function Preview.busy(): boolean
	return busy
end

--- The preview of a plugin in this look: one on its way, one kept from before, or nil.
function Preview.of(plugin: Plugin, look: Scene.Look): Preview?
	local key = name(plugin, look)
	if not known[key] then
		for _, kind in { "open", "with" } do
			local picture = read(`{KEPT}/{key}-{kind}.png`)
			if picture then
				known[key] = { phase = "done", since = 0, picture = picture, opened = kind == "open" }
				break
			end
		end
	end
	return known[key]
end

-- Writes every file, then goes on; the first that could not be written is the reason given.
local function write_all(files: { [string]: string }, next: (string?) -> ())
	local left = 0
	for _ in files do
		left += 1
	end
	local failed: string? = nil
	for path, text in files do
		tern.fs.write(path, text):next(function(_, err: string?)
			left -= 1
			failed = failed or err
			if left == 0 then
				next(failed)
			end
		end)
	end
end

-- Adds to `files` a package with the styles of the reader's other plugins.
local function dress(files: { [string]: string }, json: string, plugin_id: string)
	local ok, list = pcall(tern.json.decode, json)
	local plugins: { any } = if ok and type(list) == "table" and type(list.plugins) == "table" then list.plugins else {}
	local folder = LOAD .. "/reader-styles"
	local names: { string }, size = {}, 0
	tern.fs.mkdir(folder)
	for _, each in plugins do
		if each.status == "ready" and each.id ~= plugin_id and type(each.css) == "string" and each.css ~= "" then
			size += #each.css
			if size > MOST_STYLES then
				break
			end
			local file = `{#names + 1}.css`
			table.insert(names, file)
			files[`{folder}/{file}`] = each.css
		end
	end
	files[folder .. "/window.luau"] = "-- Styles only.\n"
	files[folder .. "/plugin.toml"] = Scene.styles(names)
end

--- Downloads and runs the plugin. `changed` runs at each step.
function Preview.start(plugin: Plugin, look: Scene.Look, changed: () -> ())
	if busy then
		return
	end
	busy = true
	local key = name(plugin, look)
	local preview: Preview = { phase = "download", since = os.time(), opened = false }
	known[key] = preview

	local function finish(why: string?)
		busy = false
		preview.phase = if why then "failed" else "done"
		preview.why = why
		tern.fs.remove(WORK)
		changed()
	end
	-- Runs a program; `next` gets what it wrote and its errors, and a failure ends the preview unless `lenient`.
	local function run(argv: { string }, ms: number, lenient: boolean, next: (string, string) -> ())
		local ok, err: any = pcall(tern.process.run :: any, argv, { timeout_ms = ms, cwd = ROOT }, function(result: ProcessResult)
			if result.timed_out then
				finish("It took too long.")
			elseif result.status ~= 0 and not lenient then
				finish(last_line(result.stderr .. "\n" .. result.stdout))
			else
				local fine, problem: any = pcall(next :: any, result.stdout, result.stderr)
				if not fine then
					finish(tostring(problem))
				end
			end
		end)
		if not ok then
			finish(tostring(err))
		end
	end

	local exe = Source.tern
	local clone = WORK .. "/clone"
	tern.fs.remove(WORK):next(function()
		tern.fs.mkdir(WORK)
		run({ "git", "clone", "--quiet", "--depth", "1", `https://github.com/{plugin.repo}`, clone }, DOWNLOAD_MS, false, function()
			local dir = if plugin.path ~= "" then `{clone}/{plugin.path}` else clone
			local manifest = Manifest.parse(tern.fs.read(dir .. "/plugin.toml"))
			-- The id becomes a file's name below.
			assert(string.find(manifest.id, "^%l[%l%d%-]*$"), "Its plugin.toml has no id that Tern takes.")
			local source = if manifest.window then read(`{dir}/{manifest.window}`) else nil
			local opening = Scene.opening(manifest, Manifest.commands(source or ""))
			preview.phase = "draw"
			changed()
			run({ exe, "plugin", "list", "--json" }, 20000, true, function(json)
				local files = {
					[`{LOAD}/{manifest.id}.path`] = dir,
					[WORK .. "/preview.txt"] = table.concat(Scene.lines(look, opening), "\n") .. "\n",
					[WORK .. "/load.txt"] = `plugins load {Scene.quote(LOAD)}\n`,
				}
				dress(files, json, manifest.id)
				write_all(files, function(why)
					if why then
						finish(why)
						return
					end
					local theme = if look.light then "light" else "dark"
					run({
						exe, "shot", WORK .. "/preview.txt", "--prelude", WORK .. "/load.txt", "--theme", theme,
						"--size", SIZE, "--flat", "--out", WORK .. "/out",
					}, DRAW_MS, true, function(output, errors)
						-- A step that failed leaves the pictures before it.
						local suffix = if look.light then "" else "-dark"
						for _, kind in { "open", "with" } do
							local picture = read(`{WORK}/out/{kind}{suffix}.png`)
							if picture then
								preview.picture, preview.opened = picture, kind == "open"
								tern.fs.mkdir(KEPT)
								tern.fs.write(`{KEPT}/{key}-{kind}.png`, picture)
								finish(nil)
								return
							end
						end
						local said = last_line(output .. "\n" .. errors)
						finish(if said ~= "" then said else "The hidden Tern drew nothing.")
					end)
				end)
			end)
		end)
	end)
end

return Preview
