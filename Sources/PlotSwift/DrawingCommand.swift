//
//  DrawingCommand.swift
//  PlotSwift
//
//  Vector graphics operations for the retained-mode drawing system.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics

// MARK: - DrawingCommand

/// A single vector graphics operation stored in a ``DrawingContext``.
///
/// DrawingCommand represents all the operations that can be recorded
/// and later rendered. This retained-mode architecture enables scale-free
/// rendering and export to multiple formats.
public enum DrawingCommand: Equatable, Sendable {
  // Path construction
  case moveTo(x: Double, y: Double)
  case lineTo(x: Double, y: Double)
  case curveTo(cp1x: Double, cp1y: Double, cp2x: Double, cp2y: Double, x: Double, y: Double)
  case quadCurveTo(cpx: Double, cpy: Double, x: Double, y: Double)
  case closePath

  // Shapes
  case rect(x: Double, y: Double, width: Double, height: Double)
  case ellipse(cx: Double, cy: Double, rx: Double, ry: Double)
  case arc(
    cx: Double, cy: Double, r: Double, startAngle: Double, endAngle: Double,
    clockwise: Bool)

  // Text
  case text(String, x: Double, y: Double, style: TextStyle)

  // Markers
  case marker(style: MarkerStyle, x: Double, y: Double, size: Double)

  // Transform stack
  case pushTransform(CGAffineTransform)
  case popTransform

  // Style state
  case setStrokeColor(Color)
  case setStrokeWidth(Double)
  case setStrokeStyle(LineStyle)
  case setFillColor(Color)
  case setAlpha(Double)

  // Drawing operations
  case strokePath
  case fillPath
  case fillAndStrokePath
  /// Starts a new path, as `CGContext.beginPath()`: what was added to the last one and
  /// not painted is discarded.
  case beginPath

  // Clipping
  case clipRect(x: Double, y: Double, width: Double, height: Double)
  case resetClip

  // Save/restore graphics state
  case saveState
  case restoreState
}

// MARK: - Discarded paths

extension [DrawingCommand] {

  /// The commands without the paths that ``DrawingCommand/beginPath`` discards.
  var withoutDiscardedPaths: [DrawingCommand] {
    // Most drawings have none, and need no copy.
    guard contains(where: { if case .beginPath = $0 { return true } else { return false } })
    else { return self }
    var isDiscarded = false
    // From the last command to the first, what becomes of a path is known before its parts.
    let kept = reversed().filter { command in
      switch command {
      case .beginPath: isDiscarded = true
      case .strokePath, .fillPath, .fillAndStrokePath: isDiscarded = false
      case .moveTo, .lineTo, .curveTo, .quadCurveTo, .closePath, .rect, .ellipse, .arc:
        return !isDiscarded
      default: break
      }
      return true
    }
    return kept.reversed()
  }
}
