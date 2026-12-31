--!strict
-- Window half: the palette command that opens the store, or focuses the one this window already has.

local KIND = "good-tern.store"

tern.command({
	id = "open",
	title = "Good Tern: browse plugins",
	icon = "package",
	run = function(cx: WindowCx)
		for _, pane in cx.session:panes() do
			if pane.block == KIND and not pane.parked then
				cx.layout:focus(pane.pane)
				return
			end
		end
		if cx:new_block(KIND, nil, "tab") == nil then
			cx:toast("error", "Could not open Good Tern", "Its host half is not loaded: see `tern plugin list`.")
		end
	end,
})
