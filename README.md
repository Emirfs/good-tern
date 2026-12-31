# good-tern

*One good tern deserves another.*

A plugin store inside [Tern](https://github.com/stencil-hq/tern). It shows the community's
[Awesome Tern](https://github.com/theblazehen/awesome-tern) list by what a plugin does for you, with its
screenshot first.

In development: it browses the list, but does not install plugins yet.

## Layout

| Path | What it holds |
| --- | --- |
| `plugin.toml` | The manifest |
| `window.luau` | The palette command that opens the store |
| `host.luau` | The block: its state, keys and events |
| `style.css` | The look, for this block only |
| `lib/` | One job for each module |
| `tests/` | `test_*.luau` for the modules, `*.txt` scenarios for the block in a headless Tern |

Modules in `lib/` that say so at their top do not use Tern's API, so they are tested without Tern.

## Development

```sh
tern plugin link .           # use this folder as the installed plugin
lune run tests/run           # the modules
tern plugin test .           # the block
```

The versions of [lune](https://github.com/lune-org/lune) and
[luau-lsp](https://github.com/JohnnyMorganz/luau-lsp) are in `rokit.toml`.

## License

[MIT](LICENSE)
