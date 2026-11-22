# Building the browser typesetter

The web form typesets character sheets in the browser, using files it
loads from `typesetter/` beside it: `bin/charsheet` and TeX compiled to
WebAssembly, the formats, and the TeX Live files that sheets read
(see `README.md` in this directory).  The public repository includes a
built typesetter in `docs/typesetter`.  Build one yourself after
changing `bin/charsheet`, the templates, or anything in `browser/`.

## Prerequisites

Besides what `bin/charsheet` needs (see `INSTALL.md` at the top of the
repository), building the typesetter needs these commands:

| Command | Debian package | Used for |
|---|---|---|
| `mk` | none; from [plan9port](https://9fans.github.io/plan9port/) | running the build (`mkfile`) |
| `emcc` | `emscripten` | compiling TeX and Lua to WebAssembly (see "Emscripten versions") |
| `gcc`, `g++`, GNU `make`, `cmake`, `gperf`, `perl`, `python3` | same names | building BusyTeX, which first builds some TeX Live tools natively |
| `node` | `nodejs` | running the WebAssembly TeX to build the formats |
| `git`, `wget`, `curl` | same names | downloads (see "What the build downloads") |
| `pigz` | `pigz` | compressing the typesetter's files |

On Debian or Ubuntu:

    sudo apt install emscripten gcc g++ make cmake gperf perl python3 nodejs git wget curl pigz

`./configure` checks for all of them but `mk`.  If you don't want the
typesetter, run `./configure -no-browser` instead; it skips these
checks, and `mk all` then leaves out the typesetter.

## Building

    ./configure
    browser/fetch-external-assets
    mk typesetter

`browser/fetch-external-assets` checks out the external assets (see
"Updating the external assets") in `browser/build/external-assets`;
`./configure` tells you when to run it.  `mk typesetter` writes the
typesetter to `browser/build/typesetter`.  To try it, serve that
directory as `typesetter/` beside the form, `docs/index.html`;
`mk bundle` copies both into `~/www`.

## What the build downloads

| What | From | By |
|---|---|---|
| the external assets: Lua 5.1.5, lyaml 6.2.9, and the TeX Live snapshot | github.com | `browser/fetch-external-assets` |
| BusyTeX | github.com | `browser/build-busytex` |
| TeX Live 2023 source (108 MB) and expat | github.com | BusyTeX's Makefile |
| fontconfig | www.freedesktop.org | BusyTeX's Makefile |
| libyaml 0.2.5 | github.com | `browser/build-lua` |

A first build therefore needs github.com and www.freedesktop.org.  Later
builds download nothing unless `browser/external-assets` or a version in
a build script changes.

## Time and disk space

The first build of BusyTeX takes about half an hour on an 8-core
machine and leaves 1.3 GB in `browser/build/src/busytex`.  mk rebuilds
BusyTeX only when `browser/build-busytex` or `browser/icu-data.keep`
changes.  Everything else (Lua, the TeX tree, the formats, and the
typesetter's files) takes under a minute.  Delete `browser/build` to
start over.

## When something goes wrong

The build scripts write their progress and errors to standard error;
`mk typesetter 2>&1 | tee build.log` keeps a copy.

### A download fails

Check that github.com and www.freedesktop.org are reachable, then run
`mk typesetter` again.  If BusyTeX's Makefile fails while unpacking a
tarball, the download was cut short and the Makefile will not fetch it
again: delete the tarball from `browser/build/src/busytex/source` first.
If `browser/build-lua` reports that libyaml's tarball has the wrong
SHA-256, the file on GitHub has changed; the build refuses to use it.

### BusyTeX fails to build

BusyTeX compiles TeX Live 2023, whose C predates errors that newer
compilers raise; `browser/build-busytex` turns the errors that GCC 14
and Clang 16 raise into warnings.  A newer compiler, native or
Emscripten's, may raise others.  Look for the first `error:` in the
log, and see "Emscripten versions".

### A format fails to build

`browser/build/fmt-busytex/NAME.log` holds TeX's log for format NAME.
The usual cause is a template that now needs a TeX Live file that the
snapshot lacks; `browser/build-texmf` names such files as it assembles
the TeX tree.  See "Refreshing the TeX Live snapshot".

### Emscripten versions

The typesetter is built and tested with Emscripten 3.1.69, the version
in Debian 13; later 3.1 releases should also work, and `./configure`
warns about any other version.  If yours fails, install 3.1.69 with
emsdk:

    git clone https://github.com/emscripten-core/emsdk
    cd emsdk && ./emsdk install 3.1.69 && ./emsdk activate 3.1.69
    source ./emsdk_env.sh

### When browser and native PDFs differ

The typesetter reads TeX Live files from the snapshot in the external
assets; `bin/charsheet` reads your installed TeX Live.  Where the two
differ, which `./configure` reports, a PDF from the web form can differ
from one that `bin/charsheet` makes from the same YAML.  The public
site's typesetter is built from the snapshot, so its PDFs do not depend
on the TeX Live of whoever built it.  To make your typesetter match
your TeX Live instead, refresh the snapshot.

## Updating the external assets

The external assets are files the build needs that it does not
download from elsewhere: Lua, lyaml, and a snapshot of TeX Live.  They
live in the repository github.com/dnd-character-sheets/external-assets,
and `browser/external-assets` names the commit of it to build with.
Because the commit determines every file, the build always gets exactly
the files that commit holds.  To change them:

1. In `browser/build/external-assets`, a clone of that repository,
   `git switch main`, change the files, update `README.md`, commit, and
   push (pushing needs write access to the repository).
2. Put the new commit, from `git -C browser/build/external-assets rev-parse HEAD`,
   in `browser/external-assets`, and commit it here.
3. Run `mk typesetter`, and test the result (see "Testing" in
   `README.md` in this directory).

Any checkout's `mk typesetter` fetches the new commit once it has the
changed `browser/external-assets`.

## Adding fonts

The typesetter holds the fonts that the baseline sheets use, with the
rest of their families: those that typesetting `browser/baseline/cases`
opens, including `browser/baseline/markup.yaml`, which exercises the
markup that sheets may use.  A sheet that uses another font fails in
the browser, and the web form's error page links here.  To add a font,
add text that uses it to `browser/baseline/markup.yaml`, then refresh
the TeX Live snapshot and rebuild.

## Refreshing the TeX Live snapshot

The snapshot holds the TeX Live files named in `browser/texlive/*.files`,
plus `texmf.cnf` and `pdftex.map`.  Refresh it when the templates need
TeX Live files it lacks, or to move to a newer TeX Live:

1. `mk texlive-lists`, which traces native TeX building the formats and
   typesetting the baseline sheets (it needs `strace`), and commit any
   changes to `browser/texlive/*.files`.
2. `git -C browser/build/external-assets switch main`, then
   `browser/refresh-texlive-snapshot`, which copies the files from your
   TeX Live.
3. Continue with step 1 of "Updating the external assets": review the
   changes with `git diff --stat`, commit, push, and so on.

The engines are TeX Live 2023.  A LaTeX much newer than that may
refuse to run on them, which shows up when the formats are built.
