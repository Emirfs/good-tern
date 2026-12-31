--!strict
-- Makes a README readable away from its repository: its relative pictures and links get full addresses. Does not
-- use Tern's API.
--
-- A README is a stranger's text. Every address that is not on the web is taken as one inside the repository, so
-- none can name a file or a network share of the reader's machine.

local Readme = {}

--- What is shown of a longer one, in bytes.
Readme.MOST = 200000

-- `folder` and `address` as one path, with `.` and `..` worked out.
local function join(folder: string, address: string): string
	local parts: { string } = {}
	local from = if string.sub(address, 1, 1) == "/" then "" else folder
	for part in string.gmatch(string.gsub(`{from}/{address}`, "\\", "/"), "[^/]+") do
		if part == ".." then
			table.remove(parts)
		elseif part ~= "." then
			table.insert(parts, part)
		end
	end
	return table.concat(parts, "/")
end

--- `address`, found in a README of `folder` in `repo`, as a full one.
function Readme.address(address: string, repo: string, folder: string, picture: boolean): string
	local lower = string.lower(address)
	if string.find(lower, "^https?://") then
		-- GitHub's page of a picture is no picture.
		return if picture then (string.gsub(address, "^(https://github%.com/[^/]+/[^/]+)/blob/", "%1/raw/")) else address
	elseif string.sub(address, 1, 1) == "#" or (picture and string.find(lower, "^data:image/")) or (not picture and string.find(lower, "^mailto:")) then
		return address
	end
	return `https://github.com/{repo}/{if picture then "raw" else "blob"}/HEAD/{join(folder, address)}`
end

-- `gsub` with a function of several captures, which its type does not know.
local function swap(line: string, pattern: string, with: any): string
	return (string.gsub(line, pattern, with))
end

local function outside_code(line: string, repo: string, folder: string): string
	local function full(address: string, picture: boolean): string
		return Readme.address(address, repo, folder, picture)
	end
	-- [text](address "title") and ![alt](address)
	line = swap(line, "(!?)(%[[^%[%]]*%])%(<?([^%s%)>]+)>?", function(bang: string, text: string, address: string)
		return `{bang}{text}({full(address, bang ~= "")}`
	end)
	-- A picture that is itself a link: [![alt](picture)](address)
	line = swap(line, "(%)%])%(([^%s%)]+)", function(close: string, address: string)
		return `{close}({full(address, false)}`
	end)
	-- [name]: address
	line = swap(line, "^(%s*%[[^%]]+%]:%s*)<?([^%s>]+)>?", function(head: string, address: string)
		return head .. full(address, string.find(string.lower(address), "%.%a+$") ~= nil and string.find(string.lower(address), "%.md$") == nil)
	end)
	line = swap(line, "(src%s*=%s*[\"'])([^\"']+)", function(head: string, address: string)
		return head .. full(address, true)
	end)
	line = swap(line, "(srcset%s*=%s*[\"'])([^\"'%s]+)", function(head: string, address: string)
		return head .. full(address, true)
	end)
	return swap(line, "(href%s*=%s*[\"'])([^\"']+)", function(head: string, address: string)
		return head .. full(address, false)
	end)
end

--- The README of `folder` in `repo`, for showing anywhere. Code blocks stay as they are.
function Readme.portable(text: string, repo: string, folder: string): string
	if #text > Readme.MOST then
		text = string.sub(text, 1, Readme.MOST) .. "\n\n…"
	end
	text = string.gsub(string.gsub(text, "\r\n", "\n"), "<!%-%-.-%-%->", "")
	local out: { string } = {}
	local fence: string? = nil
	for _, line in string.split(text, "\n") do
		local mark = string.match(line, "^%s*(```+)") or string.match(line, "^%s*(~~~+)")
		if fence then
			if mark and string.sub(mark, 1, #fence) == fence then
				fence = nil
			end
		elseif mark then
			fence = mark
		else
			line = outside_code(line, repo, folder)
		end
		table.insert(out, line)
	end
	return table.concat(out, "\n")
end

return Readme
