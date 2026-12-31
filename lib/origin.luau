--!strict
-- Says where an installed plugin came from, in the words the list uses. Does not use Tern's API.

local Origin = {}

--- `owner/name` of a git remote on GitHub, however it is written; nil for another site.
function Origin.repo(url: string): string?
	local path = string.match(url, "^https?://[^/]*github%.com/(.+)$")
		or string.match(url, "^ssh://git@github%.com/(.+)$")
		or string.match(url, "^git@github%.com:(.+)$")
	local owner, name = string.match(path or "", "^([%w%-]+)/([%w%._%-]+)/?$")
	return if owner and name then `{owner}/{string.gsub(name, "%.git$", "")}` else nil
end

--- What two sources are compared by: GitHub takes a repository's name in any case, not a folder's.
function Origin.key(repo: string, path: string): string
	return `{string.lower(repo)}/{path}`
end

--- The address of the remote `origin` in a repository's `.git/config`.
function Origin.remote(config: string): string?
	local inside = false
	for line in string.gmatch(config, "[^\r\n]+") do
		if string.find(line, "^%s*%[") then
			inside = string.find(line, '^%s*%[remote "origin"%]') ~= nil
		elseif inside then
			local url = string.match(line, "^%s*url%s*=%s*(%S+)")
			if url then
				return url
			end
		end
	end
	return nil
end

return Origin
