//
//  Axes+SeabornPlots.swift
//  PlotSwift
//
//  Seaborn-style plot type extensions on Axes: point plot, count plot,
//  lineplot with hue/style, scatterplot with hue/size.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import Foundation

// MARK: - Axes + SeabornPlots

extension Axes {

  // MARK: Point plot

  /// Draws markers at category means with 95% confidence interval lines.
  ///
  /// For each category in `x`, the corresponding slice of `y` provides the
  /// sample values. A marker is drawn at the sample mean and an error bar
  /// spanning the 95% CI is drawn through it.
  ///
  /// - Parameters:
  ///   - x: Category labels, one per group in `y`.
  ///   - y: One array of values per category.
  ///   - color: Color for markers and CI lines; cycles when `nil`.
  ///   - markers: Per-category marker shapes; uses `.circle` when `nil`.
  ///   - label: Legend label applied to the first series.
  /// - Returns: The line, markers and intervals; the item is the index of the category.
  @discardableResult
  public func pointplot(
    _ x: [String],
    _ y: [[Double]],
    color: Color? = nil,
    markers: [MarkerStyle]? = nil,
    label: String? = nil
  ) -> ArtistGroup {
    group {
      guard !x.isEmpty, x.count == y.count else { return }
      let c = color ?? nextColor()
      let positions = x.indices.map { Double($0 + 1) }

      // Connect means with a line.
      let means = y.map { meanOf($0) }
      plot(positions, means, color: c, lineStyle: .solid, label: label)

      for (idx, values) in y.enumerated() where !values.isEmpty {
        let (position, mean) = (positions[idx], means[idx])
        let (lo, hi) = confidenceInterval95(values)
        group(item: idx) {
          scatter(
            [position], [mean], color: c, marker: markers?[safe: idx] ?? .circle, markerSize: 8)
          errorbar(
            [position], [mean],
            yerr: .asymmetric([mean - lo], [hi - mean]),
            color: c, lineStyle: .none, capsize: 4, marker: .none)
        }
      }
    }
  }

  // MARK: Count plot

  /// Draws a bar chart showing the frequency of each category.
  ///
  /// - Parameters:
  ///   - categories: Category labels for each observation (may repeat).
  ///   - color: Bar fill color; cycles automatically when `nil`.
  /// - Returns: The created ``BarSeries``, or `nil` without categories.
  @discardableResult
  public func countplot(_ categories: [String], color: Color? = nil) -> BarSeries? {
    guard !categories.isEmpty else { return nil }
    let c = color ?? nextColor()

    // Preserve insertion order for consistent bar positions.
    var seen: [String: Int] = [:]
    var orderedKeys: [String] = []
    for cat in categories {
      if seen[cat] == nil {
        seen[cat] = 0
        orderedKeys.append(cat)
      }
      seen[cat]! += 1
    }

    let positions = orderedKeys.indices.map { Double($0 + 1) }
    let counts = orderedKeys.map { Double(seen[$0] ?? 0) }
    return bar(positions, counts, width: 0.8, color: c)
  }

  // MARK: Seaborn lineplot

  /// Plots a line with optional hue and style grouping.
  ///
  /// When `hue` is provided the data is split into groups; each group
  /// receives a distinct color from the cycle. When `style` is provided,
  /// groups are additionally distinguished by line dash style.
  ///
  /// - Parameters:
  ///   - x: X-coordinate values.
  ///   - y: Y-coordinate values.
  ///   - hue: Optional group label per observation.
  ///   - style: Optional style label per observation (mapped to dash styles).
  ///   - label: Legend label used when no hue grouping is applied.
  /// - Returns: One ``DataSeries`` per hue group.
  @discardableResult
  public func lineplot(
    _ x: [Double],
    _ y: [Double],
    hue: [String]? = nil,
    style: [String]? = nil,
    label: String? = nil
  ) -> [DataSeries] {
    guard !x.isEmpty, x.count == y.count else { return [] }
    guard let hue else { return [plot(x, y, lineStyle: .solid, label: label)] }

    let lineStyles: [LineStyle] = [.solid, .dashed, .dotted, .dashDot]
    let groups = groupIndices(by: hue, count: x.count)
    let styleGroups = style.map { groupIndices(by: $0, count: x.count) }

    return groups.enumerated().map { groupIdx, group in
      let (key, indices) = group
      let c = nextColor()
      let gx = indices.map { x[$0] }
      let gy = indices.map { y[$0] }
      let ls = resolveLineStyle(
        for: key, groupIdx: groupIdx,
        styleGroups: styleGroups, lineStyles: lineStyles)
      return plot(gx, gy, color: c, lineStyle: ls, label: key)
    }
  }

  // MARK: Seaborn scatterplot

  /// Plots a scatter with optional hue and size grouping.
  ///
  /// When `hue` is provided each group gets a distinct color. When `size`
  /// is provided, marker sizes are scaled proportionally within [4, 12].
  ///
  /// - Parameters:
  ///   - x: X-coordinate values.
  ///   - y: Y-coordinate values.
  ///   - hue: Optional group label per observation.
  ///   - size: Optional per-point size scalar (relative scale).
  ///   - label: Legend label used when no hue grouping is applied.
  /// - Returns: One artist per hue group: a ``DataSeries``, or with sizes an
  ///   ``ArtistGroup`` whose item is the index of the point within the hue group.
  @discardableResult
  public func scatterplot(
    _ x: [Double],
    _ y: [Double],
    hue: [String]? = nil,
    size: [Double]? = nil,
    label: String? = nil
  ) -> [any Artist] {
    guard !x.isEmpty, x.count == y.count else { return [] }
    guard let hue else {
      let sizes = size.map { scaledSizes($0) }
      return [plotScatterWithSizes(x, y, sizes: sizes, color: nil, label: label)]
    }

    return groupIndices(by: hue, count: x.count).map { key, indices in
      let c = nextColor()
      let gx = indices.map { x[$0] }
      let gy = indices.map { y[$0] }
      let sz: [Double]? = size.map { s in indices.map { scaledSize(s[$0], all: s) } }
      return plotScatterWithSizes(gx, gy, sizes: sz, color: c, label: key)
    }
  }

}

// MARK: - Internal math helpers

extension Axes {

  /// Returns the arithmetic mean of a non-empty array.
  internal func meanOf(_ values: [Double]) -> Double {
    guard !values.isEmpty else { return 0 }
    return values.reduce(0, +) / Double(values.count)
  }

  /// Returns (lowerBound, upperBound) for the 95% CI.
  internal func confidenceInterval95(_ values: [Double]) -> (Double, Double) {
    let n = values.count
    guard n > 1 else { let v = values.first ?? 0; return (v, v) }
    let mean = meanOf(values)
    let variance = values.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(n - 1)
    let se = (variance / Double(n)).squareRoot()
    let t: Double = n >= 30 ? 1.96 : (n >= 10 ? 2.0 : 2.571)
    return (mean - t * se, mean + t * se)
  }

  /// Groups array indices by the string label at each position.
  internal func groupIndices(by labels: [String], count: Int) -> [(String, [Int])] {
    var map: [String: [Int]] = [:]
    var order: [String] = []
    for i in 0..<min(labels.count, count) {
      let key = labels[i]
      if map[key] == nil { order.append(key) }
      map[key, default: []].append(i)
    }
    return order.map { ($0, map[$0]!) }
  }

  /// Scales an array of size values into the range [4, 12] points.
  internal func scaledSizes(_ sizes: [Double]) -> [Double] {
    guard let lo = sizes.min(), let hi = sizes.max(), hi > lo else {
      return Array(repeating: 6, count: sizes.count)
    }
    return sizes.map { 4 + ($0 - lo) / (hi - lo) * 8 }
  }

  /// Scales a single size value relative to all values in the same array.
  internal func scaledSize(_ value: Double, all: [Double]) -> Double {
    guard let lo = all.min(), let hi = all.max(), hi > lo else { return 6 }
    return 4 + (value - lo) / (hi - lo) * 8
  }

  /// Resolves the line style for a hue group, optionally keyed by a style group.
  internal func resolveLineStyle(
    for key: String,
    groupIdx: Int,
    styleGroups: [(String, [Int])]?,
    lineStyles: [LineStyle]
  ) -> LineStyle {
    guard let styleGroups else { return lineStyles[groupIdx % lineStyles.count] }
    let styleIdx = styleGroups.firstIndex(where: { $0.0 == key }) ?? groupIdx
    return lineStyles[styleIdx % lineStyles.count]
  }

  /// Plots a scatter series, optionally assigning a per-point marker size.
  ///
  /// When `sizes` is `nil`, the default marker size is used. When provided,
  /// each point is drawn individually at its scaled size.
  internal func plotScatterWithSizes(
    _ x: [Double],
    _ y: [Double],
    sizes: [Double]?,
    color: Color?,
    label: String?
  ) -> any Artist {
    guard let sizes else { return scatter(x, y, color: color, label: label) }
    let c = color ?? nextColor()
    return group {
      for i in 0..<min(x.count, sizes.count) {
        group(item: i) {
          scatter([x[i]], [y[i]], color: c, markerSize: sizes[i], label: i == 0 ? label : nil)
        }
      }
    }
  }
}
