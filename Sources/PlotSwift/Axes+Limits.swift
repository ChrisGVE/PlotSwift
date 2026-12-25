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

  /// The limits in use, whether they were set or computed from the data, as
  /// matplotlib's `get_xlim` and `get_ylim` return them.
  public var viewLimits: AxisLimits { effectiveLimits() }

  /// Converts between data values and figure points, as matplotlib's `transData`.
  ///
  /// The conversion is that of the plot as it is now: ask for it again after a change
  /// of the data, the limits, the scales or the layout.
  public var dataTransform: any CoordinateTransform {
    AxesTransform(
      limits: effectiveLimits(), xScale: xScale, yScale: yScale,
      pixelBounds: layout.area.plotRect)
  }

  /// Computes the effective x/y axis limits from explicit settings or data ranges.
  ///
  /// The x range covers the data of every axes sharing this x-axis.
  internal func effectiveLimits() -> AxisLimits {
    // Error bars, violins, reference lines and spans, heatmaps and annotations name no
    // limit values yet (PLOT-9), so the automatic limits do not cover them.
    let owner = twinParent ?? self
    let sharingX = ([owner] + owner.twins).flatMap(\.artists)
    return AxisLimits(
      xRange: xScale.displayRange(
        explicit: xLimits, values: sharingX.flatMap(\.limitValues.x),
        sticky: sharingX.flatMap(\.stickyValues.x)),
      yRange: yScale.displayRange(
        explicit: yLimits, values: artists.flatMap(\.limitValues.y),
        sticky: artists.flatMap(\.stickyValues.y)))
  }
}

// MARK: - Display range per scale

extension AxisScale {

  /// The range to display for `values`, or for `explicit` when given.
  /// - Parameters:
  ///   - values: On a linear axis they are computed only when there is no explicit range,
  ///     because an image has very many. A log axis always computes them, for the parts of
  ///     an explicit range that it cannot show.
  ///   - sticky: Values that the range for `values` does not go beyond.
  func displayRange(
    explicit: DataRange?, values: @autoclosure () -> [Double],
    sticky: @autoclosure () -> [Double] = []
  ) -> DataRange {
    switch self {
    case .linear:
      let data = explicit ?? DataRange.from(values())
      let range = (data ?? DataRange(min: 0, max: 1)).expanded(by: 0.05).niceExpanded().range
      guard explicit == nil, let data else { return range }
      return range.stopped(at: sticky(), around: data)
    case .log:
      return Self.logRange(explicit: explicit, values: values(), sticky: sticky())
    }
  }

  /// Explicit limits are used as given; a non-positive lower limit, which a log
  /// axis cannot show, is replaced by the automatic one.
  private static func logRange(
    explicit: DataRange?, values: [Double], sticky: [Double]
  ) -> DataRange {
    let automatic = decadeRange(covering: values, sticky: sticky)
    guard let explicit, explicit.max > 0 else { return automatic }
    let lower = explicit.min > 0 ? explicit.min : min(automatic.min, explicit.max / 10)
    return lower < explicit.max ? DataRange(min: lower, max: explicit.max) : automatic
  }

  /// The smallest range of whole decades covering the positive `values`, or up to a
  /// positive `sticky` value that comes first.
  private static func decadeRange(covering values: [Double], sticky: [Double]) -> DataRange {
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
      .stopped(at: sticky, around: DataRange(min: smallest, max: largest))
  }
}

extension DataRange {

  /// This range, going no further on each side than the first of the `sticky` values
  /// at or beyond the end of `data`.
  fileprivate func stopped(at sticky: [Double], around data: DataRange) -> DataRange {
    let below = sticky.filter { $0 <= data.min }.max() ?? min
    let above = sticky.filter { $0 >= data.max }.min() ?? max
    let stopped = DataRange(min: Swift.max(min, below), max: Swift.min(max, above))
    // One value that is sticky itself would leave no range at all.
    return stopped.span > 0 ? stopped : self
  }
}
