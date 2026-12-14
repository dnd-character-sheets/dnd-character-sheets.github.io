# Automatic layout in `auto.tex`

`auto.tex` lays out page 1 of a character sheet by trying candidate
layouts and drawing the cheapest one that fits.  Each candidate is a set of
decisions (which shape, which fonts, how many equipment columns, …), and
each shape is described once, as a *layout*: a short list of placements.
The same layout serves twice.  Run with nothing drawn, it says whether the
candidate fits.  Run again, it draws the page.

This document describes the engine as it is.  The last section proposes
refinements.

## Vocabulary

**Coordinates.**  Positions are TeX lengths measured from the lower left
corner of the text area, which is the origin of a `charsheet` picture;
*y* grows upward.  The text area is `\textwidth` wide and `\textheight`
tall.

**Gap.**  `\mynodedistance` (7pt), the least space between neighboring
regions.

**Columns.**  Every placed region lies in one of three horizontal bands:

| band | west edge | east edge |
|---|---|---|
| right column | east edge less 134mm | east edge of hit points |
| left area | west edge of the splash | a gap west of the right column |
| proficiency column (part of the left area) | a gap east of stats | a gap west of the right column |

A region placed across the whole page (`full width`, used on page 2)
belongs to neither column.

**Shapes.**  Page 1 takes one of four shapes:

| shape | magic | equipment |
|---|---|---|
| caster left | page 1 | left area, on a shelf with features |
| caster right | page 1 | right column, under features |
| martial left | none, or page 2 | left area, on a shelf with features |
| martial right | none, or page 2 | right column, under features |

## The layout record

All decisions live in one place: the PGF keys under `/layout`.  There is
exactly one layout record, and so only one layout under consideration at
any time.  The record is mutable: the search rewrites it for every
candidate it tries, and finally sets it to the candidate chosen.

| key | values | meaning |
|---|---|---|
| `shape` | `caster left`, `caster right`, `martial left`, `martial right` | the layout to run for page 1 |
| `magic page` | `0`, `1`, `2` | no magic; magic on page 1; magic on page 2 |
| `equipment side` | `left`, `right` | |
| `equipment columns` | `2`, `3` | |
| `attacks step`, `magic step`, `features step`, `equipment step`, `proficiencies step` | `0`, `1`, `2` | how many font sizes the section drops (below) |

| command | effect |
|---|---|
| `\setlayout{key=value, …}` | sets keys of the record |
| `\layoutchoice{key}` | expands to the value of a key |
| `\iflayout{key}{value}{yes}{no}` | tests a key |
| `\usechosenlayout` | sets the record to the candidate chosen |

Because PGF keys are TeX macros, a value set inside a TeX group reverts
when the group ends.  The search runs inside the page-1 picture, so the
page-2 code calls `\usechosenlayout` again.

Everything that depends on decisions reads the record: a region's
contents (its font, its column count, which side its coins go on), the
heights measured for it, and the choice of layout to run.

## Regions

### What a region is

A region is a rectangular part of the sheet that shows one thing:
attacks, magic, features, equipment, proficiencies, stats, the
proficiency-bonus banner, the splash, or hit points.

In the world of ideas, a region is a *box whose height depends on its
width and on the layout's decisions*, and which may be able to give up
or take on height, the way TeX glue shrinks and stretches.  For a given
width and layout record, three quantities describe it:

- **natural height**, the height its contents need;
- **shrink**, how much less than its natural height it can take;
- **stretch**, how much more it can take.

Today only stats can shrink (by compressing their boxes), and any region
can stretch without limit: its frame grows, and its contents stay at the
top.

During a run of a layout, a region may also be **placed**: it then has a
rectangle, west and east and south and north, whose width is the width it
was given and whose height is its natural height, less some shrink or plus
some stretch.

Finally, a region can **draw itself** into any rectangle it can take.

A region's definition lasts for the whole document.  Its rectangle lasts
for one run.

### Operations on regions

| kind | in the world of ideas | in TeX |
|---|---|---|
| creator | define a region: its name, its frame and contents, and the decisions its height depends on | `\defineregion`, `\definedrawnregion` |
| creator | adopt something already drawn as a region with a fixed rectangle | `\registerregion` |
| producer | none: no operation makes a region out of other regions.  A shelf arranges two regions but is not a region. | |
| observer | its natural height at a width, under the record | `\setregionheight` |
| observer | its shrink and stretch | none yet (proposed below) |
| observer | its rectangle and edges, once placed | points `r.south`, `r.north`, `r.west`, `r.east` |
| mutator | place it: give it a rectangle | `\placeregion`, `\placeshelf` |
| mutator | shrink it: raise its bottom, within its shrink | done by the fit check (below) |
| mutator | stretch it: lower its bottom | key `bottom level with` |
| (effect) | draw it | `\drawlayout` |

### Defining a region

`\defineregion{r}[cache key]{TikZ style}{node text}[after drawing]`
defines a region that is one TikZ node.  The node gets the style (for
example `widecolumn, fill=features`) and the text; its height is measured
by typesetting it.  The cache key expands to every decision besides width
that changes the height; by default it is `\layoutchoice{r step}`.  The
code `after drawing` runs once node `r` exists, and draws anything that
belongs with it (equipment draws its coins).  A region defined this way
cannot shrink.

`\definedrawnregion{r}{natural height}{least height}{drawing}` defines a
region drawn by code instead of by one node.  Its natural height and its
least height are given, not measured.  The drawing code fills the
rectangle in `\rectW`, `\rectE`, `\rectS`, `\rectN`, whatever its height
between least and natural.  Stats are such a region: the code compresses
the six stat boxes to fit the height given.  So is the proficiency-bonus
banner (8mm natural and least: a rigid region).

`\registerregion{r}{node}{column}` makes region `r` from a TikZ node that
something else has already drawn, taking the node's rectangle.  The splash
and hit points are drawn by the template's own code before any layout
runs, and they never move; registering them lets a layout stack other
regions below them and check others against them.  A layout includes a
registered region with `\placeregion{r}[fixed]`.

### Writing a region's contents

The node text of a region defined with `\defineregion` is ordinary
TikZ node text for its frame style.  For the labeled frames
(`widecolumn`), it is `\nodepart{label}LABEL\nodepart{text}` followed by
the contents.  The node has `text width` set to the region's width less
`2\textmargin`.

The contents

- select their font with `\regionfont{section}`, which picks the
  section's font from its ladder at the section's step in the record;
- read any other decision with `\layoutchoice` or `\iflayout`;
- may be typeset several times (once for each distinct measurement, and
  once to draw), so any global assignment they make must give the same
  result each time;
- need not fill a given height: when a region is stretched, its frame
  grows and the contents stay at the top.

## Points

A point names a place on the page.  Placement keys and `\higherof` take
points:

- `r.south`, `r.north`: the bottom or top edge of placed region `r` (the
  *x* is its west edge);
- `r.west`, `r.east`: its west or east edge (the *y* is its bottom);
- `r` alone: same as `r.south`;
- `right column so far`, `left area so far`: the lowest bottom of the
  regions placed in that column so far in this run, or the top of the
  column (the bottom of hit points; the bottom of the splash) if none;
- a point named with `\setpoint`, `\higherof`, or `\lowerof`.

`\higherof{p}{a}{b}` defines point `p` as whichever of points `a` and `b`
is higher; `\lowerof` as whichever is lower.  `\setpoint{p}{x}{y}`
defines `p` directly.

## Placing regions

### `\placeregion`

`\placeregion{r}[keys]` gives region `r` a rectangle, adds `r` to the
regions placed in this run, and records any way in which the layout no
longer fits.  It draws nothing.

The rectangle is computed in three steps:

1. A **horizontal key** gives the west and east edges, and the column:
   `in right column`, `in left area`, `in proficiency column`, or `full
   width`.  `width=length` then moves the east edge to that distance from
   the west edge.
2. The **height** is `r`'s natural height at that width, under the
   record (for a drawn region, its natural height).
3. A **vertical key** gives the bottom and top, given the height:

   | key | top or bottom |
   |---|---|
   | `stacked below=p` | top a gap below point `p` |
   | `stacked above=p` | bottom a gap above `p` |
   | `bottom on=p` | bottom at `p` |
   | `top level with=p` | top at `p` |

   `next in right column` means `in right column, stacked below=right
   column so far`.

The keys may come in any order.  Two more keys change the height later:

- `bottom level with=p`: when the run ends, `r`'s bottom moves down to
  `p`, if `p` is lower, and `r` is checked again;
- `variable height`: `r` may shrink (see below).  Only a drawn region,
  which has a least height, may have it.

With key `fixed`, `r` keeps the rectangle given it by `\registerregion`,
and the other keys are ignored.

### The fit check

After computing `r`'s rectangle, `\placeregion` checks it.  A layout fits
when every check passes, allowing 0.5pt of error:

- **Inside the text area, top to bottom**: the rectangle's bottom is at or
  above 0, and its top at or below `\textheight`.  Left and right are not
  checked; the columns are derived from the splash and hit points, and the
  splash itself reaches 3.6pt past the left edge of the text area.
- **Apart from its neighbors**: for every region `q` placed earlier whose
  horizontal extent overlaps `r`'s by more than 1pt, the vertical space
  between the two is at least a gap.

When `q` is above `r` and too close, and `q` has `variable height`, `q`
shrinks: its bottom rises by the shortfall, as far as its least height
allows.  This is how stats give up height to equipment below them.

Every shortfall that remains makes the layout not fit, and adds to its
*badness*, the total of all shortfalls.  When no candidate fits, the
search draws the one with least badness.

### `\placeshelf`

A **shelf** is a horizontal line on which two regions rest side by side:
one in the left area and one in the right column, both with their bottoms
on the line.  It keeps equipment and features aligned at the bottom.

`\placeshelf{l}{r}` puts region `l` in the left area and region `r` in
the right column, on the highest shelf from which `l` hangs at least a gap
below the left area so far and `r` at least a gap below the right column
so far.  At that height one side is tight, with only a gap above it; the
other side may have more.

Regions above `l` with `variable height` keep their natural height unless
the shelf would otherwise fall below the page bottom.  Only then does the
shelf rise, to the page bottom at most, by as much as those regions can
shrink, and they shrink only as far as `l` needs.

`\placeshelf` defines point `shelf`, then places `l` and `r` with
`\placeregion` (`bottom on=shelf`).

## Layouts

`\begin{layout}{name}[keys] body \end{layout}` defines a layout.  Running
it sets the keys in the record (each page-1 shape sets its equipment
side), then runs the body, a list of `\placeregion`, `\placeshelf`, and
point commands.

| command | effect |
|---|---|
| `\runlayout{name}` | runs the layout with nothing drawn; afterward `\iflayoutfits` says whether it fits |
| `\drawlayout{name}` | runs it, then draws every region placed, in the order placed, each as a TikZ node named after the region |
| `\setuplayout[node]` | in a picture whose splash (and hit points, if named) is drawn, registers them and sets the column edges |

With `\layoutdebugtrue`, `\drawlayout` logs every rectangle.

The caster-left shape:

```latex
\begin{layout}{caster left}[equipment side=left]
  \placestatsandproficiencies
  \placeregion{attacks}[next in right column]
  \placeregion{magic}[next in right column]
  \placeshelf{equipment}{features}
  \higherof{prof bottom}{stats.south}{right column so far}
\end{layout}
```

`\placestatsandproficiencies` is shared by all four shapes.  It places the
splash and hit points (`fixed`), stats (`variable height`), the banner
beside stats, and proficiencies under the banner with `bottom level
with=prof bottom`.  Proficiencies come before the shelf so that the shelf
hangs equipment below where proficiencies end.  Their bottom moves down
when the run ends, to point `prof bottom`, which each shape defines last:
the higher of the bottom of stats and the bottom of the right column.

Page 2 has one layout, which places the splash and, `full width` below it,
magic in two columns.

## Choosing a layout

`\chooselayout` tries candidates and sets the record to the cheapest that
fits.

**Candidates.**  Every combination of magic page (1 and 2 if the sheet
has magic, else 0), equipment side, equipment columns (2, 3), and a font
step for each section, from 0 to the bottom of its ladder:

| section | ladder (step 0 first) |
|---|---|
| attacks | `\normalsize`, `\small`, `\footnotesize` |
| magic | `\normalsize`, `\small`, `\footnotesize` |
| features | `\normalsize`, `\small`, `\footnotesize` |
| equipment | `\small`, `\footnotesize` |
| proficiencies | `\normalsize`, `\small` |

The ladders are PGF keys under `/layout fonts`.

**The one-step rule.**  Within each column, the steps of sections that can
shrink differ by at most one.  Candidates that break it are skipped.

**Cost.**  A candidate's cost is the sum of these weights (PGF keys under
`/layout cost`):

| weight | value | charged |
|---|---|---|
| `magic on page 2` | 1000 | once |
| `font step` | 10 | per section, times its step squared |
| `equipment`, `features`, `attacks`, `magic`, `proficiencies` | 1, 2, 3, 4, 5 | per step of that section |
| `equipment moved` | 3 | if equipment is left |
| `equipment column` | 2 | per column beyond 2 |

Squaring steps makes shrinking spread before it deepens: one step in each
of two sections costs about 25, two steps in one section about 45.  The
per-section weights break ties.  The cheapest font shrink (11) costs more
than moving equipment and adding a column together (5).

**Search.**  The candidates are enumerated in nested loops.  A candidate
that costs at least as much as the best fitting one found so far is
skipped; the others are run.  A candidate with magic on page 2 fits only
if layout `page 2` fits too.  Ties go to the candidate found first.  The
log shows the candidate chosen, its cost, and how many were run.

## Proposed refinements

### 1. Height ranges that regions report themselves

Every region would report, for a width under the record, its natural
height, its shrink, and its stretch, through observers
`\setregionheight`, `\setregionshrink`, and `\setregionstretch`.  These
come from the region's own contents, measured, not from constants.  Stats,
for instance, would be typeset at full size and at full compression to
learn their natural and least heights.

### 2. Two ways to stretch and shrink

- **Real glue.**  Features and magic are tables of rows.  Each row can be
  set as its own one-row table, as `featurestab*` already does for two
  columns, and the rows stacked in a vertical list with glue between
  them: `\vskip` *s* `plus` *t* `minus` *u*.  Then `\vbox to` *h* sets the
  region at any height *h* in its range, and TeX distributes the space.
  The natural height is the height of the plain `\vbox`; shrink and
  stretch are the totals of the glue, known because the region makes the
  glue.  Tightening and loosening feature rows become the region's shrink
  and stretch, and the assignments to `\featurespostspace` scattered
  through the code go away.

- **A parameter.**  Some contents cannot be a vertical list.  Attack rows
  are one table, whose row spacing is `\arraystretch`; stats are TikZ
  nodes, spaced by `\statseparation`.  Such a region would be typeset at a
  parameter value chosen to give the height wanted, found from its heights
  at the two ends of the parameter's range.

### 3. A macro for each kind

- `\defineregion{r}{frame}{contents}` for a rigid region, the common case:
  no shrink, and stretch only by growing the frame.
- `\defineflexibleregion{r}{frame}{contents}` for a region whose contents
  fill any height in a range.  The contents would be told the height to
  fill, as `\regionheight`, and would typically be `\vbox to
  \regionheight{…}` with glue inside.

### 4. Shrinking and stretching said where they happen

Today a placement key arranges a later change: proficiencies get `bottom
level with=prof bottom`, and `prof bottom` is defined at the end of the
layout.  Instead, a layout would say each change at the point where it
happens:

```latex
\placeregion{proficiencies}[in proficiency column, stacked below=proficiency bonus]
…
\placeshelf{equipment}{features}
\stretchregion{proficiencies}[bottom level with=higher of={stats.south}{right column so far}]
```

### 5. The splash and hit points as ordinary regions

The engine would draw them too, from definitions like any other region's,
placed with keys such as `at top` and `top right`.  `\registerregion`,
`\setuplayout`, and key `fixed` would go away.

### Questions

1. Do proposals 1–5 head the right way?
2. For real glue: how loose may feature and magic rows get, and how
   tight?  Should a region stretched beyond its glue still grow its frame?
3. Names: `\defineregion` (rigid) and `\defineflexibleregion`?
   `\stretchregion`, and `\shrinkregion` for its opposite?
