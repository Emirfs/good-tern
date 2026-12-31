--!strict
local Manifest = require("../lib/manifest")
local check = require("./check")

local m = Manifest.parse([==[
schema = 1
id = "cards"
version = "1.2.0" # the last one
min_tern_version = "1.0.1"
window = 'window.luau'
styles = ["a.css"]

[[blocks]]
id = "deck"
title = "Cards"

[[blocks]]
id = "reader"
palette = false

[[lenses]]
id = "log"

[ui.main]
id = "not-a-block"
entry = "ui.luau"
]==])
check.eq(m.id, "cards", "the plugin's id, not a table's")
check.eq(m.name, "cards", "a plugin without a name goes by its id")
check.eq(m.version, "1.2.0", "a value before a comment")
check.eq(m.min_tern, "1.0.1", "the oldest Tern")
check.eq(m.window, "window.luau", "a value in single quotes")
check.eq(#m.blocks, 2, "the blocks")
check.eq(m.blocks[1].title, "Cards", "a block's title")
check.eq(m.blocks[1].palette, true, "in the palette unless it says not")
check.eq(m.blocks[2].palette, false, "not in the palette")
check.eq(m.blocks[2].title, "reader", "a block without a title")
check.eq(m.lenses, 1, "the lenses")
check.eq(m.styled, true, "a style sheet")
check.eq(Manifest.parse("").styled, false, "an empty manifest")

local commands = Manifest.commands([==[
tern.command({
	id = "open",
	title = "Open Cards",
	run = function(cx) other({ id = "inner" }) end,
})
tern.command({ id = 'quiet', title = L.quiet, run = quiet })
tern.command(build("made"))
]==])
check.eq(#commands, 2, "commands with a written-out id")
check.eq(commands[1].id, "open", "a command's id")
check.eq(commands[1].title, "Open Cards", "a command's title")
check.eq(commands[2].title, "quiet", "a title that is no text")
