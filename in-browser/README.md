(This page is written by Claude.)

# Typesetting character sheets in the browser

The character form (`www/character-form.html`, deployed as
`docs/index.html`) makes PDFs with no server: `bin/charsheet` and TeX
run in the browser, compiled to WebAssembly, in a Web Worker whose
files the form finds in `typesetting/` beside it (`INSTALL.md` lists them).
The PDFs are identical to those that `bin/charsheet` makes with the TeX
Live 2025 files in the external assets' snapshot (`INSTALL.md`).

## How the in-browser support is organized

The typesetting files (`docs/typesetting`) hold the layouts,
`charsheet.sty`, the formats, the TeX tree, and `bin/charsheet` with its
Lua modules.  `make in-browser` rebuilds them whenever any of those
changes, or an image does.

The external assets, in the `dnd-character-sheets/external-assets`
repository, are the Lua and lyaml tarballs and the TeX Live snapshot.
They change only when

  - you upgrade Lua or lyaml,
  - you move to a newer TeX Live, or
  - the templates start using TeX Live files that the snapshot lacks,
    such as a new package or font.  `make test-in-browser` catches this,
    because a baseline sheet then fails in the browser.

Each such change is a new commit in that repository, which
`in-browser/external-assets` then names (see "Updating the external
assets" and ["Refreshing the TeX Live
snapshot"](INSTALL.md#refreshing-the-tex-live-snapshot) in
`INSTALL.md`).  Its history is never rewritten: other checkouts, and
other people's sites, build with the commits they name.

## How a sheet is typeset

```
form (generatePDF in character-form.html)
  │  YAML text, from createYAMLContent()
  ▼
Web Worker (typeset-worker.js)
  1. Lua 5.1 + lyaml (lua.wasm) runs charsheet.lua -wasm   YAML → sheet.tex
  2. engine choice, as in bin/charsheet: any byte ≥ 0x80 → XeTeX, else pdfTeX
  3. BusyTeX (busytex.wasm):  pdftex                       sheet.tex → sheet.pdf
                          or  xetex -no-pdf, xdvipdfmx     sheet.tex → .xdv → .pdf
  │  PDF Blob, or the console output of each program run
  ▼
new tab, opened during the click so that pop-up blockers allow it; a PDF
shows at typesetting/pdf/NAME.pdf, which the service worker pdf-server.js
serves from the browser's cache with the headers a server would send,
so that the browser shows it and saves it as NAME.pdf.  Otherwise the
form shows a page (failurePage) that explains which program failed,
with TeX's error in color.
```

Each run gets a fresh Wasm instance, so it starts from a clean address
space, and the instance's in-memory file system (Emscripten's MEMFS)
receives the files it needs:

| Path | Contents |
|---|---|
| `/charsheet/bin/charsheet` | `charsheet.lua`: a copy of `bin/charsheet` |
| `/charsheet/lib/lua/` | the Lua modules `bin/charsheet` uses, where it looks for them |
| `/usr/local/share/lua/5.1/lyaml/` | lyaml's Lua modules, built into `lua.wasm` |
| `/charsheet/templates/` | layouts, `charsheet.sty`, `charsheet-packages.sty`, `articlesize.sty`, images |
| `/texmf/` | the TeX Live files that sheets read, `texmf.cnf`, a small `pdftex.map`, `fonts.conf` |
| `/formats/` | the format for the chosen engine |
| `/work/` | `sheet.yaml`, `sheet.tex`, and outputs |

## What loads when

The page starts the worker as it loads, and the worker fetches, in
parallel, everything but the pdfTeX format and the extra fonts:

| File | Compressed | Loaded |
|---|---|---|
| `busytex.wasm` | 1.9 MB | at page load |
| `charsheet-xetex.fmt` | 3.6 MB | at page load |
| `core.tar` | 2.7 MB | at page load |
| `lua.wasm`, `lua.js`, `busytex.js`, `charsheet.lua` | 0.2 MB | at page load |
| `charsheet-pdftex.fmt` | 3.4 MB | when an ASCII sheet first needs it |
| `extras.tar` | 3.6 MB | when TeX fails for want of a font; the run is then retried |

Every file is served gzipped, so it downloads compressed from any
server, and the worker gunzips it unless the server has.  The served
names include a hash of the contents, as listed in `manifest.json`,
which the worker rechecks with the server whenever it starts: browsers
may cache files indefinitely, engines and formats from different builds
never meet, and returning visitors download only files that changed.
The worker compiles Wasm as it downloads, whatever Content-Type the
server sends.  Once loaded, files serve every later
sheet.  A sheet then takes about 0.2 to 1.3 s, median 0.7 s, in Chrome
and Firefox.

## Pieces

**Templates.**  The layouts share a preamble, `charsheet-packages.sty`,
which loads packages only and so can live in a format.  Each layout
loads it, marks the end of the shared preamble with `\csname
endofdump\endcsname` (`./configure` recognizes layouts by that line),
and sets its type size with `\articlesize`
from `articlesize.sty`, which reproduces the article class's size
option after the class.  `DOCUMENT FONT` rewrites that `\articlesize`
argument.  booktabs (which measures in em as it loads) and fontspec
(which loads OpenType fonts as it loads) are loaded by `charsheet.sty`.

**Formats.**  `build-formats` builds, for each engine, a LaTeX kernel
format with English hyphenation only (`texmf/.../language.dat`) and on
top of it a `mylatexformat` format from `charsheet-format.tex`, which
holds a layout's preamble up to `\endofdump`.  A format must be built by
the engine build that loads it.

**TeX files.**  `texlive-files` runs the native pipeline under strace
and lists the TeX Live files read while building formats
(`texlive/formats.files`), while typesetting the baseline sheets
(`texlive/sheets.files`), and the rest of the font families those
sheets use (`texlive/extras.files`).  `baseline/markup.yaml` exercises
the markup that sheets may use, so that its fonts are traced.
`refresh-texlive-snapshot` copies the listed files from the native TeX
Live into the external assets (`INSTALL.md`), and `build-texmf`
assembles a tree from that snapshot.

**Engines.**  `build-busytex` builds BusyTeX (TeX Live 2023) with only
pdfTeX, XeTeX, xdvipdfmx, and kpsewhich, and with only the ICU data in
`icu-data.keep`.  `build-lua` builds Lua 5.1.5 with libyaml and lyaml, its
C module and its Lua modules, built in.  `charsheet -wasm` runs no
other programs and writes TeX only.

**Typesetting files.**  `build-typesetting` fills `docs/typesetting`
with the worker, the compressed engines, formats, and TeX files under
hashed names, `manifest.json`, `web/pdf-server.js`, and
`web/selftest.html`.  Rebuilding from the same sources makes the same
files, in any checkout.

## Building

`INSTALL.md` gives the prerequisites and what to do when a build fails.
`make in-browser` runs these steps as needed, and `make deploy-local`
copies `docs/`, the form and its typesetting files among it, to the
directory that `./configure` chose, to try them:

```
in-browser/fetch-external-assets              # when in-browser/external-assets changes
in-browser/build-busytex                      # first time about 30 minutes
in-browser/build-lua
cp bin/charsheet in-browser/build/lua/charsheet.lua
cp -r lib/lua/. in-browser/build/lua/modules/    # in the private repository, lib/copy-lua-modules
in-browser/build-texmf in-browser/texlive/*.files
BUSYTEX=$PWD/in-browser/build/engines/busytex-slim TEXMFTREE=$PWD/in-browser/build/texmf \
  PDFTEX=$PWD/in-browser/wasm-bin/pdftex XETEX=$PWD/in-browser/wasm-bin/xetex \
  in-browser/build-formats -d in-browser/build/fmt-busytex
in-browser/build-typesetting -d docs/typesetting
```

`build-formats` and `build-typesetting` take the layouts from `LAYOUTS`,
which `./configure` writes to `config.mk` and `make` exports; run by
hand, they read `config.mk` themselves.

`in-browser/wasm-bin` holds links to `busytex` named for the programs it
runs.  When the templates need other TeX Live files, or TeX Live
changes, regenerate `in-browser/texlive/*.files` and refresh the
snapshot (`INSTALL.md`).

The page needs WebAssembly, Web Workers, and `DecompressionStream`
(Chrome 80, Firefox 113, Safari 16.4).

## The baseline sheets

The baseline sheets, listed in `baseline/cases`, determine which TeX
Live files go into the snapshot, and so into the browser:
`texlive-files` traces native TeX as it typesets them.  A file that a
sheet needs reaches the browser only if typesetting some baseline sheet
reads it.  So the cases cover both engines (pdfTeX for ASCII sheets,
XeTeX otherwise) in every layout, the type sizes, color and no color,
magic on a page of its own, and, through `baseline/markup.yaml`, the
fonts that markup in a sheet's text can select.

Each line of `baseline/cases` gives a case's name, a layout (or `-` for
the sheet's own), and a command that writes the sheet's YAML; the
comment at the top of the file explains the format.  A new layout needs
two cases, one for each engine: copy the `mario-ascii` (pdfTeX) and
`mario` (XeTeX) lines, give each copy a new name, and replace its `-`
with the new layout's name.

## Testing

`make test-in-browser` runs `compare-charsheets` on the repository's
YAML files, then `record-baseline` on `baseline/cases`, `browser-test`
in the browser that `./configure` found on the same YAML, and `compare-pdfs` on the two sets of PDFs.
Each step works on several files at once: the shell scripts with GNU
parallel, `browser-test` with four workers, typesetting each sheet once.

| Script | Checks |
|---|---|
| `compare-charsheets` | `bin/charsheet -wasm` natively and in the WebAssembly Lua make the same TeX and messages |
| `record-baseline` | typesets `baseline/cases` natively, optionally with formats, and times it |
| `compare-pdfs` | PDFs alike: same bytes (ignoring `/ID`), else same pixels |
| `busytex`, `wasm-charsheet` | run the Wasm builds under Node as native commands, so the scripts above can drive them |
| `browser-test` | typesets YAML files in headless Chrome, Chromium, or Firefox (`../lib/headless.cjs`, `web/selftest.html`, from a URL or from the typesetting files, which it serves itself) and times first, warm, and reloaded runs; `-1` typesets each file once, and `-j` runs several workers |

Timings come from one job at a time: `record-baseline` without `-j`,
and `browser-test` without `-1` or `-j`.

`baseline/timings.tsv` times native TeX Live; `baseline/browser-timings.tsv`
times Chrome and Firefox with files from a local web server, and
`baseline/live-timings.tsv` with files from dnd-character-sheets.github.io.

All baseline sheets, the markup sheets, and private sheets kept out of
the repository render identically to native TeX Live in Node, Chrome,
and Firefox.

## Limitations

- The engines are TeX Live 2023; the TeX files are TeX Live 2025.
- With the reduced ICU data, `\XeTeXlinebreaklocale` breaks CJK and
  Southeast Asian text by rule rather than by dictionary, and
  `\XeTeXinputencoding` knows only UTF-8, UTF-16, and Mac Roman.
- A sheet whose fonts are in neither `core.tar` nor `extras.tar` fails (see "Adding fonts" in `INSTALL.md`).
- The first sheet waits for about 8.4 MB to download.
- Assets are cached only by the browser's HTTP cache; offline use and
  cache invalidation across versions are not yet provided.
