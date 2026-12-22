//
//  Axes+Limits.swift
//  PlotSwift
//
//  Computes the displayed axis ranges of an Axes from its data, its explicit
//  limits and its scales. Used by the renderer (Axes+Render.swift).
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import Foundation

// MARK: - Effective limits

extension Axes {

  /// Computes the effective x/y axis limits from explicit settings or data ranges.
  ///
  /// The x range covers the data of every axes sharing this x-axis.
  internal func effectiveLimits() -> AxisLimits {
    let owner = twinParent ?? self
    let sharedX = ([owner] + owner.twins).flatMap { $0.xValues }
    return AxisLimits(
      xRange: xScale.displayRange(explicit: xLimits, values: sharedX),
      yRange: yScale.displayRange(explicit: yLimits, values: yValues))
  }

  /// Every x value the automatic limits must cover.
  private var xValues: [Double] {
    var values = dataSeries.flatMap { $0.x }
    for b in barSeriesList {
      values += b.orientation == .vertical ? b.positionValues : b.lengthValues
    }
    for f in fillBetweens { values.append(contentsOf: f.x) }
    return values
  }

  /// Every y value the automatic limits must cover.
  private var yValues: [Double] {
    var values = dataSeries.flatMap { $0.y }
    for b in barSeriesList {
      values += b.orientation == .vertical ? b.lengthValues : b.positionValues
    }
    for f in fillBetweens {
      values.append(contentsOf: f.y1)
      if let y2 = f.y2 { values.append(contentsOf: y2) } else { values.append(0) }
    }
    return values
  }
}

extension BarSeries {

  /// Both edges of every bar on the axis along which the bars are placed.
  fileprivate var positionValues: [Double] {
    x.enumerated().flatMap { [$1 - width(at: $0) / 2, $1 + width(at: $0) / 2] }
  }

  /// Both ends of every bar on the axis along which its length is measured.
  fileprivate var lengthValues: [Double] {
    heights.enumerated().flatMap { i, height -> [Double] in
      let base = i < bottom.count ? bottom[i] : 0
      return [base, base + height]
    }
  }
}

// MARK: - Display range per scale

extension AxisScale {

  /// The range to display for `values`, or for `explicit` when given.
  func displayRange(explicit: DataRange?, values: [Double]) -> DataRange {
    switch self {
    case .linear:
      let range = explicit ?? DataRange.from(values) ?? DataRange(min: 0, max: 1)
      return range.expanded(by: 0.05).niceExpanded().range
    case .log:
      return Self.logRange(explicit: explicit, values: values)
    }
  }

  /// Explicit limits are used as given; a non-positive lower limit, which a log
  /// axis cannot show, is replaced by the automatic one.
  private static func logRange(explicit: DataRange?, values: [Double]) -> DataRange {
    let automatic = decadeRange(covering: values)
    guard let explicit, explicit.max > 0 else { return automatic }
    let lower = explicit.min > 0 ? explicit.min : min(automatic.min, explicit.max / 10)
    return lower < explicit.max ? DataRange(min: lower, max: explicit.max) : automatic
  }

  /// The smallest range of whole decades covering the positive `values`.
  private static func decadeRange(covering values: [Double]) -> DataRange {
    let positive = values.filter { $0 > 0 && $0.isFinite }
    guard let smallest = positive.min(), let largest = positive.max() else {
      return DataRange(min: 1, max: 10)
    }
    // Rounding slack, so that a value on a power of ten needs no extra decade.
    let slack = 1e-9
    var low = floor(log10(smallest) + slack)
    var high = ceil(log10(largest) - slack)

    if low == high {
      // A single power of ten: show the decade on either side of it.
      low -= 1
      high += 1
    } else if values.contains(where: { $0 <= 0 }) && abs(log10(smallest) - low) < slack {
      // A bar rising from zero to exactly the lower edge would have no height.
      low -= 1
    }
    // Stay within what a Double can represent.
    return DataRange(min: pow(10, max(low, -307)), max: pow(10, min(high, 308)))
  }
}
