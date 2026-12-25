# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- **Figure / Axes API** — `Figure` container with `addAxes(rect:)` and
  `addSubplot(rows:cols:index:)` for single and grid layouts; module-level
  `subplots(rows:cols:figsize:)` convenience mirroring matplotlib's signature.
- **Line and scatter plots** — `Axes.plot(_:_:)` for connected line series and
  `Axes.scatter(_:_:)` for marker-only series, both with automatic color cycling;
  `step` and `stem` variants.
- **Bar charts** — `Axes.bar(_:_:)` with a `bottom` parameter for stacking,
  horizontal bars with `Axes.barh(_:_:)`, and `Axes.stackplot(_:_:)` for stacked
  areas.
- **Histograms** — `Axes.hist(_:bins:)` with four binning strategies (`auto`,
  `count`, `edges`, `width`), density normalization, and cumulative mode.
- **Statistical plots** — `boxplot`, `violinplot`, `kdeplot`, `ecdfplot`,
  `pointplot`, `countplot`, and grouped `lineplot` / `scatterplot`.
- **Images and fields** — `heatmap`, `imshow`, `pcolormesh`, `quiver`,
  `streamplot`, `eventplot`, and a `Colorbar` that can stand alone or be placed
  beside a plot with `Axes.colorbar`.
- **Annotations** — `Axes.annotate` for text with an optional straight, curved or
  wedge-shaped arrow; `axhline` /
  `axvline` reference lines; `axhspan` / `axvspan` shaded bands.
- **Error bars and fills** — `Axes.errorbar` with symmetric, per-point and
  asymmetric errors; `Axes.fillBetween` to shade between two curves.
- **Styles** — `PlotStyle` and `setStyle(_:)` set the defaults for figure size,
  background, fonts, line widths, palette, grid and axis lines, with five
  predefined themes. A figure or axes keeps the style active at its creation.
- **Logarithmic axes** — `Axes.setXScale(_:)` and `Axes.setYScale(_:)`, with ticks
  on powers of ten; `TickGenerator.generateLogTicks(range:maxTicks:)`.
- **Second y-axis** — `Axes.twinx()`, exported together with its parent axes.
- **Color palettes** — `ColorPalette` with `tab10`, `set1`, `set2`, `set3`, and the
  continuous `viridis`, `plasma`, `magma`, `inferno` and `coolwarm`; `color(at:)`
  interpolates linearly.
- **Ticks, ranges and transforms** — `TickGenerator` and tick formatters,
  `DataRange`, `AxisLimits`, `LinearTransform` and `LogTransform`.
- **Legend and grid** — `Axes.legend(position:)` with four corner positions, listing
  every labelled artist but heatmaps, images, color meshes and annotations, each with a
  sample in its own colors, and `Axes.grid(_:color:lineStyle:lineWidth:)`.
- **Artists** — everything plotted is an `Artist` on one public list,
  `Axes.artists`. The plot functions return the drawn object, whose data, colors,
  `zorder`, `isVisible` and `alpha` can be changed afterwards. `addArtist`,
  `removeArtist` and `findArtists(_:)` manage the list, and code outside PlotSwift can
  add kinds of plot of its own. `Figure` takes artists of its own as well, placed in
  fractions of the figure, under or over the axes.
  Whatever an artist sets ends with it, and so does a path that it does not paint: the
  drawing then records the new command `DrawingCommand.beginPath`.
- **Plots made of parts** — `boxplot`, `violinplot`, `errorbar`, `stem`, `pointplot`,
  `quiver`, `streamplot`, `eventplot`, `imshow`, `pcolormesh`, `kdeplot` with a fill and
  `scatterplot` with sizes add one `ArtistGroup`, which is hidden, removed and made
  transparent as one. Plot functions that returned nothing return what they add.
- **Limits of one side, and direction** — `Axes.setXLim(left:right:)` and
  `setYLim(bottom:top:)` set one limit and leave the other as it is, `setXBound` and
  `setYBound` set limits without turning the axis round. `invertXAxis()`,
  `invertYAxis()`, `xAxisInverted` and `yAxisInverted` turn it, and so do limits given
  from high to low. A limit that is not a finite number throws the new `PlotError`.
- **Margins and autoscale** — `Axes.margins`, `setXMargin` and `setYMargin` set the space
  that automatic limits leave around the data, `autoscale(_:axis:tight:)` makes limits
  automatic or fixes them, and `useStickyEdges` says whether margins stop at the values
  that artists name.
- **Aspect** — `Axes.setAspect(_:adjustable:anchor:)` sets the ratio between a unit of y
  and a unit of x, by a smaller plot or by wider limits. `setBoxAspect`, `setAdjustable`
  and `setAnchor` set the shape of the plot, what gives way, and where a smaller plot
  stands.
- **`axis`** — `Axes.axis(_:)` takes the options `on`, `off`, `equal`, `scaled`, `tight`,
  `auto`, `image` and `square` of matplotlib, `axis(xmin:xmax:ymin:ymax:)` sets the limits
  that it is given, and both return the limits in use, as `axis()` does.
- **Limits in use** — `Axes.viewLimits` reads the limits, set or computed, and
  `Axes.dataTransform` converts between data and figure points. An artist can name
  values beyond which the automatic limits add no margin (`stickyValues`).
- **Finding what was drawn** — `Figure.makeDrawingContext()` returns the drawing, and
  `DrawingContext.pick(at:radius:)` the artist and the data item at a point of it.
- **Animation** — `AnimationScene` for frame sequences, with PNG frame export.
- **Benchmarking** — `PlotBenchmark` measures render time and SVG size.
- **Optional integrations** — plot methods for NumericSwift and ArraySwift types,
  compiled only when those packages are present.
- **More platforms** — visionOS 1+, watchOS 8+ and tvOS 15+.
- **Documentation** — Getting Started, Plotting Guide and Export Formats articles.

### Changed

- The license is now Apache 2.0 instead of MIT.
- `DataSeries`, `BarSeries`, `FillBetween`, `PolygonSeries`, `HeatmapData`,
  `ReferenceLine`, `ReferenceSpan` and `Annotation` are classes with properties that can
  be set, no longer `Sendable` values.

- Automatic limits are those of matplotlib: the data with a margin of 5% on each side.
  They are no longer rounded to ticks, nor to powers of ten on a log axis, and an axes
  without data shows 0 to 1. Bars, stacked areas and density curves stand on the edge of
  the plot, and a color mesh, a stream plot and an `ecdfplot` fill it.
- Artists on an axes are cut off at the edges of the plot, in every export and in `pick`,
  so that limits inside the data show a part of them. An annotation is not, and
  `clipsToAxes` changes it for any artist.
- `imshow` and `heatmap` no longer set the limits. These follow from the image, so limits
  that were set before stay, and artists added later can widen them.

### Fixed

- Automatic limits cover error bars, violins, polygons, reference lines and bands, which
  could lie outside the plot.
- `setXLim` and `setYLim` show the limits that were given. They were padded by 5% and
  rounded to ticks, and limits from high to low gave no picture.
- `DrawingContext.currentTransform` follows `restoreState()` as well as
  `popTransform()`, as the exports do.
- Bounds account for stroke width and translation.
- The light font weight is applied when rendering text.
- Histogram bins of unequal width are drawn from edge to edge.
- PNG and PDF show the colors that were asked for. They were drawn too light,
  because they were read as Generic RGB and not as sRGB.
- `step` with `.pre` draws the line of matplotlib's `pre`, no longer that of `post`.
- `imshow` and `pcolormesh` draw one rectangle per value, without extra bars over
  them. There and in `heatmap`, a value that is not finite leaves its cell empty,
  where `.nan` stopped the program.
- `boxplot` shows its whiskers and caps, and a whisker never ends inside the box.
- `scatter` applies an opacity once, not twice, and markers have an edge in their
  own color.
- `viridis`, `plasma`, `magma`, `inferno` and `coolwarm` give the 256 colors of the
  original maps, and the named colors those of CSS. The default grid, drawn in `lightGray`, is
  therefore lighter.
- Many PNG or PDF exports at the same time no longer block each other: the default
  font family is not looked up under a name that no font has.
- `toHex` rounds to the nearest value instead of rounding down.
- PNG and PDF paint a marker without a path that waits to be painted, as SVG does, and
  the path goes on waiting.
- `clipRect` ends a path that waits to be painted, in every export, in `bounds` and in
  `pick`; the SVG export went on with it, and PNG and PDF did not.
- An artist can call `DrawingContext.clear()` while it draws, which stopped the program;
  the drawing goes on as an empty one. A `popTransform` or `restoreState` that ends
  nothing is no longer recorded.
- The ticks of a linear axis are exact multiples of their distance. The one at zero could
  be labelled `-1.388e-17`, and one at the lower limit could be missing.
- The y label is turned to read upwards.
- SVG output shows the same picture as PNG and PDF: it is no longer mirrored
  vertically, strokes and fills are separate, `saveState` / `restoreState` and
  nested transforms work, and nested clips intersect.

## [0.1.0] - 2026-01-17

### Added

- **Color type** with multiple initialization options:
  - RGB/RGBA constructors with values 0-1
  - Hex string parsing (with/without `#`, 6 and 8 digit formats)
  - Named color parsing (case insensitive, gray/grey variants)
  - 14 predefined static colors (black, white, red, green, blue, yellow, cyan, magenta, orange, purple, gray, lightGray, darkGray, clear)
  - `toHex()` conversion with optional alpha output
  - `cgColor` property for CoreGraphics integration

- **TextStyle** for text rendering configuration:
  - Font family, size, and weight (normal, bold, light)
  - Text color
  - Text anchor alignment (start, middle, end)

- **LineStyle** enum for stroke patterns:
  - Solid (`-`), dashed (`--`), dotted (`:`), dash-dot (`-.`), none

- **MarkerStyle** enum for scatter plot markers:
  - Circle, square, diamond, triangles (up/down), plus, cross, star, dot

- **DrawingCommand** enum for vector graphics operations:
  - Path commands: moveTo, lineTo, curveTo, quadCurveTo, closePath
  - Shape commands: rect, ellipse, arc
  - Text rendering with style
  - Style commands: setStrokeColor, setStrokeWidth, setFillColor, setAlpha
  - Drawing operations: strokePath, fillPath, fillAndStrokePath
  - Transform commands: translate, scale, rotate, pushTransform, popTransform
  - State management: saveState, restoreState
  - Clipping: clip

- **DrawingContext** retained-mode vector graphics system:
  - All drawing operations stored as commands for scale-free rendering
  - Full 2D transformation stack support
  - State stack for save/restore operations
  - Bounds computation for drawn content
  - Three export formats:
    - PNG (raster) via CoreGraphics with configurable scale
    - PDF (vector) via CoreGraphics
    - SVG (vector) via string generation

- **Documentation**:
  - Comprehensive DocC documentation catalog
  - Quick start guide with examples
  - Installation instructions

### Dependencies

- Swift 5.9+
- iOS 15.0+ / macOS 12.0+
- Apple frameworks: CoreGraphics, CoreText, ImageIO (included in platforms)

[Unreleased]: https://github.com/ChrisGVE/PlotSwift/compare/0.1.0...HEAD
[0.1.0]: https://github.com/ChrisGVE/PlotSwift/releases/tag/0.1.0
