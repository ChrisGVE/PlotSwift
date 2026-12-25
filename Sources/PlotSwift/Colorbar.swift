//
//  Colorbar.swift
//  PlotSwift
//
//  Colorbar widget that renders a gradient legend with tick marks.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation

// MARK: - Orientation

/// The orientation of a colorbar or similar widget.
public enum Orientation: Sendable {
  /// Taller than wide; gradient runs bottom-to-top.
  case vertical
  /// Wider than tall; gradient runs left-to-right.
  case horizontal
}

// MARK: - Colorbar

/// A colorbar widget that maps scalar values to colors via a ``ColorPalette``.
///
/// ```swift
/// let cb = Colorbar(palette: .viridis, vmin: 0, vmax: 1)
/// cb.label = "Intensity"
/// cb.render(to: ctx, in: CGRect(x: 820, y: 50, width: 20, height: 500))
/// ```
public final class Colorbar {

  // MARK: Public properties

  /// The color palette used for the gradient.
  public let palette: ColorPalette

  /// Scalar value that maps to the low end of the palette.
  public let vmin: Double

  /// Scalar value that maps to the high end of the palette.
  public let vmax: Double

  /// Optional axis label drawn alongside the gradient bar.
  public var label: String?

  /// Whether the gradient is rendered vertically or horizontally.
  public var orientation: Orientation

  /// Explicit tick positions in data units; `nil` uses auto-generated ticks.
  public var tickPositions: [Double]?

  // MARK: Private constants

  private static let stripeCount = 256
  private static let tickLength: Double = 4
  private static let tickGap: Double = 3
  private static let labelFontSize: Double = 11
  /// Distance from the bar to the centre of its label.
  private static let verticalLabelOffset: Double = 40
  private static let horizontalLabelOffset: Double = 28

  // MARK: Init

  /// Creates a colorbar.
  /// - Parameters:
  ///   - palette: The continuous palette for gradient rendering.
  ///   - vmin: Data value at the low end.
  ///   - vmax: Data value at the high end.
  ///   - label: Optional axis label.
  ///   - orientation: `.vertical` (default) or `.horizontal`.
  public init(
    palette: ColorPalette,
    vmin: Double,
    vmax: Double,
    label: String? = nil,
    orientation: Orientation = .vertical
  ) {
    self.palette = palette
    self.vmin = vmin
    self.vmax = vmax
    self.label = label
    self.orientation = orientation
  }

  // MARK: Rendering

  /// Renders the colorbar into `context`: the gradient fills `rect`, the ticks and
  /// the label go to its right (vertical) or below it (horizontal).
  ///
  /// - Parameters:
  ///   - context: The drawing context to append commands to.
  ///   - rect: The rectangle of the gradient bar.
  public func render(to context: DrawingContext, in rect: CGRect) {
    render(to: context, in: rect, style: .current)
  }

  /// Renders the colorbar with the fonts and line color of `style`.
  func render(to context: DrawingContext, in rect: CGRect, style: PlotStyle) {
    context.saveState()
    drawGradient(to: context, in: rect)
    drawBorder(to: context, in: rect, style: style)
    drawTicks(to: context, in: rect, style: style)
    if let labelText = label {
      drawLabel(labelText, to: context, in: rect, style: style)
    }
    context.restoreState()
  }

  /// Space the ticks and the label take beside the bar.
  var decorationSpace: Double {
    let vertical = orientation == .vertical
    // Without a label, leave room for the tick labels only.
    guard label != nil else { return vertical ? 34 : 20 }
    let offset = vertical ? Self.verticalLabelOffset : Self.horizontalLabelOffset
    return offset + Self.labelFontSize
  }

  // MARK: Private rendering helpers

  private func drawGradient(to ctx: DrawingContext, in rect: CGRect) {
    let n = Self.stripeCount
    for i in 0..<n {
      let t = Double(i) / Double(n - 1)
      let color = palette.color(at: t)
      ctx.setFillColor(color)
      let stripeRect = stripeRect(index: i, count: n, in: rect)
      ctx.rect(
        Double(stripeRect.origin.x),
        Double(stripeRect.origin.y),
        Double(stripeRect.width),
        Double(stripeRect.height)
      )
      ctx.fillPath()
    }
  }

  private func drawBorder(to ctx: DrawingContext, in rect: CGRect, style: PlotStyle) {
    ctx.setStrokeColor(style.axesColor)
    ctx.setStrokeWidth(0.5)
    ctx.rect(
      Double(rect.origin.x), Double(rect.origin.y),
      Double(rect.width), Double(rect.height)
    )
    ctx.strokePath()
  }

  private func drawTicks(to ctx: DrawingContext, in rect: CGRect, style: PlotStyle) {
    let ticks = resolvedTicks()
    let tickStyle = TextStyle(
      fontFamily: style.fontFamily,
      fontSize: style.tickFontSize,
      color: style.axesColor,
      anchor: orientation == .vertical ? .start : .middle
    )
    ctx.setStrokeColor(style.axesColor)
    ctx.setStrokeWidth(0.5)

    for value in ticks where value >= vmin && value <= vmax {
      // A single-valued range has no extent: put its tick in the middle.
      let t = vmax > vmin ? (value - vmin) / (vmax - vmin) : 0.5
      renderTick(t: t, value: value, style: tickStyle, to: ctx, in: rect)
    }
  }

  private func renderTick(
    t: Double, value: Double, style: TextStyle,
    to ctx: DrawingContext, in rect: CGRect
  ) {
    let formatter = DefaultTickFormatter()
    let labelStr = formatter.format(value)
    let tLen = Self.tickLength
    let gap = Self.tickGap

    if orientation == .vertical {
      let y = Double(rect.maxY) - t * Double(rect.height)
      let x1 = Double(rect.maxX)
      ctx.moveTo(x1, y)
      ctx.lineTo(x1 + tLen, y)
      ctx.strokePath()
      ctx.text(labelStr, x: x1 + tLen + gap, y: y, style: style)
    } else {
      let x = Double(rect.minX) + t * Double(rect.width)
      let y1 = Double(rect.maxY)
      ctx.moveTo(x, y1)
      ctx.lineTo(x, y1 + tLen)
      ctx.strokePath()
      // Text is centred on y, so go down by half its height as well.
      ctx.text(labelStr, x: x, y: y1 + tLen + gap + style.fontSize / 2, style: style)
    }
  }

  private func drawLabel(
    _ text: String, to ctx: DrawingContext, in rect: CGRect, style: PlotStyle
  ) {
    let style = TextStyle(
      fontFamily: style.fontFamily,
      fontSize: Self.labelFontSize, fontWeight: .bold, color: style.axesColor, anchor: .middle)
    if orientation == .vertical {
      let cx = Double(rect.maxX) + Self.verticalLabelOffset
      let cy = Double(rect.midY)
      ctx.translate(cx, cy)
      ctx.rotate(-.pi / 2)
      ctx.text(text, x: 0, y: 0, style: style)
      ctx.popTransform()
      ctx.popTransform()
    } else {
      let cx = Double(rect.midX)
      let cy = Double(rect.maxY) + Self.horizontalLabelOffset
      ctx.text(text, x: cx, y: cy, style: style)
    }
  }

  private func stripeRect(index: Int, count: Int, in rect: CGRect) -> CGRect {
    if orientation == .vertical {
      let stripeH = rect.height / CGFloat(count)
      let y = rect.maxY - CGFloat(index + 1) * stripeH
      return CGRect(x: rect.origin.x, y: y, width: rect.width, height: stripeH + 0.5)
    } else {
      let stripeW = rect.width / CGFloat(count)
      let x = rect.origin.x + CGFloat(index) * stripeW
      return CGRect(x: x, y: rect.origin.y, width: stripeW + 0.5, height: rect.height)
    }
  }

  private func resolvedTicks() -> [Double] {
    if let explicit = tickPositions { return explicit }
    let range = DataRange(min: vmin, max: vmax)
    return TickGenerator().generateTicks(range: range, maxTicks: 6)
  }
}

// MARK: - Axes + Colorbar

extension Axes {

  /// Attaches a colorbar to this axes and returns it.
  ///
  /// The plot shrinks to make room: a vertical colorbar is drawn to its right, a
  /// horizontal one below it. An axes has one colorbar; a second call replaces it.
  ///
  /// - Parameters:
  ///   - palette: The continuous palette for the gradient.
  ///   - vmin: Data value at the low end.
  ///   - vmax: Data value at the high end.
  ///   - label: Optional axis label.
  ///   - orientation: `.vertical` (default) or `.horizontal`.
  /// - Returns: The created ``Colorbar`` (discardable).
  @discardableResult
  public func colorbar(
    palette: ColorPalette,
    vmin: Double,
    vmax: Double,
    label: String? = nil,
    orientation: Orientation = .vertical
  ) -> Colorbar {
    let cb = Colorbar(
      palette: palette, vmin: vmin, vmax: vmax,
      label: label, orientation: orientation
    )
    self.colorbar = cb
    return cb
  }
}

// MARK: - Colorbar layout

extension Axes {

  private enum ColorbarLayout {
    /// Thickness of the gradient bar.
    static let thickness = 15.0
    /// Distance between the bar and the plot with its labels.
    static let gap = 8.0
  }

  /// Where the plot and the colorbars go within ``plotArea``.
  var layout: (area: PlotArea, colorbars: [(Colorbar, CGRect)]) { (view.area, place.colorbars) }

  /// The place that ``plotArea`` has for the plot, and the colorbars beside it. A plot with
  /// an aspect can be smaller than its place; the colorbars do not follow it, as in
  /// matplotlib.
  ///
  /// Axes sharing an x-axis share one plot rectangle, so the colorbars of all of
  /// them are taken into account.
  var place: (area: PlotArea, colorbars: [(Colorbar, CGRect)]) {
    let owner = twinParent ?? self
    let colorbars = ([owner] + owner.twins).compactMap { $0.colorbar }

    // Take a strip for each colorbar off the right or the bottom of the plot area.
    var bounds = plotArea.bounds
    var barOrigins: [CGFloat] = []
    for colorbar in colorbars {
      let strip = CGFloat(
        ColorbarLayout.gap + ColorbarLayout.thickness + colorbar.decorationSpace)
      if colorbar.orientation == .vertical {
        bounds.size.width -= strip
        barOrigins.append(bounds.maxX + CGFloat(ColorbarLayout.gap))
      } else {
        bounds.size.height -= strip
        barOrigins.append(bounds.maxY + CGFloat(ColorbarLayout.gap))
      }
    }

    // Each bar runs along the full side of the plot that remains.
    let area = PlotArea(bounds: bounds, margins: plotArea.margins)
    let plot = area.plotRect
    let thickness = CGFloat(ColorbarLayout.thickness)
    let placed = zip(colorbars, barOrigins).map { colorbar, origin in
      let rect =
        colorbar.orientation == .vertical
        ? CGRect(x: origin, y: plot.minY, width: thickness, height: plot.height)
        : CGRect(x: plot.minX, y: origin, width: plot.width, height: thickness)
      return (colorbar, rect)
    }
    return (area, placed)
  }
}
