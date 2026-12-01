# Building the in-browser typesetting

The web form typesets character sheets in the browser.  It loads what it
needs from `typesetting/` beside it, the *typesetting files*:

- `typeset-worker.js`, the Web Worker that runs charsheet and TeX;
- BusyTeX, TeX compiled to WebAssembly;
- Lua, with lyaml, compiled to WebAssembly, and `bin/charsheet` with its
  Lua modules;
- the pdfTeX and XeTeX formats;
- the layouts, styles, and images from `templates/`, and the TeX Live
  files that sheets read;
- `pdf-server.js`, the service worker that serves each PDF under its
  name.

`make in-browser` builds them into `docs/typesetting`, the files of
GitHub Pages, and `README.md` in this directory explains how they work.
The public repository includes them, built.  Build them yourself after
changing `bin/charsheet`, the templates, or anything in `in-browser/`.

## Prerequisites

Besides what `bin/charsheet` needs (see `INSTALL.md` at the top of the
repository), building the typesetting files needs these commands:

| Command | Debian package | Used for |
|---|---|---|
| GNU `make` | `make` | running the build (`Makefile`); BusyTeX's build too |
| `emcc` | `emscripten` | compiling TeX and Lua to WebAssembly (see "Emscripten versions") |
| `gcc`, `g++`, `cmake`, `gperf`, `perl`, `python3` | same names | building BusyTeX, which first builds some TeX Live tools natively |
| `node` | `nodejs` | running the WebAssembly TeX to build the formats |
| `git`, `wget`, `curl` | same names | downloads (see "What the build downloads") |
| `pigz` | `pigz` | compressing the typesetting files |

On Debian or Ubuntu:

    sudo apt install make emscripten gcc g++ cmake gperf perl python3 nodejs git wget curl pigz

`./configure -in-browser` checks for all of them.  Without `-in-browser`,
`./configure` skips these checks, and `make all` leaves the typesetting
files alone.
`make test-in-browser` also needs Chrome, Chromium, or Firefox; `./configure` finds one.

## Building

    in-browser/fetch-external-assets
    ./configure -in-browser -no-install     # or -install-dir DIR; see INSTALL.md
    make in-browser

`in-browser/fetch-external-assets` checks out the external assets (see
"Updating the external assets") in `in-browser/build/external-assets`,
and `./configure -in-browser` checks that it has.  `make in-browser` writes the
typesetting files to `docs/typesetting`.  To try them, `make
deploy-local` copies `docs/` to the directory that `./configure` chose
(`-local-deploy-to DIR`, by default `~/public_html/dnd-character-sheets`),
which a web server must serve: browsers will not run the typesetting
files from a `file://` page.  `make test-in-browser` checks charsheet
and TeX in WebAssembly against native ones.

## What the build downloads

| What | From | By |
|---|---|---|
| the external assets: Lua 5.1.5, lyaml 6.2.9, and the TeX Live snapshot | github.com | `in-browser/fetch-external-assets` |
| BusyTeX | github.com | `in-browser/build-busytex` |
| TeX Live 2023 source (108 MB) and expat | github.com | BusyTeX's Makefile |
| fontconfig | www.freedesktop.org | BusyTeX's Makefile |
| libyaml 0.2.5 | github.com | `in-browser/build-lua` |

A first build therefore needs github.com and www.freedesktop.org.  Later
builds download nothing unless `in-browser/external-assets` or a version in
a build script changes.

## Time and disk space

The first build of BusyTeX takes about half an hour on an 8-core
machine and leaves 1.3 GB in `in-browser/build/src/busytex`.  make
rebuilds BusyTeX only when `in-browser/build-busytex` or
`in-browser/icu-data.keep` changes.  Everything else (Lua, the TeX tree,
the formats, and the typesetting files) takes under a minute.
`make clean` removes everything but BusyTeX and the external assets;
`make distclean` removes all of `in-browser/build`, and `config.mk`.

## When something goes wrong

The build scripts write their progress and errors to standard error;
`make in-browser 2>&1 | tee build.log` keeps a copy.

### A download fails

Check that github.com and www.freedesktop.org are reachable, then run
`make in-browser` again.  If BusyTeX's Makefile fails while unpacking a
tarball, the download was cut short and the Makefile will not fetch it
again: delete the tarball from `in-browser/build/src/busytex/source` first.
If `in-browser/build-lua` reports that libyaml's tarball has the wrong
SHA-256, the file on GitHub has changed; the build refuses to use it.

### BusyTeX fails to build

BusyTeX compiles TeX Live 2023, whose C predates errors that newer
compilers raise; `in-browser/build-busytex` turns the errors that GCC 14
and Clang 16 raise into warnings.  A newer compiler, native or
Emscripten's, may raise others.  Look for the first `error:` in the
log, and see "Emscripten versions".

### A format fails to build

`in-browser/build/fmt-busytex/NAME.log` holds TeX's log for format NAME.
The usual cause is a template that now needs a TeX Live file that the
snapshot lacks; `in-browser/build-texmf` names such files as it assembles
the TeX tree.  See "Refreshing the TeX Live snapshot".

### Emscripten versions

The typesetting files are built and tested with Emscripten 3.1.69, the
version in Debian 13; later 3.1 releases should also work, and
`./configure -in-browser` warns about any other version.  If yours fails, install
3.1.69 with emsdk:

    git clone https://github.com/emscripten-core/emsdk
    cd emsdk && ./emsdk install 3.1.69 && ./emsdk activate 3.1.69
    source ./emsdk_env.sh

### When browser and native PDFs differ

The typesetting files hold TeX Live files from the snapshot in the
external assets; `bin/charsheet` reads your installed TeX Live.  Where
the two differ, which `./configure -in-browser` reports, a PDF from the web form can
differ from one that `bin/charsheet` makes from the same YAML.  The
public site's typesetting files are built from the snapshot, so its PDFs
do not depend on the TeX Live of whoever built them.  To make your
typesetting files match your TeX Live instead, refresh the snapshot.

## Updating the external assets

The external assets are files the build needs that it does not
download from elsewhere: Lua, lyaml, and a snapshot of TeX Live.  They
live in the repository github.com/dnd-character-sheets/external-assets,
and `in-browser/external-assets` names the commit of it to build with.
Because the commit determines every file, the build always gets exactly
the files that commit holds.  To change them:

1. In `in-browser/build/external-assets`, a clone of that repository,
   `git switch main`, change the files, update `README.md`, commit, and
   push (pushing needs write access to the repository).
2. Put the new commit, from `git -C in-browser/build/external-assets rev-parse HEAD`,
   in `in-browser/external-assets`, and commit it here.
3. Run `make in-browser` and `make test-in-browser`.

Any checkout's `make in-browser` fetches the new commit once it has the
changed `in-browser/external-assets`.

## Adding fonts

The typesetting files hold the fonts that the baseline sheets use, with
the rest of their families: those that typesetting
`in-browser/baseline/cases` opens, including
`in-browser/baseline/markup.yaml`, which exercises the markup that
sheets may use.  A sheet that uses another font fails in the browser,
and the web form's error page links here.  To add a font, add text that
uses it to `in-browser/baseline/markup.yaml`, then refresh the TeX Live
snapshot and rebuild.

## Refreshing the TeX Live snapshot

The snapshot holds the TeX Live files named in `in-browser/texlive/*.files`,
plus `texmf.cnf` and `pdftex.map`.  Refresh it when the templates need
TeX Live files it lacks, or to move to a newer TeX Live:

1. List the files, by tracing native TeX as it builds the formats and
   typesets the baseline sheets (this needs `strace`), and commit any
   changes to the lists:

       for s in formats sheets extras; do
         in-browser/texlive-files -o in-browser/texlive/$s.files $s
       done

2. `git -C in-browser/build/external-assets switch main`, then
   `in-browser/refresh-texlive-snapshot`, which copies the files from your
   TeX Live.
3. Continue with step 1 of "Updating the external assets": review the
   changes with `git diff --stat`, commit, push, and so on.

The engines are TeX Live 2023.  A LaTeX much newer than that may
refuse to run on them, which shows up when the formats are built.
