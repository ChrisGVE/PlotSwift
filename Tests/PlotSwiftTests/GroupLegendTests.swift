//
//  GroupLegendTests.swift
//  PlotSwiftTests
//
//  When a plot made of parts is in the legend, and at which place. PlotSwift is imported
//  without @testable.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation
import PlotSwift
import Testing

@Suite("Plots made of parts in the legend")
struct GroupLegendTests {
  private let figure = Figure(width: 400, height: 300)
  private let axes: Axes

  init() {
    axes = figure.addAxes()
    axes.legend()
  }

  /// The names in the legend, from top to bottom, out of those that are asked for.
  private func listed(_ names: String...) -> [String] {
    figure.renderToSVG().components(separatedBy: "\n").compactMap { line in
      names.first { line.contains(">\($0)</text>") }
    }
  }

  @Test("a part counts when it has a label and the legend lists its kind")
  func labelledParts() {
    let image = axes.imshow([[1, 2], [3, 4]])
    image.add(DataSeries(x: [0, 1], y: [0, 1], color: .red))
    image.label = "x"
    #expect(!image.showsInLegend, "the label is that of a cell")
    #expect(!ArtistGroup([image]).showsInLegend)
    #expect(listed("x").isEmpty)

    let line = DataSeries(x: [0, 1], y: [0, 1], label: "line", color: .red)
    let group = ArtistGroup([line])
    #expect(group.showsInLegend && ArtistGroup([group]).showsInLegend)
    line.label = nil
    #expect(!group.showsInLegend && !ArtistGroup([group]).showsInLegend)
    line.label = "line"
    image.add(group)
    #expect(image.showsInLegend, "one part is enough")
    #expect(listed("x", "line") == ["line"])
  }

  @Test("the part that has the label decides on the place, as the guide says")
  func order() {
    axes.violinplot([[1, 2, 4]]).label = "violin"
    axes.bar([1], [1], label: "bar")
    axes.boxplot([[1, 2, 3]], labels: ["box"])
    axes.plot([1, 2], [1, 2], label: "line")
    axes.fillBetween([1, 2], [1, 2], label: "fill")
    #expect(listed("violin", "bar", "box", "line", "fill")
      == ["line", "bar", "box", "fill", "violin"])
  }
}
