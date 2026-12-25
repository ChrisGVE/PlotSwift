//
//  DrawingArea.swift
//  PlotSwift
//
//  What an artist needs to know about its surroundings while it draws, and the loop
//  that draws the artists of an axes or a figure in order.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation

// MARK: - DrawingArea

/// What an ``Artist`` draws on: where to draw, and how values become positions.
///
/// It is the plot rectangle of an ``Axes``. For an artist of a ``Figure`` it is the
/// whole figure, with limits from 0 to 1 on both axes.
public struct DrawingArea {
  /// Receives the drawing commands. Positions are in figure points, with y growing
  /// downwards.
  public let context: DrawingContext
  /// The axis limits in use.
  public let limits: AxisLimits
  /// The rectangle that the limits span, in figure points.
  public let rect: CGRect
  /// The fonts, colors and line widths of the axes.
  public let style: PlotStyle
  /// How x values map to positions.
  public let xScale: AxisScale
  /// How y values map to positions.
  public let yScale: AxisScale

  private let transform: AxesTransform
  /// The opacity in force, that of all enclosing artists together.
  private var opacity = 1.0

  init(
    context: DrawingContext, limits: AxisLimits, rect: CGRect, style: PlotStyle,
    xScale: AxisScale = .linear, yScale: AxisScale = .linear
  ) {
    self.context = context
    self.limits = limits
    self.rect = rect
    self.style = style
    self.xScale = xScale
    self.yScale = yScale
    transform = AxesTransform(
      limits: limits, xScale: xScale, yScale: yScale, pixelBounds: rect)
  }

  /// The position of a pair of values, in figure points.
  ///
  /// On a log axis a value of zero or less has no position; a line or bar that
  /// reaches one stops at the edge of the plot, which is what is returned. Use
  /// ``hasPosition(_:_:)`` to leave out a mark at such a place.
  public func point(_ x: Double, _ y: Double) -> CGPoint {
    let (px, py) = transform.dataToPixel(x: x, y: y)
    return CGPoint(x: px, y: py)
  }

  /// Whether both values have a position of their own: false for a value of zero or
  /// less on a log axis.
  public func hasPosition(_ x: Double, _ y: Double) -> Bool {
    transform.canPlace(x: x, y: y)
  }

  // MARK: Naming data items

  /// Names the data item that the commands inside `draw` show, so that
  /// ``DrawingContext/pick(at:radius:)`` returns it.
  ///
  /// ```swift
  /// for i in heights.indices {
  ///   area.item(i) { drawBar(i) }
  /// }
  /// ```
  public func item(_ index: Int, _ draw: () -> Void) {
    context.noteItem(index, draw)
  }

  /// Names a data item and its place on a mark that joins many, such as a line or a
  /// filled area. A point on the mark belongs to the item with the nearest place.
  /// - Parameter point: The place in figure points, as ``point(_:_:)`` returns it.
  public func item(_ index: Int, at point: CGPoint) {
    context.notePlace(of: index, at: point)
  }
}

// MARK: - Drawing in order

extension DrawingArea {

  /// Something the axes or the figure itself draws, with its place in the order.
  typealias FixedPart = (zorder: Double, draw: () -> Void)

  /// Draws the visible ones of `leaves` from the lowest `zorder` to the highest, and in
  /// the given order where it is equal. Each part of a group has its own place.
  /// - Parameters:
  ///   - fixed: Drawn between them, in this order; an artist with the same `zorder` as a
  ///     fixed part is drawn before it.
  ///   - clipping: Whether the leaves that want it are cut off at the edges of ``rect``.
  func draw(_ leaves: [Leaf], around fixed: [FixedPart] = [], clipping: Bool = false) {
    var waiting = fixed[...]
    // One clip holds for all artists in a row that need it. One for each would slow down
    // an image, whose cells are artists.
    var isClipping = false
    func clip(_ isWanted: Bool) {
      guard isWanted != isClipping else { return }
      isClipping = isWanted
      if isWanted {
        context.saveState()
        context.clipRect(rect.minX, rect.minY, rect.width, rect.height)
      } else {
        context.restoreState()
      }
    }
    // The sort of the standard library is stable.
    let ordered = leaves.filter(\.isVisible)
      .map { (leaf: $0, zorder: $0.artist.zorder) }
      .sorted { $0.zorder < $1.zorder }
    for (leaf, zorder) in ordered {
      while let next = waiting.first, next.zorder < zorder {
        clip(false)
        next.draw()
        waiting.removeFirst()
      }
      clip(clipping && leaf.clipsToAxes)
      context.note(leaf.outermost, item: leaf.item) {
        isolated(alpha: leaf.alpha) { leaf.artist.draw(in: $0) }
      }
    }
    clip(false)
    waiting.forEach { $0.draw() }
  }

  /// Runs `body` with an opacity, and ends every state that it sets or leaves open.
  func isolated(alpha: Double, _ body: (DrawingArea) -> Void) {
    var area = self
    area.opacity *= min(max(alpha, 0), 1)
    context.isolateState {
      if area.opacity != 1 { context.setAlpha(area.opacity) }
      body(area)
    }
  }
}

// MARK: - Shapes shared by the artists

extension DrawingContext {

  /// Adds a path through all `points`, without drawing it.
  func addLines(_ points: [CGPoint]) {
    guard let first = points.first else { return }
    moveTo(first.x, first.y)
    for point in points.dropFirst() { lineTo(point.x, point.y) }
  }

  /// Adds the rectangle with `a` and `b` as opposite corners, without drawing it.
  func rect(from a: CGPoint, to b: CGPoint) {
    rect(min(a.x, b.x), min(a.y, b.y), abs(b.x - a.x), abs(b.y - a.y))
  }

  /// Adds a rectangle, without drawing it.
  func rect(_ rect: CGRect) {
    self.rect(rect.minX, rect.minY, rect.width, rect.height)
  }
}
