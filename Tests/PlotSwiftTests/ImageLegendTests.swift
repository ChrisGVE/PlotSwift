//
//  ImageLegendTests.swift
//  PlotSwiftTests
//
//  Images and colour meshes in the legend. PlotSwift is imported without @testable.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation
import PlotSwift
import Testing

@Suite("Images in the legend")
struct ImageLegendTests {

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

  @Test("an image and a colour mesh with a label are not listed, as in matplotlib")
  func images() {
    let image = axes.imshow([[1, 2], [3, 4]])
    let mesh = axes.pcolormesh(x: [0, 1, 2], y: [0, 1, 2], [[1, 2], [3, 4]])
    (image.label, mesh.label) = ("image", "mesh")
    #expect(image.label == "image" && mesh.label == "mesh")
    #expect(!image.showsInLegend && !mesh.showsInLegend)
    #expect(listed("image", "mesh").isEmpty)
    axes.addArtist(ArtistGroup([image]))
    #expect(listed("image").isEmpty)
  }

  @Test("bars and plots made of parts stay listed")
  func others() {
    axes.imshow([[1, 2], [3, 4]]).label = "image"
    let bars = axes.bar([1], [1], label: "bars")
    let boxes = axes.boxplot([[1, 2, 3]], labels: ["boxes"])
    #expect(bars.showsInLegend && boxes.showsInLegend)
    #expect(Set(listed("image", "bars", "boxes")) == ["bars", "boxes"])
  }
}
