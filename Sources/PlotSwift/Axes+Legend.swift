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

// MARK: - LegendEntry

/// One line of the legend: a label and the sample drawn in front of it.
private struct LegendEntry {
  enum Sample {
    /// A line, for line and marker series.
    case line(color: Color, width: Double)
    /// A filled box, for bars and filled areas.
    case box(fill: Color, edge: Color?, edgeWidth: Double)
  }

  let label: String
  let sample: Sample
}

// MARK: - Axes legend rendering

extension Axes {

  /// The labelled items of this axes: lines and markers first, then bars, then
  /// filled areas, each in the order they were added.
  private var legendEntries: [LegendEntry] {
    let lines = dataSeries.compactMap { series in
      series.label.map {
        LegendEntry(
          label: $0,
          sample: .line(
            color: series.color,
            width: series.lineWidth > 0 ? series.lineWidth : style.lineWidth))
      }
    }
    let bars = barSeriesList.compactMap { bar in
      bar.label.map {
        LegendEntry(
          label: $0,
          sample: .box(fill: bar.color, edge: bar.edgeColor, edgeWidth: bar.edgeWidth))
      }
    }
    let fills = fillBetweens.compactMap { fill in
      fill.label.map {
        LegendEntry(
          label: $0,
          sample: .box(fill: fill.color.withAlpha(fill.alpha), edge: nil, edgeWidth: 0))
      }
    }
    return lines + bars + fills
  }

  func renderLegend(_ context: DrawingContext, rect: CGRect) {
    let entries = legendEntries
    guard !entries.isEmpty else { return }
    let lineH: Double = 18
    let pad: Double = 8
    let swatchW: Double = 20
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
      renderSample(entry.sample, context, x: origin.x + pad, y: y, width: swatchW)
      context.text(entry.label, x: origin.x + pad + swatchW + 4, y: y, style: labelStyle)
    }
    context.restoreState()
  }

  /// Draws a legend sample starting at `x` and centred vertically on `y`.
  private func renderSample(
    _ sample: LegendEntry.Sample, _ context: DrawingContext,
    x: Double, y: Double, width: Double
  ) {
    switch sample {
    case .line(let color, let lineWidth):
      context.setStrokeColor(color)
      context.setStrokeWidth(lineWidth)
      context.moveTo(x, y)
      context.lineTo(x + width, y)
      context.strokePath()
    case .box(let fill, let edge, let edgeWidth):
      let height: Double = 10
      context.setFillColor(fill)
      context.rect(x, y - height / 2, width, height)
      if let edge, edgeWidth > 0 {
        context.setStrokeColor(edge)
        context.setStrokeWidth(edgeWidth)
        context.fillAndStrokePath()
      } else {
        context.fillPath()
      }
    }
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
