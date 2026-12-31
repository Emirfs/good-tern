--!strict
-- Installs, updates and removes a plugin through `tern plugin`, one at a time.
--
-- Tern reloads every plugin after each of them, this one too, often before the command ended. So what is under way
-- is kept in the plugin's store, and the end of the command reaches whichever load of the store is there: as the
-- callback, or as Tern's `process_exit` event.
local Source = require("./source")

local Changes = {}

export type Verb = "install" | "update" | "remove" | "unlink"
export type Change = {
	verb: Verb,
	--- The id of the plugin in the store's list, and its name.
	plugin: string,
	name: string,
	pid: number,
	since: number,
	--- Why it did not work; nil while it is under way.
	why: string?,
}

local KEY = "change"
-- A command that is not heard of again, such as after a restart of the machine.
local FORGET = 180

local current: Change? = nil
local on_change: (Change, boolean) -> () = function() end

-- What the command said, without the clone's own chatter.
local function reason(stderr: string): string
	local out = {}
	for line in string.gmatch(stderr, "[^\r\n]+") do
		table.insert(out, (string.gsub(line, "^tern plugin: ", "")))
	end
	return string.sub(table.concat(out, "\n", math.max(1, #out - 2)), 1, 400)
end

local function settle(status: number, stderr: string)
	local change = current
	if not change then
		return
	end
	tern.kv.set(KEY, nil)
	if status == 0 then
		current = nil
	else
		change.why = if stderr ~= "" then reason(stderr) else `It ended with {status}.`
	end
	on_change(change, status == 0)
end

--- What is under way, or the last one when it failed.
function Changes.current(): Change?
	return current
end

function Changes.busy(): boolean
	return current ~= nil and current.why == nil
end

--- Runs `tern plugin …` for a plugin. `argument` is what the verb takes: a source, or an id.
function Changes.start(verb: Verb, plugin: string, name: string, argument: string)
	if Changes.busy() then
		return
	end
	local argv = { Source.tern, "plugin", if verb == "update" then "install" else verb, argument }
	if verb == "update" then
		table.insert(argv, "--force")
	end
	local change: Change = { verb = verb, plugin = plugin, name = name, pid = 0, since = os.time() }
	current = change
	local ok, child = pcall(tern.process.spawn, argv, {
		exit = function(result: SpawnExit)
			settle(result.status, result.stderr)
		end,
	})
	if not ok then
		settle(-1, tostring(child))
		return
	end
	change.pid = child.pid
	tern.kv.set(KEY, change)
end

--- Clears a failure that was read.
function Changes.clear()
	if not Changes.busy() then
		current = nil
	end
end

--- Takes up what an earlier load of the store began. `changed` gets each one that ended, and whether it worked.
function Changes.listen(changed: (Change, boolean) -> ())
	on_change = changed
	local kept = tern.kv.get(KEY)
	if type(kept) == "table" and type(kept.since) == "number" and os.time() - kept.since < FORGET then
		current = kept
		tern.timer((FORGET - (os.time() - kept.since)) * 1000, function()
			if Changes.busy() and current and current.pid == kept.pid then
				settle(-1, "Tern did not say how it ended. See `tern plugin list`.")
			end
		end)
	end
	tern.on("process_exit", function(ev: ProcessExitEvent)
		if current and current.pid == ev.pid and Changes.busy() then
			settle(ev.status, ev.stderr)
		end
	end)
end

return Changes
