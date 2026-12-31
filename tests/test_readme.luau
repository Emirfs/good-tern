--!strict
local Readme = require("../lib/readme")
local check = require("./check")

local RAW, PAGE = "https://github.com/o/r/raw/HEAD/", "https://github.com/o/r/blob/HEAD/"
local function line(text: string): string
	return Readme.portable(text, "o/r", "plugins/one")
end

check.eq(line("![a](docs/a.png)"), `![a]({RAW}plugins/one/docs/a.png)`, "a picture in the plugin's folder")
check.eq(line("![a](./a.png \"A\")"), `![a]({RAW}plugins/one/a.png "A")`, "a picture with a title")
check.eq(line("![a](../../a.png)"), `![a]({RAW}a.png)`, "a picture above the folder")
check.eq(line("![a](/docs/a.png)"), `![a]({RAW}docs/a.png)`, "a picture from the repository's root")
check.eq(line("[guide](docs/guide.md#top)"), `[guide]({PAGE}plugins/one/docs/guide.md#top)`, "a link to a file")
check.eq(line("[x](https://example.com/x)"), "[x](https://example.com/x)", "a full link stays")
check.eq(line("[x](#install)"), "[x](#install)", "a link in the page stays")
check.eq(line("[![b](b.svg)](LICENSE)"), `[![b]({RAW}plugins/one/b.svg)]({PAGE}plugins/one/LICENSE)`, "a picture that is a link")
check.eq(line("![a](https://github.com/o/r/blob/main/a.png)"), "![a](https://github.com/o/r/raw/main/a.png)", "GitHub's page of a picture")
check.eq(line('<img src="a.png" width="50%">'), `<img src="{RAW}plugins/one/a.png" width="50%">`, "an HTML picture")
check.eq(line("[a]: a.png"), `[a]: {RAW}plugins/one/a.png`, "an address at the end")
check.eq(line("one<!-- two\nlines -->three"), "onethree", "a comment")

-- Nothing of the reader's machine or network can be named.
check.eq(line("![a](file:///etc/a.png)"), `![a]({RAW}plugins/one/file:/etc/a.png)`, "a local file")
check.eq(line("![a](\\\\host\\share\\a.png)"), `![a]({RAW}plugins/one/host/share/a.png)`, "a network share")
check.eq(line("![a](//host/a.png)"), `![a]({RAW}host/a.png)`, "an address without a scheme")
check.eq(line("![a](~/a.png)"), `![a]({RAW}plugins/one/~/a.png)`, "a home folder")

local code = "```md\n![a](a.png)\n```\n![a](a.png)"
check.eq(line(code), `\`\`\`md\n![a](a.png)\n\`\`\`\n![a]({RAW}plugins/one/a.png)`, "code stays as it is")
check.truthy(#line(string.rep("x", Readme.MOST + 100)) < Readme.MOST + 10, "a very long one is cut")
