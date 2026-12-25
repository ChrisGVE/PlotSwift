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
/// ``Axes/heatmap(_:palette:annotate:fmt:)``. The data item of a cell is
/// row × columns + column.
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
  public var clipsToAxes = true
  public var alpha = 1.0
  /// `false`: a color map has no sample to show in a legend.
  public var showsInLegend: Bool { false }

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

  /// The outline of the grid.
  public var limitValues: (x: [Double], y: [Double]) {
    guard let first = values.first, !first.isEmpty else { return ([], []) }
    return ([0, Double(first.count)], [0, Double(values.count)])
  }
  /// The outline of the grid: the cells reach the edges of the plot.
  public var stickyValues: (x: [Double], y: [Double]) { limitValues }

  public func draw(in area: DrawingArea) {
    for (row, line) in values.enumerated() {
      for (column, value) in line.prefix(values[0].count).enumerated() {
        area.item(row * values[0].count + column) {
          drawCell(value, row: row, column: column, in: area)
        }
      }
    }
  }

  private func drawCell(_ value: Double, row: Int, column: Int, in area: DrawingArea) {
    let fromBottom = values.count - row - 1
    let bottomLeft = area.point(Double(column), Double(fromBottom))
    let topRight = area.point(Double(column + 1), Double(fromBottom + 1))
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
