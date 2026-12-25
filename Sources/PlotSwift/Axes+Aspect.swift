//
//  Axes+Aspect.swift
//  PlotSwift
//
//  Sets the shape of an Axes, and the settings that matplotlib bundles in `axis`.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import Foundation

// MARK: - Aspect

extension Axes {

  /// The ratio between a unit of y and a unit of x that was asked for.
  public var aspect: Aspect { shape.aspect }
  /// What gives way for the ``aspect``.
  public var adjustable: Adjustable { shape.adjustable }
  /// Where the box of the plot stands when it is smaller than its place.
  public var anchor: Anchor { shape.anchor }
  /// The height of the box divided by its width, if it was set.
  public var boxAspect: Double? { (twinParent ?? self).shape.boxAspect }

  /// Sets how long a unit of y is drawn, compared with a unit of x.
  ///
  /// ```swift
  /// try axes.setAspect(.equal)                        // circles are round
  /// try axes.setAspect(2, adjustable: .datalim)
  /// ```
  /// On a log axis a unit is a factor of ten.
  /// - Parameters:
  ///   - aspect: The ratio, as a case or a number.
  ///   - adjustable: What gives way: the box of the plot, or the limits of one axis.
  ///     `nil` keeps the present choice, at first ``Adjustable/box``.
  ///   - anchor: Where a smaller box stands in its place; `nil` keeps the present choice,
  ///     at first ``Anchor/center``.
  /// - Throws: ``PlotError`` when the ratio is not a finite number above zero, and for
  ///   ``Adjustable/box`` on a ``twinx()`` axes, which has the box of its parent.
  public func setAspect(
    _ aspect: Aspect, adjustable: Adjustable? = nil, anchor: Anchor? = nil
  ) throws {
    try requireRatio(aspect.value, "aspect")
    var settings = shape
    settings.aspect = aspect
    if let adjustable { settings.adjustable = adjustable }
    if let anchor { settings.anchor = anchor }
    try change(to: settings)
  }

  /// Sets what gives way for the aspect; see ``setAspect(_:adjustable:anchor:)``.
  public func setAdjustable(_ adjustable: Adjustable) throws {
    var settings = shape
    settings.adjustable = adjustable
    try change(to: settings)
  }

  /// Sets where the box of the plot stands when it is smaller than its place.
  public func setAnchor(_ anchor: Anchor) { shape.anchor = anchor }

  /// Sets the height of the box of the plot divided by its width, whatever the limits
  /// are; `nil` lets it fill its place again.
  ///
  /// An aspect that is set as well then changes the limits: the adjustable becomes
  /// ``Adjustable/datalim``, here and on every ``twinx()`` axes, which share the box.
  /// - Throws: ``PlotError`` when the ratio is not a finite number above zero.
  public func setBoxAspect(_ ratio: Double?) throws {
    try requireRatio(ratio, "ratio")
    let owner = twinParent ?? self
    owner.shape.boxAspect = ratio
    guard ratio != nil else { return }
    for axes in [owner] + owner.twins { axes.shape.adjustable = .datalim }
  }

  private func change(to settings: AspectSettings) throws {
    if twinParent != nil, settings.aspect != .auto, settings.adjustable == .box {
      throw PlotError.invalidArgument(
        name: "adjustable", reason: "must be .datalim on a twin, which has the box of its parent")
    }
    shape = settings
  }

  private func requireRatio(_ value: Double?, _ name: String) throws {
    if let value, !(value.isFinite && value > 0) {
      throw PlotError.invalidArgument(name: name, reason: "must be a finite number above 0")
    }
  }
}

// MARK: - axis

/// What ``Axes/axis(_:)`` sets, with the names of matplotlib.
public enum AxisOption: Sendable, CaseIterable {
  /// Shows the background, the frame, the ticks, the axis labels and the grid, if any.
  case on
  /// Hides them. Title, plots and legend stay.
  case off
  /// Units of the same length on both axes, by wider limits.
  case equal
  /// Units of the same length on both axes, by a smaller box. The limits are fixed.
  case scaled
  /// Fixes the limits around the present data. The margins stay, as in matplotlib.
  case tight
  /// Automatic limits, and a plot that fills its place.
  case auto
  /// The same as ``scaled``, for images.
  case image
  /// A square plot whose axes have the same length in units. The limits are fixed.
  case square
}

extension Axes {

  /// The limits in use, as ``viewLimits``.
  public func axis() -> AxisLimits { viewLimits }

  /// Applies one of the settings that belong together.
  ///
  /// All of them but ``AxisOption/on`` and ``AxisOption/off`` start from automatic limits
  /// and an automatic aspect.
  /// - Returns: The limits in use.
  /// - Throws: ``PlotError`` for ``AxisOption/scaled``, ``AxisOption/image`` and
  ///   ``AxisOption/square`` on a ``twinx()`` axes, which has the box of its parent.
  @discardableResult
  public func axis(_ option: AxisOption) throws -> AxisLimits {
    switch option {
    case .on, .off: showsAxis = option == .on
    case .auto, .tight: try changeShape(to: .auto, adjustable: nil)
    case .equal: try changeShape(to: .equal, adjustable: .datalim)
    case .scaled, .image, .square: try changeShape(to: .equal, adjustable: .box)
    }
    switch option {
    case .scaled, .image, .tight: autoscale(false)
    case .square:
      let (x, y) = (viewLimits.xRange, viewLimits.yRange)
      let length = max(abs(x.span), abs(y.span))
      xView.range = DataRange(min: x.min, max: x.min + (xAxisInverted ? -length : length))
      yView.range = DataRange(min: y.min, max: y.min + (yAxisInverted ? -length : length))
    case .on, .off, .auto, .equal: break
    }
    return viewLimits
  }

  /// Sets the limits that are given, and leaves the others as they are.
  /// - Returns: The limits in use.
  /// - Throws: ``PlotError`` when a limit is not a finite number.
  @discardableResult
  public func axis(
    xmin: Double? = nil, xmax: Double? = nil, ymin: Double? = nil, ymax: Double? = nil
  ) throws -> AxisLimits {
    for (value, name) in [(xmin, "xmin"), (xmax, "xmax"), (ymin, "ymin"), (ymax, "ymax")] {
      try requireFinite(value, name)
    }
    try setXLim(left: xmin, right: xmax)
    try setYLim(bottom: ymin, top: ymax)
    return viewLimits
  }

  /// Makes the limits automatic and sets the aspect, with the box in the middle.
  private func changeShape(to aspect: Aspect, adjustable: Adjustable?) throws {
    try setAspect(aspect, adjustable: adjustable, anchor: adjustable == .box ? .center : nil)
    autoscale()
  }
}
