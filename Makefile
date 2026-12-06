# Makefile -- build, test, and deploy the D&D character sheets
#
# Run ./configure first; it writes config.mk.  Configured with neither
# -with-tests nor -in-browser, make does only uninstall, clean, and distclean.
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
#   test-in-browser      charsheet and TeX in WebAssembly against native ones (-in-browser)
#   test-all             all the tests, one after another (all but test-in-browser
#                        without -in-browser)
#   uninstall        remove the links that ./configure -install-dir made
#   clean            remove what is quick to rebuild
#   distclean        remove everything built, BusyTeX included, and config.mk

SHELL = /bin/bash
.SHELLFLAGS = -euo pipefail -c
.ONESHELL:
.DELETE_ON_ERROR:
.SUFFIXES:
.DEFAULT_GOAL := all

# config.mk has no rule, so that make -B, which remakes even the makefiles
# it includes, leaves it alone
ifeq ($(wildcard config.mk),)
$(error run ./configure first)
endif
include config.mk

# goals other than uninstalling and cleaning up
building := $(filter-out uninstall clean distclean,$(or $(MAKECMDGOALS),all))
ifneq ($(building),)
ifndef LAYOUTS
$(error config.mk is from an older ./configure; run ./configure again)
endif
ifeq ($(IN_BROWSER)$(WITH_TESTS),nono)
$(error this checkout is configured only to run charsheet; to build the site or run the tests, run ./configure again with -in-browser or -with-tests (see INSTALL.md))
endif
endif

# the layouts, which ./configure lists and the in-browser scripts read too
export LAYOUTS
LAYOUT_FILES = $(LAYOUTS:%=templates/%.tex)

KINGS = fighter barbarian cleric paladin rogue monk wizard sorcerer
KINGYAMLS = $(KINGS:%=yaml/king-%.yaml)
SILVERKINGYAMLS = $(KINGS:%=yaml/silver-king-%.yaml)
STYS = templates/charsheet.sty templates/charsheet-packages.sty templates/articlesize.sty
IMAGES = templates/splash.png templates/splash-nocolor.png templates/merman.pdf

GITDOCS = index.html README.html YAML.html QUICKSTART.html CHANGELOG.html INSTALL.html \
	  DEVELOPERS.html \
	  mario.pdf mario-preview.png gmsheet.pdf gmsheet-preview.png \
	  zanogh.pdf miriel.pdf \
	  vendor/js-yaml-4.1.0.min.js

B = in-browser/build
TYPESETTING = docs/typesetting
TEXLISTS = in-browser/texlive/formats.files in-browser/texlive/sheets.files in-browser/texlive/extras.files
TESTOUT = testing/out

# The Lua scripts this Makefile runs find their modules first in lib/lua,
# as bin/charsheet does, then on the path the environment gives, and last
# where luarocks puts them, even in the user's own tree (luarocks --local).
LUA_LIB := $(CURDIR)/lib/lua/?.lua;$(CURDIR)/lib/lua/?/init.lua
rocks = $(shell luarocks --lua-version=$(1) path --lr-$(2) 2>/dev/null)
export LUA_PATH := $(LUA_LIB);$(LUA_PATH);;$(call rocks,5.1,path)
export LUA_CPATH := $(LUA_CPATH);;$(call rocks,5.1,cpath)
export LUA_PATH_5_2 := $(LUA_LIB);$(LUA_PATH_5_2);;$(call rocks,5.2,path)
export LUA_CPATH_5_2 := $(LUA_CPATH_5_2);;$(call rocks,5.2,cpath)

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

MARKDOWN = markdown
# The Quick-Start Guide labels its fences with the sheet they build
# (```yaml zanogh), which GitHub-flavored Markdown accepts and pandoc's own
# Markdown takes for text
docs/QUICKSTART.html: MARKDOWN = gfm+smart

PANDOC_FILTERS =
# In the YAML reference, inline keys and KEY: value pairs are highlighted
# as YAML; the keys come from bin/charsheet
docs/YAML.html: PANDOC_FILTERS = --lua-filter=lib/inline-yaml.lua
docs/YAML.html: lib/inline-yaml.lua bin/charsheet

docs/%.html: %.md
	pandoc -s -f $(MARKDOWN) -t html $(PANDOC_FILTERS) -c charsheet.css $< | sed -E 's/(QUICKSTART|README|YAML|INSTALL|DEVELOPERS)\.md/\1.html/g' > $@

docs/%.pdf: %.pdf
	cp $< $@

docs/%.png: %.png
	cp $< $@

# JavaScript libraries that the form uses, from www/vendor
docs/vendor/%: www/vendor/%
	mkdir -p $(@D)
	cp $< $@

# The sheets that the README and the Quick-Start Guide show.  Each is dated
# by the last commit to its YAML (or now, outside git), and its /ID, which
# TeX derives from charsheet's temporary directory, is zeroed, so that a
# rebuild changes its bytes only when what it shows changes.
SHEETS = mario.pdf zanogh.pdf miriel.pdf
$(SHEETS): %.pdf: yaml/%.yaml bin/charsheet $(LAYOUT_FILES) $(STYS)
	committed=$$(git log -1 --format=%ct -- $< 2>/dev/null || true)
	SOURCE_DATE_EPOCH=$${committed:-$$(date +%s)} FORCE_SOURCE_DATE=1 bin/charsheet -q -o $@ $<
	perl -0777 -pi -e 's{(/ID\s*\[\s*<)[0-9A-Fa-f]+(>\s*<)[0-9A-Fa-f]+>}{$$1 . "0" x 32 . $$2 . "0" x 32 . ">"}ge' $@

# the README's images of sheets
PREVIEWS = mario-preview.png gmsheet-preview.png
$(PREVIEWS): %-preview.png: %.pdf
	convert -density 50 $< -define png:exclude-chunks=date,time $@

yaml/silver-king-%.yaml: yaml/king-%.yaml lib/un3ify
	lib/un3ify $< > $@

# Generated files that are committed.  Every file in a fresh checkout has
# the time of the checkout, in no particular order, so ./configure, on its
# first run, touches these in this order to show that they are up to date.
COMMITTED = $(SHEETS) $(PREVIEWS) $(GITDOCS:%=docs/%)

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
        $(B)/fmt-busytex/charsheet-xetex.fmt $(B)/texmf/web2c/texmf.cnf $(LAYOUT_FILES) $(STYS) $(IMAGES)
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

$(B)/fmt-busytex/charsheet-xetex.fmt: in-browser/build-formats in-browser/charsheet-format.tex $(LAYOUT_FILES) $(STYS) \
        $(B)/engines/busytex-slim/busytex.wasm $(B)/texmf/web2c/texmf.cnf
	BUSYTEX=$(CURDIR)/$(B)/engines/busytex-slim TEXMFTREE=$(CURDIR)/$(B)/texmf \
	  PDFTEX=$(CURDIR)/in-browser/wasm-bin/pdftex XETEX=$(CURDIR)/in-browser/wasm-bin/xetex \
	  in-browser/build-formats -d $(@D)

#################### tests

TESTS = test-quick test-crashers test-form-roundtrip test-in-browser
.PHONY: test-all $(TESTS) test-dnd-keys tests-configured in-browser-configured

# The tests need no X display, so nothing waits on one that has hung
test-all $(TESTS) test-dnd-keys: export DISPLAY =

# what ./configure must have been given
tests-configured:
	@[[ $(WITH_TESTS) == yes ]] || { echo 'make: the tests need ./configure -with-tests' >&2; exit 1; }
in-browser-configured:
	@[[ $(IN_BROWSER) == yes ]] || { echo 'make: test-in-browser needs ./configure -in-browser' >&2; exit 1; }

# one after another: a concurrent pdflatex job corrupts formcrash's results;
# -f passes on the makefile that make was given, which make itself does not
test-all: tests-configured
	for t in $(filter-out $(if $(filter yes,$(IN_BROWSER)),,test-in-browser),$(TESTS)); do
	  $(MAKE) -f $(firstword $(MAKEFILE_LIST)) $$t
	done

test-quick: tests-configured test-dnd-keys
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

test-dnd-keys: tests-configured
	testing/compare-dnd-keys

test-crashers: tests-configured
	testing/formcrash
	testing/formcrash testing/crashers/*.yaml

test-form-roundtrip: tests-configured docs/index.html
	testing/roundtrip-diffs $(TEST_BROWSER) yaml/*.yaml

# Without -in-browser, the guards are its only prerequisites, so that make
# does not start building the typesetting files
test-in-browser: tests-configured in-browser-configured \
                 $(if $(filter yes,$(IN_BROWSER)),in-browser $(SILVERKINGYAMLS))
	in-browser/compare-charsheets yaml/*.yaml yaml/*/*.yaml testing/valid-yamls/*.yaml \
	  testing/crashers/*.yaml in-browser/baseline/markup.yaml
	rm -rf $(B)/test
	in-browser/record-baseline -j $$(nproc) -d $(B)/test/native in-browser/baseline/cases > /dev/null
	in-browser/browser-test -1 -j 4 $(TEST_BROWSER) $(TYPESETTING) $(B)/test/browser $(B)/test/native/*.yaml > /dev/null
	in-browser/compare-pdfs $(B)/test/native $(B)/test/browser

#################### uninstalling and cleaning

# the links in INSTALL_DIR that lead into this checkout's bin/
.PHONY: uninstall
uninstall:
	@[[ -n '$(INSTALL_DIR)' ]] || { echo 'make: ./configure made no links: it was not given -install-dir' >&2; exit 0; }
	[[ -w '$(INSTALL_DIR)' ]] || { echo 'make: you cannot remove links from $(INSTALL_DIR)' >&2; exit 1; }
	bin=$$(realpath bin)
	for link in '$(INSTALL_DIR)'/*; do
	  if [[ -L $$link && $$(realpath -q -- "$$link") == "$$bin"/* ]]; then
	    rm -- "$$link"
	    echo "make: removed $$link" >&2
	  fi
	done

.PHONY: clean distclean
clean:
	rm -rf $(B)/lua $(B)/texmf $(B)/fmt-busytex $(B)/test $(S)/*.pdf $(TESTOUT)

distclean: clean
	rm -rf $(B) config.mk
