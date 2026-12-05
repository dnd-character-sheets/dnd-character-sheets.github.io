---
title: Running character-sheet software on the command line
---

These instructions let you run `charsheet`
on your own machine, turning a character's YAML into a PDF without
using a web browser.
You can also run the `gmsheet` and `gmspells` scripts, which prepare
useful summaries for a Game Master to use at the table.

## Dependencies

The character-sheet software requires the following dependencies:

  - The TeX Live distribution from 2025.  Later distributions may work,
    but new TeX Live distributions often introduce incompatibilities.

    A full or nearly-full TeX Live install covers the packages the
    templates need.
  - TeX Gyre fonts
  - Lua version 5.1 or 5.2.
  - The `lyaml` Lua binding for YAML parsing
  - Possibly `luarocks`, to install `lyaml`, plus a C compiler

TeX Live and Lua should both be easy to install with your
distribution's package manager.
On Debian/Ubuntu, the following should suffice:

```sh
sudo apt install \
    texlive-latex-base texlive-latex-recommended \
    texlive-latex-extra texlive-base texlive-pictures \
    texlive-plain-generic texlive-xetex \
    fonts-texgyre \
    lua5.1
```

If you're lucky the `lyaml` binding can also be installed using your
package manager:

```sh
sudo apt install lua-yaml
```

If that fails, you'll need a YAML development library, LuaRocks, and a C compiler.
Then you'll need to use LuaRocks to install `lyaml`:

```sh
sudo apt install libyaml-dev luarocks gcc
sudo luarocks --lua-version=5.1 install lyaml
```

## Check out the repository

```sh
git clone https://github.com/dnd-character-sheets/dnd-character-sheets.github.io.git charsheets
cd charsheets
```

## Plan for commands and configure the system

The repository includes a `configure` script that checks for the necessary
dependencies.
This script demands to be told how you plan to make the
`charsheet`, `gmsheet`, and
`gmspells` commands available to be run.
You have two options:

  - Put the installation directory's `bin` on your `$PATH`.  For
    example, if you checked out the repository into local directory
    `~/downloads/charsheets`, you would put the following line in your
    [shell's startup file](https://docs.nersc.gov/environment/shell_startup/):

    ```sh
    export PATH="$HOME/downloads/charsheets/bin:$PATH"
    ```

    If you exercise this option, run `./configure -no-install`.

  - Have the `configure` script create symbolic links in a directory
    that is already on your `$PATH`, perhaps `~/bin`.
    To exercise this option, run `./configure -install-dir ~/bin`.
    You won't need to change your shell's startup file.

If you're not sure which option you want, run `./configure` with no
options and it will suggest something.

When you run the `./configure` script, it 
checks for the dependencies above, including the LaTeX
packages actually used in the templates.  It prints what it's
checking, and if something is missing it tells you what to install.

Unless you are planning to create a web site of your own or to run the test suite,
**you do not need to run `make`**.  Which is good, because `make` may
take half an hour or more.

## Make sure it works

As a test, run

```sh
charsheet -q -o /tmp/mario.pdf yaml/mario.yaml
```

This command should produce a one-page PDF at `/tmp/mario.pdf` with no error
output.

If `charsheet` complains about a missing Lua module or can't find
`charsheet.sty`, run `./configure` again with the options you chose;
it should tell you what is missing.


## Creating game-master sheets

When invoked as `gmspells` or `gmsheet`, the main script produces
pages of summary information.  The arguments should include YAML files
for each of the characters in your party, as in these examples:

```sh
gmspells -o /tmp/spells.pdf yaml/king-barbarian.yaml yaml/king-cleric.yaml yaml/king-wizard.yaml yaml/king-rogue.yaml
gmsheet -o /tmp/sheet.pdf yaml/king-barbarian.yaml yaml/king-cleric.yaml yaml/king-wizard.yaml yaml/king-rogue.yaml
```

## If you want to extend or rebuild the system

The repository includes a `Makefile` that can build what's needed to
host a web site.  It can also rebuild the site after a change or
extension.  But there are many more dependencies: Emscripten 3.1.69,
gcc, g++, cmake, ImageMagick, gperf, make, Pandoc, perl, python3,
Node.js, wget, curl, pigz, and rsync.  On Debian:

```sh
sudo apt install make pandoc imagemagick rsync emscripten \
     gcc g++ cmake gperf perl python3 nodejs wget curl pigz
```



## If you want to make your own web site

The web site includes a version of TeX Live compiled for the web browser, plus all the
material in the `templates` directory.
If you want to make your own, perhaps to include new layouts,
you'll need to run `./configure` with the `-in-browser` option.
The script will check for additional dependencies and will get you
set up to run `make`, which builds the site.
*The build may take half an hour or more.*
Once the site is built, you can try `make deploy-local` to put it
where it can be served to the Web.
(The default is `~/public_html/dnd-character-sheets`, which can be
changed by passing `-local-deploy-to DIRECTORY` to `./configure`.)

For details, see `in-browser/INSTALL.md`.


## If you want to run the tests

You'll need more dependencies:
GNU Make, GNU parallel, yamllint, ksh, Lua 5.2, Poppler (pdfinfo,
pdftoppm), ImageMagick, Node.js, and Chrome, Chromium or Firefox.
You will need to rerun `./configure`, adding the `-with-tests` option.
The `configure` script will then check for missing dependencies.

## If you want to extend the system

If you want to change an existing layout or make a new one, or fix a
bug, you will find guidelines in file
[`DEVELOPERS.md`](DEVELOPERS.md).
