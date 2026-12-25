//
//  Axes+LimitSettings.swift
//  PlotSwift
//
//  Sets the limits of an Axes, and the direction in which its axes run. What follows
//  from the settings is computed in Axes+Limits.swift.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import Foundation

// MARK: - Limits that are set

extension Axes {

  /// The x-axis limits when both were set, otherwise `nil` (shared with ``twinx()``
  /// axes).
  ///
  /// Read ``viewLimits`` for the limits in use. Setting `nil` makes both limits
  /// automatic again, and the axis keeps the direction in which it runs.
  public var xLimits: DataRange? {
    get { xView.range }
    set {
      if newValue == nil { xView.isInverted = xAxisInverted }
      xView.range = newValue
    }
  }

  /// The y-axis limits when both were set, otherwise `nil`; see ``xLimits``.
  public var yLimits: DataRange? {
    get { yView.range }
    set {
      if newValue == nil { yView.isInverted = yAxisInverted }
      yView.range = newValue
    }
  }

  /// Sets both limits of the x-axis, which are shown exactly as given.
  ///
  /// With `min` greater than `max` the axis runs from high to low. Two equal limits are
  /// moved apart by 5% of their value on each side, or on a log axis to the next powers
  /// of ten. A log axis has no place for a limit of zero or less, and goes down to the
  /// lower one of its automatic limits instead.
  /// - Parameters:
  ///   - min: The limit at the left.
  ///   - max: The limit at the right.
  public func setXLim(_ min: Double, _ max: Double) {
    xLimits = DataRange(min: min, max: max)
  }

  /// Sets both limits of the y-axis, `min` at the bottom and `max` at the top; see
  /// ``setXLim(_:_:)``.
  public func setYLim(_ min: Double, _ max: Double) {
    yLimits = DataRange(min: min, max: max)
  }

  /// Sets one limit of the x-axis or both.
  ///
  /// A side that is left out keeps what it had. An automatic one goes on following the
  /// data, where matplotlib fixes it at its present value.
  ///
  /// ```swift
  /// try axes.setXLim(left: 0)
  /// ```
  /// - Returns: The limits in use.
  /// - Throws: ``PlotError`` when a limit is not a finite number.
  @discardableResult
  public func setXLim(left: Double? = nil, right: Double? = nil) throws -> DataRange {
    try requireFinite(left, "left")
    try requireFinite(right, "right")
    if let left { xView.start = left }
    if let right { xView.end = right }
    return viewLimits.xRange
  }

  /// Sets one limit of the y-axis or both; see ``setXLim(left:right:)``.
  @discardableResult
  public func setYLim(bottom: Double? = nil, top: Double? = nil) throws -> DataRange {
    try requireFinite(bottom, "bottom")
    try requireFinite(top, "top")
    if let bottom { yView.start = bottom }
    if let top { yView.end = top }
    return viewLimits.yRange
  }

  /// Sets the smaller limit of the x-axis, the greater one or both, and keeps the
  /// direction in which the axis runs.
  /// - Throws: ``PlotError`` when a limit is not a finite number.
  public func setXBound(lower: Double? = nil, upper: Double? = nil) throws {
    try xView.setBound(lower: lower, upper: upper, inUse: viewLimits.xRange)
  }

  /// Sets the smaller limit of the y-axis, the greater one or both, and keeps the
  /// direction in which the axis runs.
  /// - Throws: ``PlotError`` when a limit is not a finite number.
  public func setYBound(lower: Double? = nil, upper: Double? = nil) throws {
    try yView.setBound(lower: lower, upper: upper, inUse: viewLimits.yRange)
  }
}

extension AxisView {

  /// - Parameter inUse: The limits that the axis has now.
  fileprivate mutating func setBound(lower: Double?, upper: Double?, inUse: DataRange) throws {
    try requireFinite(lower, "lower")
    try requireFinite(upper, "upper")
    let isReversed = inUse.min > inUse.max
    let bounds = DataRange(min: lower ?? inUse.ordered.min, max: upper ?? inUse.ordered.max)
    if bounds.min > bounds.max {
      // In the wrong order, or beyond the other limit: both change places.
      range = isReversed ? bounds : bounds.reversed
      return
    }
    if let lower { if isReversed { end = lower } else { start = lower } }
    if let upper { if isReversed { start = upper } else { end = upper } }
  }
}

// MARK: - Direction

extension Axes {

  /// Turns the x-axis round, so that it runs from high to low, or back again.
  public func invertXAxis() { xView.invert() }

  /// Turns the y-axis round, so that it runs from high to low, or back again.
  ///
  /// Limits that were set change sides, and automatic ones follow the new direction.
  public func invertYAxis() { yView.invert() }

  /// Whether the x-axis runs from high to low (shared with ``twinx()`` axes).
  public var xAxisInverted: Bool {
    get { viewLimits.xRange.min > viewLimits.xRange.max }
    set { if newValue != xAxisInverted { invertXAxis() } }
  }

  /// Whether the y-axis runs from high to low.
  public var yAxisInverted: Bool {
    get { viewLimits.yRange.min > viewLimits.yRange.max }
    set { if newValue != yAxisInverted { invertYAxis() } }
  }
}
