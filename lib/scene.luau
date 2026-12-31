--!strict
-- Writes the script that shows a plugin in a hidden Tern, dressed as the reader's own. Does not use Tern's API.
-- The commands are Tern's own, for its headless runs: `tern docs scripts/index`.
local Manifest = require("./manifest")

local Scene = {}

--- How the reader's Tern looks. What is nil stays as Tern has it.
export type Look = {
	light: boolean?,
	theme: string?,
	layout: string?,
	material: string?,
	density: string?,
	tabs: string?,
	font: string?,
	font_size: number?,
	ui_font: string?,
	ui_font_size: number?,
}

-- A text as one argument, in the script's own quotes.
local function quote(text: string): string
	return `"{string.gsub(string.gsub(text, "[%c]", " "), "[\\\"]", "\\%0")}"`
end
Scene.quote = quote

local OPENS = { "open", "show", "browse", "toggle", "panel", "sidebar", "dashboard" }

--- The step that opens what the plugin is for: a block the palette offers, else the command whose name says so,
--- else its first; nil when it has neither.
function Scene.opening(manifest: Manifest.Manifest, commands: { Manifest.Command }): { string }?
	for _, word in OPENS do
		for _, command in commands do
			if string.find(string.lower(command.id), word, 1, true) then
				return { `plugins run plugin.{manifest.id}.{command.id}` }
			end
		end
	end
	for _, block in manifest.blocks do
		if block.palette then
			return { `palette {quote(`New {block.title}`)}`, "key Enter" }
		end
	end
	if commands[1] then
		return { `plugins run plugin.{manifest.id}.{commands[1].id}` }
	end
	return nil
end

--- The script's lines. It draws `with`, the window with the plugin on, then `open`, what it opens.
function Scene.lines(look: Look, opening: { string }?): { string }
	local out: { string } = {}
	local function add(command: string, value: any)
		if value ~= nil and value ~= "" then
			table.insert(out, `{command} {value}`)
		end
	end
	add("theme", look.theme and quote(look.theme))
	add("style", look.layout and string.lower(look.layout))
	add("style", look.material and string.lower(look.material))
	add("style", look.density and string.lower(look.density))
	add("tabs", look.tabs and string.lower(look.tabs))
	add("font-family", look.font and look.font ~= "" and quote(look.font) or nil)
	add("font", look.font_size)
	add("ui-font", look.ui_font and look.ui_font ~= "" and quote(look.ui_font) or nil)
	add("ui-font-size", look.ui_font_size)
	table.insert(out, "wait 300")
	table.insert(out, "shot with")
	if opening then
		for _, step in opening do
			table.insert(out, step)
		end
		table.insert(out, "wait 2000")
		table.insert(out, "shot open")
	end
	return out
end

--- The manifest of a package that holds nothing but `sheets`: the styles of the reader's other plugins, whose
--- code has no part in a preview.
function Scene.styles(sheets: { string }): string
	local names = {}
	for _, sheet in sheets do
		table.insert(names, quote(sheet))
	end
	return `schema = 1\nid = "reader-styles"\nname = "Reader styles"\nversion = "1"\nwindow = "window.luau"\nstyles = [{table.concat(names, ", ")}]\n`
end

return Scene
