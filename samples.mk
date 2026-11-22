# samples.mk -- sample sheets, in samples/ (included by Makefile)
#
#   samples                      samples.pdf and wizard.pdf
#   samples/samples.pdf          each king in 3col and silverpine, then Mario in both
#   samples/wizard.pdf           the wizard king in 3col and silverpine
#   samples/3samples.pdf         each king in 3col
#   samples/ssamples.pdf         each king in silverpine
#   samples/samples1.pdf, samples/3samples1.pdf, samples/ssamples1.pdf
#                                the same, first pages only (lib/catpage1s)

S = samples
PAIRS = $(foreach k,$(KINGS),$(S)/king-$(k).3.pdf $(S)/king-$(k).s.pdf)
THREES = $(KINGS:%=$(S)/king-%.3.pdf)
SILVERS = $(KINGS:%=$(S)/king-%.s.pdf)

.PHONY: samples
samples: $(S)/samples.pdf $(S)/wizard.pdf

$(S)/samples.pdf: $(PAIRS) mario.pdf $(S)/mario.3.pdf
	pdftk $^ cat output $@

$(S)/wizard.pdf: $(S)/king-wizard.3.pdf $(S)/king-wizard.s.pdf
	pdftk $^ cat output $@

$(S)/3samples.pdf: $(THREES)
	pdftk $^ cat output $@

$(S)/ssamples.pdf: $(SILVERS)
	pdftk $^ cat output $@

$(S)/samples1.pdf: $(PAIRS)
	lib/catpage1s $@ $^

$(S)/3samples1.pdf: $(THREES)
	lib/catpage1s $@ $^

$(S)/ssamples1.pdf: $(SILVERS)
	lib/catpage1s $@ $^

$(S)/king-%.s.pdf: yaml/silver-king-%.yaml bin/charsheet templates/caster.tex $(STYS)
	bin/charsheet -t silverpine -o $@ $<

$(S)/%.3.pdf: yaml/%.yaml bin/charsheet templates/3col.tex $(STYS)
	bin/charsheet -t 3col -o $@ $<
