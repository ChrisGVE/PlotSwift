//
//  DrawingContext.swift
//  PlotSwift
//
//  Retained-mode drawing context for vector graphics.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import CoreText
import Foundation

#if canImport(ImageIO)
  import ImageIO
#endif
#if canImport(UniformTypeIdentifiers)
  import UniformTypeIdentifiers
#endif
#if os(macOS)
  import AppKit
#elseif canImport(UIKit)
  import UIKit
#endif

// MARK: - DrawingContext

/// A retained-mode drawing context that stores vector commands for scale-free rendering.
///
/// DrawingContext is the primary interface for creating vector graphics in PlotSwift.
/// All drawing operations are stored as ``DrawingCommand`` instances that can later
/// be rendered to PNG, PDF, or SVG at any resolution.
///
/// ## Basic Usage
///
/// ```swift
/// let ctx = DrawingContext()
///
/// // Draw a filled rectangle
/// ctx.setFillColor(.blue)
/// ctx.rect(50, 50, 200, 150)
/// ctx.fillPath()
///
/// // Export to PNG
/// let data = ctx.renderToPNG(size: CGSize(width: 400, height: 300))
/// ```
///
/// ## Coordinate System
///
/// The coordinate system uses mathematical conventions: origin at bottom-left,
/// y-axis pointing upward. This is automatically converted to screen coordinates
/// during rendering.
public final class DrawingContext {
  /// All drawing commands stored in execution order.
  public private(set) var commands: [DrawingCommand] = []

  /// What the artists drew, in the order of the commands; see ``pick(at:radius:)``.
  var drawnParts: [DrawnPart] = []
  /// The artist that is drawing now, if any.
  var openPart: DrawnPart?
  /// How often the drawing was cleared; see ``commands(addedBy:)``.
  var clearings = 0

  /// The transform of every saved state, and the current one last. A pushed transform
  /// and a saved state are ended in the reverse order of their start, by either of
  /// ``popTransform()`` and ``restoreState()``, as in Core Graphics.
  private var transformStack: [CGAffineTransform] = [.identity]
  /// How many entries of the stack cannot be ended: the first one, and those that
  /// ``isolateState(_:)`` protects.
  private var protectedDepth = 1
  /// Whether something was added to a path that is not painted yet.
  private var hasUnpaintedPath = false

  /// The current transformation matrix (top of the transform stack).
  public var currentTransform: CGAffineTransform {
    transformStack.last ?? .identity
  }

  /// The bounding rectangle of all drawing commands.
  ///
  /// Computes the minimal rectangle that contains all drawn content,
  /// including expansion for the current stroke width at the time each
  /// geometry command is issued and application of the active
  /// translation offset from the transform stack (MVP: translation only).
  ///
  /// Returns `.zero` if no drawing commands have been added.
  public var bounds: CGRect {
    var minX = Double.infinity
    var minY = Double.infinity
    var maxX = -Double.infinity
    var maxY = -Double.infinity

    // Track the stroke width and translation stack during command replay.
    var currentStrokeWidth: Double = 1.0
    var txStack: [CGAffineTransform] = [.identity]

    /// Apply the current transform to a data-space point.
    func transformed(_ x: Double, _ y: Double) -> (Double, Double) {
      let t = txStack.last ?? .identity
      let pt = CGPoint(x: x, y: y).applying(t)
      return (Double(pt.x), Double(pt.y))
    }

    for command in commands.withoutDiscardedPaths {
      switch command {
      case .setStrokeWidth(let width):
        currentStrokeWidth = width

      case .pushTransform(let t):
        let combined = (txStack.last ?? .identity).concatenating(t)
        txStack.append(combined)

      case .popTransform:
        if txStack.count > 1 { txStack.removeLast() }

      case .moveTo(let x, let y), .lineTo(let x, let y):
        let hw = currentStrokeWidth / 2
        let (tx, ty) = transformed(x, y)
        minX = Swift.min(minX, tx - hw); maxX = Swift.max(maxX, tx + hw)
        minY = Swift.min(minY, ty - hw); maxY = Swift.max(maxY, ty + hw)

      case .curveTo(let cp1x, let cp1y, let cp2x, let cp2y, let x, let y):
        let hw = currentStrokeWidth / 2
        for (px, py) in [(cp1x, cp1y), (cp2x, cp2y), (x, y)] {
          let (tx, ty) = transformed(px, py)
          minX = Swift.min(minX, tx - hw); maxX = Swift.max(maxX, tx + hw)
          minY = Swift.min(minY, ty - hw); maxY = Swift.max(maxY, ty + hw)
        }

      case .quadCurveTo(let cpx, let cpy, let x, let y):
        let hw = currentStrokeWidth / 2
        for (px, py) in [(cpx, cpy), (x, y)] {
          let (tx, ty) = transformed(px, py)
          minX = Swift.min(minX, tx - hw); maxX = Swift.max(maxX, tx + hw)
          minY = Swift.min(minY, ty - hw); maxY = Swift.max(maxY, ty + hw)
        }

      case .rect(let x, let y, let w, let h):
        let hw = currentStrokeWidth / 2
        for (px, py) in [(x, y), (x + w, y + h)] {
          let (tx, ty) = transformed(px, py)
          minX = Swift.min(minX, tx - hw); maxX = Swift.max(maxX, tx + hw)
          minY = Swift.min(minY, ty - hw); maxY = Swift.max(maxY, ty + hw)
        }

      case .ellipse(let cx, let cy, let rx, let ry):
        let hw = currentStrokeWidth / 2
        let (tcx, tcy) = transformed(cx, cy)
        minX = Swift.min(minX, tcx - rx - hw); maxX = Swift.max(maxX, tcx + rx + hw)
        minY = Swift.min(minY, tcy - ry - hw); maxY = Swift.max(maxY, tcy + ry + hw)

      case .arc(let cx, let cy, let r, _, _, _):
        let hw = currentStrokeWidth / 2
        let (tcx, tcy) = transformed(cx, cy)
        minX = Swift.min(minX, tcx - r - hw); maxX = Swift.max(maxX, tcx + r + hw)
        minY = Swift.min(minY, tcy - r - hw); maxY = Swift.max(maxY, tcy + r + hw)

      case .text(_, let x, let y, _):
        let (tx, ty) = transformed(x, y)
        minX = Swift.min(minX, tx); maxX = Swift.max(maxX, tx)
        minY = Swift.min(minY, ty); maxY = Swift.max(maxY, ty)

      case .marker(_, let x, let y, let size):
        let (tx, ty) = transformed(x, y)
        let half = size / 2
        minX = Swift.min(minX, tx - half); maxX = Swift.max(maxX, tx + half)
        minY = Swift.min(minY, ty - half); maxY = Swift.max(maxY, ty + half)

      default:
        break
      }
    }

    if minX == Double.infinity { return .zero }
    return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
  }

  public init() {}

  /// Removes all commands, and starts again as a new context.
  ///
  /// An artist may call it while it draws. It then goes on with an empty drawing: what
  /// was drawn before is gone, together with the clip, the opacity and the states that
  /// were open.
  public func clear() {
    commands.removeAll()
    forgetParts()
    transformStack = [.identity]
    protectedDepth = 1
    hasUnpaintedPath = false
  }

  /// Number of commands
  public var commandCount: Int {
    commands.count
  }

  // MARK: - Path Construction

  public func moveTo(_ x: Double, _ y: Double) {
    addToPath(.moveTo(x: x, y: y))
  }

  public func lineTo(_ x: Double, _ y: Double) {
    addToPath(.lineTo(x: x, y: y))
  }

  public func curveTo(
    cp1x: Double, cp1y: Double,
    cp2x: Double, cp2y: Double,
    x: Double, y: Double
  ) {
    addToPath(.curveTo(cp1x: cp1x, cp1y: cp1y, cp2x: cp2x, cp2y: cp2y, x: x, y: y))
  }

  public func quadCurveTo(cpx: Double, cpy: Double, x: Double, y: Double) {
    addToPath(.quadCurveTo(cpx: cpx, cpy: cpy, x: x, y: y))
  }

  public func closePath() {
    addToPath(.closePath)
  }

  // MARK: - Shapes

  public func rect(_ x: Double, _ y: Double, _ width: Double, _ height: Double) {
    addToPath(.rect(x: x, y: y, width: width, height: height))
  }

  public func ellipse(cx: Double, cy: Double, rx: Double, ry: Double) {
    addToPath(.ellipse(cx: cx, cy: cy, rx: rx, ry: ry))
  }

  public func circle(cx: Double, cy: Double, r: Double) {
    ellipse(cx: cx, cy: cy, rx: r, ry: r)
  }

  public func arc(
    cx: Double, cy: Double, r: Double,
    startAngle: Double, endAngle: Double,
    clockwise: Bool = false
  ) {
    addToPath(
      .arc(
        cx: cx, cy: cy, r: r,
        startAngle: startAngle, endAngle: endAngle,
        clockwise: clockwise
      ))
  }

  // MARK: - Text

  public func text(_ string: String, x: Double, y: Double, style: TextStyle = TextStyle()) {
    commands.append(.text(string, x: x, y: y, style: style))
  }

  // MARK: - Markers

  /// Draw a marker at the specified position.
  public func drawMarker(
    style: MarkerStyle, x: Double, y: Double, size: Double = 6.0
  ) {
    guard style != .none else { return }
    commands.append(.marker(style: style, x: x, y: y, size: size))
  }

  // MARK: - Transform Stack

  public func pushTransform(_ transform: CGAffineTransform) {
    let combined = currentTransform.concatenating(transform)
    transformStack.append(combined)
    commands.append(.pushTransform(transform))
  }

  public func popTransform() {
    endState(with: .popTransform)
  }

  public func translate(_ tx: Double, _ ty: Double) {
    pushTransform(CGAffineTransform(translationX: tx, y: ty))
  }

  public func scale(_ sx: Double, _ sy: Double) {
    pushTransform(CGAffineTransform(scaleX: sx, y: sy))
  }

  public func rotate(_ angle: Double) {
    pushTransform(CGAffineTransform(rotationAngle: angle))
  }

  // MARK: - Style State

  public func setStrokeColor(_ color: Color) {
    commands.append(.setStrokeColor(color))
  }

  public func setStrokeWidth(_ width: Double) {
    commands.append(.setStrokeWidth(width))
  }

  public func setStrokeStyle(_ style: LineStyle) {
    commands.append(.setStrokeStyle(style))
  }

  public func setFillColor(_ color: Color) {
    commands.append(.setFillColor(color))
  }

  public func setAlpha(_ alpha: Double) {
    commands.append(.setAlpha(alpha))
  }

  // MARK: - Drawing Operations

  public func strokePath() {
    endPath(with: .strokePath)
  }

  public func fillPath() {
    endPath(with: .fillPath)
  }

  public func fillAndStrokePath() {
    endPath(with: .fillAndStrokePath)
  }

  private func addToPath(_ command: DrawingCommand) {
    commands.append(command)
    hasUnpaintedPath = true
  }

  private func endPath(with command: DrawingCommand) {
    commands.append(command)
    hasUnpaintedPath = false
  }

  /// Forgets a path that was not painted. A saved state does not hold the path, so that
  /// restoring one does not end it.
  private func discardUnpaintedPath() {
    if hasUnpaintedPath { endPath(with: .beginPath) }
  }

  // MARK: - State Management

  public func saveState() {
    transformStack.append(currentTransform)
    commands.append(.saveState)
  }

  public func restoreState() {
    endState(with: .restoreState)
  }

  private func endState(with command: DrawingCommand) {
    guard transformStack.count > protectedDepth else { return }
    transformStack.removeLast()
    commands.append(command)
  }

  /// Runs `body`, and ends every state that it leaves open. It cannot end one that was
  /// open before: a call without a counterpart in `body` does nothing.
  ///
  /// A path that is not painted ends as well, one from before with the start of `body`
  /// and one of `body` with its end.
  func isolateState(_ body: () -> Void) {
    discardUnpaintedPath()
    saveState()
    let outerDepth = protectedDepth
    protectedDepth = transformStack.count
    body()
    discardUnpaintedPath()
    // Counted once: a loop until the depth is right would never end if it was wrong.
    for _ in 0..<max(transformStack.count - protectedDepth, 0) { restoreState() }
    // The states from before are gone when `body` cleared the drawing.
    protectedDepth = min(outerDepth, transformStack.count)
    restoreState()
  }

  // MARK: - Clipping

  /// Limits what is drawn from here on to a rectangle, within the clips already set. It
  /// holds until the state in which it was set ends, or until ``resetClip()``.
  ///
  /// A clip ends a path that waits to be painted, as in Core Graphics: what was added to
  /// the path before is not drawn.
  public func clipRect(_ x: Double, _ y: Double, _ width: Double, _ height: Double) {
    discardUnpaintedPath()
    commands.append(.clipRect(x: x, y: y, width: width, height: height))
  }

  public func resetClip() {
    commands.append(.resetClip)
  }
}
