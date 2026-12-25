//
//  ErrorBars.swift
//  PlotSwift
//
//  Error bars: the artist of errorbar, and how the errors are given.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation

// MARK: - ErrorBarData

/// The error bars of a set of points; the points themselves are a ``DataSeries``.
public final class ErrorBarData: Artist {
  /// X-coordinates of the points.
  public var x: [Double]
  /// Y-coordinates of the points. Nothing is drawn unless there are as many as in
  /// ``x``.
  public var y: [Double]
  /// The errors along y (`nil` means no vertical bars).
  public var yerr: ErrorBarValue?
  /// The errors along x (`nil` means no horizontal bars).
  public var xerr: ErrorBarValue?
  /// Line color.
  public var color: Color
  /// Line width in points.
  public var lineWidth: Double
  /// Half the length of the cap at each end of a bar, in points.
  public var capsize: Double

  public var label: String?
  public var zorder = Zorder.errorBar
  public var isVisible = true
  public var clipsToAxes = true
  public var alpha = 1.0

  /// Creates error bars; see the properties for the meaning of each parameter.
  public init(
    x: [Double], y: [Double],
    yerr: ErrorBarValue?, xerr: ErrorBarValue?,
    color: Color, lineWidth: Double, capsize: Double
  ) {
    self.x = x
    self.y = y
    self.yerr = yerr
    self.xerr = xerr
    self.color = color
    self.lineWidth = lineWidth
    self.capsize = capsize
  }

  /// Both ends of each bar. The caps have a length in points and do not count.
  public var limitValues: (x: [Double], y: [Double]) {
    var values: (x: [Double], y: [Double]) = ([], [])
    guard x.count == y.count else { return values }
    for i in x.indices {
      if let (lower, upper) = yerr?.resolve(at: i) {
        values.x.append(x[i])
        values.y += [y[i] - lower, y[i] + upper]
      }
      if let (lower, upper) = xerr?.resolve(at: i) {
        values.x += [x[i] - lower, x[i] + upper]
        values.y.append(y[i])
      }
    }
    return values
  }

  public func draw(in area: DrawingArea) {
    guard x.count == y.count else { return }
    area.context.setStrokeColor(color)
    area.context.setStrokeWidth(lineWidth)
    for i in x.indices {
      area.item(i) {
        if let (lower, upper) = yerr?.resolve(at: i) {
          drawBar(
            on: area.context, from: area.point(x[i], y[i] - lower),
            to: area.point(x[i], y[i] + upper), cap: CGVector(dx: capsize, dy: 0))
        }
        if let (lower, upper) = xerr?.resolve(at: i) {
          drawBar(
            on: area.context, from: area.point(x[i] - lower, y[i]),
            to: area.point(x[i] + upper, y[i]), cap: CGVector(dx: 0, dy: capsize))
        }
      }
    }
  }

  /// Draws a line as wide as the bars.
  public func drawLegendKey(in rect: CGRect, of area: DrawingArea) {
    area.context.drawLegendLine(in: rect, color: color, width: lineWidth)
  }

  /// Draws a line with a cap at both ends that reaches `cap` to either side.
  private func drawBar(
    on context: DrawingContext, from start: CGPoint, to end: CGPoint, cap: CGVector
  ) {
    context.addLines([start, end])
    context.strokePath()
    for point in [start, end] {
      context.addLines([
        CGPoint(x: point.x - cap.dx, y: point.y - cap.dy),
        CGPoint(x: point.x + cap.dx, y: point.y + cap.dy),
      ])
      context.strokePath()
    }
  }
}

// MARK: - ErrorBarValue

/// Error bar specification for data points.
public enum ErrorBarValue: Sendable {
  /// Same error for all points.
  case symmetric(Double)
  /// Per-point symmetric error.
  case symmetricArray([Double])
  /// Per-point asymmetric error (lower, upper).
  case asymmetric([Double], [Double])

  /// Resolves the lower and upper error for a given point index.
  public func resolve(at index: Int) -> (lower: Double, upper: Double) {
    switch self {
    case .symmetric(let value):
      return (value, value)
    case .symmetricArray(let values):
      let v = index < values.count ? values[index] : 0
      return (v, v)
    case .asymmetric(let lower, let upper):
      let lo = index < lower.count ? lower[index] : 0
      let hi = index < upper.count ? upper[index] : 0
      return (lo, hi)
    }
  }
}
