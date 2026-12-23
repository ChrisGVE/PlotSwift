//
//  ErrorBarGroupTests.swift
//  PlotSwiftTests
//
//  The object that errorbar returns stands for the points and the bars together.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation
import PlotSwift
import Testing

@Suite("The group of an error bar plot")
struct ErrorBarGroupTests {

  @Test("an error bar plot is found as the object that errorbar returned")
  func errorbar() {
    let figure = Figure(width: 400, height: 300)
    let axes = figure.addAxes()
    let empty = figure.renderToSVG()
    let bars = axes.errorbar([1, 2, 3], [4, 5, 6], yerr: .symmetric(1), label: "measured")
    #expect(axes.artists.count == 1 && axes.artists[0] === bars && bars.label == "measured")
    let (x, y) = axes.dataTransform.dataToPixel(x: 2, y: 5)
    expect(figure.makeDrawingContext().pick(at: CGPoint(x: x, y: y)), bars, item: 1)
    bars.isVisible = false
    #expect(figure.makeDrawingContext().pick(at: CGPoint(x: x, y: y)) == nil)
    #expect(axes.removeArtist(bars) && axes.artists.isEmpty)
    #expect(figure.renderToSVG() == empty)
  }
}
