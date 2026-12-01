# How to add a new layout

- To the templates dir (nothing else required?)
- To the web form

# things that are here

----------------------   --------------------------------------------------------
bin                      scripts: charsheet, gmsheet, gmspells
configure                configuration script
docs                     directory that serves github pages
exported                 ??? why is this here
in-browser               code to make charsheet and LaTeX run in the browser
lib                      various scripts used to build the site
private.mk               used to deploy to github pages
samples                  used to hold example character sheets
samples.mk               used to build example character sheets
templates                *.tex layouts, *.sty packages, plus images
testing                  AI-generated test code
www                      Template www/character-form.html (site root)
yaml                     Sample character sheets and other YAML data





Not the external assets. What changes with charsheet.sty is the typesetting files. Here's the difference:

- The typesetting files (docs/typesetting) hold the layouts, charsheet.sty, the formats and the TeX tree. make in-browser rebuilds them whenever charsheet.sty, a layout or an image changes. The dry run above shows a change to charsheet.sty rebuilding just the formats and the typesetting files. They go public through mk deploy-github, and nothing gets pushed to the external-assets repository.
- The external assets are the Lua and lyaml tarballs and the TeX Live snapshot, in the dnd-character-sheets/external-assets repository. They change only in three cases:
  - you upgrade Lua or lyaml;
  - you move to a newer TeX Live;
  - the templates start using TeX Live files the snapshot doesn't have, such as a new package or font.

  Only then do you push to that repository and update the commit named in in-browser/external-assets.

There is one connection between the two. If an edit to charsheet.sty loads a package it didn't use before, the typesetting files will lack that package's files. Then you need the steps in "Refreshing the TeX Live snapshot" in in-browser/INSTALL.md: rerun the texlive-files loop, refresh the snapshot, push it, and update the pinned commit.

make test-in-browser would catch the omission. The baseline sheets would fail to typeset in the browser, because the package isn't there. It's a good check to run after any edit to charsheet.sty.
