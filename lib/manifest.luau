--!strict
-- Reads what a plugin brings from its `plugin.toml` and its window half. Does not use Tern's API.
--
-- This reads the TOML a manifest is written in: tables, and one-line values. It is no check of a manifest;
-- Tern does that when the plugin is installed.

local Manifest = {}

export type Block = { id: string, title: string, palette: boolean }
export type Command = { id: string, title: string }

export type Manifest = {
	id: string,
	name: string,
	description: string,
	version: string,
	--- The oldest Tern it takes, or nil.
	min_tern: string?,
	--- The window half's file, or nil.
	window: string?,
	blocks: { Block },
	--- How many commands' output it draws.
	lenses: number,
	styled: boolean,
}

function Manifest.parse(toml: string): Manifest
	local top: { [string]: string } = {}
	local blocks: { { [string]: string } } = {}
	local lenses = 0
	local into: { [string]: string } = top
	for line in string.gmatch(toml, "[^\r\n]+") do
		local list = string.match(line, "^%s*%[%[%s*([%w_%-]+)%s*%]%]")
		if list then
			into = {}
			if list == "blocks" then
				table.insert(blocks, into)
			elseif list == "lenses" then
				lenses += 1
			end
		elseif string.find(line, "^%s*%[") then
			into = {}
		else
			local key, value = string.match(line, "^%s*([%w_%-]+)%s*=%s*(.-)%s*$")
			if key and value then
				into[key] = string.match(value, '^"(.-)"') or string.match(value, "^'(.-)'") or string.match(value, "^[^#%s]+") or ""
			end
		end
	end
	local out: { Block } = {}
	for _, block in blocks do
		if block.id then
			table.insert(out, { id = block.id, title = block.title or block.id, palette = block.palette ~= "false" })
		end
	end
	return {
		id = top.id or "",
		name = top.name or top.id or "",
		description = top.description or "",
		version = top.version or "",
		min_tern = top.min_tern_version,
		window = top.window,
		blocks = out,
		lenses = lenses,
		styled = top.styles ~= nil and top.styles ~= "[]",
	}
end

--- The palette commands a window half's source registers with a written-out id and title.
function Manifest.commands(source: string): { Command }
	local out: { Command } = {}
	for call in string.gmatch(source, "tern%.command%s*(%b())") do
		local head = string.match(call, "^(.-)run%s*=") or call
		local id = string.match(head, "%f[%w]id%s*=%s*[\"']([%w_%-]+)[\"']")
		if id then
			table.insert(out, { id = id, title = string.match(head, "%f[%w]title%s*=%s*\"([^\"]+)\"") or id })
		end
	end
	return out
end

return Manifest
