//
//  Axes+VectorFields.swift
//  PlotSwift
//
//  Vector field plot extensions on Axes: quiver and streamplot.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import Foundation

// MARK: - Axes + Vector field plots

extension Axes {

  // MARK: Quiver plot

  /// Draws a vector field using arrows from `(x,y)` pointing in the `(u,v)` direction.
  ///
  /// - Parameters:
  ///   - x: X-origins of the arrows.
  ///   - y: Y-origins of the arrows.
  ///   - u: X-components of the direction vectors.
  ///   - v: Y-components of the direction vectors.
  ///   - color: Arrow color; cycles automatically when `nil`.
  ///   - scale: Multiplier applied to vector magnitudes (default `1.0`).
  /// - Returns: The arrows; the item of each is its index.
  @discardableResult
  public func quiver(
    _ x: [Double],
    _ y: [Double],
    _ u: [Double],
    _ v: [Double],
    color: Color? = nil,
    scale: Double = 1.0
  ) -> ArtistGroup {
    let arrows = group {
      guard !x.isEmpty,
        x.count == y.count, x.count == u.count, x.count == v.count
      else { return }
      let c = color ?? nextColor()
      for i in x.indices {
        let tip = (x[i] + u[i] * scale, y[i] + v[i] * scale)
        group(item: i) {
          plot([x[i], tip.0], [y[i], tip.1], color: c, lineWidth: 1.0)
          for barb in quiverArrowhead(from: (x[i], y[i]), to: tip) {
            plot(barb.0, barb.1, color: c, lineWidth: 1.0)
          }
        }
      }
    }
    // As in matplotlib, an arrow at the edge can point out of the plot.
    if !arrows.parts.isEmpty { arrows.ownLimitValues = (x, y) }
    return arrows
  }

  // MARK: Streamplot

  /// Draws a simplified streamplot following a 2D vector field.
  ///
  /// Seeds are placed on a regular grid controlled by `density`, then lines
  /// are integrated forward using Euler steps until they exit the domain.
  ///
  /// - Parameters:
  ///   - x: 1D x-axis positions (sorted ascending).
  ///   - y: 1D y-axis positions (sorted ascending).
  ///   - u: 2D `u[yi][xi]` x-velocity components.
  ///   - v: 2D `v[yi][xi]` y-velocity components.
  ///   - color: Line color; cycles automatically when `nil`.
  ///   - density: Relative seed density (default `1.0`).
  /// - Returns: The stream lines; the item of each is its index among the lines drawn.
  @discardableResult
  public func streamplot(
    _ x: [Double],
    _ y: [Double],
    _ u: [[Double]],
    _ v: [[Double]],
    color: Color? = nil,
    density: Double = 1.0
  ) -> ArtistGroup {
    let streams = group {
      guard !x.isEmpty, !y.isEmpty,
        u.count == y.count, v.count == y.count
      else { return }
      let c = color ?? nextColor()
      let lines = streamSeeds(x: x, y: y, density: density)
        .map { streamLine(from: $0, x: x, y: y, u: u, v: v) }
        .filter { $0.x.count >= 2 }
      for (index, line) in lines.enumerated() {
        addArtist(DataSeries(x: line.x, y: line.y, color: c, lineWidth: 1.0), item: index)
      }
    }
    if !streams.parts.isEmpty { streams.nameOutline(x: x, y: y) }
    return streams
  }
}

// MARK: - Vector field helpers (internal)

extension Axes {

  /// Follows the field from `seed` until it ends or leaves the grid.
  private func streamLine(
    from seed: (Double, Double),
    x: [Double], y: [Double], u: [[Double]], v: [[Double]]
  ) -> (x: [Double], y: [Double]) {
    let step = streamStepSize(x: x, y: y)
    var (px, py) = seed
    var lx: [Double] = [px], ly: [Double] = [py]
    for _ in 0..<100 {
      guard let (uf, vf) = streamInterpolate(
        px: px, py: py, x: x, y: y, u: u, v: v) else { break }
      let mag = (uf * uf + vf * vf).squareRoot()
      guard mag > 1e-12 else { break }
      px += (uf / mag) * step; py += (vf / mag) * step
      lx.append(px); ly.append(py)
      if px < x[0] || px > x[x.count - 1] { break }
      if py < y[0] || py > y[y.count - 1] { break }
    }
    return (lx, ly)
  }

  /// Returns two arrowhead barb segments terminating at `to`.
  internal func quiverArrowhead(
    from tail: (Double, Double),
    to tip: (Double, Double),
    length: Double = 0.12
  ) -> [([Double], [Double])] {
    let dx = tip.0 - tail.0, dy = tip.1 - tail.1
    let mag = (dx * dx + dy * dy).squareRoot()
    guard mag > 1e-12 else { return [] }
    let ux = dx / mag, uy = dy / mag
    let ca = cos(Double.pi / 6), sa = sin(Double.pi / 6)
    let lx = tip.0 - length * (ux * ca - uy * sa)
    let ly = tip.1 - length * (uy * ca + ux * sa)
    let rx = tip.0 - length * (ux * ca + uy * sa)
    let ry = tip.1 - length * (uy * ca - ux * sa)
    return [([tip.0, lx], [tip.1, ly]), ([tip.0, rx], [tip.1, ry])]
  }

  /// Generates seed positions on a regular grid for stream integration.
  internal func streamSeeds(
    x: [Double], y: [Double], density: Double
  ) -> [(Double, Double)] {
    let d = max(0.1, density)
    let nx = max(2, Int((Double(x.count) * d * 0.5).rounded()))
    let ny = max(2, Int((Double(y.count) * d * 0.5).rounded()))
    var seeds: [(Double, Double)] = []
    for i in 0..<nx {
      for j in 0..<ny {
        let sx = x[0] + Double(i) / Double(nx - 1) * (x[x.count - 1] - x[0])
        let sy = y[0] + Double(j) / Double(ny - 1) * (y[y.count - 1] - y[0])
        seeds.append((sx, sy))
      }
    }
    return seeds
  }

  /// Step size for stream integration (~1% of the smaller domain span).
  internal func streamStepSize(x: [Double], y: [Double]) -> Double {
    let xSpan = abs((x.last ?? 1) - (x.first ?? 0))
    let ySpan = abs((y.last ?? 1) - (y.first ?? 0))
    return min(xSpan, ySpan) * 0.01
  }

  /// Bilinear interpolation of the vector field at `(px, py)`.
  internal func streamInterpolate(
    px: Double, py: Double,
    x: [Double], y: [Double],
    u: [[Double]], v: [[Double]]
  ) -> (Double, Double)? {
    guard let xi = streamBisect(px, in: x),
      let yi = streamBisect(py, in: y),
      yi + 1 < u.count, xi + 1 < u[yi].count,
      xi + 1 < u[yi + 1].count
    else { return nil }
    let tx = (px - x[xi]) / (x[xi + 1] - x[xi])
    let ty = (py - y[yi]) / (y[yi + 1] - y[yi])
    let uf = streamBilerp(u[yi][xi], u[yi][xi + 1],
                          u[yi + 1][xi], u[yi + 1][xi + 1], tx: tx, ty: ty)
    let vf = streamBilerp(v[yi][xi], v[yi][xi + 1],
                          v[yi + 1][xi], v[yi + 1][xi + 1], tx: tx, ty: ty)
    return (uf, vf)
  }

  /// Returns the largest index `i` where `sorted[i] <= value < sorted[i+1]`.
  internal func streamBisect(_ value: Double, in sorted: [Double]) -> Int? {
    guard sorted.count >= 2,
      value >= sorted[0], value <= sorted[sorted.count - 1]
    else { return nil }
    var lo = 0, hi = sorted.count - 2
    while lo < hi {
      let mid = (lo + hi + 1) / 2
      if sorted[mid] <= value { lo = mid } else { hi = mid - 1 }
    }
    return lo
  }

  /// Bilinear interpolation over four corner values.
  internal func streamBilerp(
    _ v00: Double, _ v10: Double, _ v01: Double, _ v11: Double,
    tx: Double, ty: Double
  ) -> Double {
    let bot = v00 + (v10 - v00) * tx
    let top = v01 + (v11 - v01) * tx
    return bot + (top - bot) * ty
  }
}
