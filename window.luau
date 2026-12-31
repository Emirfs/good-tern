--!strict
-- Window half: the palette command that opens the store where the reader is, and how their Tern looks, which a
-- preview is drawn in.

local KIND = "good-tern.store"

-- Settings by what lib/scene.luau calls them; one that is not set is left out.
local LOOK: { [string]: string } = {
	layout = "layout",
	material = "material",
	density = "density",
	tabs = "tabs",
	font = "font_family",
	font_size = "font_size",
	ui_font = "ui_font",
	ui_font_size = "ui_font_size",
}

local function look(cx: WindowCx): string
	local out: { [string]: any } = {}
	local function read(name: string, key: string)
		-- A Tern of another version may not know the setting.
		local ok, value = pcall(function()
			return cx.settings:get(key)
		end)
		if ok and (type(value) == "string" or type(value) == "number") then
			out[name] = value
		end
	end
	for name, key in LOOK do
		read(name, key)
	end
	read("appearance", "theme")
	out.light = out.appearance == "Light"
	out.appearance = nil
	read("theme", if out.light then "theme_light" else "theme_dark")
	return tern.json.encode(out)
end

tern.command({
	id = "open",
	title = "Good Tern: browse plugins",
	icon = "package",
	run = function(cx: WindowCx)
		-- In the focused pane's place: that pane comes back, as it was, when the store closes.
		if cx:new_block(KIND, { look(cx) }, "over") == nil then
			cx:toast("error", "Could not open Good Tern", "Its host half is not loaded: see `tern plugin list`.")
		end
	end,
})
