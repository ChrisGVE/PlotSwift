//
//  Axes+Limits.swift
//  PlotSwift
//
//  Reads the limits in use on an Axes, from its data and what was asked of them. They
//  are set in Axes+LimitSettings.swift, and computed in AxisView.swift.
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

  /// The limits in use on both axes. Those of x cover the data of every axes that shares
  /// this x-axis.
  internal func effectiveLimits() -> AxisLimits {
    // Error bars, violins, reference lines and spans, heatmaps and annotations name no
    // limit values yet (PLOT-9), so the automatic limits do not cover them.
    let owner = twinParent ?? self
    let sharingX = ([owner] + owner.twins).flatMap(\.artists)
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
