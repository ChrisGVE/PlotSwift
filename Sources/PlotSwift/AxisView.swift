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

  /// `range`, or a wider one around it when both ends are equal, as matplotlib's
  /// `nonsingular`.
  func widened(_ range: DataRange) -> DataRange {
    switch self {
    case .linear:
      let largest = max(abs(range.min), abs(range.max))
      guard abs(range.span) <= largest * 1e-15 else { return range }
      // Too close to zero to divide by.
      if largest < 1e21 * .leastNormalMagnitude { return DataRange(min: -0.05, max: 0.05) }
      return DataRange(
        min: range.min - 0.05 * abs(range.min), max: range.max + 0.05 * abs(range.max))
    case .log:
      guard range.isEmpty, range.min > 0 else { return range }
      let exponent = log10(range.min)
      let below = exponent.rounded(.down), above = exponent.rounded(.up)
      return DataRange(
        min: pow(10, below == exponent ? below - 1 : below),
        max: pow(10, above == exponent ? above + 1 : above))
    }
  }
}
