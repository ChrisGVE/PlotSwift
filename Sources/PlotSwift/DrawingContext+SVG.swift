//
//  DrawingContext+SVG.swift
//  PlotSwift
//
//  SVG export for DrawingContext.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation

// MARK: - SVG Export

extension DrawingContext {

  /// Render to SVG string.
  ///
  /// The picture matches ``renderToPNG(size:scale:)``: drawing coordinates have
  /// their origin at the top left with y growing downwards, as in SVG.
  public func renderToSVG(size: CGSize) -> String {
    var writer = SVGWriter()
    for command in commands { writer.write(command) }
    return writer.document(size: size)
  }
}

// MARK: - SVGWriter

/// Replays drawing commands as SVG elements, following the CoreGraphics rules
/// that the PNG and PDF exports rely on:
///
/// - Shapes collect in one path, which is drawn only by a stroke or fill command.
/// - Colors, line settings, alpha, transform and clip belong to a graphics state
///   that is saved and restored as a whole.
private struct SVGWriter {

  /// Everything that a save/restore pair, or a push/pop of a transform, protects.
  private struct GraphicsState {
    var strokeColor = Color.black
    var fillColor = Color.black
    var strokeWidth = 1.0
    var strokeStyle = LineStyle.solid
    var alpha = 1.0
    /// SVG transform functions, outermost first.
    var transforms: [String] = []
    /// The clip path in force, if any.
    var clipID: String?

    var transformAttribute: String {
      transforms.isEmpty ? "" : " transform=\"\(transforms.joined(separator: " "))\""
    }
  }

  private var body = ""
  private var state = GraphicsState()
  private var savedStates: [GraphicsState] = []

  /// The clip paths, one on each line, in front of everything that uses them.
  private var definitions = ""
  /// The id of each clip path by its content, so that equal clips share one.
  private var clipIDs: [String: String] = [:]
  /// The clip of the group that the last element is in, if any. The group is still open.
  private var groupClipID: String?

  /// Path data waiting for a stroke or fill command.
  private var path = ""
  /// The transform in force when the path was started; it applies to all of it.
  private var pathTransform = ""

  // MARK: Document

  /// Returns the complete SVG document.
  mutating func document(size: CGSize) -> String {
    closeGroup()
    let width = Int(size.width)
    let height = Int(size.height)
    // CoreGraphics never draws a path that was not stroked or filled. Keep such a
    // path in the document, but invisible.
    let unpainted =
      path.isEmpty ? "" : "<path d=\"\(path)\" fill=\"none\" stroke=\"none\"\(pathTransform)/>\n"
    return """
      <?xml version="1.0" encoding="UTF-8"?>
      <svg width="\(width)" height="\(height)" viewBox="0 0 \(width) \(height)" \
      xmlns="http://www.w3.org/2000/svg">
      <rect width="100%" height="100%" fill="white"/>
      \(definitions)\(body)\(unpainted)</svg>
      """
  }

  // MARK: Commands

  mutating func write(_ command: DrawingCommand) {
    switch command {
    case .moveTo(let x, let y): append("M\(x),\(y) ")
    case .lineTo(let x, let y): append("L\(x),\(y) ")
    case .curveTo(let cp1x, let cp1y, let cp2x, let cp2y, let x, let y):
      append("C\(cp1x),\(cp1y) \(cp2x),\(cp2y) \(x),\(y) ")
    case .quadCurveTo(let cpx, let cpy, let x, let y): append("Q\(cpx),\(cpy) \(x),\(y) ")
    case .closePath: append("Z ")
    case .rect(let x, let y, let w, let h): append("M\(x),\(y) h\(w) v\(h) h\(-w) Z ")
    case .ellipse(let cx, let cy, let rx, let ry):
      append(
        "M\(cx + rx),\(cy) A\(rx),\(ry) 0 0,1 \(cx - rx),\(cy) "
          + "A\(rx),\(ry) 0 0,1 \(cx + rx),\(cy) Z ")
    case .arc(let cx, let cy, let r, let startAngle, let endAngle, let clockwise):
      append(
        arcPath(
          cx: cx, cy: cy, r: r,
          startAngle: startAngle, endAngle: endAngle, clockwise: clockwise))

    case .strokePath: paint(fill: false, stroke: true)
    case .fillPath: paint(fill: true, stroke: false)
    case .fillAndStrokePath: paint(fill: true, stroke: true)
    case .beginPath: path = ""

    case .text(let string, let x, let y, let style): writeText(string, x: x, y: y, style: style)
    case .marker(let style, let x, let y, let size): writeMarker(style, x: x, y: y, size: size)

    case .setStrokeColor(let color): state.strokeColor = color
    case .setStrokeWidth(let width): state.strokeWidth = width
    case .setStrokeStyle(let style): state.strokeStyle = style
    case .setFillColor(let color): state.fillColor = color
    case .setAlpha(let alpha): state.alpha = alpha

    case .pushTransform(let t):
      savedStates.append(state)
      state.transforms.append("matrix(\(t.a),\(t.b),\(t.c),\(t.d),\(t.tx),\(t.ty))")
    case .saveState: savedStates.append(state)
    case .popTransform, .restoreState:
      if let saved = savedStates.popLast() { state = saved }

    case .clipRect(let x, let y, let w, let h): clip(x: x, y: y, width: w, height: h)
    case .resetClip: state.clipID = nil
    }
  }

  // MARK: Paths

  private mutating func append(_ segment: String) {
    if path.isEmpty { pathTransform = state.transformAttribute }
    path += segment
  }

  /// Draws the collected path and starts a new one.
  private mutating func paint(fill: Bool, stroke: Bool) {
    guard !path.isEmpty else { return }
    let fillPart = fill ? fillAttributes : " fill=\"none\""
    let strokePart = stroke ? strokeAttributes : ""
    emit("<path d=\"\(path)\"\(fillPart)\(strokePart)\(pathTransform)/>")
    path = ""
  }

  private func arcPath(
    cx: Double, cy: Double, r: Double,
    startAngle: Double, endAngle: Double, clockwise: Bool
  ) -> String {
    func point(_ angle: Double) -> String { "\(cx + r * cos(angle)),\(cy + r * sin(angle))" }
    // An arc added to an open path is joined to it by a line.
    let start = (path.isEmpty ? "M" : "L") + point(startAngle)
    // With y pointing down, SVG's positive sweep is the direction of growing angles.
    let sweep = clockwise ? 0 : 1
    var span = endAngle - startAngle

    if abs(abs(span) - 2 * .pi) < 1e-10 {
      // One SVG arc cannot end where it starts, so a full circle takes two.
      return "\(start) A\(r),\(r) 0 0,\(sweep) \(point(startAngle + .pi)) "
        + "A\(r),\(r) 0 0,\(sweep) \(point(startAngle)) "
    }
    if clockwise && span > 0 { span -= 2 * .pi }
    if !clockwise && span < 0 { span += 2 * .pi }
    let largeArc = abs(span) > .pi ? 1 : 0
    return "\(start) A\(r),\(r) 0 \(largeArc),\(sweep) \(point(endAngle)) "
  }

  // MARK: Elements

  /// Adds an element to the document, inside the current clip.
  private mutating func emit(_ element: String) {
    // The clip goes on a group, so that the element's own transform does not move it. One
    // group holds all elements in a row with the same clip.
    if state.clipID != groupClipID {
      closeGroup()
      if let id = state.clipID { body += "<g clip-path=\"url(#\(id))\">" }
      groupClipID = state.clipID
    }
    body += element
    body += "\n"
  }

  /// Ends the group of a clip, on the line of its last element.
  private mutating func closeGroup() {
    guard groupClipID != nil else { return }
    body.removeLast()
    body += "</g>\n"
    groupClipID = nil
  }

  /// Narrows the current clip to its intersection with a rectangle.
  private mutating func clip(x: Double, y: Double, width: Double, height: Double) {
    let outer = state.clipID.map { " clip-path=\"url(#\($0))\"" } ?? ""
    let content =
      "\(outer)><rect x=\"\(x)\" y=\"\(y)\" width=\"\(width)\" height=\"\(height)\""
      + "\(state.transformAttribute)/>"
    if clipIDs[content] == nil {
      let id = "clip\(clipIDs.count + 1)"
      clipIDs[content] = id
      definitions += "<defs><clipPath id=\"\(id)\"\(content)</clipPath></defs>\n"
    }
    state.clipID = clipIDs[content]
  }

  private mutating func writeText(_ string: String, x: Double, y: Double, style: TextStyle) {
    var font = "font-size=\"\(style.fontSize)\" font-family=\"\(escapeXML(style.fontFamily))\""
    switch style.fontWeight {
    case .bold: font += " font-weight=\"bold\""
    case .light: font += " font-weight=\"300\""
    case .normal: break
    }
    let alpha = style.color.alpha * state.alpha
    let opacity = alpha < 1 ? " opacity=\"\(alpha)\"" : ""
    // The PNG and PDF exports put the baseline a quarter of the line height below
    // y, about 0.3 em.
    emit(
      "<text x=\"\(x)\" y=\"\(y)\" dy=\"0.3em\" \(font) "
        + "text-anchor=\"\(style.anchor.rawValue)\" fill=\"\(style.color.toHex())\""
        + "\(opacity)\(state.transformAttribute)>\(escapeXML(string))</text>")
  }

  // MARK: Attributes

  private var strokeAttributes: String {
    var attrs = " stroke=\"\(state.strokeColor.toHex())\""
    let alpha = state.strokeColor.alpha * state.alpha
    if alpha < 1 { attrs += " stroke-opacity=\"\(alpha)\"" }
    attrs += " stroke-width=\"\(state.strokeWidth)\""
    if let pattern = state.strokeStyle.dashPattern {
      attrs += " stroke-dasharray=\"\(pattern.map { "\($0)" }.joined(separator: ","))\""
    }
    return attrs
  }

  private var fillAttributes: String {
    guard state.fillColor != .clear else { return " fill=\"none\"" }
    let alpha = state.fillColor.alpha * state.alpha
    let opacity = alpha < 1 ? " fill-opacity=\"\(alpha)\"" : ""
    return " fill=\"\(state.fillColor.toHex())\"\(opacity)"
  }

  // MARK: Markers

  private mutating func writeMarker(_ style: MarkerStyle, x: Double, y: Double, size: Double) {
    let half = size / 2
    let outline = "\(strokeAttributes)\(state.transformAttribute)"
    let paint = "\(fillAttributes)\(outline)"

    func polygon(_ points: [(Double, Double)]) -> String {
      let list = points.map { "\(x + $0.0),\(y + $0.1)" }.joined(separator: " ")
      return "<polygon points=\"\(list)\"\(paint)/>"
    }
    func line(_ from: (Double, Double), _ to: (Double, Double)) -> String {
      "<line x1=\"\(x + from.0)\" y1=\"\(y + from.1)\" "
        + "x2=\"\(x + to.0)\" y2=\"\(y + to.1)\"\(outline)/>"
    }

    switch style {
    case .circle:
      emit("<circle cx=\"\(x)\" cy=\"\(y)\" r=\"\(half)\"\(paint)/>")
    case .square:
      emit(
        "<rect x=\"\(x - half)\" y=\"\(y - half)\" "
          + "width=\"\(size)\" height=\"\(size)\"\(paint)/>")
    case .diamond:
      emit(polygon([(0, -half), (half, 0), (0, half), (-half, 0)]))
    case .triangleUp:
      emit(polygon([(0, -half), (half, half), (-half, half)]))
    case .triangleDown:
      emit(polygon([(0, half), (half, -half), (-half, -half)]))
    case .triangleLeft:
      emit(polygon([(-half, 0), (half, -half), (half, half)]))
    case .triangleRight:
      emit(polygon([(half, 0), (-half, -half), (-half, half)]))
    case .plus:
      emit(line((0, -half), (0, half)))
      emit(line((-half, 0), (half, 0)))
    case .cross:
      emit(line((-half, -half), (half, half)))
      emit(line((half, -half), (-half, half)))
    case .star:
      emit(
        polygon(
          (0..<10).map { i in
            let angle = Double(i) * .pi / 5 - .pi / 2
            let radius = i % 2 == 0 ? half : half * 0.4
            return (radius * cos(angle), radius * sin(angle))
          }))
    case .dot:
      emit(
        "<circle cx=\"\(x)\" cy=\"\(y)\" r=\"\(size * 0.15)\""
          + "\(fillAttributes)\(state.transformAttribute)/>")
    case .none:
      break
    }
  }

  // MARK: Helpers

  private func escapeXML(_ text: String) -> String {
    var result = text
    result = result.replacingOccurrences(of: "&", with: "&amp;")
    result = result.replacingOccurrences(of: "<", with: "&lt;")
    result = result.replacingOccurrences(of: ">", with: "&gt;")
    result = result.replacingOccurrences(of: "\"", with: "&quot;")
    result = result.replacingOccurrences(of: "'", with: "&apos;")
    return result
  }
}
