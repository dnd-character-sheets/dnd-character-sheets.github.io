# Makefile -- build, test, and deploy the D&D character sheets
#
# Run ./configure first; it writes config.mk.
#
#   all              the site, and the in-browser typesetting if configured (default)
#   site             docs/: the web form, the documentation pages, and the README's sheets
#   in-browser       docs/typesetting: charsheet and TeX for the web form (in-browser/INSTALL.md)
#   samples          sample sheets in samples/ (samples.mk)
#   deploy-local     copy docs/ to the directory that ./configure chose
#   test-quick           the QUICKSTART examples, the valid YAML files, and test-dnd-keys
#   test-dnd-keys        the keys that YAML.md, charsheet.sty, and charsheet disagree about
#   test-crashers        formcrash, and the sheets it has found that crashed
#   test-form-roundtrip  what the web form changes in YAML files it loads and saves
#   test-in-browser      charsheet and TeX in WebAssembly against native ones
#   test-all             all the tests, one after another
#   clean            remove what is quick to rebuild
#   distclean        remove everything built, BusyTeX included, and config.mk

SHELL = /bin/bash
.SHELLFLAGS = -euo pipefail -c
.ONESHELL:
.DELETE_ON_ERROR:
.SUFFIXES:
.DEFAULT_GOAL := all

include config.mk
config.mk:
	@echo 'make: run ./configure first' >&2
	exit 1

KINGS = fighter barbarian cleric paladin rogue monk wizard sorcerer
KINGYAMLS = $(KINGS:%=yaml/king-%.yaml)
SILVERKINGYAMLS = $(KINGS:%=yaml/silver-king-%.yaml)
LAYOUTS = templates/caster.tex templates/3col.tex templates/tropical.tex
STYS = templates/charsheet.sty templates/charsheet-packages.sty templates/articlesize.sty
IMAGES = templates/splash.png templates/splash-nocolor.png templates/merman.pdf

GITDOCS = index.html README.html YAML.html QUICKSTART.html CHANGELOG.html INSTALL.html \
          mario.pdf mario-preview.png gmsheet.pdf gmsheet-preview.png vendor/js-yaml-4.1.0.min.js

B = in-browser/build
TYPESETTING = docs/typesetting
TEXLISTS = in-browser/texlive/formats.files in-browser/texlive/sheets.files in-browser/texlive/extras.files
TESTOUT = testing/out

# The Lua scripts this Makefile runs find their modules first in lib/lua,
# as bin/charsheet does, and then on the path the environment gives.
LUA_LIB := $(CURDIR)/lib/lua/?.lua;$(CURDIR)/lib/lua/?/init.lua
export LUA_PATH := $(LUA_LIB);$(LUA_PATH);;
export LUA_PATH_5_2 := $(LUA_LIB);$(LUA_PATH_5_2);;

# The Lua modules that bin/charsheet uses, which the in-browser typesetting
# carries: those in lib/lua, unless a makefile that includes this one says
# otherwise.
LUA_MODULE_SOURCES ?= lib/lua $(wildcard lib/lua/*.lua lib/lua/*/*.lua)
COPY_LUA_MODULES ?= cp -r lib/lua/. $@/
lib/lua:
	@echo 'make: lib/lua is missing; it holds the Lua modules that charsheet uses' >&2
	exit 1

.PHONY: all in-browser-yes in-browser-no
all: site in-browser-$(IN_BROWSER)
in-browser-yes: in-browser
in-browser-no:

include samples.mk

#################### the site

.PHONY: site
site: $(GITDOCS:%=docs/%)

docs/index.html: yaml/mario.yaml $(KINGYAMLS) $(SILVERKINGYAMLS) lib/insert-pregen-yamls www/character-form.html
	lib/insert-pregen-yamls -html www/character-form.html -o $@ yaml/mario.yaml $(KINGYAMLS) $(SILVERKINGYAMLS)

docs/%.html: %.md
	pandoc -s -t html -c charsheet.css $< | sed -E 's/(QUICKSTART|README|YAML|INSTALL)\.md/\1.html/g' > $@

docs/%.pdf: %.pdf
	cp $< $@

docs/%.png: %.png
	cp $< $@

# JavaScript libraries that the form uses, from www/vendor
docs/vendor/%: www/vendor/%
	mkdir -p $(@D)
	cp $< $@

mario.pdf: bin/charsheet yaml/mario.yaml $(LAYOUTS) $(STYS)
	bin/charsheet -q -o $@ yaml/mario.yaml

# the README's images of sheets
PREVIEWS = mario-preview.png gmsheet-preview.png
$(PREVIEWS): %-preview.png: %.pdf
	convert -density 50 $< $@

yaml/silver-king-%.yaml: yaml/king-%.yaml lib/un3ify
	lib/un3ify $< > $@

# Generated files that are committed.  Every file in a fresh checkout has
# the time of the checkout, in no particular order, so ./configure, on its
# first run, touches these in this order to show that they are up to date.
COMMITTED = mario.pdf $(PREVIEWS) $(GITDOCS:%=docs/%)

.PHONY: touch-committed
touch-committed:
	touch -c $(COMMITTED)

.PHONY: deploy-local
deploy-local: all
	rsync -avP --delete docs/* $(LOCAL_DEPLOY_TO)/

#################### the in-browser typesetting (in-browser/README.md)

.PHONY: in-browser
in-browser: $(TYPESETTING)/typeset-worker.js

$(TYPESETTING)/typeset-worker.js: in-browser/build-typesetting $(wildcard in-browser/web/*) \
        $(B)/engines/busytex-slim/busytex.wasm $(B)/lua/lua.wasm $(B)/lua/charsheet.lua $(B)/lua/modules \
        $(B)/fmt-busytex/charsheet-xetex.fmt $(B)/texmf/web2c/texmf.cnf $(LAYOUTS) $(STYS) $(IMAGES)
	in-browser/build-typesetting -d $(TYPESETTING)

# when the external assets were last checked out
$(B)/external-assets.fetched: in-browser/external-assets
	in-browser/fetch-external-assets
	touch $@

# The first build of BusyTeX takes about half an hour.
$(B)/engines/busytex-slim/busytex.wasm: in-browser/build-busytex in-browser/icu-data.keep
	in-browser/build-busytex -d $(@D)

$(B)/lua/lua.wasm: in-browser/build-lua $(B)/external-assets.fetched
	in-browser/build-lua -d $(@D)

$(B)/lua/charsheet.lua: bin/charsheet
	mkdir -p $(@D)
	cp $< $@

# make deletes no directory after an error, so the recipe does
$(B)/lua/modules: bin/charsheet $(LUA_MODULE_SOURCES)
	rm -rf $@
	mkdir -p $@
	$(COPY_LUA_MODULES) || { rm -rf $@; exit 1; }

$(B)/texmf/web2c/texmf.cnf: in-browser/build-texmf $(TEXLISTS) $(B)/external-assets.fetched
	in-browser/build-texmf -d $(B)/texmf $(TEXLISTS)

$(B)/fmt-busytex/charsheet-xetex.fmt: in-browser/build-formats in-browser/charsheet-format.tex $(LAYOUTS) $(STYS) \
        $(B)/engines/busytex-slim/busytex.wasm $(B)/texmf/web2c/texmf.cnf
	BUSYTEX=$(CURDIR)/$(B)/engines/busytex-slim TEXMFTREE=$(CURDIR)/$(B)/texmf \
	  PDFTEX=$(CURDIR)/in-browser/wasm-bin/pdftex XETEX=$(CURDIR)/in-browser/wasm-bin/xetex \
	  in-browser/build-formats -d $(@D)

#################### tests

TESTS = test-quick test-crashers test-form-roundtrip test-in-browser
.PHONY: test-all $(TESTS) test-dnd-keys test-browser

# The tests need no X display, so nothing waits on one that has hung
test-all $(TESTS) test-dnd-keys: export DISPLAY =

# one after another: a concurrent pdflatex job corrupts formcrash's results;
# -f passes on the makefile that make was given, which make itself does not
test-all:
	for t in $(TESTS); do $(MAKE) -f $(firstword $(MAKEFILE_LIST)) $$t; done

test-quick: test-dnd-keys
	rm -rf $(TESTOUT)/quickstart
	mkdir -p $(TESTOUT)/quickstart
	lib/yaml-examples-from-md -d $(TESTOUT)/quickstart QUICKSTART.md > $(TESTOUT)/QUICKSTART.yaml
	yamllint -d '{extends: default, rules: { document-start: disable, key-duplicates: disable } }' \
	  $(TESTOUT)/QUICKSTART.yaml
	for y in $(TESTOUT)/quickstart/*.yaml; do
	  yamllint -d '{extends: default, rules: { document-start: disable } }' $$y
	  bin/charsheet -o /dev/null -s $$y
	  bin/charsheet -q -o $${y%.yaml}.pdf $$y
	done
	for y in testing/valid-yamls/*.yaml; do bin/charsheet -o /dev/null -s $$y; done

test-dnd-keys:
	testing/compare-dnd-keys

test-crashers:
	testing/formcrash
	testing/formcrash testing/crashers/*.yaml

# the browser that ./configure found, for the tests that need one
test-browser:
	@[[ $(TEST_BROWSER) != none ]] ||
	  { echo 'make: this test needs Chrome, Chromium, or Firefox; install one, then run ./configure' >&2; exit 1; }

test-form-roundtrip: test-browser docs/index.html
	testing/roundtrip-diffs $(TEST_BROWSER) yaml/*.yaml

test-in-browser: test-browser in-browser $(SILVERKINGYAMLS)
	in-browser/compare-charsheets yaml/*.yaml yaml/*/*.yaml testing/valid-yamls/*.yaml \
	  testing/crashers/*.yaml in-browser/baseline/markup.yaml
	rm -rf $(B)/test
	in-browser/record-baseline -j $$(nproc) -d $(B)/test/native in-browser/baseline/cases > /dev/null
	in-browser/browser-test -1 -j 4 $(TEST_BROWSER) $(TYPESETTING) $(B)/test/browser $(B)/test/native/*.yaml > /dev/null
	in-browser/compare-pdfs $(B)/test/native $(B)/test/browser

#################### cleaning

.PHONY: clean distclean
clean:
	rm -rf $(B)/lua $(B)/texmf $(B)/fmt-busytex $(B)/test $(S)/*.pdf $(TESTOUT)

distclean: clean
	rm -rf $(B) config.mk
