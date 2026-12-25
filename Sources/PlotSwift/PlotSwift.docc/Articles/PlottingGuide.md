# Plotting Guide

Create line, scatter, bar, and histogram plots and customize them with labels,
annotations, and grid styling.

## Overview

All plot content lives on an ``Axes`` instance. You create axes by calling
``Figure/addAxes(rect:)`` or ``Figure/addSubplot(rows:cols:index:)`` on a
``Figure``, then call the plot methods below. The axes auto-scales its limits to
fit all data unless you set explicit limits with ``Axes/setXLim(_:_:)`` /
``Axes/setYLim(_:_:)``.

## Line Plots

``Axes/plot(_:_:color:lineStyle:lineWidth:marker:markerSize:label:)`` draws a
connected line through the data points:

```swift
let x = stride(from: 0.0, through: .pi * 4, by: 0.05).map { $0 }

ax.plot(x, x.map { sin($0) },
        color: .blue, lineStyle: .solid, lineWidth: 2,
        label: "sin")

ax.plot(x, x.map { cos($0) },
        color: .red, lineStyle: .dashed, lineWidth: 1.5,
        label: "cos")
```

When color is `nil`, the next color from the active ``ColorPalette`` is used.

Pass only a y-array to use sequential indices as x-values:

```swift
ax.plot([3.0, 1.0, 4.0, 1.0, 5.0, 9.0], label: "π digits")
```

Available ``LineStyle`` values: `.solid`, `.dashed`, `.dotted`, `.dashDot`, `.none`.

Available ``MarkerStyle`` values: `.none`, `.circle`, `.square`, `.diamond`,
`.triangleUp`, `.triangleDown`, `.plus`, `.cross`, `.star`, `.dot`.

## Scatter Plots

``Axes/scatter(_:_:color:marker:markerSize:alpha:label:)`` draws markers without
connecting lines and accepts an opacity parameter:

```swift
ax.scatter(x, y,
           color: .orange, marker: .diamond,
           markerSize: 8, alpha: 0.6,
           label: "observations")
```

## Bar Charts

``Axes/bar(_:_:width:bottom:color:edgeColor:edgeWidth:label:)`` draws vertical bars:

```swift
let categories = [1.0, 2.0, 3.0, 4.0]
let values     = [5.0, 8.0, 3.0, 7.0]

ax.bar(categories, values, width: 0.6,
       color: .blue, edgeColor: .black, edgeWidth: 0.5,
       label: "Q1 sales")
```

Stack bars by passing a `bottom` array equal in length to `heights`:

```swift
let baseValues = [2.0, 3.0, 1.0, 4.0]
ax.bar(categories, baseValues, label: "Base")
ax.bar(categories, [3.0, 5.0, 2.0, 3.0], bottom: baseValues, label: "Top")
```

``Axes/barh(_:_:height:left:color:edgeColor:edgeWidth:label:)`` produces
horizontal bars with the same parameters mapped to the horizontal axis.

## Histograms

``Axes/hist(_:bins:range:density:cumulative:color:edgeColor:alpha:label:)``
bins a flat array of values and plots the result as a bar chart:

```swift
let samples: [Double] = (0..<500).map { _ in Double.random(in: 0...10) }

let (counts, edges) = ax.hist(samples,
                               bins: .count(20),
                               density: false,
                               color: .blue, alpha: 0.7,
                               label: "samples")
```

``HistogramBins`` options:

| Case | Behavior |
|------|----------|
| `.auto` | Sturges' rule: `ceil(log2(n)) + 1` bins |
| `.count(k)` | `k` equal-width bins |
| `.edges([…])` | Explicit bin-edge array |
| `.width(w)` | Bins of width `w` starting at the data minimum |

Pass `density: true` to normalize so that the histogram area integrates to 1.
Pass `cumulative: true` to accumulate counts from left to right.

## Axis Labels and Title

```swift
ax.setTitle("Annual Revenue")
ax.setXLabel("Year")
ax.setYLabel("Revenue (USD)")
```

All three methods accept an optional ``TextStyle`` for custom typography:

```swift
let bold = TextStyle(fontSize: 16, fontWeight: .bold, color: .black)
ax.setTitle("Annual Revenue", style: bold)
```

## Grid

```swift
ax.grid(true)                                    // default: light gray solid
ax.grid(true, color: .lightGray, lineStyle: .dotted, lineWidth: 0.5)
ax.grid(false)                                   // hide
```

## Legend

Call ``Axes/legend(position:)`` after adding series with `label` values:

```swift
ax.legend()                           // defaults to .topRight
ax.legend(position: .bottomLeft)
```

``LegendPosition`` options: `.topRight`, `.topLeft`, `.bottomRight`, `.bottomLeft`.

What has no `label` parameter, such as a reference line, is listed once its label is
set: `ax.axhline(y: 0.5).label = "limit"`. Heatmaps, images, color meshes and annotations
are never listed.

The list goes from front to back: the artist with the highest `zorder` comes first, and
artists with the same one follow in the order they were added. As long as no `zorder` is
changed, reference lines are listed first, then lines and markers, bars and histograms,
filled areas, and shaded bands. In a plot made of several parts, the `zorder` of the part
that has the label counts: `boxplot` is listed among the bars, because its boxes are drawn
as bars, and `violinplot` after them, among the filled shapes.

## Colorbar

``Axes/colorbar(palette:vmin:vmax:label:orientation:)`` shows which value each color
stands for. The plot shrinks to make room for it:

```swift
ax.colorbar(palette: .viridis, vmin: 0, vmax: 100, label: "Intensity")
ax.colorbar(palette: .viridis, vmin: 0, vmax: 100, orientation: .horizontal)  // below
```

## Axis Limits

Limits that you set are shown exactly. With the greater one first, the axis runs from
high to low:

```swift
ax.setXLim(0, 100)
ax.setYLim(1, -1)
ax.yLimits = nil          // automatic again, still from high to low
```

Set one side alone, and the other goes on following the data. `setXBound` and
`setYBound` set limits without changing the direction:

```swift
try ax.setXLim(left: 0)
try ax.setYBound(lower: -2)
ax.invertXAxis()
ax.yAxisInverted = false
```

Automatic limits leave 5% of the length of the data free on each side. Change that part
with `margins`, or fix the limits where they are:

```swift
try ax.margins(0)             // the data reach the edges
try ax.margins(x: 0.1)        // 10% on the x-axis
ax.autoscale(false)           // data added from here on change nothing
ax.autoscale()                // automatic again
```

Bars stand on the edge of the plot and images fill it, because they name values that the
margin does not go beyond. Set ``Axes/useStickyEdges`` to `false` to ignore those.

What lies outside the limits is cut off at the edges of the plot, except for annotations.
Set ``Artist/clipsToAxes`` of an artist to change that:

```swift
let line = ax.plot(x, y)
line.clipsToAxes = false
```

``Axes/viewLimits`` reads the limits in use. A call that cannot use an argument, such as a
limit that is not a finite number, throws a ``PlotError``.

## Aspect

An axes fills its place, so a unit of x and a unit of y differ in length. Set the ratio
between them with ``Axes/setAspect(_:adjustable:anchor:)``. Either the plot becomes
smaller, or one axis shows more:

```swift
try ax.setAspect(.equal)                          // circles are round
try ax.setAspect(2, anchor: .west)                // y twice as long, plot at the left
try ax.setAspect(.equal, adjustable: .datalim)    // the plot keeps its size
try ax.setBoxAspect(1)                            // a square plot, whatever the limits
```

``Axes/axis(_:)`` sets what is often wanted together, with the names of matplotlib:

```swift
try ax.axis(.scaled)      // equal units, limits fixed around the data
try ax.axis(.off)         // no frame, ticks, grid or axis labels
try ax.axis(ymin: 0)      // one limit
```

## Logarithmic Axes

Each axis has its own scale, linear by default:

```swift
ax.plot(frequency, gain)
ax.setXScale(.log)
```

Automatic limits on a log axis cover the positive data, with a margin that has the same
length on both sides.
See ``AxisScale`` for how zero and negative values are treated.

## Second Y-Axis

``Axes/twinx()`` returns an axes with the same x-axis and its own y-axis, drawn
on the right. It is exported with the figure:

```swift
ax.plot(days, temperature, color: .red)
ax.setYLabel("°C")

let right = ax.twinx()
right.plot(days, rainfall, color: .blue)
right.setYLabel("mm")
```

## Styles

``setStyle(_:)`` sets the defaults for figures, axes and series created after the
call. Set it before building the figure:

```swift
setStyle(.darkgrid)
PlotStyle.current.lineWidth = 2

let fig = Figure()
```

Arguments passed to a plot method win over the style. Predefined styles are
`.default`, `.darkgrid`, `.whitegrid`, `.dark`, `.white` and `.ticks`.

## Annotations

Text annotations point to data locations and can carry an arrow:

```swift
ax.annotate("peak",
            xy: (3.14, 1.0),
            xytext: (4.0, 0.8),
            arrowprops: ArrowProps(arrowStyle: .simple, color: .black),
            fontsize: 11)
```

``ArrowStyle`` options: `.simple` (straight line), `.fancy` (curved line with a filled
head) and `.wedge` (filled triangle that narrows towards the point).

Reference lines span the full plot area:

```swift
ax.axhline(y: 0, color: .darkGray, lineStyle: .dashed)  // horizontal
ax.axvline(x: 3.14, color: .red, lineStyle: .dotted)    // vertical
```

Shaded spans:

```swift
ax.axhspan(ymin: -0.5, ymax: 0.5, color: .yellow, alpha: 0.2)
ax.axvspan(xmin: 0, xmax: 1, color: .green, alpha: 0.15)
```

Fill between two curves:

```swift
ax.fillBetween(x, y1, y2, color: .blue, alpha: 0.25, label: "confidence")
```

Error bars:

```swift
ax.errorbar(x, y,
            yerr: .symmetric(0.2),
            color: .blue, capsize: 4, marker: .circle)
```

## Changing a Plot Afterwards

Every plot function returns what it adds, an ``Artist``. Change its data or its look,
and the next export shows it:

```swift
let line = ax.plot(x, y, label: "measured")
line.color = .red
line.alpha = 0.5        // multiplies the opacity of its colors
line.zorder = 5         // drawn over artists with a lower number
line.isVisible = false  // the automatic limits still cover it
ax.removeArtist(line)
```

A plot made of several parts, such as a box plot, is one ``ArtistGroup``. All artists of
an axes are in ``Axes/artists``; ``Axes/findArtists(_:)`` returns those of one type.
``Axes/viewLimits`` reads the limits in use, and ``Axes/dataTransform`` converts between
data and figure points.

A class of your own that conforms to ``Artist`` is a new kind of plot:
``Axes/addArtist(_:)`` adds it, and it takes part in limits, legend and drawing order.
``Figure/addArtist(_:)`` puts an artist on the figure, outside any axes.

## Finding What Is Drawn at a Point

``Figure/makeDrawingContext()`` returns the drawing that the exports use.
``DrawingContext/pick(at:radius:)`` finds the artist and its data item at a point of it:

```swift
let drawing = fig.makeDrawingContext()
if let found = drawing.pick(at: CGPoint(x: 320, y: 180)) {
    print(found.artist.label ?? "no label", found.item ?? 0)
}
```

The point is in figure points, with y growing downwards.

## Working Directly with DrawingContext

For full control, create a ``DrawingContext`` and render an axes into it before
adding additional custom drawing commands:

```swift
let ctx = DrawingContext()
ax.render(to: ctx)

// Overlay a custom watermark
ctx.setAlpha(0.1)
ctx.setFillColor(.gray)
ctx.text("DRAFT", x: 300, y: 300,
         style: TextStyle(fontSize: 72, fontWeight: .bold,
                          color: .gray, anchor: .middle))

let png = ctx.renderToPNG(size: CGSize(width: 800, height: 600))
```
