--!strict
-- Reads Awesome Tern's `list.yml` and `metadata.json` into plugins. Does not use Tern's API.
--
-- `list.yml` is written by a formatter: two-space steps, one line for each value. This reads that form, not
-- YAML in general; a field it does not know is ignored.

local Catalog = {}

export type Plugin = {
	--- Stable between readings, and safe inside a node's id.
	id: string,
	name: string,
	url: string,
	description: string,
	--- The list's section, such as "Usage and quotas".
	section: string,
	--- `owner/name` on GitHub. Only a plugin of this machine that is not in the list may have none.
	repo: string?,
	--- The plugin's folder inside the repository; "" is its root.
	path: string,
	stars: number,
	--- The day of the last push, `YYYY-MM-DD`, or "".
	pushed: string,
	--- "archived", "inactive" or "unavailable".
	status: string?,
	screenshot: string?,
	--- Where it is on this machine, for one that is not in the list.
	folder: string?,
}

-- What `metadata.json` says of a repository. `screenshots` is by folder, "" being the root.
export type Meta = {
	stars: number?,
	pushed: string?,
	status: any,
	screenshots: { [string]: string }?,
}

type Entry = { [string]: string }

local function unquote(value: string): string
	local quote = string.sub(value, 1, 1)
	if #value >= 2 and (quote == "'" or quote == '"') and string.sub(value, -1) == quote then
		local inner = string.sub(value, 2, -2)
		if quote == "'" then
			return (string.gsub(inner, "''", "'"))
		end
		return (string.gsub(inner, "\\(.)", "%1"))
	end
	return value
end

--- The entries of `list.yml` in its order, each with its fields and its `section`.
function Catalog.entries(yaml: string): { Entry }
	local out: { Entry } = {}
	local section = ""
	local entry: Entry? = nil
	for line in string.gmatch(yaml, "[^\r\n]+") do
		local title = string.match(line, "^%s*%- title: (.+)$")
		local name = string.match(line, "^%s*%- name: (.+)$")
		if title then
			section, entry = unquote(title), nil
		elseif name then
			entry = { name = unquote(name), section = section }
			table.insert(out, entry :: Entry)
		elseif entry then
			local key, value = string.match(line, "^%s+([%l_]+): (.+)$")
			if key and value then
				entry[key] = unquote(value)
			end
		end
	end
	return out
end

--- `owner/name` and the folder a GitHub address points at. No folder for an address inside the repository that
--- is not one (a file, a pull request).
function Catalog.locate(url: string): (string?, string?)
	local owner, name, rest = string.match(url, "^https://github%.com/([%w%-]+)/([%w%._%-]+)(.*)$")
	if not owner then
		return nil, nil
	end
	local repo = `{owner}/{string.gsub(name :: string, "%.git$", "")}`
	local inside = string.gsub(rest :: string, "/+$", "")
	if inside == "" or string.find(inside, "^/tree/[^/]+$") then
		return repo, ""
	end
	return repo, (string.match(inside, "^/tree/[^/]+/(.+)$"))
end

local function slug(url: string): string
	return (string.gsub(string.gsub(url, "^https?://", ""), "[^%w]+", "-"))
end

--- The plugins of the list: entries of another kind (apps, documentation) do not install as one, and neither
--- does an address that is no folder on GitHub.
function Catalog.plugins(yaml: string, meta: { [string]: Meta }): { Plugin }
	local out: { Plugin } = {}
	for _, entry in Catalog.entries(yaml) do
		local url = entry.url or ""
		local repo, path = Catalog.locate(url)
		if entry.kind ~= "plugin" or not path then
			continue
		end
		local about: Meta = meta[entry.repo or repo or ""] or {}
		local shot = entry.screenshot or (about.screenshots or {} :: { [string]: string })[path]
		table.insert(out, {
			id = slug(url),
			name = entry.name,
			url = url,
			description = entry.description or "",
			section = entry.section,
			repo = repo,
			path = path,
			stars = about.stars or 0,
			pushed = about.pushed or "",
			status = if type(about.status) == "string" then about.status else nil,
			screenshot = if shot ~= "none" then shot else nil,
		})
	end
	return out
end

--- What `tern plugin install` takes; for a plugin that is on this machine only, its folder.
function Catalog.source(plugin: Plugin): string
	if not plugin.repo then
		return plugin.folder or ""
	end
	return `github.com/{plugin.repo}` .. (if plugin.path ~= "" then `/{plugin.path}` else "")
end

return Catalog
