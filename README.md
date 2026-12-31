# good-tern

*One good tern deserves another.*

A plugin store inside [Tern](https://github.com/stencil-hq/tern). It shows the community's
[Awesome Tern](https://github.com/theblazehen/awesome-tern) list by what a plugin does for you, with its
screenshot first.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/store-dark.webp">
  <img src="images/store-light.webp" alt="Good Tern in a Tern pane: categories on the left, plugins as cards with their screenshots, and the selected one on the right" width="1600">
</picture>

- **Opens where you are**, in the focused pane's place. Close it and that pane is back as it was.
- **A page for each plugin**: its README, the panels and commands it brings, and what is like it.
- **In your Tern**: a picture of the plugin in your own theme, layout and fonts, without installing it.
- **Dressed as your Tern**: colours, corners and fonts come from your theme, and it holds still with *Reduce motion*.
- **For your system**: leaves out the plugins that say they do not run on macOS, Linux or Windows, as you choose. One
  that names no system stays, as nobody has said it does not work.
- **Installs, updates and removes** through Tern's own `tern plugin` command, and lists what you have under
  *Installed*, also what is not in the list.

A plugin's page has its README, what it brings and the buttons to install it:

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/page-dark.webp">
  <img src="images/page-light.webp" alt="The page of Flashcards for Tern, with its README beside its facts" width="1600">
</picture>

Its *In your Tern* tab shows it running in a hidden Tern that looks like yours:

<img src="images/preview.webp" alt="Flashcards for Tern open beside a terminal, in the reader's theme" width="1600">

## Install

```sh
tern plugin install github.com/Emirfs/good-tern
```

Then choose **Good Tern: browse plugins** from the command palette. It needs `git`, as `tern plugin install` does.

A plugin's code runs in your Tern with your rights. The store shows the community's list and vouches for none of it:
read what you install.

## Add your plugin

The store shows [Awesome Tern](https://github.com/theblazehen/awesome-tern), so a plugin is added there: **Add your
plugin** (`a`) opens [its steps](https://github.com/theblazehen/awesome-tern/blob/main/CONTRIBUTING.md#adding-an-entry).
Once the list has it, it shows up here by itself.

## What it reads

The list and its star counts come from Awesome Tern on GitHub, and each screenshot from the address the list
gives. Both are kept in the plugin's data folder. A plugin's page reads `README.md`, `plugin.toml` and the window
half from its repository. Nothing about you is sent.

**A preview runs the plugin.** It clones the repository and opens it in a hidden Tern, so its code runs on your
computer with your rights, as it would once installed. It only happens when you press *Run the preview*. The clone
is removed afterwards and the picture is kept. Without a graphics card it takes a minute or two.

## Layout

| Path | What it holds |
| --- | --- |
| `plugin.toml` | The manifest |
| `window.luau` | The palette command that opens the store |
| `host.luau` | The block: its state, keys and events |
| `style.css` | The look, for this block only |
| `lib/` | One job for each module |
| `images/` | This page's pictures |
| `scripts/` | Checks to run by hand |
| `tests/` | `test_*.luau` for the modules, `*.txt` scenarios for the block in a headless Tern, over the made-up list in `catalog/` |

Modules in `lib/` that say so at their top do not use Tern's API, so they are tested without Tern.

## Development

```sh
tern plugin link .           # use this folder as the installed plugin
lune run tests/run           # the modules
GOOD_TERN_CATALOG=tests/catalog tern plugin test .   # the block, over a made-up list
lune run scripts/platforms   # what lib/platforms.luau says against the READMEs of today
```

The versions of [lune](https://github.com/lune-org/lune) and
[luau-lsp](https://github.com/JohnnyMorganz/luau-lsp) are in `rokit.toml`.

## License

[MIT](LICENSE)
