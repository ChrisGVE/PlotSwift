//
//  Aspect.swift
//  PlotSwift
//
//  The ratio between the units of both axes, and how a plot takes it on: by a smaller
//  box or by wider limits. The rules are those of matplotlib's `apply_aspect`.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation

// MARK: - Aspect

/// How long a unit of the y-axis is drawn, compared with a unit of the x-axis.
///
/// A number can be given in its place: `try axes.setAspect(2)`.
public enum Aspect: Equatable, Sendable {
  /// The plot fills its place, whatever the units become.
  case auto
  /// Both units have the same length, so that a circle is round.
  case equal
  /// A unit of y is this many times as long as a unit of x.
  case ratio(Double)

  /// The number that the case stands for; `nil` for ``auto``.
  var value: Double? {
    switch self {
    case .auto: return nil
    case .equal: return 1
    case .ratio(let value): return value
    }
  }
}

extension Aspect: ExpressibleByFloatLiteral, ExpressibleByIntegerLiteral {
  public init(floatLiteral value: Double) { self = .ratio(value) }
  public init(integerLiteral value: Int) { self = .ratio(Double(value)) }
}

// MARK: - Adjustable

/// What gives way so that a plot has the aspect that was asked for.
public enum Adjustable: Sendable {
  /// The box: the plot becomes smaller within its place.
  case box
  /// The limits: one axis shows more, also where its limits were set.
  case datalim
}

// MARK: - Anchor

/// Where a box that is smaller than its place stands in it, as a point of the compass.
public enum Anchor: Sendable, CaseIterable {
  case center
  case southWest, south, southEast
  case east
  case northEast, north, northWest
  case west

  /// The part of the free space that lies to the left of the box, and above it.
  fileprivate var share: (left: Double, above: Double) {
    let left: Double
    switch self {
    case .southWest, .west, .northWest: left = 0
    case .south, .center, .north: left = 0.5
    case .southEast, .east, .northEast: left = 1
    }
    switch self {
    case .northWest, .north, .northEast: return (left, 0)
    case .west, .center, .east: return (left, 0.5)
    case .southWest, .south, .southEast: return (left, 1)
    }
  }
}

// MARK: - AspectSettings

/// What was asked of the shape of an axes.
struct AspectSettings {
  var aspect = Aspect.auto
  var adjustable = Adjustable.box
  var anchor = Anchor.center
  /// The height of the box divided by its width, when that was asked for.
  var boxAspect: Double?

  /// The height of the box divided by its width, for a plot with `limits`; `nil` when
  /// the box fills its place.
  /// - Parameter limits: Computed only when they are needed.
  func boxRatio(for limits: @autoclosure () -> ScaledLimits) -> Double? {
    if adjustable == .box, let value = aspect.value {
      let limits = limits()
      return value * limits.y.length / limits.x.length
    }
    return boxAspect
  }
}

extension PlotArea {

  /// The largest area within this one whose plot rectangle has the height `ratio` times
  /// its width. The margins stay as they are, so that title and labels follow the plot.
  func shrunk(to ratio: Double, anchor: Anchor) -> PlotArea {
    let place = plotRect
    guard ratio > 0, ratio.isFinite, place.width > 0, place.height > 0 else { return self }
    var size = CGSize(width: place.width, height: place.width * ratio)
    if size.height > place.height {
      size = CGSize(width: place.height / ratio, height: place.height)
    }
    let share = anchor.share
    let origin = CGPoint(
      x: place.minX + share.left * (place.width - size.width),
      y: place.minY + share.above * (place.height - size.height))
    return PlotArea(
      bounds: CGRect(
        x: origin.x - margins.left, y: origin.y - margins.top,
        width: size.width + margins.left + margins.right,
        height: size.height + margins.top + margins.bottom),
      margins: margins)
  }
}

// MARK: - Wider limits

/// The limits of one axis, or the extent of its data, as positions on its scale.
struct ScaledRange {
  let scale: AxisScale
  let low: Double
  let high: Double

  init(_ range: DataRange, on scale: AxisScale) {
    // A value without a logarithm is as far down as in matplotlib.
    let position = { (value: Double) in
      scale == .log && value <= 0 ? -1000 : scale.position(of: value)
    }
    (self.scale, low, high) = (scale, position(range.ordered.min), position(range.ordered.max))
  }

  /// Never zero, so that it can be divided by.
  var length: Double { max(high - low, 1e-30) }

  /// The limits around the same middle with another length.
  func resized(to length: Double) -> DataRange {
    let middle = (low + high) / 2
    return DataRange(
      min: scale.value(at: middle - length / 2), max: scale.value(at: middle + length / 2))
  }
}

/// The limits of both axes as positions on their scales.
struct ScaledLimits {
  let x: ScaledRange
  let y: ScaledRange

  /// The limits of one axis that give the plot an aspect, and those of the other as they
  /// are. The result runs from low to high.
  /// - Parameters:
  ///   - aspect: See ``Aspect/ratio(_:)``.
  ///   - box: The rectangle of the plot.
  ///   - data: The extent of the data on each axis, if there are any.
  ///   - keepsX: Whether only the y-axis may change, because others share the x-axis.
  func adjusted(
    to aspect: Double, in box: CGRect, data: (x: ScaledRange?, y: ScaledRange?), keepsX: Bool
  ) -> (x: DataRange?, y: DataRange?) {
    guard box.width > 0, box.height > 0 else { return (nil, nil) }
    /// The length of y that goes with a length of 1 along x.
    let ratio = box.height / box.width / aspect
    let (neededX, neededY) = (y.length / ratio, x.length * ratio)
    let growth = neededY / y.length - 1
    guard abs(growth) >= 0.005 else { return (nil, nil) }

    /// The length that the data take with their usual margin.
    let covered = { (range: ScaledRange?) in range.map { 1.05 * ($0.high - $0.low) } ?? -.infinity }
    let (dataX, dataY) = (covered(data.x), covered(data.y))
    var changesY = growth > 0
    if keepsX {
      changesY = true
    } else if x.length > dataX, y.length > dataY {
      // Both axes show more than the data. The one that can become shorter does, as long
      // as it still covers them.
      changesY = growth < 0 ? neededY > dataY : neededX < dataX
    }
    return changesY ? (nil, y.resized(to: neededY)) : (x.resized(to: neededX), nil)
  }
}
