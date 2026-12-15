# Automatic layout

A layout, as implemented in `auto.tex`, draws each region of the
character sheet.
The size and shape of a region may be affected by *layout choices*,
which may select fonts, choose what column or page a region is
placed on, and various other properties.
An engine in `auto.tex` searches through a space of possible layout
choices and chooses the one with the least cost.

## Central abstractions

### Regions

A *region* is a rectangle on the sheet that shows one thing:
attacks, magic, features, equipment, proficiencies, stats, the
proficiency-bonus banner, the splash, or hit points.

Abstractly, a region is a box with name, contents, and a rendering
engine.
A region may be *dimensioned* by supplying layout choices;
this operation uses the choices and the contents to determine the
natural width and height of the box.
The height of a dimensioned region
may be
able to *shrink* below the natural height or *stretch* above it, like
TeX glue.

In practice, only a few layout choices will affect the dimensions of
any given region; the identities of those choices are determined by
the region's contents.

[Ed: I don't like the default of letting a region to stretch by
growing its frame.]

### Shapes and layouts

Regions are placed on the page by a *shape*,
which contains a set of instructions for placing regions (see below).
A shape is defined as follows:

    \begin{shape}{name of shape}[default layout choices]
    ... instructions for placing regions
    \end{shape}

The combination of a shape and a set of layout choices 
determines a *layout*.
A layout is a placement, i.e., a set of coordinates for each region
in the shape.
A layout *fits the page*, or simply "fits," if and only if all of the
following properties hold accurately to 0.5pt:

 - Each region lies within the bounding box of its page.

 - If two regions overlap horizontally by more than 1pt, they are
   separated vertically by at least \mynodedistance.

 - If two regions overlap vertically by more than 1pt, they are
   separated horizontally by at least \mynodedistance.

In `auto.tex`, only one layout can be represented at any given time;
it is called the *current layout*. [Ed: possibly "current placement"?]


### Layout choices

A layout choice one of the key-value pairs or standalone keys on the following lists:

- `shape`: the name of a shape
- `magic page`: `0` (no magic), `1`, `2`
- `equipment side`: `left`, `right`
- `equipment columns`: `2`, `3`
- *name* `shrinks`, where *name* denotes a region: how many sizes below
  its natural size the region's font drops

[Ed: Rename `attacks step` to `attacks shrinks`, and so on]


The horizontal placement and width of a region are computed by one of the
following mutually exclusive keys (last one wins):

- `in right column` 
- `in left area`
- `in proficiency column`
- `full width`
- `width=length` ( "puts the east edge that far from the west" == gobbledegook)

The vertical placement of a region is computed by one of the following
mutually exclusive keys:

- `stacked below=placed region` (top is one gap below region.south)
- `stacked above=placed region` (bottom is one gap above region.north)
- `bottom on=point` [Ed: maybe use "south on" here?]
- `top level with=point` [Ed; maybe "north"?]

(A *gap* is `\mynodedistance` (7pt).  It is the least permissible
space between
neighboring regions.)

Horizontal and vertical placement can be combined using these
abbreviations:

 - `next in right column` means `in right column, stacked below=right column
so far`.

[Ed: what, no others??]

There are ~~two~~ three more keys [Ed: that need better descriptions!]:

  - `variable height` lets a drawn region shrink when a region placed below
     it needs the room, and
  - `bottom level with=p` stretches `r` down to `p` when the run ends.
  - `fixed`, `r` keeps the rectangle given by `\registerregion`.



### Current layout choices

In `auto.tex`, only one set of layout choices can be used at any given time;
it is the set stored in the PGF keys under `/layout`.

  - Mutate the set by `\setlayoutchoices{key=value, …}`.
  - Extract a single choice by `\layoutchoice{key}`.
  - Test the value of a choice by `\ifchoiceis{key}{value}{yes}{no}`.

### Points

A point may be specified as follows:

- `region.{north,south,east,west}`, as in TikZ.
   ~~`r` alone means `r.south`;~~  [Ed: don't do this---inconsistent with TikZ]

- `right column so far`: the `south` point of the bottommost region
  placed `in right column`, or if there is no such region, `hit points.south`.
  
- `left area so far`: the `south` point of the bottommost region
  placed `in left area`, or if there is no such region, `splash.south`.

- named points: `\setpoint{p}{x}{y}`; `\higherof{p}{a}{b}` and
  `\lowerof{p}{a}{b}` define `p` as the higher or lower of points `a` and
  `b`.  [Ed: fix this to use PGF conventions]


##  Details of regions

### Creators

`\defineregion{r}[cache key]{TikZ style}{node text}[after drawing]`
defines region `r` as one TikZ node with the style (say `widecolumn,
fill=features`) and the text.  Its height is measured.  The cache key
expands to every decision besides width that changes the height (by
default `\layoutchoice{r step}`).  `after drawing` runs once node `r`
exists; equipment draws its coins there.  Such a region cannot shrink.
[Ed: this paragraph is gobbledegook.  Rewrite, using the abstraction
above and only the abstraction above.  If something is missing from
the abstraction, check with me.]

`\definedrawnregion{r}{natural height}{least height}{drawing}` defines
region `r` drawn by code.  The heights are given, not measured.  The code
fills the rectangle `\rectW`, `\rectE`, `\rectS`, `\rectN`, at any height
between least and natural: stats compress their six boxes to fit.  The
proficiency-bonus banner is such a region, rigid at 8mm.
[Ed: not good.  Needs revision.]

`\registerregion{r}{node}{column}` makes region `r` from a TikZ node.

- The dimensions and contents of the region's box are the dimensions and
  contents of the node.  The rendering engine causes a fatal error
  if the placement of the region is different from the placement of
  the node; otherwise it does nothing.
  [Ed: this is how it's done]



### Observer

`\regionextent{r}{width}` is a PGF point: *x* is the width and *y* is
`r`'s natural height at that width under the record.  Read it with
`\pgfextracty\dimen{\regionextent{r}{width}}`.  The first time for each
width and cache key, it typesets `r` to measure it; afterward it reads the
height remembered.
[Ed: gobbledegook, and this API won't do.]

## Details of shapes, layouts, and placements

In the implementation, there is only ever a single set of layout
choices and a single placement for each region.
Everything in sight is mutable.

### Shapes

A shape is defined by
`\begin{shape}{name}[keys]` *body* `\end{shape}`,
where *body* contains a sequence of placement instructions, as in this example:

```latex
\begin{shape}{caster left}[equipment side=left]
  \placestatsandproficiencies
  \placeregion{attacks}[next in right column]
  \placeregion{magic}[next in right column]
  \placeshelf{equipment}{features}
  \higherof{prof bottom}{stats.south}{right column so far}
\end{shape}
```

The instruction
`\placestatsandproficiencies` places the
splash and hit points (`fixed`), stats (`variable height`), the banner, and
proficiencies (`bottom level with=prof bottom`).
[Ed: OK so far, but the rest is gobbledegook.]
Proficiencies come before
the shelf so that equipment hangs below them; `prof bottom` is defined
last.  Page 2 places the splash and, full width below it, magic in two
columns.



The instruction `\placeregion{r}[keys]` updates the current placement
as follows

  - It uses [*current layout choices*,*keys*] to dimension the region,
    then places the region.

  - If the region doesn't fit within the bounding box of its page, a
    thing happens????

  - When an earlier region above is too close and has variable
    height, it shrinks by the shortfall, as far as its least height
    allows.  Every shortfall that remains adds to the layout's
    *badness*.

The instruction
`\placeshelf{l}{r}` determines the horizontal and vertical placements
of *two* regions `l` and `r`:

  - `l` is placed horizontally `in left area`
  - `r` is placed horizontally `in right area`
  - `l` and `r` are place vertically at a $y$ coordinate (the
    "shelf") that equals both `l.south` and `r.south`.
    The $y$ coordinate is the *minimum* of what `l.south` and
    `r.south` would be if they were placed independently `in left
    area` and `in right area` respectively.

The net effect of `\placeshelf` is to place two regions on a
horizontal line that is as high as possible while leaving at least a minimum
gap on both sides.

[Ed: Idea to table: explore instead actually placing the regions
independently, then try mutating a placement with `\lowerToAlignment{south}{l}{r}`?]

If the shelf
is below the page bottom, the shelf rises, no higher than the page bottom,
by as much as regions above `l` with variable height can shrink, and they
shrink only as far as `l` needs.  `r` is placed first, so that `l` is
drawn over it.
[Ed: this is way too much freight for one operation to carry.  Can we decouple placement from
shrinking of the things above?]

## Choosing and drawing a layout

[Ed: we need a name for the search space from which layout choices are
drawn.  And in general the space isn't quite clear in this section.]
The key bit of automation is `\chooselayout`.
Every valid combination of layout choices is assigned a "badness,"
and `\chooselayout` selects the combination with the least badness.
Badness is assigned as follows:

- Placement does not fit: infinite badness
- `magic on page 2`: 1000
- `font shrinks`: 10 per region, times the number of shrinks squared, so shrinking
  spreads before it deepens
- `equipment`, `features`, `attacks`, `magic`, `proficiencies`: 1 to 5 per
  shrink, to break ties
- `equipment moved` (equipment left): 3
- `equipment column` beyond 2: 2

(The numeric weights are stored in PGF keys under `/layout cost`.)

The search is optimized as follows:

  - It skips a combination whose steps differ by more than one between two
    sections of one column that can shrink (the *one-step rule*).
  - If a combination is at least as bad as the best combination so
    far, it does not compute a placement for that combination.
  - If two candidates have the same badness, `\chooselayout` chooses
    the first.

On exit from `\chooselayout`, global variables hold the best selection
of layout choices.  The layout is actually drawn with `\drawlayout`.
[Ed: \drawlayout should use the global \layoutchoice{shape}, not take
a parameter.]

## Writing a region's contents

The `node text` parameter of `\defineregion` is 
whatever can appear in a TikZ node.
For example, for the labeled regions it is `\nodepart{label}LABEL
\nodepart{text}` and the contents.
Within the `node text`, automatic layout is supported by these macros:

  - `\regionfont{region name}` automates the choice of font size.
  - Node text can depend on `\layoutchoice{key}`.
  - Layout can be conditional on \ifchoiceis{key}{value}`.

Node text may be run multiple times, 
so it may not side effects on global mutable state.


## Proposed refinements

1. **Each region reports its own range.**  Observers for shrink and
   stretch, measured from the contents: stats typeset at full size and at
   full compression, instead of constant heights.
   [Ed: let's do it]

2. **Real glue where possible.**  Features and magic are rows; each row can
   be its own one-row table, as `featurestab*` already does, stacked in a
   vertical list with `\vskip` *s* `plus` *t* `minus` *u* between rows.
   `\vbox to` *h* then sets the region at any height in its range.
   Tightening and loosening rows become shrink and stretch, replacing the
   assignments to `\featurespostspace`.  Attacks (one table, spaced by
   `\arraystretch`) and stats (TikZ nodes) instead take a parameter value
   chosen to give the height wanted.
   [Ed: worth investigating, but the details are going to matter]

3. **A macro for each kind.**  `\defineregion` for rigid regions;
   `\defineflexibleregion` for contents that fill any height in a range,
   given as `\regionheight` (typically `\vbox to \regionheight{…}`).
   [Ed: yes]

4. **Changes said where they happen.**  An explicit
   `\stretchregion{proficiencies}[bottom level with=…]` at the end of a
   layout, instead of a placement key that acts later.
   [Ed: seems promising]

5. **The splash and hit points as ordinary regions**, drawn by the engine;
   `\registerregion`, `\setuplayout`, and `fixed` go away.
   [Ed: seems promising]

### Questions

1. Do these head the right way?

   [Ed: Yes.]

2. How loose and how tight may feature and magic rows get?  Should a region
   stretched past its glue still grow its frame?
3. Names: `\defineflexibleregion`, `\stretchregion`, `\shrinkregion`?


### k-d tree alternative

Here's an idea, which might have to be tabled: I scent here an abstraction that is
basically a 2-D tree data structure.
For silverpine stuff, the page is split horizontally below the splash.
The lower part is split vertically into two subtrees (left and right
areas),
and the left area is further split into stats and proficiencies.
And it looks like any split has a "fixed size" part and a "space left
over" part.  Even the right area could be split horizontally into "the
topmost remaining region" and "all the other remaining regions."
In this setting the "shelf" story becomes something sophisticated.
Table this, as I said, but eventually I'd like to explore this model,
so we could wind up using the same engine to automate layout in, say
3col.tex.

Concept sketch:

```
\begin{shape}{caster left}
  \splitNS{
     \region{splash},
     \splitEW{
        \splitNS{% left area
           \splitEW{\region{stats},\region{proficiencies}[width=fill]},
           \region{equipment}
        },
        \splitNW[width=\widecolumnsize]{% wide column on right
          \region{attacks},
          \region{magic},
          \region{features}
        }
    }
  }
\end{shape}
```

(I might like splits better as environments, not macros.)

Why don't you try throwing together some placement equations for
\splitNS and \splitEW, assuming they are associative and all instances
are binary.  Where there is ambiguity, like for example which half
should set the width/height and which half should adjust to take up
available space, invent some parameters that can resolve the
ambiguities.
Express your prototype as an attribute grammar with attributes
dimensions and placements.  Some synthesized, some inherited.
For \region, for example, the dimensions will be synthesized
but placement will likely be inherited.  And layout choices will
always be inherited.


# Internals

value; `\iflayout{key}{value}{yes}{no}` tests one; `\usechosenlayout` sets
the record to the candidate chosen.  Keys set inside a TeX group revert
when it ends, so page 2 calls `\usechosenlayout` again.


`\drawlayout{name}` runs a layout and draws every region placed, in the
order placed, each as a TikZ node named after the region.

it sets `keys` in the record, then runs the body.  `\runlayout{name}` runs
it with nothing drawn; afterward `\iflayoutfits` tells whether it fits.
`\setuplayout[node]` registers the splash (and the named hit-points node)
and sets the column edges.  `\layoutdebugtrue` logs every rectangle drawn
and every candidate tried.
