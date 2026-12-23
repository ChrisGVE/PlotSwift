//
//  HeatmapData.swift
//  PlotSwift
//
//  A grid of colored cells: the artist of heatmap.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation

// MARK: - HeatmapData

/// A grid of cells colored by their values, returned by
/// ``Axes/heatmap(_:palette:annotate:fmt:)``.
public final class HeatmapData: Artist {
  /// Row-major 2D array; rows are y-axis, columns are x-axis.
  public var values: [[Double]]
  /// Color palette for mapping scalar values to color.
  public var palette: ColorPalette
  /// Whether to draw cell value text annotations.
  public var annotate: Bool
  /// Format string for cell annotations (e.g. `"%.1f"`).
  public var fmt: String
  /// Minimum value (maps to palette start).
  public var vmin: Double
  /// Maximum value (maps to palette end).
  public var vmax: Double

  public var label: String?
  public var zorder = Zorder.heatmap
  public var isVisible = true
  public var alpha = 1.0

  /// Creates a heatmap; see the properties for the meaning of each parameter.
  public init(
    values: [[Double]], palette: ColorPalette, annotate: Bool, fmt: String,
    vmin: Double, vmax: Double
  ) {
    self.values = values
    self.palette = palette
    self.annotate = annotate
    self.fmt = fmt
    self.vmin = vmin
    self.vmax = vmax
  }

  public func draw(in area: DrawingArea) {
    let rows = values.count
    for (row, line) in values.enumerated() {
      for (column, value) in line.prefix(values[0].count).enumerated() {
        let bottomLeft = area.point(Double(column), Double(rows - row - 1))
        let topRight = area.point(Double(column + 1), Double(rows - row))
        area.context.setFillColor(palette.color(for: value, from: vmin, to: vmax))
        area.context.rect(from: bottomLeft, to: topRight)
        area.context.fillPath()
        if annotate, value.isFinite {
          area.context.text(
            String(format: fmt, value),
            x: (bottomLeft.x + topRight.x) / 2, y: (bottomLeft.y + topRight.y) / 2,
            style: TextStyle(fontFamily: area.style.fontFamily, fontSize: 8, anchor: .middle))
        }
      }
    }
  }
}
