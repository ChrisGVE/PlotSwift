//
//  AxisScale.swift
//  PlotSwift
//
//  Linear or logarithmic axis scales, and the transform that combines one
//  scale per axis. Used by the Axes renderer (Axes+Render.swift).
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation

// MARK: - AxisScale

/// How the values along one axis map to positions.
///
/// ```swift
/// ax.plot(frequency, gain)
/// ax.setXScale(.log)
/// ```
///
/// Zero and negative values have no logarithm. On a `.log` axis they are left
/// out of the automatic limits, lines and bars that reach them stop at the edge of the
/// plot with the smaller limit, and markers at such points are not drawn.
public enum AxisScale: Sendable {
  /// Equal differences take equal distances.
  case linear
  /// Equal ratios take equal distances (base 10).
  case log
}

// MARK: - Ticks

extension AxisScale {

  /// Tick positions suited to this scale.
  func ticks(in range: DataRange) -> [Double] {
    switch self {
    case .linear: return TickGenerator().generateTicks(range: range)
    case .log: return TickGenerator().generateLogTicks(range: range)
    }
  }

  /// The formatter for tick labels on this scale.
  var tickFormatter: TickFormatter {
    switch self {
    case .linear: return DefaultTickFormatter()
    case .log: return LogTickFormatter()
    }
  }
}

// MARK: - AxesTransform

/// Maps data to pixels with an independent scale per axis, taking each
/// coordinate from ``LinearTransform`` or ``LogTransform``.
struct AxesTransform: CoordinateTransform {
  let xScale: AxisScale
  let yScale: AxisScale
  private let linear: LinearTransform
  private let log: LogTransform

  init(limits: AxisLimits, xScale: AxisScale, yScale: AxisScale, pixelBounds: CGRect) {
    self.xScale = xScale
    self.yScale = yScale
    linear = LinearTransform(
      dataXRange: limits.xRange, dataYRange: limits.yRange, pixelBounds: pixelBounds)
    log = LogTransform(
      dataXRange: limits.xRange, dataYRange: limits.yRange, pixelBounds: pixelBounds)
  }

  func dataToPixel(x: Double, y: Double) -> (Double, Double) {
    let onLinear = linear.dataToPixel(x: x, y: y)
    if xScale == .linear && yScale == .linear { return onLinear }
    // Non-positive values sit at the smaller limit of a log axis.
    let onLog = log.dataToPixel(
      x: x <= 0 ? log.dataXRange.ordered.min : x,
      y: y <= 0 ? log.dataYRange.ordered.min : y)
    return (
      xScale == .log ? onLog.0 : onLinear.0,
      yScale == .log ? onLog.1 : onLinear.1
    )
  }

  func pixelToData(x: Double, y: Double) -> (Double, Double) {
    let onLinear = linear.pixelToData(x: x, y: y)
    let onLog = log.pixelToData(x: x, y: y)
    return (
      xScale == .log ? onLog.0 : onLinear.0,
      yScale == .log ? onLog.1 : onLinear.1
    )
  }

  /// Whether the point has a true position, i.e. no log axis has to clamp it.
  func canPlace(x: Double, y: Double) -> Bool {
    !(xScale == .log && x <= 0) && !(yScale == .log && y <= 0)
  }
}
