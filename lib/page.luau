--!strict
-- Draws one plugin's page: what it is and brings, beside its README or its preview. Keeps no state.
local Catalog = require("./catalog")
local Changes = require("./changes")
local Docs = require("./docs")
local Installed = require("./installed")
local Parts = require("./parts")
local Preview = require("./preview")

local ui = tern.ui

type Plugin = Catalog.Plugin

local Page = {}

export type Tab = "readme" | "preview"

export type Model = {
	plugin: Plugin,
	similar: { Plugin },
	docs: Docs.Docs,
	installed: Installed.Installed?,
	--- What is under way or went wrong, for this plugin or another.
	change: Changes.Change?,
	--- The question before a removal is open.
	asking: boolean,
	tab: Tab,
	--- One column instead of two.
	narrow: boolean,
	shot: (string | false)?,
	preview: Preview.Preview?,
	--- The preview's picture, once this pane has it.
	picture: string?,
	--- Another plugin's preview is being drawn.
	busy: boolean,
	now: number,
}

--- What the page keys scroll.
Page.TEXT = "main.page.reading.text"

local function word(count: number, one: string): string
	return if count == 1 then `1 {one}` else `{count} {one}s`
end

-- What turns up in Tern once the plugin is on.
local function brings(docs: Docs.Docs): Node
	local rows: { Node } = {}
	local function add(icon: string, text: string)
		table.insert(rows, ui.node("row", { gap = "sm", align = "start" }, {
			ui.node("icon", { name = icon, tone = "muted" }),
			ui.node("text", { spans = { ui.span(text) }, grow = 1 }),
		}))
	end
	local manifest = docs.manifest
	if manifest then
		for _, block in manifest.blocks do
			add("grid", `A panel: {block.title}`)
		end
		for i, command in docs.commands do
			if i > 6 then
				add("terminal", `{word(#docs.commands - 6, "more command")}`)
				break
			end
			add("terminal", `A command: {command.title}`)
		end
		if manifest.lenses > 0 then
			add("layers", `Draws the output of {word(manifest.lenses, "command")} its own way`)
		end
		if manifest.styled then
			add("palette", "Its own styles")
		end
	end
	return ui.node("col", { key = "brings", gap = "sm", hidden = #rows == 0 }, {
		ui.node("text", { key = "head", spans = { ui.span("What it brings", "strong") } }),
		ui.node("col", { key = "rows", gap = "xs" }, rows),
	})
end

local DOING = { install = "Installing", update = "Updating", remove = "Removing", unlink = "Unlinking" }

-- Installing, updating and removing: buttons, the question before a removal, what is under way and what failed.
local function actions(m: Model): Node
	local change = m.change
	local mine = change ~= nil and change.plugin == m.plugin.id
	local running = change ~= nil and change.why == nil
	local wait: (boolean | string) = if running and change then `{DOING[change.verb]} {change.name}` else false
	local has = m.installed
	local rows: { Node } = {}

	if m.asking and has and not running then
		return ui.node("col", { key = "actions", role = "gt.ask", gap = "sm" }, {
			ui.node("text", {
				spans = {
					ui.span(if has.linked then `Unlink {has.name}?` else `Remove {has.name}?`, "strong"),
					ui.span(if has.linked then " Its folder stays where it is." else " Its files go; what it saved stays.", "muted"),
				},
			}),
			ui.node("row", { gap = "sm" }, {
				ui.button(if has.linked then "Unlink" else "Remove", { variant = "danger", keys = { "y" }, actions = { click = "remove" } }),
				ui.button("Keep it", { keys = { "n" }, actions = { click = "keep" } }),
			}),
		})
	end

	local first: { Node } = {}
	if running and mine and change then
		table.insert(first, ui.button(`{DOING[change.verb]}…`, { busy = true }))
	elseif has and has.id == tern.plugin.id then
		table.insert(first, ui.badge("This store", "muted"))
	elseif has then
		table.insert(first, ui.badge(if has.linked then "Linked" else "Installed", "success"))
		if not has.linked and m.plugin.repo then
			table.insert(first, ui.button("Update", { icon = "refresh", keys = { "u" }, disabled = wait, title = "Installs what its repository has now", actions = { click = "update" } }))
		end
		table.insert(first, ui.button(if has.linked then "Unlink" else "Remove", { variant = "quiet", keys = { "x" }, disabled = wait, actions = { click = "ask" } }))
	else
		table.insert(first, ui.button("Install", { icon = "download", variant = "primary", keys = { "i" }, disabled = wait, title = "Its code then runs in your Tern, with your rights", actions = { click = "install" } }))
	end
	if m.plugin.repo then
		table.insert(first, ui.button("GitHub", { icon = "globe", keys = { "o" }, actions = { click = "github" } }))
		table.insert(first, ui.button("", { icon = "copy", variant = "quiet", title = "Copy the install command (c)", actions = { click = "copy" } }))
	end
	table.insert(rows, ui.node("row", { key = "buttons", gap = "sm", wrap = true }, first))
	if mine and change and change.why then
		table.insert(rows, ui.node("text", { key = "why", spans = { ui.span("That did not work. ", "error"), ui.span(change.why, "muted") } }))
	end
	return ui.node("col", { key = "actions", gap = "sm" }, rows)
end

-- What it is and what to do with it.
local function intro(m: Model): { Node }
	local children: { Node } = {
		ui.node("row", { key = "back" }, {
			ui.button("All plugins", { icon = "arrow-left", variant = "quiet", keys = { "escape" }, actions = { click = "back" } }),
		}),
	}
	for _, node in Parts.about(m.plugin) do
		table.insert(children, node)
	end
	table.insert(children, actions(m))
	table.insert(children, brings(m.docs))
	return children
end

local function more_about(m: Model): { Node }
	local more: { { Spans } } = {}
	local manifest = m.docs.manifest
	if manifest and manifest.version ~= "" then
		table.insert(more, { "Version", ui.span(manifest.version, "mono") } :: { Spans })
	end
	if manifest and manifest.min_tern then
		table.insert(more, { "Needs", ui.span(`Tern {manifest.min_tern} or later`) } :: { Spans })
	end
	return { Parts.facts(m.plugin, m.now, m.installed, more), Parts.similar(m.similar) }
end

local function readme(m: Model): Node
	if m.docs.readme then
		-- `run = false`: a stranger's text offers nothing that runs in the reader's shell.
		local node = ui.md(m.docs.readme, { run = false })
		local p: { [string]: any } = node.p or {}
		p.key, p.role = `readme-{m.plugin.id}`, "gt.readme"
		node.p = p
		return node
	elseif m.docs.settled then
		return ui.node("empty", { key = "none", icon = "inbox", title = "No README arrived", text = if m.plugin.repo then "The plugin has none, or GitHub did not answer." else "The plugin has none." }, {
			ui.button("Open on GitHub", { keys = { "o" }, hidden = m.plugin.repo == nil, actions = { click = "github" } }),
		})
	end
	return ui.node("skeleton", { key = "waiting", shape = "lines", rows = 8 })
end

local function preview(m: Model): Node
	local p = m.preview
	if p and (p.phase == "download" or p.phase == "draw") then
		return ui.node("col", { key = "working", role = "gt.working", gap = "md", align = "center" }, {
			ui.node("spinner", { label = { ui.span(if p.phase == "download" then "Downloading it" else "Opening it in a hidden Tern that looks like yours", "muted") } }),
			ui.node("text", { spans = { ui.span("This can take a minute or two. You can go on browsing.", "dim") } }),
		})
	elseif p and p.phase == "done" and m.picture then
		return ui.node("col", { key = "done", gap = "md" }, {
			ui.node("image", { key = "picture", role = "gt.preview", blob = m.picture, alt = `{m.plugin.name} in your Tern` }),
			ui.node("row", { key = "foot", gap = "md", justify = "between" }, {
				ui.node("text", {
					spans = {
						ui.span(
							if p.opened
								then "In your theme and layout, with none of your data. Click to zoom."
								else "It opens nothing by itself: this is a window in your theme with it on.",
							"muted"
						),
					},
				}),
				ui.button("Draw again", { size = "sm", disabled = m.busy, actions = { click = "preview" } }),
			}),
		})
	end
	local failed = p and p.phase == "failed"
	return ui.node("empty", {
		key = "ask",
		icon = if failed then nil else "image",
		tone = if failed then "error" else nil,
		title = if failed then "The preview did not work" else "See it in your own Tern",
		text = if failed
			then (p :: Preview.Preview).why
			else `Downloads {m.plugin.name} and opens it in a hidden Tern with your theme, layout and fonts. Nothing is installed, but its code does run on this computer, as it would once installed.`,
	}, {
		ui.button(if failed then "Try again" else "Run the preview", {
			icon = "image",
			keys = { "p" },
			disabled = if m.busy then "Another preview is being drawn" else false,
			actions = { click = "preview" },
		}),
	})
end

function Page.draw(m: Model): Node
	local tabs = ui.node("tabs", {
		key = "tabs",
		active = m.tab,
		-- A preview starts from a repository.
		items = if m.plugin.repo
			then { { id = "readme", label = "README" }, { id = "preview", label = "In your Tern" } }
			else { { id = "readme", label = "README" } },
	})
	local content = if m.tab == "readme" then readme(m) else preview(m)
	-- The key names the plugin and the tab, so another one comes in anew and starts at its top.
	local inner = ui.node("col", { key = `{m.tab}-{m.plugin.id}`, role = "gt.fresh" }, { content })
	local first, last = intro(m), more_about(m)
	if m.narrow then
		-- One column: the README before the small print.
		return ui.node("col", { key = "page", role = "gt.page" }, {
			ui.node("col", { key = "reading", role = "gt.reading" }, {
				ui.node("scroll", { key = "text", role = "gt.text", gap = "lg" }, {
					ui.node("col", { key = "intro", gap = "lg" }, first),
					tabs,
					inner,
					ui.node("col", { key = "more", gap = "lg" }, last),
				}),
			}),
		})
	end
	table.move(last, 1, #last, #first + 1, first)
	return ui.node("row", { key = "page", role = "gt.page", align = "stretch", gap = "lg" }, {
		ui.node("scroll", { key = "aside", role = "gt.aside", gap = "lg" }, first),
		ui.node("col", { key = "reading", role = "gt.reading", gap = "md", grow = 1 }, {
			tabs,
			ui.node("scroll", { key = "text", role = "gt.text" }, { inner }),
		}),
	})
end

return Page
