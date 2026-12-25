//
//  BarSeries.swift
//  PlotSwift
//
//  Bars: the artist of bar, barh, hist and the plots built on them.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation

// MARK: - BarSeries

/// The bars of a vertical or horizontal bar chart.
///
/// Returned by ``Axes/bar(_:_:width:bottom:color:edgeColor:edgeWidth:label:)``
/// and ``Axes/barh(_:_:height:left:color:edgeColor:edgeWidth:label:)``.
public final class BarSeries: Artist {
  /// Centre x-positions (vertical bars) or y-positions (horizontal bars).
  public var x: [Double]
  /// Heights (vertical bars) or widths (horizontal bars). Nothing is drawn unless
  /// there are as many as in ``x``.
  public var heights: [Double]
  /// Width of each bar (vertical) or height of each bar (horizontal). Setting it makes
  /// all bars of a histogram that wide, also where its bins differ.
  public var width: Double { didSet { individualWidths = nil } }
  /// Baseline offset for each bar; enables stacking.
  public var bottom: [Double]
  /// Fill color of the bars.
  public var color: Color
  /// Edge stroke color.
  public var edgeColor: Color
  /// Edge stroke width in points.
  public var edgeWidth: Double
  /// `.vertical` for ``Axes/bar(_:_:width:bottom:color:edgeColor:edgeWidth:label:)``,
  /// `.horizontal` for ``Axes/barh(_:_:height:left:color:edgeColor:edgeWidth:label:)``.
  public var orientation: Orientation
  /// The width of each bar when they differ, as in a histogram with unequal bins;
  /// `nil` when every bar is `width` wide.
  internal var individualWidths: [Double]?

  /// Optional legend label.
  public var label: String?
  public var zorder = Zorder.bar
  public var isVisible = true
  public var clipsToAxes = true
  public var alpha = 1.0
  /// `true`, but for the cells of ``Axes/imshow(_:palette:vmin:vmax:interpolation:)`` and
  /// ``Axes/pcolormesh(x:y:_:palette:vmin:vmax:)``, which are no bars to the reader.
  public internal(set) var showsInLegend = true

  /// Creates bars; see the properties for the meaning of each parameter.
  public init(
    x: [Double], heights: [Double], width: Double,
    bottom: [Double], color: Color,
    edgeColor: Color, edgeWidth: Double,
    label: String?, orientation: Orientation = .vertical
  ) {
    self.x = x
    self.heights = heights
    self.width = width
    self.bottom = bottom
    self.color = color
    self.edgeColor = edgeColor
    self.edgeWidth = edgeWidth
    self.label = label
    self.orientation = orientation
  }

  // MARK: Limits

  public var limitValues: (x: [Double], y: [Double]) {
    let across = x.indices.map(edges).flatMap { [$0.near, $0.far] }
    let along = heights.indices.map(ends).flatMap { [$0.base, $0.top] }
    return orientation == .vertical ? (across, along) : (along, across)
  }

  /// The foot of each bar, along its length: the limits leave no space below it.
  public var stickyValues: (x: [Double], y: [Double]) {
    let feet = heights.indices.map { ends(at: $0).base }
    return orientation == .vertical ? ([], feet) : (feet, [])
  }

  /// Both edges of a bar on the axis along which the bars are placed.
  private func edges(at index: Int) -> (near: Double, far: Double) {
    let half = (individualWidths?[safe: index] ?? width) / 2
    return (x[index] - half, x[index] + half)
  }

  /// Both ends of a bar on the axis along which its length is measured.
  private func ends(at index: Int) -> (base: Double, top: Double) {
    let base = bottom[safe: index] ?? 0
    return (base, base + heights[index])
  }

  // MARK: Drawing

  public func draw(in area: DrawingArea) {
    guard x.count == heights.count else { return }
    area.context.setFillColor(color)
    area.context.setStrokeColor(edgeColor)
    area.context.setStrokeWidth(edgeWidth)
    for i in x.indices {
      let (near, far) = edges(at: i)
      let (base, top) = ends(at: i)
      area.item(i) {
        if orientation == .vertical {
          area.context.rect(from: area.point(near, base), to: area.point(far, top))
        } else {
          area.context.rect(from: area.point(base, near), to: area.point(top, far))
        }
        area.context.fillAndStrokePath()
      }
    }
  }

  /// Draws a box in the color of the bars.
  public func drawLegendKey(in rect: CGRect, of area: DrawingArea) {
    area.context.drawLegendBox(in: rect, color: color, edgeColor: edgeColor, edgeWidth: edgeWidth)
  }
}
