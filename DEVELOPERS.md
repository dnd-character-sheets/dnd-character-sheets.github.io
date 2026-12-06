---
title: Info for Character-Sheet Developers
---

# Extending or improving the character-sheet tools

## How to add a new layout on the command line

To add or change a layout, all you need to do is add a `.tex` file to the `templates` directory.  For example, if I want to add a layout called `2page`, I write a file `templates/2page.tex`, then I run

    charsheet -layout 2page ...

You will also want to add the new layout to the `LAYOUT` entry in `YAML.md`.

To test the new layout, try `lib/build-layout-samples 2page`.
The script should put sample PDFs in directory `samples`.

I don't yet have any guidance for creating a new layout;
when I build the existing layouts I was feeling my way,
and the existing code is a mess.
Maybe copy an existing layout, study [TikZ](https://tikz.dev), and wish yourself luck?


## How to add a new layout to the web form

Because a new layout needs to be precompiled into the browser's
assets, adding one is a bit involved.

   - The layout must start with the same preamble that is used in
     `templates/caster.tex`, through `\csname endofdump\endcsname`.
   - In `www/character-form.html`, look for the `div` with ID
     `sheet-options` and add a radiobutton.
   - In `www/character-form.html`, look for "`Version:`", and bump the
     version to the next letter of the alphabet.
   - Rerun `./configure -in-browser`; this step will add the new layout to the
     list in `config.mk`.
   - Add at least two new lines to `in-browser/baseline/cases`.  Each
     new line should typeset a character sheet using your new layout:
     one with XeTeX and one with pdfTeX.  Adding your layout to the
     baseline ensures that the compiled browser assets include any
     LaTeX packages your layout needs.

     I recommend copying and editing the lines for `mario-ascii` and `mario`.
   - Run `make in-browser`.
   - Run `make test-in-browser`.
   - If `make test-in-browser` fails, the problem may be that your
     new layout uses a package or font that is not already in the
     external-assets bundle. If so, [open an issue on GitHub](https://github.com/dnd-character-sheets/dnd-character-sheets.github.io/issues).

<!--Note: make in-browser rebuilds the typesetting files whenever charsheet.sty, a layout or an image changes.-->

For details, consult `in-browser/README.md`.

## Guide to the repository

----------------------   --------------------------------------------------------
bin                      scripts: charsheet, with gmsheet & gmspells links
configure                configuration script
docs                     directory that serves github pages
in-browser               code to make charsheet and LaTeX run in the browser
lib                      scripts used to build the site and run tests
lib/lua                  Lua modules used in scripts
Makefile                 used to build the web site or run tests
samples                  example character sheets built by samples.mk
samples.mk               used to build example character sheets
templates                *.tex layouts, *.sty packages, plus images
testing                  the tests that `make test-all` runs (AI-generated)
www                      The web form's source and its `js-yaml`
yaml                     Sample character sheets and other YAML data
----------------------   --------------------------------------------------------

## Expectations of the code

The following properties ought to hold, regardless of changes:

  - `YAML.md`, `templates/charsheet.sty`, and `bin/charsheet` (`sheet_validation` text) all agree on the set of YAML keys that are supported and the type of each key.

  - Uploading and then downloading YAML preserves all the fields, even those that are unknown or undocumented.  Exception: if `CLASS` or `LAYOUT` are invalid, those fields are not preserved.

  - Any well-formed YAML produces a PDF.
  
  - System changes update the version field in the web form (alphabetical vegetables).

  - Tests pass (`make test-all`).

