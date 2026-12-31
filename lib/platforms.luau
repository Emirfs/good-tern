--!strict
-- Which systems a plugin runs on, for those that say they do not run on every one. Does not use Tern's API.
--
-- Awesome Tern has no field for it, so this is read by a person from each plugin's README or its line in the list:
-- `says` is the sentence, word for word. A plugin that was only tested on one system is not here, as it may well
-- run on the others. `lune run scripts/platforms` checks that every sentence still stands.
local Origin = require("./origin")

local Platforms = {}

--- The filter that leaves nothing out, and all of them in the order the store offers them.
Platforms.ANY = "any"
Platforms.choices = { Platforms.ANY, "macos", "linux", "windows" }

export type System = "macos" | "linux" | "windows"
export type Statement = { runs: { System }, says: string }

Platforms.statements = {
	["acrogenesis/tern-omarchy"] = { runs = { "linux" }, says = "Follows Omarchy's colors" },
	["ahmetenesdur/whodo/plugins/tern"] = { runs = { "macos", "linux" }, says = "1.6 or later, on macOS or Linux" },
	["Akshay-patel7/tern-omp-sessions"] = { runs = { "macos" }, says = "It is a window-only Tern plugin for macOS" },
	["aliefe04/tern-base-diff"] = { runs = { "macos", "linux" }, says = "Windows is not supported" },
	["alphastorm/tern-sidepulse"] = { runs = { "macos" }, says = "agent monitor on macOS" },
	["baekjosh/tern-attention"] = { runs = { "macos" }, says = "macOS only" },
	["betizzel/omaterm"] = { runs = { "linux" }, says = "to your active Omarchy theme" },
	["betizzel/tern-rmd"] = { runs = { "macos", "linux" }, says = "on Linux or macOS (on Windows, run Tern inside WSL)" },
	["blastworksai/tools/plugins/tern/USAGE"] = { runs = { "linux" }, says = "macOS and Windows remain unqualified" },
	["bmanturner/tern-agent-scheduler"] = { runs = { "macos", "linux" }, says = "Runs on macOS or Linux (not Windows yet)" },
	["bmanturner/tern-puppet-league"] = { runs = { "macos", "linux" }, says = "on macOS or Linux, 64-bit Intel, AMD or ARM" },
	["bmanturner/tern-swarm"] = { runs = { "macos", "linux" }, says = "Windows, iOS and remote hosts are unsupported" },
	["boot-industries/tom"] = { runs = { "macos", "linux" }, says = "macOS and Linux (Unix only)" },
	["bpbp-boop/tern-windows"] = { runs = { "windows" }, says = "for Tern on Windows" },
	["cgasgarth/tern-claude-workflows"] = { runs = { "macos", "linux" }, says = "runs on macOS and Linux" },
	["deLiseLINO/tern-todo"] = { runs = { "macos", "linux" }, says = "The plugin runs inside Tern on macOS and Linux" },
	["duwanqiebi/tern-wallpaper"] = { runs = { "macos" }, says = "with adjustable transparency, on macOS" },
	["duzui300/tern-plugins/plugins/netease"] = { runs = { "windows" }, says = "Windows only for now" },
	["edheltzel/GitButler-for-Tern"] = { runs = { "macos" }, says = "macOS with [Tern]" },
	["eggpeat/tern-jobs"] = { runs = { "linux" }, says = "watches the systemd user timers" },
	["ElkinAMG/tern-warble"] = { runs = { "macos" }, says = "macOS only for now" },
	["etnperlong/pinentry-tern"] = { runs = { "macos", "linux" }, says = "- [ ] Windows support" },
	["Evolt0/tern-go-navigation"] = { runs = { "macos", "linux" }, says = "Release packages cover **macOS (`darwin-arm64`, `darwin-amd64`)** and **Linux (`linux-amd64`, `linux-arm64`)**" },
	["gabrielmoreira/mise-tern-plugin"] = { runs = { "macos", "windows" }, says = "on Windows or macOS" },
	["getpipher/tern-status"] = { runs = { "macos" }, says = "(closed beta) and macOS" },
	["hanbong5938/jira-tern"] = { runs = { "macos", "linux" }, says = "Tern only; macOS/Linux" },
	["Hime7864/tern-dbgview"] = { runs = { "windows" }, says = "Windows only" },
	["ian139/tern-browser-profiles"] = { runs = { "macos" }, says = "Opens a Chrome, Brave or Edge profile on macOS" },
	["illustriousdevelopment/tern-themes"] = { runs = { "macos", "linux" }, says = "on macOS or Linux" },
	["itsjxck/flightdeck"] = { runs = { "macos" }, says = "You need macOS and" },
	["kodlian/tern-sim-preview"] = { runs = { "macos" }, says = "Needs macOS" },
	["LeuciRemi/tern-project-switcher"] = { runs = { "macos", "linux" }, says = "Tern with plugin support, on macOS or Linux" },
	["LoneExile/tern-remote-open"] = { runs = { "macos" }, says = "**macOS only.**" },
	["manusajith/tern-jj"] = { runs = { "macos", "linux" }, says = "This is a window-only plugin for Linux and macOS, not SSH hosts, Windows or iOS" },
	["maxtuzz/tern-agents"] = { runs = { "macos", "linux" }, says = "The plugin runs on macOS and Linux desktops" },
	["mmnavarr/overseer"] = { runs = { "macos" }, says = "**You'll need** macOS" },
	["moose-app/tern-claude-sessions"] = { runs = { "macos", "linux" }, says = "Windows is unsupported" },
	["Moti-Velz/tern-forge/omarchy"] = { runs = { "linux" }, says = "fall through to Hyprland at the edges" },
	["Moti-Velz/tern-forge/projects"] = { runs = { "macos", "linux" }, says = "You need macOS or Linux and" },
	["MrsKugla/custom-script-buttons"] = { runs = { "windows" }, says = "Windows only" },
	["MrsKugla/tern-snapshot-plugin"] = { runs = { "windows" }, says = "Windows only" },
	["naraaalt/tern-custom-background"] = { runs = { "windows" }, says = "Windows only, for now" },
	["PyroFlareX/kicad-pcb-viewer-tern"] = { runs = { "linux" }, says = "using the KiCad 10 Flatpak on Linux" },
	["PyroFlareX/tern-sysstat"] = { runs = { "linux" }, says = "Shows Linux CPU, memory, disk, GPU and network usage" },
	["qiaoqinyu/tern-bell"] = { runs = { "macos" }, says = "Bell needs macOS" },
	["striderZA/tern-wingman"] = { runs = { "linux", "windows" }, says = "Windows x64 or Linux x64" },
	["vulturetone/tern-close-empty-window"] = { runs = { "linux" }, says = "by asking Hyprland to close it" },
	["zhenyu-cpu/tern-wsl"] = { runs = { "windows" }, says = "Opens real `wsl.exe` panes on Windows" },
	["zhsks311/tern-gestures"] = { runs = { "macos", "windows" }, says = "You need Windows (x64) or macOS" },
	["zyzhou-s-lab/carly-switch"] = { runs = { "macos" }, says = "Only local macOS sessions" },
	["zyzhou-s-lab/remote-image-paste"] = { runs = { "macos" }, says = "macOS only. Other systems get a toast and do not upload" },
} :: { [string]: Statement }

local NAMES: { [string]: string } = { macos = "macOS", linux = "Linux", windows = "Windows" }

local by_key: { [string]: Statement } = {}
for source, statement in Platforms.statements do
	local repo, path = string.match(source, "^([^/]+/[^/]+)/?(.*)$")
	by_key[Origin.key(repo :: string, path :: string)] = statement
end

--- What a plugin says of the systems it runs on; nil when it names none.
function Platforms.of(repo: string?, path: string): Statement?
	return if repo then by_key[Origin.key(repo, path)] else nil
end

--- Whether a plugin runs on a system, as far as it says: one that names none is taken to run on all.
function Platforms.runs(repo: string?, path: string, system: string): boolean
	local statement = Platforms.of(repo, path)
	return system == Platforms.ANY or statement == nil or table.find(statement.runs :: { any }, system) ~= nil
end

--- A system's name for people.
function Platforms.name(system: string): string
	return if system == Platforms.ANY then "Any system" else NAMES[system] or system
end

--- "macOS only", or "macOS and Linux".
function Platforms.words(statement: Statement): string
	local names = {}
	for _, system in statement.runs do
		table.insert(names, Platforms.name(system))
	end
	return if #names == 1 then `{names[1]} only` else table.concat(names, " and ")
end

return Platforms
