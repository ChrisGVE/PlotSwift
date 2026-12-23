//
//  ArrowProps+Drawing.swift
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

extension ArrowProps {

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

  /// Draws an arrow from the text position to the annotated point, in figure points.
  func draw(on context: DrawingContext, from start: CGPoint, to target: CGPoint) {
    guard let direction = unitVector(from: start, to: target) else { return }
    context.setStrokeColor(color)
    context.setFillColor(color)
    context.setStrokeWidth(lineWidth)
    switch arrowStyle {
    case .simple: drawSimple(on: context, from: start, to: target, direction: direction)
    case .fancy: drawCurved(on: context, from: start, to: target)
    case .wedge: drawWedge(on: context, from: start, to: target, direction: direction)
    }
  }

  /// A straight line with an open head.
  private func drawSimple(
    on context: DrawingContext, from start: CGPoint, to target: CGPoint, direction: CGVector
  ) {
    context.addLines([start, target])
    context.strokePath()
    let head = headCorners(at: target, direction: direction)
    context.addLines([head.left, target, head.right])
    context.strokePath()
  }

  /// A curved line with a filled head.
  private func drawCurved(on context: DrawingContext, from start: CGPoint, to target: CGPoint) {
    let dx = target.x - start.x
    let dy = target.y - start.y
    let control = CGPoint(
      x: (start.x + target.x) / 2 + ArrowShape.bend * dy,
      y: (start.y + target.y) / 2 - ArrowShape.bend * dx)
    // The curve reaches the target along the line from its control point.
    guard let direction = unitVector(from: control, to: target) else { return }
    let head = headCorners(at: target, direction: direction)
    context.moveTo(start.x, start.y)
    // Stop at the base of the head, so that the line does not blunt its tip.
    context.quadCurveTo(
      cpx: control.x, cpy: control.y,
      x: (head.left.x + head.right.x) / 2, y: (head.left.y + head.right.y) / 2)
    context.strokePath()
    context.addLines([target, head.left, head.right])
    context.closePath()
    context.fillPath()
  }

  /// A filled triangle, wide at the text and pointed at the target.
  private func drawWedge(
    on context: DrawingContext, from start: CGPoint, to target: CGPoint, direction: CGVector
  ) {
    let halfWidth = ArrowShape.wedgeHalfWidth + lineWidth
    context.addLines([
      target,
      CGPoint(x: start.x + halfWidth * direction.dy, y: start.y - halfWidth * direction.dx),
      CGPoint(x: start.x - halfWidth * direction.dy, y: start.y + halfWidth * direction.dx),
    ])
    context.closePath()
    context.fillPath()
  }

  /// The two rear corners of an arrowhead with its tip at `tip`.
  private func headCorners(
    at tip: CGPoint, direction: CGVector
  ) -> (left: CGPoint, right: CGPoint) {
    let baseX = tip.x - ArrowShape.headLength * direction.dx
    let baseY = tip.y - ArrowShape.headLength * direction.dy
    let half = ArrowShape.headHalfWidth
    return (
      CGPoint(x: baseX + half * direction.dy, y: baseY - half * direction.dx),
      CGPoint(x: baseX - half * direction.dy, y: baseY + half * direction.dx)
    )
  }

  /// The direction from `a` to `b`, or `nil` when the points coincide.
  private func unitVector(from a: CGPoint, to b: CGPoint) -> CGVector? {
    let dx = b.x - a.x
    let dy = b.y - a.y
    let length = (dx * dx + dy * dy).squareRoot()
    return length > 0 ? CGVector(dx: dx / length, dy: dy / length) : nil
  }
}
