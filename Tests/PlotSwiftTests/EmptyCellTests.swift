//
//  EmptyCellTests.swift
//  PlotSwiftTests
//
//  Cells without a value in imshow, pcolormesh and heatmap.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation
import Testing

@testable import PlotSwift

@Suite("Cells without a value")
struct EmptyCellTests {

  /// The colours painted by the cells of `data`, for each of the three functions.
  private func paintedCells(_ data: [[Double]]) -> [[Color]] {
    let edges = { (count: Int) in (0...count).map(Double.init) }
    let plots: [(Axes) -> Void] = [
      { $0.imshow(data) },
      { $0.pcolormesh(x: edges(data[0].count), y: edges(data.count), data) },
      { $0.heatmap(data) },
    ]
    return plots.map { plot in
      let axes = Axes(plotArea: PlotArea(bounds: CGRect(x: 0, y: 0, width: 400, height: 300)))
      plot(axes)
      let context = DrawingContext()
      axes.render(to: context)
      return filledColors(context.commands)
    }
  }

  /// The colour of every rectangle filled in `commands`, without the background and
  /// without rectangles filled with no opacity.
  private func filledColors(_ commands: [DrawingCommand]) -> [Color] {
    var colors: [Color] = []
    var fill = Color.black
    for command in commands {
      switch command {
      case .setFillColor(let color): fill = color
      case .fillPath, .fillAndStrokePath: if fill.alpha > 0 { colors.append(fill) }
      default: break
      }
    }
    return Array(colors.dropFirst())
  }

  @Test("only the cells with a value are painted", arguments: [Double.nan, .infinity, -.infinity])
  func onlyValues(missing: Double) {
    let first = ColorPalette.viridis.color(at: 0)
    let last = ColorPalette.viridis.color(at: 1)
    for painted in paintedCells([[missing, 1], [1, 1]]) {
      #expect(painted == [first, first, first])
    }
    for painted in paintedCells([[missing, 0], [1, 1]]) {
      #expect(painted == [first, last, last])
    }
  }

  @Test("data without any value paint nothing", arguments: [Double.nan, .infinity])
  func noValues(missing: Double) {
    for painted in paintedCells([[missing, missing], [missing, missing]]) {
      #expect(painted.isEmpty)
    }
  }

  @Test("a heatmap without any value keeps the size of its grid, as imshow does")
  func size() {
    let data = [[Double.nan, .nan, .nan]]
    let area = PlotArea(bounds: CGRect(x: 0, y: 0, width: 400, height: 300))
    let map = Axes(plotArea: area)
    map.heatmap(data)
    let image = Axes(plotArea: area)
    image.imshow(data)
    #expect(map.effectiveLimits() == image.effectiveLimits())
  }
}
