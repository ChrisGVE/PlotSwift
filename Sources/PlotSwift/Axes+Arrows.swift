//
//  Axes+Arrows.swift
//  PlotSwift
//
//  Draws the arrows of text annotations.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation

// MARK: - Annotation arrows

extension Axes {

  private enum ArrowShape {
    /// Length of an arrowhead along the shaft, and half its width across it.
    static let headLength = 8.0
    static let headHalfWidth = 3.0
    /// Sideways reach of the control point of a curved shaft, relative to the
    /// distance covered.
    static let bend = 0.25
    /// Half the width of a wedge at its wide end, on top of the line width.
    static let wedgeHalfWidth = 3.0
  }

  /// Draws an arrow from the text position to the annotated point, in pixels.
  func renderAnnotationArrow(
    _ context: DrawingContext,
    from start: (Double, Double), to target: (Double, Double),
    arrow: ArrowProps
  ) {
    guard let direction = unitVector(from: start, to: target) else { return }
    context.saveState()
    context.setStrokeColor(arrow.color)
    context.setFillColor(arrow.color)
    context.setStrokeWidth(arrow.lineWidth)
    switch arrow.arrowStyle {
    case .simple:
      renderSimpleArrow(context, from: start, to: target, direction: direction)
    case .fancy:
      renderCurvedArrow(context, from: start, to: target)
    case .wedge:
      renderWedge(
        context, from: start, to: target, direction: direction,
        halfWidth: ArrowShape.wedgeHalfWidth + arrow.lineWidth)
    }
    context.restoreState()
  }

  /// A straight line with an open head.
  private func renderSimpleArrow(
    _ context: DrawingContext,
    from start: (Double, Double), to target: (Double, Double), direction: (Double, Double)
  ) {
    context.moveTo(start.0, start.1)
    context.lineTo(target.0, target.1)
    context.strokePath()
    let head = headCorners(at: target, direction: direction)
    context.moveTo(head.left.0, head.left.1)
    context.lineTo(target.0, target.1)
    context.lineTo(head.right.0, head.right.1)
    context.strokePath()
  }

  /// A curved line with a filled head.
  private func renderCurvedArrow(
    _ context: DrawingContext, from start: (Double, Double), to target: (Double, Double)
  ) {
    let dx = target.0 - start.0
    let dy = target.1 - start.1
    let control = (
      (start.0 + target.0) / 2 + ArrowShape.bend * dy,
      (start.1 + target.1) / 2 - ArrowShape.bend * dx
    )
    // The curve reaches the target along the line from its control point.
    guard let direction = unitVector(from: control, to: target) else { return }
    let head = headCorners(at: target, direction: direction)
    context.moveTo(start.0, start.1)
    // Stop at the base of the head, so that the line does not blunt its tip.
    context.quadCurveTo(
      cpx: control.0, cpy: control.1,
      x: (head.left.0 + head.right.0) / 2, y: (head.left.1 + head.right.1) / 2)
    context.strokePath()
    context.moveTo(target.0, target.1)
    context.lineTo(head.left.0, head.left.1)
    context.lineTo(head.right.0, head.right.1)
    context.closePath()
    context.fillPath()
  }

  /// A filled triangle, wide at the text and pointed at the target.
  private func renderWedge(
    _ context: DrawingContext,
    from start: (Double, Double), to target: (Double, Double),
    direction: (Double, Double), halfWidth: Double
  ) {
    let (ux, uy) = direction
    context.moveTo(target.0, target.1)
    context.lineTo(start.0 + halfWidth * uy, start.1 - halfWidth * ux)
    context.lineTo(start.0 - halfWidth * uy, start.1 + halfWidth * ux)
    context.closePath()
    context.fillPath()
  }

  /// The two rear corners of an arrowhead with its tip at `tip`.
  private func headCorners(
    at tip: (Double, Double), direction: (Double, Double)
  ) -> (left: (Double, Double), right: (Double, Double)) {
    let (ux, uy) = direction
    let baseX = tip.0 - ArrowShape.headLength * ux
    let baseY = tip.1 - ArrowShape.headLength * uy
    let half = ArrowShape.headHalfWidth
    return (
      (baseX + half * uy, baseY - half * ux),
      (baseX - half * uy, baseY + half * ux)
    )
  }

  /// The direction from `a` to `b`, or `nil` when the points coincide.
  private func unitVector(
    from a: (Double, Double), to b: (Double, Double)
  ) -> (Double, Double)? {
    let dx = b.0 - a.0
    let dy = b.1 - a.1
    let length = (dx * dx + dy * dy).squareRoot()
    return length > 0 ? (dx / length, dy / length) : nil
  }
}
