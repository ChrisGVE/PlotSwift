//
//  DrawingContext+Markers.swift
//  PlotSwift
//
//  Marker shapes, and their rendering for DrawingContext.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation

// MARK: - Marker shapes

extension MarkerStyle {

  /// Whether the shape is filled, stroked or both.
  var drawingMode: CGPathDrawingMode {
    switch self {
    case .plus, .cross: return .stroke
    case .dot: return .fill
    default: return .fillStroke
    }
  }

  /// The outline of the marker, in coordinates with y growing downwards.
  /// - Parameters:
  ///   - center: The center of the marker.
  ///   - size: The bounding size of the marker.
  func path(at center: CGPoint, size: Double) -> CGPath {
    let half = size / 2
    let path = CGMutablePath()

    func addPolygon(_ corners: [(Double, Double)]) {
      path.addLines(between: corners.map { CGPoint(x: center.x + $0.0, y: center.y + $0.1) })
      path.closeSubpath()
    }
    func addLine(_ from: (Double, Double), _ to: (Double, Double)) {
      path.move(to: CGPoint(x: center.x + from.0, y: center.y + from.1))
      path.addLine(to: CGPoint(x: center.x + to.0, y: center.y + to.1))
    }
    func square(_ side: Double) -> CGRect {
      CGRect(x: center.x - side / 2, y: center.y - side / 2, width: side, height: side)
    }

    switch self {
    case .circle: path.addEllipse(in: square(size))
    case .square: path.addRect(square(size))
    case .diamond: addPolygon([(0, -half), (half, 0), (0, half), (-half, 0)])
    case .triangleUp: addPolygon([(0, -half), (half, half), (-half, half)])
    case .triangleDown: addPolygon([(0, half), (half, -half), (-half, -half)])
    case .triangleLeft: addPolygon([(-half, 0), (half, -half), (half, half)])
    case .triangleRight: addPolygon([(half, 0), (-half, -half), (-half, half)])
    case .plus:
      addLine((0, -half), (0, half))
      addLine((-half, 0), (half, 0))
    case .cross:
      addLine((-half, -half), (half, half))
      addLine((half, -half), (-half, half))
    case .star:
      addPolygon(
        (0..<10).map { i in
          let angle = Double(i) * .pi / 5 - .pi / 2
          let radius = i % 2 == 0 ? half : half * 0.4
          return (radius * cos(angle), radius * sin(angle))
        })
    case .dot: path.addEllipse(in: square(size * 0.3))
    case .none: break
    }
    return path
  }
}

// MARK: - Marker Rendering

extension CGAffineTransform {
  /// Whether it maps everything onto a line or a point, but for rounding errors.
  fileprivate var isFlat: Bool {
    let (one, other) = (a * d, b * c)
    return abs(one - other) <= .ulpOfOne * (abs(one) + abs(other))
  }
}

extension DrawingContext {

  /// Renders a single marker shape into the given Core Graphics context. A path that
  /// waits there to be painted is not painted with it, and goes on waiting.
  /// - Parameters:
  ///   - style: The marker shape to draw.
  ///   - point: The center of the marker in pixel coordinates.
  ///   - size: The bounding size of the marker.
  ///   - context: The Core Graphics context that receives the drawing commands.
  func renderMarker(
    _ style: MarkerStyle, at point: CGPoint, size: Double, context: CGContext
  ) {
    // Under a transform without an area no marker shows, and the path could not come back:
    // it is handed over in the coordinates of the transform.
    guard !context.ctm.isFlat else { return }
    let waiting = context.path
    context.beginPath()
    context.addPath(style.path(at: point, size: size))
    context.drawPath(using: style.drawingMode)
    if let waiting { context.addPath(waiting) }
  }
}
