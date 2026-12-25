//
//  DataSeries.swift
//  PlotSwift
//
//  Lines and markers: the artist of plot, scatter and the plots built on them.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation

// MARK: - SeriesType

/// The visual representation style for a data series.
public enum SeriesType: Sendable {
  /// A connected line plot.
  case line
  /// A scatter plot of individual markers.
  case scatter
  /// A bar chart.
  case bar
}

// MARK: - DataSeries

/// A single dataset with associated visual styling, drawn as a line, as markers or
/// both.
///
/// Returned by ``Axes/plot(_:_:color:lineStyle:lineWidth:marker:markerSize:label:)``
/// and ``Axes/scatter(_:_:color:marker:markerSize:alpha:label:)``. Its data items, as
/// ``DrawingContext/pick(at:radius:)`` returns them, are the indices into ``x``.
public final class DataSeries: Artist {
  /// X-coordinate values.
  public var x: [Double]
  /// Y-coordinate values. Nothing is drawn unless there are as many as in ``x``.
  public var y: [Double]
  /// Stroke and marker color.
  public var color: Color
  /// Line dash style.
  public var lineStyle: LineStyle
  /// Marker shape drawn at each point.
  public var marker: MarkerStyle
  /// Stroke width in points.
  public var lineWidth: Double
  /// Marker diameter in points.
  public var markerSize: Double
  /// How the series is rendered.
  public var seriesType: SeriesType

  /// Optional label shown in the legend.
  public var label: String?
  public var zorder = Zorder.series
  public var isVisible = true
  public var clipsToAxes = true
  public var alpha = 1.0

  /// Creates a DataSeries with all styling parameters.
  public init(
    x: [Double],
    y: [Double],
    label: String? = nil,
    color: Color,
    lineStyle: LineStyle = .solid,
    marker: MarkerStyle = .none,
    lineWidth: Double = 1.5,
    markerSize: Double = 6.0,
    seriesType: SeriesType = .line
  ) {
    self.x = x
    self.y = y
    self.label = label
    self.color = color
    self.lineStyle = lineStyle
    self.marker = marker
    self.lineWidth = lineWidth
    self.markerSize = markerSize
    self.seriesType = seriesType
  }

  public var limitValues: (x: [Double], y: [Double]) { (x, y) }
  /// None, but for the curves of ``Axes/kdeplot(_:bandwidth:color:fill:alpha:label:)``
  /// and ``Axes/ecdfplot(_:color:label:)``, which start at zero.
  public internal(set) var stickyValues: (x: [Double], y: [Double]) = ([], [])

  // MARK: Drawing

  public func draw(in area: DrawingArea) {
    guard x.count == y.count, !x.isEmpty else { return }
    switch seriesType {
    case .line:
      if lineStyle != .none { drawLine(in: area) }
      drawMarkers(in: area)
    case .scatter:
      drawMarkers(in: area)
    case .bar:
      drawBars(in: area)
    }
  }

  private func drawLine(in area: DrawingArea) {
    area.context.setStrokeColor(color)
    area.context.setStrokeWidth(lineWidth)
    area.context.setStrokeStyle(lineStyle)
    let points = zip(x, y).map { area.point($0, $1) }
    area.context.addLines(points)
    area.context.strokePath()
    for (index, point) in points.enumerated() { area.item(index, at: point) }
  }

  /// Draws the markers filled with ``color``, with a solid edge of the same color.
  private func drawMarkers(in area: DrawingArea) {
    guard marker != .none else { return }
    area.context.setFillColor(color)
    area.context.setStrokeColor(color)
    area.context.setStrokeWidth(1)
    area.context.setStrokeStyle(.solid)
    for i in x.indices where area.hasPosition(x[i], y[i]) {
      let point = area.point(x[i], y[i])
      area.item(i) {
        area.context.drawMarker(style: marker, x: point.x, y: point.y, size: markerSize)
      }
    }
  }

  private func drawBars(in area: DrawingArea) {
    area.context.setFillColor(color)
    let barWidth =
      x.count > 1 ? abs(area.point(x[1], 0).x - area.point(x[0], 0).x) * 0.8 : 20.0
    let base = min(max(area.point(0, 0).y, area.rect.minY), area.rect.maxY)
    for i in x.indices {
      let top = area.point(x[i], y[i])
      area.item(i) {
        area.context.rect(top.x - barWidth / 2, top.y, barWidth, base - top.y)
        area.context.fillPath()
      }
    }
  }

  /// Draws a piece of the line. Markers without a line get one of the default width.
  public func drawLegendKey(in rect: CGRect, of area: DrawingArea) {
    area.context.drawLegendLine(
      in: rect, color: color, width: lineWidth > 0 ? lineWidth : area.style.lineWidth)
  }
}
