--!strict
-- The store's categories: what a plugin does for you, over Awesome Tern's sections. Does not use Tern's API.

local Categories = {}

export type Category = { id: string, title: string, icon: string, sections: { string } }
export type Group = { title: string, categories: { Category } }

--- The category that shows everything, and the one of the plugins this machine has.
Categories.ALL = "all"
Categories.INSTALLED = "installed"

Categories.groups = {
	{
		title = "Agents",
		categories = {
			{ id = "watch", title = "Watch agents", icon = "bell", sections = { "Status and dashboards", "Notifications and alerts" } },
			{ id = "run", title = "Run agents", icon = "users", sections = { "Orchestration", "Worktrees" } },
			{ id = "limits", title = "Track limits", icon = "gauge", sections = { "Usage and quotas" } },
			{ id = "sessions", title = "Find sessions", icon = "layers", sections = { "Sessions and sidebars" } },
		},
	},
	{
		title = "Work",
		categories = {
			{ id = "git", title = "Git and review", icon = "git-branch", sections = { "Git", "Review and feedback" } },
			{ id = "issues", title = "Issues and tasks", icon = "kanban", sections = { "Issues and tasks" } },
			{ id = "files", title = "Files and data", icon = "folder", sections = { "File viewers and notebooks", "Cloud and data" } },
			{ id = "remote", title = "Remote hosts", icon = "server", sections = { "Remote hosts" } },
			{ id = "tools", title = "Dev tools", icon = "wrench", sections = { "System and developer tools" } },
		},
	},
	{
		title = "Tern",
		categories = {
			{ id = "look", title = "Look and layout", icon = "palette", sections = { "Themes and appearance", "Navigation, layout and input" } },
			{ id = "fun", title = "Music and fun", icon = "sparkle", sections = { "Music and media", "Fun" } },
			-- Also every section that no category names, such as one the list adds later.
			{ id = "more", title = "More", icon = "puzzle", sections = {} },
		},
	},
} :: { Group }

local by_id: { [string]: Category } = {}
local by_section: { [string]: Category } = {}
for _, group in Categories.groups do
	for _, category in group.categories do
		by_id[category.id] = category
		for _, section in category.sections do
			by_section[section] = category
		end
	end
end

--- The category a section of the list belongs to.
function Categories.of(section: string): Category
	return by_section[section] or by_id.more
end

--- The category with this id; nil for `ALL`, `INSTALLED` and an id there is none of.
function Categories.get(id: string): Category?
	return by_id[id]
end

--- What a category is called.
function Categories.title(id: string): string
	local category = by_id[id]
	return if category then category.title elseif id == Categories.INSTALLED then "Installed" else "All plugins"
end

--- Every id in the order the store shows them.
function Categories.ids(): { string }
	local out = { Categories.ALL, Categories.INSTALLED }
	for _, group in Categories.groups do
		for _, category in group.categories do
			table.insert(out, category.id)
		end
	end
	return out
end

return Categories
