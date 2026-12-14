# Automatic layout in `auto.tex`

`auto.tex` tries candidate layouts for page 1 and draws the cheapest one
that fits.  A candidate is a set of decisions: shape, font sizes, equipment
columns.  Each shape is written once, as a *layout*, a list of placements.
Run with nothing drawn, a layout says whether a candidate fits; run again,
it draws the page.  The last section proposes refinements.

## Coordinates, gaps, and columns

Positions are TeX lengths from the lower left corner of the text area,
*y* upward.  A *gap* is `\mynodedistance` (7pt), the least space between
neighboring regions.  Every region lies in one of three bands:

- **right column**: 134mm wide, its east edge that of hit points;
- **left area**: from the west edge of the splash to a gap west of the
  right column;
- **proficiency column**, part of the left area: from a gap east of stats
  to a gap west of the right column.

## The layout record

All decisions live in the PGF keys under `/layout`.  There is exactly one
record, so only one layout is considered at a time; the search rewrites
it for every candidate.

- `shape`: `caster left`, `caster right`, `martial left`, `martial right`
  (*caster* has magic on page 1; *left* puts equipment in the left area)
- `magic page`: `0` (no magic), `1`, `2`
- `equipment side`: `left`, `right`
- `equipment columns`: `2`, `3`
- `attacks step`, `magic step`, `features step`, `equipment step`,
  `proficiencies step`: how many sizes the section's font drops

`\setlayout{key=value, …}` sets keys; `\layoutchoice{key}` expands to a
value; `\iflayout{key}{value}{yes}{no}` tests one; `\usechosenlayout` sets
the record to the candidate chosen.  Keys set inside a TeX group revert
when it ends, so page 2 calls `\usechosenlayout` again.

## Regions

A region is a framed rectangle of the sheet that shows one thing:
attacks, magic, features, equipment, proficiencies, stats, the
proficiency-bonus banner, the splash, or hit points.

Abstractly, a region is a box whose height depends on its width and on the
layout record.  At a given width it has a *natural height*, and it may be
able to *shrink* below it or *stretch* above it, like TeX glue.  Today only
stats shrink, and any region stretches by growing its frame (the contents
stay at the top).  During a run of a layout, a region may also be
*placed*: it then has a rectangle (west, east, south, north).  A region can
draw itself into any rectangle it can take.  Its definition lasts for the
document; its rectangle, for one run.  No operation makes a region from
other regions.

### Creators

`\defineregion{r}[cache key]{TikZ style}{node text}[after drawing]`
defines region `r` as one TikZ node with the style (say `widecolumn,
fill=features`) and the text.  Its height is measured.  The cache key
expands to every decision besides width that changes the height (by
default `\layoutchoice{r step}`).  `after drawing` runs once node `r`
exists; equipment draws its coins there.  Such a region cannot shrink.

`\definedrawnregion{r}{natural height}{least height}{drawing}` defines
region `r` drawn by code.  The heights are given, not measured.  The code
fills the rectangle `\rectW`, `\rectE`, `\rectS`, `\rectN`, at any height
between least and natural: stats compress their six boxes to fit.  The
proficiency-bonus banner is such a region, rigid at 8mm.

`\registerregion{r}{node}{column}` makes region `r` from a TikZ node
already drawn, with that node's rectangle.  The template draws the splash
and hit points before any layout runs; registering them lets layouts
stack regions below them and check against them.

### Observer

`\regionextent{r}{width}` is a PGF point: *x* is the width and *y* is
`r`'s natural height at that width under the record.  Read it with
`\pgfextracty\dimen{\regionextent{r}{width}}`.  The first time for each
width and cache key, it typesets `r` to measure it; afterward it reads the
height remembered.

The rectangle of a placed region is read through points (below).

### Mutators

`\placeregion{r}[keys]` places `r`: it gives `r` a rectangle, adds `r` to
the regions placed in this run, and checks that the layout still fits.  It
draws nothing.  The rectangle comes from three things:

1. a horizontal key, which gives west, east, and column: `in right
   column`, `in left area`, `in proficiency column`, or `full width`;
   then `width=length` puts the east edge that far from the west;
2. the height: `r`'s natural height at that width;
3. a vertical key, which puts the bottom and top: `stacked below=p` (top a
   gap below point `p`), `stacked above=p` (bottom a gap above `p`),
   `bottom on=p`, or `top level with=p`.

`next in right column` means `in right column, stacked below=right column
so far`.  Keys may come in any order.  Two keys change the height later:
`variable height` lets a drawn region shrink when a region placed below
it needs the room, and `bottom level with=p` stretches `r` down to `p`
when the run ends.  With `fixed`, `r` keeps the rectangle given by
`\registerregion`.

`\placeshelf{l}{r}` places `l` in the left area and `r` in the right
column on a *shelf*: a horizontal line on which both rest.  The shelf is
the highest line from which `l` hangs at least a gap below the left area
so far and `r` at least a gap below the right column so far.  If that line
is below the page bottom, the shelf rises, no higher than the page bottom,
by as much as regions above `l` with variable height can shrink, and they
shrink only as far as `l` needs.  `r` is placed first, so that `l` is
drawn over it.

`\drawlayout{name}` runs a layout and draws every region placed, in the
order placed, each as a TikZ node named after the region.

### Writing a region's contents

The node text of a region defined with `\defineregion` is ordinary TikZ
node text; for the labeled frames it is `\nodepart{label}LABEL
\nodepart{text}` and the contents, at text width `width − 2\textmargin`.
The contents select their font with `\regionfont{section}`, which picks
from the section's ladder at the section's step, and read other decisions
with `\layoutchoice` or `\iflayout`.  They may be typeset several times,
so any global assignment must give the same result each time.

## Points

- `r.south`, `r.north`: the bottom or top of placed region `r` (*x* its
  west edge); `r` alone means `r.south`;
- `r.west`, `r.east`: its west or east edge (*y* its bottom);
- `right column so far`, `left area so far`: the lowest bottom placed so
  far in that column, or the column's top (the bottom of hit points; of
  the splash);
- named points: `\setpoint{p}{x}{y}`; `\higherof{p}{a}{b}` and
  `\lowerof{p}{a}{b}` define `p` as the higher or lower of points `a` and
  `b`.

## Fitting

A layout fits when, within 0.5pt,

- every rectangle lies between 0 and `\textheight` (left and right are not
  checked: columns come from the splash and hit points, and the splash
  reaches 3.6pt past the text area);
- any two placed regions whose horizontal extents overlap by more than 1pt
  are at least a gap apart vertically.

`\placeregion` checks the new rectangle against all earlier ones.  When an
earlier region above is too close and has variable height, it shrinks by
the shortfall, as far as its least height allows.  Every shortfall that
remains adds to the layout's *badness*.

## Layouts

`\begin{layout}{name}[keys] body \end{layout}` defines a layout.  Running
it sets `keys` in the record, then runs the body.  `\runlayout{name}` runs
it with nothing drawn; afterward `\iflayoutfits` tells whether it fits.
`\setuplayout[node]` registers the splash (and the named hit-points node)
and sets the column edges.  `\layoutdebugtrue` logs every rectangle drawn
and every candidate tried.

```latex
\begin{layout}{caster left}[equipment side=left]
  \placestatsandproficiencies
  \placeregion{attacks}[next in right column]
  \placeregion{magic}[next in right column]
  \placeshelf{equipment}{features}
  \higherof{prof bottom}{stats.south}{right column so far}
\end{layout}
```

`\placestatsandproficiencies`, shared by the four shapes, places the
splash and hit points (`fixed`), stats (`variable height`), the banner, and
proficiencies (`bottom level with=prof bottom`).  Proficiencies come before
the shelf so that equipment hangs below them; `prof bottom` is defined
last.  Page 2 places the splash and, full width below it, magic in two
columns.

## Choosing a layout

`\chooselayout` tries every combination of magic page, equipment side,
equipment columns, and font steps (ladders under `/layout fonts`):

- attacks, magic, features: `\normalsize`, `\small`, `\footnotesize`
- equipment: `\small`, `\footnotesize`
- proficiencies: `\normalsize`, `\small`

It skips a candidate whose steps differ by more than one between two
sections of one column that can shrink (the *one-step rule*), or that costs
at least as much as the best fitting candidate so far.  With magic on page
2, layout `page 2` must fit too.  Ties go to the candidate found first.  If
none fits, the one with least badness is drawn.  The cost adds these
weights, PGF keys under `/layout cost`:

- `magic on page 2`: 1000
- `font step`: 10 per section, times the step squared, so shrinking
  spreads before it deepens
- `equipment`, `features`, `attacks`, `magic`, `proficiencies`: 1 to 5 per
  step, to break ties
- `equipment moved` (equipment left): 3
- `equipment column` beyond 2: 2

## Proposed refinements

1. **Each region reports its own range.**  Observers for shrink and
   stretch, measured from the contents: stats typeset at full size and at
   full compression, instead of constant heights.

2. **Real glue where possible.**  Features and magic are rows; each row can
   be its own one-row table, as `featurestab*` already does, stacked in a
   vertical list with `\vskip` *s* `plus` *t* `minus` *u* between rows.
   `\vbox to` *h* then sets the region at any height in its range.
   Tightening and loosening rows become shrink and stretch, replacing the
   assignments to `\featurespostspace`.  Attacks (one table, spaced by
   `\arraystretch`) and stats (TikZ nodes) instead take a parameter value
   chosen to give the height wanted.

3. **A macro for each kind.**  `\defineregion` for rigid regions;
   `\defineflexibleregion` for contents that fill any height in a range,
   given as `\regionheight` (typically `\vbox to \regionheight{…}`).

4. **Changes said where they happen.**  An explicit
   `\stretchregion{proficiencies}[bottom level with=…]` at the end of a
   layout, instead of a placement key that acts later.

5. **The splash and hit points as ordinary regions**, drawn by the engine;
   `\registerregion`, `\setuplayout`, and `fixed` go away.

### Questions

1. Do these head the right way?
2. How loose and how tight may feature and magic rows get?  Should a region
   stretched past its glue still grow its frame?
3. Names: `\defineflexibleregion`, `\stretchregion`, `\shrinkregion`?
