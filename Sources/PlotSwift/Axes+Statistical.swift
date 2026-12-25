//
//  Axes+Statistical.swift
//  PlotSwift
//
//  Statistical plot extensions on Axes: box plot, violin plot, KDE, ECDF, heatmap.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import Foundation

// MARK: - Axes + Statistical

extension Axes {

  // MARK: Box plot

  /// Draws box plots for one or more datasets.
  ///
  /// Each box spans Q1 to Q3, with a median line. Whiskers extend to 1.5 × IQR
  /// (clamped to actual data). Points beyond the whiskers are drawn as outliers.
  ///
  /// - Parameters:
  ///   - data: One array per group.
  ///   - positions: Centre x-positions; defaults to 1, 2, 3, …
  ///   - widths: Box width as a fraction of the inter-position spacing (default `0.5`).
  ///   - color: Fill color; cycles automatically when `nil`.
  ///   - labels: Legend labels per group.
  /// - Returns: The boxes; the item of each is the index of its dataset.
  @discardableResult
  public func boxplot(
    _ data: [[Double]],
    positions: [Double]? = nil,
    widths: Double = 0.5,
    color: Color? = nil,
    labels: [String]? = nil
  ) -> ArtistGroup {
    let pos = positions ?? data.indices.map { Double($0 + 1) }
    let boxes = group {
      for (idx, values) in data.enumerated() {
        guard !values.isEmpty, idx < pos.count else { continue }
        let fill = color ?? nextColor()
        let label = labels.flatMap { $0.indices.contains(idx) ? $0[idx] : nil }
        group(item: idx) {
          drawBox(group: values, x: pos[idx], width: widths, color: fill, label: label)
        }
      }
    }
    // The boxes are drawn as bars, but the foot of a box is not where the data begin.
    boxes.ownStickyValues = ([], [])
    return boxes
  }

  // MARK: Violin plot

  /// Draws violin plots (KDE mirrored around the position axis).
  ///
  /// - Parameters:
  ///   - data: One array per group.
  ///   - positions: Centre x-positions; defaults to 1, 2, 3, …
  ///   - widths: Half-width scale for the violin (default `0.8`).
  ///   - color: Fill color; cycles automatically when `nil`.
  ///   - showMedian: When `true`, draws a dot at the median (default `true`).
  /// - Returns: The violins; the item of each is the index of its dataset.
  @discardableResult
  public func violinplot(
    _ data: [[Double]],
    positions: [Double]? = nil,
    widths: Double = 0.8,
    color: Color? = nil,
    showMedian: Bool = true
  ) -> ArtistGroup {
    let pos = positions ?? data.indices.map { Double($0 + 1) }
    return group {
      for (idx, values) in data.enumerated() {
        guard !values.isEmpty, idx < pos.count else { continue }
        let fill = color ?? nextColor()
        group(item: idx) {
          drawViolin(
            group: values, x: pos[idx], halfWidth: widths / 2, color: fill,
            showMedian: showMedian)
        }
      }
    }
  }

  // MARK: KDE plot

  /// Plots a Kernel Density Estimate using a Gaussian kernel.
  ///
  /// Bandwidth defaults to Silverman's rule: h = 1.06 · σ · n^(−1/5).
  ///
  /// - Parameters:
  ///   - data: Input sample values.
  ///   - bandwidth: Smoothing bandwidth; `nil` uses Silverman's rule.
  ///   - color: Line color; cycles automatically when `nil`.
  ///   - fill: When `true`, shades the area under the curve.
  ///   - alpha: Opacity of the fill (default `0.3`).
  ///   - label: Legend label.
  /// - Returns: The ``DataSeries`` of the curve, or with a fill the ``ArtistGroup`` of
  ///   curve and area; `nil` when there is nothing to draw.
  @discardableResult
  public func kdeplot(
    _ data: [Double],
    bandwidth: Double? = nil,
    color: Color? = nil,
    fill: Bool = false,
    alpha: Double = 0.3,
    label: String? = nil
  ) -> (any Artist)? {
    guard !data.isEmpty else { return nil }
    let c = color ?? nextColor()
    let h = bandwidth ?? silvermanBandwidth(data)
    guard h > 0 else { return nil }
    let (xs, ys) = gaussianKDE(data: data, bandwidth: h, steps: 200)
    func curve() -> DataSeries {
      let line = plot(xs, ys, color: c, label: label)
      line.stickyValues.y = [0]
      return line
    }
    guard fill else { return curve() }
    return group {
      _ = curve()
      fillBetween(xs, ys, color: c, alpha: alpha).stickyValues.y = [0]
    }
  }

  // MARK: ECDF plot

  /// Plots the Empirical Cumulative Distribution Function as a step function.
  ///
  /// - Parameters:
  ///   - data: Input sample values.
  ///   - color: Line color; cycles automatically when `nil`.
  ///   - label: Legend label.
  /// - Returns: The created ``DataSeries``, or `nil` without data.
  @discardableResult
  public func ecdfplot(
    _ data: [Double],
    color: Color? = nil,
    label: String? = nil
  ) -> DataSeries? {
    guard !data.isEmpty else { return nil }
    let c = color ?? nextColor()
    let sorted = data.sorted()
    let n = Double(sorted.count)
    var xs: [Double] = []
    var ys: [Double] = []
    // Emit two points per step to produce a proper step function.
    for (i, v) in sorted.enumerated() {
      let cdf = Double(i) / n
      xs.append(v)
      ys.append(cdf)
      xs.append(v)
      ys.append(Double(i + 1) / n)
    }
    let steps = plot(xs, ys, color: c, lineStyle: .solid, label: label)
    steps.stickyValues.y = [0, 1]
    return steps
  }

  // MARK: Heatmap

  /// Draws a heatmap, mapping each cell value to a palette color.
  ///
  /// - Parameters:
  ///   - data: Row-major 2D array; `data[row][col]` is at `(col, nRows - 1 - row)`.
  ///   - palette: Palette for scalar-to-color mapping (default `.viridis`).
  ///   - annotate: When `true`, renders each cell's numeric value.
  ///   - fmt: `String(format:)` format string for cell annotations (default `"%.1f"`).
  /// - Returns: The created ``HeatmapData``, or `nil` without data.
  @discardableResult
  public func heatmap(
    _ data: [[Double]],
    palette: ColorPalette = .viridis,
    annotate: Bool = false,
    fmt: String = "%.1f"
  ) -> HeatmapData? {
    guard !data.isEmpty else { return nil }
    let flat = data.flatMap { $0 }.filter { $0.isFinite }
    // Data without any value still show their grid, with every cell empty.
    let vmin = flat.min() ?? 0
    let vmax = flat.max() ?? 1
    let entry = HeatmapData(
      values: data, palette: palette,
      annotate: annotate, fmt: fmt,
      vmin: vmin, vmax: vmax)
    addArtist(entry)
    return entry
  }
}

// MARK: - Statistical helpers (internal)

extension Axes {

  /// Draws one box plot for a single group at position `x`.
  internal func drawBox(
    group: [Double], x: Double, width: Double, color: Color, label: String?
  ) {
    let sorted = group.sorted()
    let (q1, med, q3) = quartiles(sorted)
    let iqr = q3 - q1
    let loFence = q1 - 1.5 * iqr
    let hiFence = q3 + 1.5 * iqr
    // A whisker never ends inside the box.
    let whiskerLo = min(sorted.first(where: { $0 >= loFence }) ?? q1, q1)
    let whiskerHi = max(sorted.last(where: { $0 <= hiFence }) ?? q3, q3)
    let outliers = sorted.filter { $0 < loFence || $0 > hiFence }

    // IQR box (height = q3 - q1, baseline = q1)
    bar(
      [x], [q3 - q1], width: width,
      bottom: [q1], color: color.withAlpha(0.6),
      edgeColor: color, edgeWidth: 1.0, label: label)

    // Median line as a narrow contrasting bar
    bar(
      [x], [0.02 * (q3 - q1 + 1e-9)], width: width,
      bottom: [med - 0.01 * (q3 - q1 + 1e-9)],
      color: .black, edgeColor: .black, edgeWidth: 0)

    appendWhisker(x: x, capWidth: width / 2, from: q1, to: whiskerLo)
    appendWhisker(x: x, capWidth: width / 2, from: q3, to: whiskerHi)

    // Outlier scatter
    if !outliers.isEmpty {
      let xs = Array(repeating: x, count: outliers.count)
      scatter(xs, outliers, color: color, marker: .circle, markerSize: 4)
    }
  }

  /// Adds a whisker from the edge of the box to its end, and the cap at that end.
  private func appendWhisker(x: Double, capWidth: Double, from edge: Double, to end: Double) {
    plot([x, x], [edge, end], color: .black, lineWidth: 1)
    plot([x - capWidth / 2, x + capWidth / 2], [end, end], color: .black, lineWidth: 1)
  }

  /// Draws one violin at `x` using a Gaussian KDE mirrored around the position axis.
  internal func drawViolin(
    group: [Double], x: Double, halfWidth: Double, color: Color, showMedian: Bool
  ) {
    let h = silvermanBandwidth(group)
    guard h > 0 else { return }
    let (evalYs, densities) = gaussianKDE(data: group, bandwidth: h, steps: 100)
    guard let maxDensity = densities.max(), maxDensity > 0 else { return }
    let scale = halfWidth / maxDensity

    // Right side (bottom to top), then left side (top to bottom) — closed polygon.
    // polyX: x-coords (data horizontal axis), polyY: data values (vertical axis).
    let rightXs = densities.map { x + $0 * scale }
    let leftXs  = densities.reversed().map { x - $0 * scale }
    let polyX = rightXs + leftXs
    let polyY = evalYs + evalYs.reversed()

    // The fill is transparent, its edge is not.
    addArtist(
      PolygonSeries(
        xs: polyX, ys: polyY,
        fillColor: color.withAlpha(0.6), alpha: 1,
        edgeColor: color, edgeWidth: 1.0))

    if showMedian {
      let sorted = group.sorted()
      let (_, med, _) = quartiles(sorted)
      scatter([x], [med], color: .white, marker: .circle, markerSize: 5)
    }
  }

  // MARK: Statistical math

  /// Returns (Q1, median, Q3) for a pre-sorted array.
  internal func quartiles(_ sorted: [Double]) -> (q1: Double, median: Double, q3: Double) {
    let n = sorted.count
    guard n > 0 else { return (0, 0, 0) }
    let med = percentile(sorted, 0.5)
    let q1 = percentile(sorted, 0.25)
    let q3 = percentile(sorted, 0.75)
    return (q1, med, q3)
  }

  /// Linear interpolation percentile on a pre-sorted array.
  internal func percentile(_ sorted: [Double], _ p: Double) -> Double {
    let n = sorted.count
    guard n > 1 else { return sorted[0] }
    let index = p * Double(n - 1)
    let lo = Int(index)
    let hi = min(lo + 1, n - 1)
    let frac = index - Double(lo)
    return sorted[lo] + frac * (sorted[hi] - sorted[lo])
  }

  /// Silverman's rule of thumb: h = 1.06 · σ · n^(−1/5).
  internal func silvermanBandwidth(_ data: [Double]) -> Double {
    let n = data.count
    guard n > 1 else { return 1 }
    let mean = data.reduce(0, +) / Double(n)
    let variance = data.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(n - 1)
    let std = variance.squareRoot()
    guard std > 0 else { return 1 }
    return 1.06 * std * pow(Double(n), -0.2)
  }

  /// Evaluates a Gaussian KDE over `steps` evenly-spaced points.
  /// - Returns: `(xs, densities)` where `xs.count == steps`.
  internal func gaussianKDE(
    data: [Double], bandwidth h: Double, steps: Int
  ) -> (xs: [Double], ys: [Double]) {
    guard !data.isEmpty, h > 0, steps > 1 else { return ([], []) }
    let lo = data.min()! - 3 * h
    let hi = data.max()! + 3 * h
    let xs = linspace(from: lo, to: hi, count: steps)
    let inv2h2 = 1 / (2 * h * h)
    let norm = 1 / (h * (2 * Double.pi).squareRoot() * Double(data.count))
    let ys = xs.map { x -> Double in
      data.reduce(0) { $0 + exp(-((x - $1) * (x - $1)) * inv2h2) } * norm
    }
    return (xs, ys)
  }

  /// Returns `count` evenly-spaced values in `[from, to]`.
  internal func linspace(from lo: Double, to hi: Double, count: Int) -> [Double] {
    guard count > 1 else { return count == 1 ? [lo] : [] }
    let step = (hi - lo) / Double(count - 1)
    return (0..<count).map { lo + Double($0) * step }
  }
}
