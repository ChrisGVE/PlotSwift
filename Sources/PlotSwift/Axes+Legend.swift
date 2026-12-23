//
//  Axes+Legend.swift
//  PlotSwift
//
//  Draws the legend of an Axes.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation

// MARK: - Axes legend rendering

extension Axes {

  /// Draws the visible artists that have a label and are not kept out of the legend, see
  /// ``Artist/showsInLegend``, from the highest `zorder` to the
  /// lowest, and in the order they were added where it is equal.
  func renderLegend(in area: DrawingArea) {
    let (context, rect) = (area.context, area.rect)
    let entries = artists.leaves
      .filter { $0.isVisible && $0.artist.label != nil && $0.artist.showsInLegend }
      .sorted { $0.artist.zorder > $1.artist.zorder }
    guard !entries.isEmpty else { return }
    let lineH: Double = 18
    let pad: Double = 8
    let keySize = CGSize(width: 20, height: 10)
    let boxW: Double = 120
    let boxH = Double(entries.count) * lineH + pad * 2
    let origin = legendOrigin(rect: rect, boxWidth: boxW, boxHeight: boxH)
    context.saveState()
    context.setFillColor(Color(red: 1, green: 1, blue: 1, alpha: 0.85))
    context.rect(origin.x, origin.y, boxW, boxH)
    context.fillPath()
    context.setStrokeColor(.darkGray)
    context.setStrokeWidth(0.5)
    context.rect(origin.x, origin.y, boxW, boxH)
    context.strokePath()
    let labelStyle = TextStyle(
      fontFamily: style.fontFamily, fontSize: 10, anchor: .start)
    for (idx, entry) in entries.enumerated() {
      let y = origin.y + pad + Double(idx) * lineH + lineH / 2
      let key = CGRect(
        origin: CGPoint(x: origin.x + pad, y: y - keySize.height / 2), size: keySize)
      area.isolated(alpha: entry.alpha) { entry.artist.drawLegendKey(in: key, of: $0) }
      context.text(
        entry.artist.label ?? "", x: origin.x + pad + keySize.width + 4, y: y, style: labelStyle)
    }
    context.restoreState()
  }

  private func legendOrigin(rect: CGRect, boxWidth: Double, boxHeight: Double) -> (
    x: Double, y: Double
  ) {
    let pad: Double = 8
    switch legendPosition {
    case .topRight:
      return (Double(rect.maxX) - boxWidth - pad, Double(rect.minY) + pad)
    case .topLeft:
      return (Double(rect.minX) + pad, Double(rect.minY) + pad)
    case .bottomRight:
      return (Double(rect.maxX) - boxWidth - pad, Double(rect.maxY) - boxHeight - pad)
    case .bottomLeft:
      return (Double(rect.minX) + pad, Double(rect.maxY) - boxHeight - pad)
    }
  }
}

// MARK: - Samples shared by the artists

extension DrawingContext {

  /// Draws a line through the middle of `rect`.
  func drawLegendLine(in rect: CGRect, color: Color, width: Double) {
    setStrokeColor(color)
    setStrokeWidth(width)
    addLines([CGPoint(x: rect.minX, y: rect.midY), CGPoint(x: rect.maxX, y: rect.midY)])
    strokePath()
  }

  /// Fills `rect`, with an edge if one is given.
  func drawLegendBox(
    in rect: CGRect, color: Color, edgeColor: Color? = nil, edgeWidth: Double = 0
  ) {
    setFillColor(color)
    self.rect(rect)
    if let edgeColor, edgeWidth > 0 {
      setStrokeColor(edgeColor)
      setStrokeWidth(edgeWidth)
      fillAndStrokePath()
    } else {
      fillPath()
    }
  }
}
