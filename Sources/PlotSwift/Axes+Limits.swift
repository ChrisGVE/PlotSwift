//
//  Axes+Limits.swift
//  PlotSwift
//
//  Reads the limits in use on an Axes and the place of its plot, from its data and what
//  was asked of them. Limits are set in Axes+LimitSettings.swift and computed in
//  AxisView.swift; the shape is set in Axes+Aspect.swift and computed in Aspect.swift.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation

// MARK: - Effective limits

extension Axes {

  /// The limits in use, whether they were set or computed from the data, as
  /// matplotlib's `get_xlim` and `get_ylim` return them.
  ///
  /// The range of an axis that runs from high to low has a `min` greater than its `max`.
  public var viewLimits: AxisLimits { effectiveLimits() }

  /// Converts between data values and figure points, as matplotlib's `transData`.
  ///
  /// The conversion is that of the plot as it is now: ask for it again after a change
  /// of the data, the limits, the scales or the layout.
  public var dataTransform: any CoordinateTransform {
    let view = view
    return AxesTransform(
      limits: view.limits, xScale: xScale, yScale: yScale, pixelBounds: view.area.plotRect)
  }

  /// The place of the plot and the limits in use. One can follow from the other when the
  /// axes has an aspect, so everything that needs them reads both here.
  var view: (area: PlotArea, limits: AxisLimits) {
    let owner = twinParent ?? self
    let limits = limitsWithoutAspect()
    var area = owner.place.area
    let ratio = owner.shape.boxRatio(
      for: owner.scaled(owner === self ? limits : owner.limitsWithoutAspect()))
    if let ratio { area = area.shrunk(to: ratio, anchor: owner.shape.anchor) }

    guard shape.adjustable == .datalim, let aspect = shape.aspect.value else {
      return (area, limits)
    }
    let adjusted = scaled(limits).adjusted(
      to: aspect, in: area.plotRect,
      data: (
        DataRange.covering(dataAlongX.flatMap(\.limitValues.x)).map { ScaledRange($0, on: xScale) },
        DataRange.covering(artists.flatMap(\.limitValues.y)).map { ScaledRange($0, on: yScale) }
      ),
      keepsX: !owner.twins.isEmpty)
    func inUse(_ new: DataRange?, _ old: DataRange) -> DataRange {
      new.map { old.min > old.max ? $0.reversed : $0 } ?? old
    }
    return (
      area,
      AxisLimits(
        xRange: inUse(adjusted.x, limits.xRange), yRange: inUse(adjusted.y, limits.yRange))
    )
  }

  private func scaled(_ limits: AxisLimits) -> ScaledLimits {
    ScaledLimits(
      x: ScaledRange(limits.xRange, on: xScale), y: ScaledRange(limits.yRange, on: yScale))
  }

  /// The artists of every axes that shares this x-axis.
  private var dataAlongX: [any Artist] {
    let owner = twinParent ?? self
    return ([owner] + owner.twins).flatMap(\.artists)
  }

  /// The limits in use on both axes.
  func effectiveLimits() -> AxisLimits { view.limits }

  /// The limits that follow from the data and from what was asked of each axis alone.
  private func limitsWithoutAspect() -> AxisLimits {
    let owner = twinParent ?? self
    let sharingX = dataAlongX
    return AxisLimits(
      xRange: xView.limits(
        on: xScale,
        automatic: xScale.automaticRange(
          covering: sharingX.flatMap(\.limitValues.x),
          sticky: owner.useStickyEdges ? sharingX.flatMap(\.stickyValues.x) : [],
          margin: xView.margin)),
      yRange: yView.limits(
        on: yScale,
        automatic: yScale.automaticRange(
          covering: artists.flatMap(\.limitValues.y),
          sticky: useStickyEdges ? artists.flatMap(\.stickyValues.y) : [],
          margin: yView.margin)))
  }
}

extension DataRange {
  /// The range from the smallest to the largest of the `values` that are finite.
  fileprivate static func covering(_ values: [Double]) -> DataRange? {
    let finite = values.filter(\.isFinite)
    guard let low = finite.min(), let high = finite.max() else { return nil }
    return DataRange(min: low, max: high)
  }
}
