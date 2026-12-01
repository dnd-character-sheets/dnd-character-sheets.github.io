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

  - Lua version 5.1 or 5.2.
  - `luarocks`, to install `lyaml`
  - The `lyaml` Lua binding for YAML parsing
  - The TeX Live distribution from 2025.  Later distributions may work,
    but new TeX Live distributions often introduce incompatibilities.

    A full or nearly-full TeXLive install covers the packages the
    templates need.
  - TeX Gyre fonts

Lua, `luarocks`, and TeXLive should all be easy to install with your
distribution's package manager.
On Debian/Ubuntu, the following should suffice:

```sh
sudo apt install lua5.1 luarocks \
    texlive-latex-base texlive-latex-recommended \
    texlive-latex-extra texlive-base texlive-pictures \
    texlive-plain-generic texlive-xetex \
    fonts-texgyre \
    libyaml-dev
luarocks --local --lua-version=5.1 install lyaml
```

## Check out the repository

```sh
git clone https://github.com/dnd-character-sheets/dnd-character-sheets.github.io.git charsheets
cd charsheets
```

## Plan for commands and configure the system

The repo includes a `configure` script that checks for the necessary
dependencies.
This script demands to be told how you plan to make the
`charsheet`, `gmsheet`, and
`gmspells` commands available to be run.
You have two options:

  - Put the installation directory's `bin` on your `$PATH`, as in

    ```sh
    export PATH="$(pwd)/bin:$PATH"
    ```

    To exercise this option, run `./configure -no-install`, and change
    the `$PATH` yourself in your shell's startup file.

  - Have the `configure` script create symbolic links in a directory
    that is already on your `$PATH`, perhaps `~/bin`.
    To exercise this option, run `./configure -install-dir ~/bin`.

Before installing anything, the `configure`
script checks for the dependencies above, including the LaTeX
packages actually used in the templates.  It prints what it's
checking, and if something is missing it tells you what to install.

## Verify

As a test, run

```sh
charsheet -o /tmp/mario.pdf yaml/mario.yaml
```

This command should produce a one-page PDF at `/tmp/mario.pdf` with no error
output.
(LaTeX will emit a tremendous amount of noise; ignore it.)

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

## If you want to make your own web site

The web site includes a compiled version of TeX Live, plus all the
material in the `templates` directory.
If you want to make your own, perhaps to include new layouts,
you'll need to run `./configure` with the `-in-browser` option.
The script will check for additional dependencies and will get you
set up to run `make in-browser`, which builds the site.
For details, see `in-browser/INSTALL.md`.
