--!strict
-- The text and caret of a one-line field, edited from a block's `key` handler. Does not use Tern's API.
-- The caret is a byte offset that always sits between two characters.

local Line = {}

export type Line = { text: string, cursor: number }

function Line.new(text: string?): Line
	local t = text or ""
	return { text = t, cursor = #t }
end

-- The offset of the character before (`-1`) or after (`1`) byte offset `at`.
local function step(text: string, at: number, dir: number): number
	local i = at + dir
	-- Continuation bytes (10xxxxxx) are inside a character.
	while i > 0 and i < #text and bit32.band(string.byte(text, i + 1), 0xC0) == 0x80 do
		i += dir
	end
	return math.clamp(i, 0, #text)
end

local function insert(line: Line, text: string)
	local flat = string.gsub(string.gsub(text, "[\r\n\t]+", " "), "%c", "")
	line.text = string.sub(line.text, 1, line.cursor) .. flat .. string.sub(line.text, line.cursor + 1)
	line.cursor += #flat
end

--- Applies an editing key; false when `name` is none.
function Line.key(line: Line, name: string, text: string?): boolean
	if name == "backspace" then
		local from = step(line.text, line.cursor, -1)
		line.text = string.sub(line.text, 1, from) .. string.sub(line.text, line.cursor + 1)
		line.cursor = from
	elseif name == "delete" then
		local to = step(line.text, line.cursor, 1)
		line.text = string.sub(line.text, 1, line.cursor) .. string.sub(line.text, to + 1)
	elseif name == "left" then
		line.cursor = step(line.text, line.cursor, -1)
	elseif name == "right" then
		line.cursor = step(line.text, line.cursor, 1)
	elseif name == "home" then
		line.cursor = 0
	elseif name == "end" then
		line.cursor = #line.text
	elseif text and text ~= "" and (name == "paste" or not string.find(text, "^%c")) then
		insert(line, text)
	else
		return false
	end
	return true
end

--- The caret as an `input` node wants it: in UTF-16 code units.
function Line.caret(line: Line): number
	local head = string.sub(line.text, 1, line.cursor)
	if not utf8.len(head) then
		return line.cursor
	end
	local units = 0
	for _, code in utf8.codes(head) do
		units += if code > 0xFFFF then 2 else 1
	end
	return units
end

return Line
