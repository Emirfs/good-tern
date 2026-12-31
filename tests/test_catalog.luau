--!strict
local Catalog = require("../lib/catalog")
local check = require("./check")

local YAML = [[
title: Awesome Tern
intro: |-
  Tern is a terminal.

  Plugins are written in Luau.
sections:
- title: Agents
  blurb: Coding agents.
  sections:
  - title: Coding agents
    entries:
    - name: some-app
      url: https://github.com/a/app
      kind: app
      description: An app.
  - title: Usage and quotas
    entries:
    - name: '@scope/it''s'
      url: https://github.com/b/quota
      kind: plugin
      description: 'Shows limits: all of them.'
    - name: nested
      url: https://github.com/c/many/tree/HEAD/plugins/nested
      kind: plugin
      description: Lives in a folder.
      repo: c/many
      screenshot: https://example.com/own.png
    - name: a-file
      url: https://github.com/d/nix/blob/master/tern.nix
      kind: plugin
      description: Not a folder.
      repo: d/nix
- title: Packaging and dotfiles
  blurb: Packages.
  entries:
  - name: quiet
    url: https://github.com/e/quiet/
    kind: plugin
    description: No screenshot, please.
    screenshot: none
]]

local entries = Catalog.entries(YAML)
check.eq(#entries, 5, "every entry is read")
check.eq(entries[1].section, "Coding agents", "an entry has its section")
check.eq(entries[2].name, "@scope/it's", "a quoted name")
check.eq(entries[2].description, "Shows limits: all of them.", "a quoted value with a colon")
check.eq(entries[5].section, "Packaging and dotfiles", "a group without sections")
check.eq(entries[5].blurb, nil, "a section's own fields are not an entry's")

local plugins = Catalog.plugins(YAML, {
	["b/quota"] = { stars = 7, pushed = "2026-12-01", status = "archived", screenshots = { [""] = "https://example.com/b.png" } },
	["c/many"] = { stars = 3, screenshots = { other = "https://example.com/other.png" } },
	["e/quiet"] = { screenshots = { [""] = "https://example.com/e.png" } },
})
check.eq(#plugins, 3, "only plugins that install")
local quota, nested, quiet = plugins[1], plugins[2], plugins[3]
check.eq(quota.id, "github-com-b-quota", "an id that is safe in a node's id")
check.eq(quota.stars, 7, "stars")
check.eq(quota.status, "archived", "status")
check.eq(quota.screenshot, "https://example.com/b.png", "the repository's screenshot")
check.eq(Catalog.source(quota), "github.com/b/quota", "the source of a repository")
check.eq(nested.screenshot, "https://example.com/own.png", "the entry's own screenshot wins")
check.eq(Catalog.source(nested), "github.com/c/many/plugins/nested", "the source of a folder")
check.eq(quiet.screenshot, nil, "a screenshot turned off")
check.eq(quiet.path, "", "a slash at the end is no folder")
check.eq(#Catalog.plugins("", {}), 0, "an empty list")

local repo, path = Catalog.locate("https://github.com/a/b.git")
check.eq(repo, "a/b", "an address with .git")
check.eq(path, "", "its folder is the root")
check.eq(select(2, Catalog.locate("https://github.com/a/b/tree/main")), "", "a branch's root")
check.eq(select(2, Catalog.locate("https://github.com/a/b/pull/4")), nil, "a pull request is no folder")
check.eq((Catalog.locate("https://example.com/a/b")), nil, "another site")
