//
//  ReferenceLines.swift
//  PlotSwift
//
//  Lines and bands that cross the whole plot: the artists of axhline, axvline,
//  axhspan, axvspan and eventplot.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation

// MARK: - ReferenceLine

/// A horizontal or vertical reference line spanning the plot area.
public final class ReferenceLine: Artist, Equatable {
  /// The axis this line is parallel to.
  public enum Axis: Sendable, Equatable {
    /// A line across the plot at the height `y`.
    case horizontal(y: Double)
    /// A line from the bottom to the top of the plot at `x`.
    case vertical(x: Double)
  }

  /// Which axis the line is on.
  public var axis: Axis
  /// Line color.
  public var color: Color
  /// Line dash style.
  public var lineStyle: LineStyle
  /// Line width.
  public var lineWidth: Double

  public var label: String?
  public var zorder = Zorder.referenceLine
  public var isVisible = true
  public var clipsToAxes = true
  public var alpha = 1.0

  /// Creates a reference line; see the properties for the meaning of each parameter.
  public init(
    axis: Axis,
    color: Color = .black,
    lineStyle: LineStyle = .solid,
    lineWidth: Double = 1.0
  ) {
    self.axis = axis
    self.color = color
    self.lineStyle = lineStyle
    self.lineWidth = lineWidth
  }

  /// Whether both lines are at the same place and look the same.
  public static func == (lhs: ReferenceLine, rhs: ReferenceLine) -> Bool {
    lhs.axis == rhs.axis
      && lhs.color == rhs.color
      && lhs.lineStyle == rhs.lineStyle
      && lhs.lineWidth == rhs.lineWidth
  }

  /// The value of the line, on its own axis alone: along the other it has no end.
  public var limitValues: (x: [Double], y: [Double]) {
    switch axis {
    case .horizontal(let y): return ([], [y])
    case .vertical(let x): return ([x], [])
    }
  }

  public func draw(in area: DrawingArea) {
    area.context.setStrokeColor(color)
    area.context.setStrokeWidth(lineWidth)
    area.context.setStrokeStyle(lineStyle)
    // From edge to edge, so that the dashes start at the same end when an axis is
    // inverted. The other coordinate of the point is not used.
    switch axis {
    case .horizontal(let height):
      let y = area.point(0, height).y
      area.context.addLines([
        CGPoint(x: area.rect.minX, y: y), CGPoint(x: area.rect.maxX, y: y),
      ])
    case .vertical(let position):
      let x = area.point(position, 0).x
      area.context.addLines([
        CGPoint(x: x, y: area.rect.maxY), CGPoint(x: x, y: area.rect.minY),
      ])
    }
    area.context.strokePath()
  }

  /// Draws a piece of the line, with its dashes.
  public func drawLegendKey(in rect: CGRect, of area: DrawingArea) {
    area.context.setStrokeStyle(lineStyle)
    area.context.drawLegendLine(in: rect, color: color, width: lineWidth)
  }
}

// MARK: - ReferenceSpan

/// A shaded horizontal or vertical region on the plot.
public final class ReferenceSpan: Artist, Equatable {
  /// The axis direction of the span.
  public enum Axis: Sendable, Equatable {
    /// A band across the plot between two heights.
    case horizontal(yMin: Double, yMax: Double)
    /// A band from the bottom to the top of the plot between two x values.
    case vertical(xMin: Double, xMax: Double)
  }

  /// Which region to shade.
  public var axis: Axis
  /// Fill color. Its own opacity is not used; set ``alpha`` instead.
  public var color: Color

  public var label: String?
  public var zorder = Zorder.span
  public var isVisible = true
  public var clipsToAxes = true
  /// Opacity (0.0 to 1.0).
  public var alpha: Double

  /// Creates a shaded band; see the properties for the meaning of each parameter.
  public init(
    axis: Axis,
    color: Color = .blue,
    alpha: Double = 0.3
  ) {
    self.axis = axis
    self.color = color
    self.alpha = alpha
  }

  /// Whether both bands cover the same region and look the same.
  public static func == (lhs: ReferenceSpan, rhs: ReferenceSpan) -> Bool {
    lhs.axis == rhs.axis && lhs.color == rhs.color && lhs.alpha == rhs.alpha
  }

  /// Both edges of the band, on its own axis alone.
  public var limitValues: (x: [Double], y: [Double]) {
    switch axis {
    case .horizontal(let yMin, let yMax): return ([], [yMin, yMax])
    case .vertical(let xMin, let xMax): return ([xMin, xMax], [])
    }
  }

  public func draw(in area: DrawingArea) {
    area.context.setFillColor(color.withAlpha(1))
    let (x, y) = (area.limits.xRange, area.limits.yRange)
    switch axis {
    case .horizontal(let yMin, let yMax):
      area.context.rect(from: area.point(x.min, yMin), to: area.point(x.max, yMax))
    case .vertical(let xMin, let xMax):
      area.context.rect(from: area.point(xMin, y.min), to: area.point(xMax, y.max))
    }
    area.context.fillPath()
  }

  /// Draws a box in the color of the band.
  public func drawLegendKey(in rect: CGRect, of area: DrawingArea) {
    area.context.drawLegendBox(in: rect, color: color.withAlpha(1))
  }
}
