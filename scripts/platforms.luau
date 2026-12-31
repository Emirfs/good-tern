--!strict
-- Checks lib/platforms.luau against what the plugins say today, from the repository's root:
--
--   lune run scripts/platforms
--
-- It lists the sentences that are gone, the plugins that left the list, and the lines of other plugins that may name
-- a system they need. The last are for a person to read: many speak of one feature, or of how it was tested.
-- Nothing is written.
local net = require("@lune/net")
local process = require("@lune/process")
local task = require("@lune/task")

local Catalog = require("../lib/catalog")
local Platforms = require("../lib/platforms")

local RAW = "https://raw.githubusercontent.com/"
local AT_ONCE = 16

local function get(url: string): string?
	local ok, answer = pcall(net.request, url)
	return if ok and answer.ok then answer.body else nil
end

local function flat(text: string): string
	return (string.gsub(text, "%s+", " "))
end

local HINTS = {
	"[mM]acOS only", "[lL]inux only", "[wW]indows only", "[nN]ot supported on", "[wW]indows is not", "[wW]indows is unsupported",
	"[nN]eeds? macOS", "[rR]equires? macOS", "[nN]eeds? Linux", "[rR]equires? Linux", "on macOS or Linux", "on macOS and Linux", "on Linux and macOS",
}

local list = get(RAW .. "theblazehen/awesome-tern/main/list.yml")
if not list then
	print("Awesome Tern did not answer.")
	process.exit(1)
end
local plugins = Catalog.plugins(list :: string, {})

local seen: { [string]: boolean } = {}
local gone: { string }, maybe: { string } = {}, {}
local at, left = 0, #plugins
local function work()
	while at < #plugins do
		at += 1
		local plugin = plugins[at]
		local source = plugin.repo .. (if plugin.path ~= "" then "/" .. plugin.path else "")
		local folder = if plugin.path ~= "" then plugin.path .. "/" else ""
		local readme = get(`{RAW}{plugin.repo}/HEAD/{folder}README.md`)
		local text = flat(`{plugin.description} {readme or ""}`)
		local statement = Platforms.of(plugin.repo, plugin.path)
		if statement then
			seen[string.lower(source)] = true
			if not readme and not string.find(text, flat(statement.says), 1, true) then
				table.insert(gone, `{source}: its README did not arrive`)
			elseif not string.find(text, flat(statement.says), 1, true) then
				table.insert(gone, `{source}: no longer says "{statement.says}"`)
			end
		else
			for _, hint in HINTS do
				local from, to = string.find(text, hint)
				if from and to then
					table.insert(maybe, `{source}: …{string.sub(text, math.max(1, from - 60), to + 60)}…`)
					break
				end
			end
		end
		left -= 1
	end
end
for _ = 1, AT_ONCE do
	task.spawn(work)
end
while left > 0 do
	task.wait(0.1)
end

for source in Platforms.statements do
	if not seen[string.lower(source)] then
		table.insert(gone, `{source}: not in the list any more`)
	end
end
table.sort(gone)
table.sort(maybe)
print(`{#gone} to correct`)
for _, line in gone do
	print("  " .. line)
end
print(`{#maybe} to read`)
for _, line in maybe do
	print("  " .. line)
end
process.exit(if #gone > 0 then 1 else 0)
