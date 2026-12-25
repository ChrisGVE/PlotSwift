//
//  Axes+Image.swift
//  PlotSwift
//
//  2D data visualization: imshow, pcolormesh, contour helpers.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation

// MARK: - Image-like plot types

extension Axes {

  /// Displays a 2D array as a colored image.
  ///
  /// Each element of `data` maps to a cell colored by the palette. Row 0 is rendered
  /// at the top of the plot area (matching matplotlib's default `origin='upper'`).
  ///
  /// - Parameters:
  ///   - data: A 2D array of Double values (rows of columns).
  ///   - palette: Color palette for mapping values (default: `.viridis`).
  ///   - vmin: Minimum value for color mapping (nil = data minimum).
  ///   - vmax: Maximum value for color mapping (nil = data maximum).
  ///   - interpolation: Reserved for future use.
  /// - Returns: The cells; the item of each is row × columns + column.
  @discardableResult
  public func imshow(
    _ data: [[Double]],
    palette: ColorPalette = .viridis,
    vmin: Double? = nil,
    vmax: Double? = nil,
    interpolation _: String = "nearest"
  ) -> ArtistGroup {
    let cells = group {
      guard !data.isEmpty, !data[0].isEmpty else { return }
      let rows = data.count
      let cols = data[0].count

      let allValues = data.flatMap { $0 }.filter { $0.isFinite }
      let lo = vmin ?? (allValues.min() ?? 0)
      let hi = vmax ?? (allValues.max() ?? 1)

      for r in 0..<rows {
        for c in 0..<min(cols, data[r].count) {
          let color = palette.color(for: data[r][c], from: lo, to: hi)
          let yFlipped = Double(rows - 1 - r)
          addImageCell(
            x: Double(c), y: yFlipped, width: 1, height: 1, color: color,
            item: r * cols + c)
        }
      }
    }
    if !cells.parts.isEmpty {
      cells.nameOutline(x: [0, Double(data[0].count)], y: [0, Double(data.count)])
    }
    return cells
  }

  /// Displays a pseudocolor mesh from 2D data with explicit grid coordinates.
  ///
  /// - Parameters:
  ///   - x: Column edge coordinates (length = cols + 1).
  ///   - y: Row edge coordinates (length = rows + 1).
  ///   - data: 2D values array (rows x cols).
  ///   - palette: Color palette for mapping.
  ///   - vmin: Minimum for color scale.
  ///   - vmax: Maximum for color scale.
  /// - Returns: The cells; the item of each is row × columns + column.
  @discardableResult
  public func pcolormesh(
    x: [Double], y: [Double], _ data: [[Double]],
    palette: ColorPalette = .viridis,
    vmin: Double? = nil, vmax: Double? = nil
  ) -> ArtistGroup {
    let cells = group {
      guard !data.isEmpty, !data[0].isEmpty else { return }
      let rows = data.count
      let cols = data[0].count
      guard x.count >= cols + 1, y.count >= rows + 1 else { return }

      let allValues = data.flatMap { $0 }.filter { $0.isFinite }
      let lo = vmin ?? (allValues.min() ?? 0)
      let hi = vmax ?? (allValues.max() ?? 1)

      for r in 0..<rows {
        for c in 0..<min(cols, data[r].count) {
          let color = palette.color(for: data[r][c], from: lo, to: hi)
          let cellX = x[c]
          let cellY = y[r]
          let cellW = x[c + 1] - x[c]
          let cellH = y[r + 1] - y[r]
          addImageCell(
            x: cellX, y: cellY, width: cellW, height: cellH, color: color,
            item: r * cols + c)
        }
      }
    }
    if !cells.parts.isEmpty {
      // An edge beyond the last cell does not count.
      cells.nameOutline(
        x: Array(x.prefix(data[0].count + 1)), y: Array(y.prefix(data.count + 1)))
    }
    return cells
  }

  /// Adds a single colored rectangle, which shows the data item `item`.
  internal func addImageCell(
    x: Double, y: Double, width: Double, height: Double, color: Color,
    item: Int
  ) {
    let cell = BarSeries(
      x: [x + width / 2], heights: [height], width: width,
      bottom: [y], color: color, edgeColor: color, edgeWidth: 0, label: nil)
    // The legend of matplotlib has no sample for an image or a QuadMesh either.
    cell.showsInLegend = false
    addArtist(cell, item: item)
  }
}

// MARK: - Color of a cell

extension ColorPalette {

  /// The color of `value` on a scale from `low` to `high`.
  ///
  /// As in matplotlib, a value that is not finite has no color, and a scale of no
  /// length gives the first color.
  func color(for value: Double, from low: Double, to high: Double) -> Color {
    guard value.isFinite else { return .clear }
    return color(at: high > low ? (value - low) / (high - low) : 0)
  }
}
