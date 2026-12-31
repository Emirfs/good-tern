--!strict
-- Host half: the store's block. One list is shared by every open store; each has its own category, search,
-- order and selection.
local Browse = require("./lib/browse")
local Catalog = require("./lib/catalog")
local Categories = require("./lib/categories")
local Line = require("./lib/line")
local Shots = require("./lib/shots")
local Source = require("./lib/source")
local View = require("./lib/view")

type Plugin = Catalog.Plugin

type State = {
	cx: BlockCx,
	category: string,
	sort: Browse.Sort,
	query: Line.Line,
	typing: boolean,
	-- The selected plugin's id. One the category or the search leaves out gives way to the first card.
	selected: string?,
	open: boolean,
	limit: number,
	-- By plugin id: a blob's id, false for none to show; `asked` also has those on their way.
	shots: { [string]: string | false },
	asked: { [string]: boolean },
	-- Ops for after the next view, as they can name what it adds.
	ops: { { any } },
}

-- Cards shown at first, and added by "Show more".
local PAGE = 30
-- Widths in cells, the same as in style.css.
local CATEGORIES, DETAILS, CARD = 28, 50, 30
local WIDE, MEDIUM = 150, 84

local plugins: { Plugin }? = nil
local counts: { [string]: number } = {}
local loading = false
local problem: string? = nil
local panes: { [number]: State } = {}

local function render_all()
	for _, state in panes do
		state.cx:render()
	end
end

local function take(list: { Plugin })
	plugins, counts = list, Browse.counts(list)
end

local function refresh()
	if loading then
		return
	end
	loading = true
	Source.fetch(function(list: { Plugin }?, why: string?)
		loading, problem = false, why
		if list then
			take(list)
			Shots.prune(list)
		end
		render_all()
	end)
end

local function size(state: State): (View.Size, number)
	local cols = state.cx.cols
	-- What the cards have, without the pane's margins and the other columns.
	local room = cols - 4
	if cols >= WIDE then
		return "wide", math.clamp((room - CATEGORIES - DETAILS) // CARD, 1, 6)
	elseif cols >= MEDIUM then
		return "medium", math.clamp((room - CATEGORIES) // CARD, 1, 6)
	end
	return "narrow", math.clamp(room // CARD, 1, 6)
end

-- Every shelf the state asks for, before the limit.
local function shelves(state: State): { Browse.Shelf }
	local all = plugins or {}
	if state.category == Categories.ALL and state.query.text == "" and state.sort == "stars" then
		-- Two full rows on each of the first shelves.
		return Browse.front(all, 2 * math.max((select(2, size(state))), 2))
	end
	local found = Browse.filter(all, state.category, state.query.text, state.sort)
	if #found == 0 then
		return {}
	end
	local category = Categories.get(state.category)
	local title = if category then category.title else "All plugins"
	return { { title = if state.query.text ~= "" then `{title}: {#found} found` else title, plugins = found } }
end

-- The first `limit` cards, still on their shelves, and how many there are in all.
local function cut(all: { Browse.Shelf }, limit: number): ({ Browse.Shelf }, { Plugin }, number)
	local shown: { Browse.Shelf }, flat: { Plugin }, total = {}, {}, 0
	for _, shelf in all do
		local kept: { Plugin } = {}
		for _, plugin in shelf.plugins do
			total += 1
			if total <= limit then
				table.insert(kept, plugin)
				table.insert(flat, plugin)
			end
		end
		if #kept > 0 then
			table.insert(shown, { title = shelf.title, plugins = kept })
		end
	end
	return shown, flat, total
end

local function find(list: { Plugin }, id: string?): (Plugin?, number)
	for i, plugin in list do
		if plugin.id == id then
			return plugin, i
		end
	end
	return nil, 0
end

local function selected(state: State): Plugin?
	-- A plugin picked under "Similar" need not be among the cards.
	return (find(plugins or {}, state.selected))
end

local function ask(state: State, plugin: Plugin)
	if state.asked[plugin.id] then
		return
	end
	state.asked[plugin.id] = true
	Shots.get(plugin, function(bytes: string?, mime: string?)
		state.shots[plugin.id] = if bytes and mime then state.cx:blob(bytes, mime) else false
		if panes[state.cx.pane] == state then
			state.cx:render()
		end
	end)
end

-- Another category, search or order: back to the first cards.
local function restart(state: State)
	state.limit, state.open, state.selected = PAGE, false, nil
	table.insert(state.ops, { "scroll", "main.body.list", "start" })
end

local function type_query(state: State, on: boolean)
	state.typing = on
	table.insert(state.ops, { "focus", if on then View.SEARCH else tern.json.null } :: { any })
end

local function reset(state: State)
	state.query, state.category = Line.new(), Categories.ALL
	restart(state)
end

local function move(state: State, by: number)
	local _, flat, total = cut(shelves(state), state.limit)
	if #flat == 0 then
		return
	end
	local _, at = find(flat, state.selected)
	local to = math.max(at + by, 1)
	if to > #flat and total > #flat then
		state.limit += PAGE
		flat = select(2, cut(shelves(state), state.limit))
	end
	state.selected = flat[math.min(to, #flat)].id
	local shown = cut(shelves(state), state.limit)
	for i, shelf in shown do
		if find(shelf.plugins, state.selected) then
			table.insert(state.ops, { "reveal", `main.body.list.shelf-{i}.{state.selected}`, "nearest" })
		end
	end
end

local function step_category(state: State, by: number)
	local ids = Categories.ids()
	local at = table.find(ids, state.category) or 1
	state.category = ids[(at - 1 + by) % #ids + 1]
	restart(state)
end

local function act(state: State, name: string, value: any)
	local plugin = selected(state)
	if name == "pick" or name == "open" then
		state.selected = value
		-- Without a details column a click has to show them itself.
		state.open = name == "open" or (size(state)) ~= "wide"
		if state.open then
			table.insert(state.ops, { "scroll", "main.body.details", "start" })
		end
	elseif name == "back" then
		state.open = false
	elseif name == "category" then
		state.category = value
		restart(state)
	elseif name == "more" then
		state.limit += PAGE
	elseif name == "reset" then
		reset(state)
	elseif name == "refresh" then
		refresh()
	elseif name == "copy" and plugin then
		state.cx:copy(`tern plugin install {Catalog.source(plugin)}`)
		state.cx:toast("success", "Install command copied")
	elseif name == "github" and plugin then
		state.cx:open(plugin.url)
	end
end

local KEYS: { [string]: (State) -> () } = {
	["/"] = function(state)
		type_query(state, true)
	end,
	["["] = function(state)
		step_category(state, -1)
	end,
	["]"] = function(state)
		step_category(state, 1)
	end,
	left = function(state)
		move(state, -1)
	end,
	right = function(state)
		move(state, 1)
	end,
	up = function(state)
		move(state, -select(2, size(state)))
	end,
	down = function(state)
		move(state, (select(2, size(state))))
	end,
	enter = function(state)
		if state.selected then
			act(state, "open", state.selected)
		end
	end,
	escape = function(state)
		if state.open then
			state.open = false
		else
			reset(state)
		end
	end,
	c = function(state)
		act(state, "copy")
	end,
	o = function(state)
		act(state, "github")
	end,
	r = refresh,
}

tern.block.define("store", {
	font = "sans",

	init = function(cx: BlockCx, _args: { string }, saved: any): State
		local s = if type(saved) == "table" then saved else {}
		local state: State = {
			cx = cx,
			category = if Categories.get(s.category) then s.category else Categories.ALL,
			sort = if s.sort == "updated" or s.sort == "name" then s.sort else "stars",
			query = Line.new(if type(s.query) == "string" then s.query else nil),
			typing = false,
			selected = if type(s.selected) == "string" then s.selected else nil,
			open = false,
			limit = PAGE,
			shots = {},
			asked = {},
			ops = {},
		}
		panes[cx.pane] = state
		local at = os.time()
		if not plugins then
			local kept, when = Source.kept()
			if kept then
				take(kept)
				at = when
			end
		end
		if not plugins or os.time() - at > Source.STALE then
			refresh()
		end
		return state
	end,

	unmount = function(state: State, cx: BlockCx)
		if panes[cx.pane] == state then
			panes[cx.pane] = nil
		end
	end,

	save = function(state: State): any
		return { category = state.category, sort = state.sort, query = state.query.text, selected = state.selected }
	end,

	view = function(state: State, cx: BlockCx): BlockView
		local kind, columns = size(state)
		local shown, flat, total = cut(shelves(state), state.limit)
		local plugin = selected(state)
		if not plugin and flat[1] then
			plugin = flat[1]
			state.selected = flat[1].id
		end
		for _, each in flat do
			-- An animation is for the details: a page of them moving is hard to read.
			if each.screenshot and not string.find(string.lower(each.screenshot), "%.gif") then
				ask(state, each)
			end
		end
		if plugin and (kind == "wide" or state.open) then
			ask(state, plugin)
		end
		if #state.ops > 0 then
			cx:frame(state.ops)
			state.ops = {}
		end
		return View.draw({
			size = kind :: View.Size,
			columns = columns,
			plugins = plugins,
			counts = counts,
			shelves = shown,
			total = total,
			more = total - #flat,
			category = state.category,
			sort = state.sort,
			query = state.query,
			loading = loading,
			error = problem,
			selected = plugin,
			similar = if plugin then Browse.similar(plugins or {}, plugin, 4) else {},
			open = state.open,
			shots = state.shots,
			now = os.time(),
		})
	end,

	event = function(state: State, ev: UiEvent, _cx: BlockCx)
		if ev.ev == "action" and ev.id == View.SEARCH then
			-- The field's clear button.
			state.query = Line.new()
			restart(state)
		elseif ev.ev == "action" and ev.act then
			act(state, ev.act, ev.value)
		elseif ev.ev == "focus" then
			state.typing = ev.id == View.SEARCH
		elseif ev.ev == "change" and ev.id == "main.head.sort" then
			state.sort = ev.value
			restart(state)
		elseif ev.ev == "change" and ev.id == "main.head.category" then
			act(state, "category", ev.value)
		end
	end,

	key = function(state: State, key: Key, _cx: BlockCx): boolean?
		if state.typing then
			if key.name == "escape" and state.query.text ~= "" then
				state.query = Line.new()
				restart(state)
				return true
			elseif key.name == "escape" or key.name == "enter" or key.name == "down" or key.name == "tab" then
				type_query(state, false)
				return true
			elseif key.ctrl or key.meta then
				return false
			end
			local before = state.query.text
			if not Line.key(state.query, key.name, key.text) then
				return false
			elseif state.query.text ~= before then
				restart(state)
			end
			return true
		end
		if key.ctrl or key.alt or key.meta then
			return false
		end
		local run = KEYS[key.name] or (key.text and KEYS[key.text])
		if not run then
			return false
		end
		run(state)
		return true
	end,
})
