//
//  Axes.swift
//  PlotSwift
//
//  Core Axes class representing a single plot area.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation

// MARK: - LegendPosition

/// The corner where the legend is anchored within the plot area.
public enum LegendPosition: Sendable {
  /// Upper-right corner.
  case topRight
  /// Upper-left corner.
  case topLeft
  /// Lower-right corner.
  case bottomRight
  /// Lower-left corner.
  case bottomLeft
}

// MARK: - Axes

/// A rectangular coordinate system that owns what is plotted on it, axis decoration, and
/// rendering.
///
/// ```swift
/// let ax = Axes(plotArea: PlotArea(bounds: CGRect(x: 0, y: 0, width: 800, height: 600)))
/// ax.plot([1, 2, 3], [4, 5, 6], label: "Series A")
/// ax.setTitle("My Plot")
/// ax.grid(true)
/// let ctx = DrawingContext()
/// ax.render(to: ctx)
/// ```
public final class Axes {

  // MARK: Public properties

  /// The drawing region and margins for this axes (shared with ``twinx()`` axes).
  public var plotArea: PlotArea {
    get { twinParent?.plotArea ?? ownPlotArea }
    set {
      if let parent = twinParent { parent.plotArea = newValue } else { ownPlotArea = newValue }
    }
  }

  /// Optional plot title.
  public var title: String?

  /// Optional x-axis label.
  public var xLabel: String?

  /// Optional y-axis label.
  public var yLabel: String?

  /// How x values map to positions (default: `.linear`; shared with ``twinx()`` axes).
  public var xScale: AxisScale {
    get { twinParent?.xScale ?? ownXScale }
    set {
      if let parent = twinParent { parent.xScale = newValue } else { ownXScale = newValue }
    }
  }

  /// How y values map to positions (default: `.linear`).
  public var yScale: AxisScale = .linear

  /// Whether the margin of the automatic limits stops at the values that artists name in
  /// ``Artist/stickyValues``, such as the foot of a bar (default: `true`). On the x-axis
  /// of a ``twinx()`` axes the setting of its parent counts.
  public var useStickyEdges = true

  /// Whether to draw grid lines at each tick.
  public var showGrid: Bool

  /// Grid line color.
  public var gridColor: Color

  /// Grid line dash style.
  public var gridLineStyle: LineStyle

  /// Grid line stroke width.
  public var gridLineWidth: Double

  /// Everything plotted on this axes, in the order it was added.
  public private(set) var artists: [any Artist] = []

  // MARK: Internal state

  /// What was asked of the x-axis limits (shared with ``twinx()`` axes).
  internal var xView: AxisView {
    get { twinParent?.xView ?? ownXView }
    set {
      if let parent = twinParent { parent.xView = newValue } else { ownXView = newValue }
    }
  }
  /// What was asked of the y-axis limits.
  internal var yView = AxisView()
  /// What was asked of the ratio between the axes. The box is that of the parent of a
  /// twin.
  internal var shape = AspectSettings()
  /// Whether everything that ``AxisOption/off`` hides is drawn.
  internal var showsAxis = true

  /// The group that plot functions are adding to, if any.
  private var openGroup: ArtistGroup?
  internal var colorCycle: ColorCycle
  internal var showLegend: Bool = false
  internal var legendPosition: LegendPosition = .topRight
  internal var titleStyle: TextStyle?
  internal var xLabelStyle: TextStyle?
  internal var yLabelStyle: TextStyle?
  internal var colorbar: Colorbar?
  /// The style that was active when this axes was created.
  internal var style: PlotStyle

  /// Axes sharing this x-axis, created by ``twinx()`` and drawn on top of this one.
  internal var twins: [Axes] = []
  /// The most recently created twin.
  internal var twinAxes: Axes? { twins.last }
  /// The axes this one is a twin of; it owns the state the two share.
  internal weak var twinParent: Axes?

  // Backing storage for the state a twin reads from its parent.
  private var ownPlotArea: PlotArea
  private var ownXView = AxisView()
  private var ownXScale: AxisScale = .linear

  // MARK: Init

  /// Creates an axes with the given plot area and optional color palette.
  ///
  /// Colors, fonts, grid and axis lines follow the ``PlotStyle`` active now.
  /// - Parameters:
  ///   - plotArea: The drawable region (bounds + margins).
  ///   - palette: Color palette for automatic series coloring (default: the active
  ///     ``PlotStyle``'s palette, `.tab10`).
  public init(plotArea: PlotArea, palette: ColorPalette = PlotStyle.current.palette) {
    let style = PlotStyle.current
    self.style = style
    self.showGrid = style.gridVisible
    self.gridColor = style.gridColor
    self.gridLineStyle = style.gridLineStyle
    self.gridLineWidth = style.gridLineWidth
    self.ownPlotArea = plotArea
    self.colorCycle = ColorCycle(palette: palette)
  }

  // MARK: Configuration

  /// Sets the x-axis scale, e.g. `.log` for a base-10 logarithmic axis.
  public func setXScale(_ scale: AxisScale) {
    xScale = scale
  }

  /// Sets the y-axis scale, e.g. `.log` for a base-10 logarithmic axis.
  public func setYScale(_ scale: AxisScale) {
    yScale = scale
  }

  /// Sets the plot title with an optional custom text style.
  public func setTitle(_ title: String, style: TextStyle? = nil) {
    self.title = title
    titleStyle = style
  }

  /// Sets the x-axis label with an optional custom text style.
  public func setXLabel(_ label: String, style: TextStyle? = nil) {
    xLabel = label
    xLabelStyle = style
  }

  /// Sets the y-axis label with an optional custom text style.
  public func setYLabel(_ label: String, style: TextStyle? = nil) {
    yLabel = label
    yLabelStyle = style
  }

  /// Configures grid display. Unspecified parameters retain their current values.
  public func grid(
    _ show: Bool,
    color: Color? = nil,
    lineStyle: LineStyle? = nil,
    lineWidth: Double? = nil
  ) {
    showGrid = show
    if let c = color { gridColor = c }
    if let s = lineStyle { gridLineStyle = s }
    if let w = lineWidth { gridLineWidth = w }
  }

  // MARK: Artists

  /// Adds an artist, which can be of a kind defined outside PlotSwift.
  public func addArtist(_ artist: any Artist) {
    addArtist(artist, item: nil)
  }

  /// Adds an artist to the group that is open, naming the data item of the group that
  /// it shows, or to the axes when no group is open.
  func addArtist(_ artist: any Artist, item: Int?) {
    if let openGroup {
      openGroup.add(artist, item: item)
    } else {
      artists.append(artist)
    }
  }

  /// Adds one group of everything that `build` adds.
  /// - Parameter item: Which data item of the enclosing group this one shows.
  @discardableResult
  func group(item: Int? = nil, _ build: () -> Void) -> ArtistGroup {
    let group = ArtistGroup()
    let enclosing = openGroup
    openGroup = group
    build()
    openGroup = enclosing
    addArtist(group, item: item)
    return group
  }

  /// Removes an artist, which can be a part of a group.
  /// - Returns: Whether the artist was on this axes.
  @discardableResult
  public func removeArtist(_ artist: any Artist) -> Bool {
    artists.removeArtist(artist)
  }

  /// The next color of the cycle that gives each new plot its own color.
  public func nextColor() -> Color {
    colorCycle.next()
  }

  // MARK: Plot methods

  /// Adds a line series to the axes.
  ///
  /// - Parameters:
  ///   - x: X-coordinate values.
  ///   - y: Y-coordinate values.
  ///   - color: Line color; cycles automatically when `nil`.
  ///   - lineStyle: Dash style for the connecting line.
  ///   - lineWidth: Stroke width in points.
  ///   - marker: Marker shape drawn at each data point.
  ///   - markerSize: Marker diameter in points.
  ///   - label: Legend label.
  /// - Returns: The created ``DataSeries`` (discardable).
  @discardableResult
  public func plot(
    _ x: [Double],
    _ y: [Double],
    color: Color? = nil,
    lineStyle: LineStyle = .solid,
    lineWidth: Double = PlotStyle.current.lineWidth,
    marker: MarkerStyle = .none,
    markerSize: Double = PlotStyle.current.markerSize,
    label: String? = nil
  ) -> DataSeries {
    let c = color ?? nextColor()
    let series = DataSeries(
      x: x, y: y, label: label, color: c,
      lineStyle: lineStyle, marker: marker,
      lineWidth: lineWidth, markerSize: markerSize,
      seriesType: .line)
    addArtist(series)
    return series
  }

  /// Adds a line series using sequential indices as x-coordinates.
  @discardableResult
  public func plot(
    _ y: [Double],
    color: Color? = nil,
    lineStyle: LineStyle = .solid,
    lineWidth: Double = PlotStyle.current.lineWidth,
    marker: MarkerStyle = .none,
    markerSize: Double = PlotStyle.current.markerSize,
    label: String? = nil
  ) -> DataSeries {
    let x = y.indices.map { Double($0) }
    return plot(
      x, y, color: color, lineStyle: lineStyle,
      lineWidth: lineWidth, marker: marker,
      markerSize: markerSize, label: label)
  }

  /// Adds a scatter series to the axes.
  ///
  /// - Parameters:
  ///   - x: X-coordinate values.
  ///   - y: Y-coordinate values.
  ///   - color: Marker color; cycles automatically when `nil`.
  ///   - marker: Marker shape.
  ///   - markerSize: Marker diameter in points.
  ///   - alpha: Overall opacity (0–1).
  ///   - label: Legend label.
  /// - Returns: The created ``DataSeries`` (discardable).
  @discardableResult
  public func scatter(
    _ x: [Double],
    _ y: [Double],
    color: Color? = nil,
    marker: MarkerStyle = .circle,
    markerSize: Double = PlotStyle.current.markerSize,
    alpha: Double = 1.0,
    label: String? = nil
  ) -> DataSeries {
    let base = color ?? nextColor()
    let c = Color(red: base.red, green: base.green, blue: base.blue, alpha: alpha)
    let series = DataSeries(
      x: x, y: y, label: label, color: c,
      lineStyle: .none, marker: marker,
      lineWidth: 0, markerSize: markerSize,
      seriesType: .scatter)
    addArtist(series)
    return series
  }

  // MARK: Legend

  /// Shows the legend at the specified position.
  /// - Parameter position: Corner to anchor the legend (default: `.topRight`).
  public func legend(position: LegendPosition = .topRight) {
    showLegend = true
    legendPosition = position
  }
}
