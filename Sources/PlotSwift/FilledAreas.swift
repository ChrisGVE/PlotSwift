//
//  FilledAreas.swift
//  PlotSwift
//
//  Filled shapes: the artists of fillBetween, stackplot and violinplot.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation

// MARK: - FillBetween

/// The filled area between two curves, returned by
/// ``Axes/fillBetween(_:_:_:color:alpha:edgeColor:edgeWidth:label:)``.
public final class FillBetween: Artist {
  /// X coordinates.
  public var x: [Double]
  /// Upper y boundary.
  public var y1: [Double]
  /// Lower y boundary (defaults to 0 if nil).
  public var y2: [Double]?
  /// Fill color. Its own opacity is not used; set ``alpha`` instead.
  public var color: Color
  /// Optional edge color.
  public var edgeColor: Color?
  /// Edge line width.
  public var edgeWidth: Double

  /// Optional label for legend.
  public var label: String?
  public var zorder = Zorder.fill
  public var isVisible = true
  public var clipsToAxes = true
  /// Fill opacity.
  public var alpha: Double

  /// Creates a filled area; see the properties for the meaning of each parameter.
  public init(
    x: [Double],
    y1: [Double],
    y2: [Double]? = nil,
    color: Color = .blue,
    alpha: Double = 0.3,
    edgeColor: Color? = nil,
    edgeWidth: Double = 0,
    label: String? = nil
  ) {
    self.x = x
    self.y1 = y1
    self.y2 = y2
    self.color = color
    self.alpha = alpha
    self.edgeColor = edgeColor
    self.edgeWidth = edgeWidth
    self.label = label
  }

  public var limitValues: (x: [Double], y: [Double]) { (x, y1 + (y2 ?? [0])) }
  /// None, but for the lowest area of ``Axes/stackplot(_:_:colors:labels:)`` and that
  /// under a curve of ``Axes/kdeplot(_:bandwidth:color:fill:alpha:label:)``: zero.
  public internal(set) var stickyValues: (x: [Double], y: [Double]) = ([], [])

  public func draw(in area: DrawingArea) {
    let lower = y2 ?? Array(repeating: 0, count: x.count)
    guard x.count >= 2, x.count == y1.count, x.count == lower.count else { return }
    let there = zip(x, y1).map { area.point($0, $1) }
    let back = zip(x, lower).map { area.point($0, $1) }
    area.context.setFillColor(color.withAlpha(1))
    area.context.addLines(there + back.reversed())
    area.context.closePath()
    area.context.fillPath()
    for index in x.indices {
      area.item(index, at: there[index])
      area.item(index, at: back[index])
    }
  }

  /// Draws a box in the color of the area.
  public func drawLegendKey(in rect: CGRect, of area: DrawingArea) {
    area.context.drawLegendBox(in: rect, color: color.withAlpha(1))
  }
}

// MARK: - PolygonSeries

/// A filled and/or stroked polygon defined by explicit (x, y) vertex coordinates.
public final class PolygonSeries: Artist {
  /// X-coordinates of the polygon vertices (in data space).
  public var xs: [Double]
  /// Y-coordinates of the polygon vertices (in data space).
  public var ys: [Double]
  /// Fill color.
  public var fillColor: Color
  /// Optional edge stroke color (`nil` means no stroke).
  public var edgeColor: Color?
  /// Edge stroke width in points.
  public var edgeWidth: Double

  public var label: String?
  public var zorder = Zorder.polygon
  public var isVisible = true
  public var clipsToAxes = true
  /// Opacity of the fill and the edge. Give ``fillColor`` an opacity to make only the
  /// fill transparent.
  public var alpha: Double

  /// Creates a polygon; see the properties for the meaning of each parameter.
  public init(
    xs: [Double],
    ys: [Double],
    fillColor: Color = .blue,
    alpha: Double = 0.5,
    edgeColor: Color? = nil,
    edgeWidth: Double = 1.0
  ) {
    self.xs = xs
    self.ys = ys
    self.fillColor = fillColor
    self.alpha = alpha
    self.edgeColor = edgeColor
    self.edgeWidth = edgeWidth
  }

  /// The corners.
  public var limitValues: (x: [Double], y: [Double]) { (xs, ys) }

  public func draw(in area: DrawingArea) {
    guard xs.count >= 3, xs.count == ys.count else { return }
    let corners = zip(xs, ys).map { area.point($0, $1) }
    area.context.setFillColor(fillColor)
    area.context.addLines(corners)
    area.context.closePath()
    area.context.fillPath()
    for (index, corner) in corners.enumerated() { area.item(index, at: corner) }
    if let edgeColor, edgeWidth > 0 {
      area.context.setStrokeColor(edgeColor)
      area.context.setStrokeWidth(edgeWidth)
      area.context.addLines(corners)
      area.context.closePath()
      area.context.strokePath()
    }
  }

  /// Draws a box in the colors of the polygon.
  public func drawLegendKey(in rect: CGRect, of area: DrawingArea) {
    area.context.drawLegendBox(
      in: rect, color: fillColor, edgeColor: edgeColor, edgeWidth: edgeWidth)
  }
}
