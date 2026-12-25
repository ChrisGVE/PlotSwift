//
//  LegendOrderTests.swift
//  PlotSwiftTests
//
//  The order of the legend that the Plotting Guide describes. PlotSwift is imported
//  without @testable.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import Foundation
import PlotSwift
import Testing

@Suite("The order of the legend")
struct LegendOrderTests {

  @Test("kinds go from front to back, and equal ones in the order they were added")
  func kinds() {
    let figure = Figure(width: 400, height: 300)
    let axes = figure.addAxes()
    axes.legend()
    axes.axhspan(ymin: 1, ymax: 2).label = "band"
    axes.fillBetween([1, 2], [1, 2], label: "area")
    axes.bar([1], [1], label: "bars")
    axes.hist([1, 2, 2], label: "histogram")
    axes.plot([1, 2], [1, 2], label: "line")
    axes.scatter([1, 2], [1, 2], label: "markers")
    let limit = axes.axhline(y: 1)
    limit.label = "limit"
    let names = ["band", "area", "bars", "histogram", "line", "markers", "limit"]
    func listed() -> [String] {
      figure.renderToSVG().components(separatedBy: "\n").compactMap { line in
        names.first { line.contains(">\($0)</text>") }
      }
    }
    #expect(listed() == ["limit", "line", "markers", "bars", "histogram", "area", "band"])
    limit.zorder = -1
    #expect(listed().last == "limit")
  }
}
