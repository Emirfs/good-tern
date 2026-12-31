--!strict
local Manifest = require("../lib/manifest")
local Scene = require("../lib/scene")
local check = require("./check")

local function text(lines: { string }?): string
	return table.concat(lines or { "nothing" }, "; ")
end

-- What opens it
local with_block = Manifest.parse('id = "a"\n[[blocks]]\nid = "b"\ntitle = "The \\"B\\""')
check.eq(text(Scene.opening(with_block, { { id = "sync", title = "" }, { id = "open-b", title = "" } })), "plugins run plugin.a.open-b", "a command that opens")
check.eq(text(Scene.opening(Manifest.parse('id = "a"\n[[blocks]]\nid = "b"\ntitle = "B"'), {})), 'palette "New B"; key Enter', "a block of the palette")
local hidden = Manifest.parse('id = "a"\n[[blocks]]\nid = "b"\npalette = false')
check.eq(text(Scene.opening(hidden, { { id = "go", title = "" } })), "plugins run plugin.a.go", "its only command")
check.eq(Scene.opening(hidden, {}), nil, "nothing to open")

-- How it looks
check.eq(text(Scene.lines({}, nil)), "wait 300; shot with", "Tern as it comes")
local lines = text(Scene.lines({
	theme = "abyss", layout = "Tiles", material = "Solid", density = "Compact", tabs = "Vertical",
	font = "", font_size = 14, ui_font = "Inter",
}, { "key Enter" }))
check.eq(lines, 'theme "abyss"; style tiles; style solid; style compact; tabs vertical; font 14; ui-font "Inter"; wait 300; shot with; key Enter; wait 2000; shot open', "the reader's Tern")
check.eq(Manifest.parse(Scene.styles({ "1.css", "2.css" })).styled, true, "the styles' manifest reads")
check.eq(Scene.quote('a"b\\c\nd'), '"a\\"b\\\\c d"', "no text ends its quotes or its line")
