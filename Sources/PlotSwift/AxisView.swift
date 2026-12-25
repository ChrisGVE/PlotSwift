//
//  AxisView.swift
//  PlotSwift
//
//  What was asked of the limits of one axis, and the limits that follow from it.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import Foundation

// MARK: - AxisView

/// What the user asked for the limits of one axis. The limits in use are computed from
/// it at every reading, so that an automatic limit follows the data.
struct AxisView {
  /// The limit at the left or bottom; `nil` is automatic.
  var start: Double?
  /// The limit at the right or top; `nil` is automatic.
  var end: Double?
  /// Whether the automatic limits run from high to low.
  var isInverted = false
  /// The space that the automatic limits leave on each side of the data, as a part of
  /// the length that the data take.
  var margin = 0.05

  /// Both limits, when both are set.
  var range: DataRange? {
    get {
      guard let start, let end else { return nil }
      return DataRange(min: start, max: end)
    }
    set { (start, end) = (newValue?.min, newValue?.max) }
  }

  /// Turns the axis round, with the limits that are set.
  mutating func invert() {
    (start, end) = (end, start)
    isInverted.toggle()
  }

  /// Makes both limits automatic, or fixes them where they are; `nil` does neither.
  /// - Parameters:
  ///   - tight: Whether the automatic limits lose their margin.
  ///   - inUse: The limits that the axis has now. Automatic ones keep their direction.
  mutating func autoscale(_ enable: Bool?, tight: Bool = false, inUse: DataRange) {
    if enable == true {
      isInverted = inUse.min > inUse.max
      range = nil
    } else if enable == false {
      range = inUse
    }
    if tight, enable != false { margin = 0 }
  }

  /// The limits in use on an axis with `scale`.
  /// - Parameter automatic: The range that follows from the data, from low to high. It is
  ///   computed only when it is needed, because an image has very many values.
  func limits(on scale: AxisScale, automatic: @autoclosure () -> DataRange) -> DataRange {
    if let range, scale.canShow(range.min), scale.canShow(range.max) {
      return scale.widened(range)
    }
    let data = automatic()
    func inUse(_ limit: Double?, automatic: Double, opposite: Double?) -> Double {
      guard let limit else { return automatic }
      if scale.canShow(limit) { return limit }
      // Zero or less is the lower end of a log axis, whichever way it runs. A tenth of the
      // other limit is used when all data lie above that one, so that the axis does not
      // turn round.
      guard let opposite, scale.canShow(opposite) else { return automatic }
      return min(data.min, opposite / 10)
    }
    let sides = isInverted ? data.reversed : data
    return scale.widened(
      DataRange(
        min: inUse(start, automatic: sides.min, opposite: end),
        max: inUse(end, automatic: sides.max, opposite: start)))
  }
}

// MARK: - Limits on a scale

extension AxisScale {

  /// Whether the scale has a position for `limit`.
  fileprivate func canShow(_ limit: Double) -> Bool { self == .linear || !(limit <= 0) }

  /// The limits that follow from the data, from low to high, as matplotlib's
  /// `autoscale_view` computes them.
  /// - Parameters:
  ///   - values: What the limits must cover. A value that is not finite does not count,
  ///     nor does one of zero or less on a log axis.
  ///   - sticky: Values that the margin does not go beyond.
  ///   - margin: See ``AxisView/margin``.
  func automaticRange(covering values: [Double], sticky: [Double], margin: Double) -> DataRange {
    let data: DataRange
    if let covering = extent(of: values) {
      data = widened(covering)
    } else if self == .log {
      data = DataRange(min: 1, max: 10)
    } else {
      return DataRange(min: 0, max: 1)
    }
    guard margin != 0 else { return data }
    let (low, high) = (position(of: data.min), position(of: data.max))
    let space = (high - low) * margin
    return DataRange(min: value(at: low - space), max: value(at: high + space))
      .stopped(at: sticky.filter(canShow), around: data)
  }

  /// The smallest and the largest of the `values` that the scale can show.
  private func extent(of values: [Double]) -> DataRange? {
    let shown = values.filter { $0.isFinite && canShow($0) }
    guard let low = shown.min(), let high = shown.max() else { return nil }
    return DataRange(min: low, max: high)
  }

  /// Where a value is along the axis, in a measure of its own.
  func position(of value: Double) -> Double { self == .log ? log10(value) : value }

  /// The value at a position; the inverse of ``position(of:)``.
  func value(at position: Double) -> Double {
    // A power of ten stays within what a Double can represent.
    self == .log ? pow(10, min(max(position, -307), 308)) : position
  }

  /// `range`, or a wider one around it when both ends are equal, as matplotlib's
  /// `nonsingular`.
  func widened(_ range: DataRange) -> DataRange {
    switch self {
    case .linear:
      let largest = max(abs(range.min), abs(range.max))
      guard abs(range.span) <= largest * 1e-15 else { return range }
      // Too close to zero for a part of the value to be a distance.
      if largest < 1e21 * .leastNormalMagnitude { return DataRange(min: -0.05, max: 0.05) }
      return DataRange(
        min: range.min - 0.05 * abs(range.min), max: range.max + 0.05 * abs(range.max))
    case .log:
      guard range.isEmpty, range.min > 0 else { return range }
      let exponent = log10(range.min)
      let (below, above) = (exponent.rounded(.down), exponent.rounded(.up))
      return DataRange(
        min: value(at: below == exponent ? below - 1 : below),
        max: value(at: above == exponent ? above + 1 : above))
    }
  }
}

extension DataRange {

  /// This range, going no further on each side than the first of the `sticky` values at
  /// the end of `data` or beyond it.
  fileprivate func stopped(at sticky: [Double], around data: DataRange) -> DataRange {
    // An end that was computed can miss the sticky value by a rounding error.
    let tolerance = 1e-5 * data.span
    let below = sticky.filter { $0 < data.min + tolerance }.max() ?? min
    let above = sticky.filter { $0 >= data.max - tolerance }.min() ?? max
    return DataRange(min: Swift.max(min, below), max: Swift.min(max, above))
  }
}
