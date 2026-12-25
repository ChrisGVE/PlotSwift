//
//  ArtistLimitsTests.swift
//  PlotSwiftTests
//
//  Reading the axis limits, and the sticky values of artists, seen from outside the
//  module: this file imports PlotSwift without @testable.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation
import PlotSwift
import Testing

private func makeAxes() -> Axes {
  Axes(plotArea: PlotArea(bounds: CGRect(x: 0, y: 0, width: 400, height: 300)))
}

@Suite("Reading the limits and the conversion")
struct ViewLimitsTests {

  @Test("the limits can be read whether they were computed or set")
  func limits() {
    let axes = makeAxes()
    axes.plot([0, 10], [0, 10])
    #expect(axes.viewLimits.xRange.min <= 0 && axes.viewLimits.xRange.max >= 10)
    axes.setYScale(.log)
    axes.setYLim(2, 500)
    #expect(axes.viewLimits.yRange == DataRange(min: 2, max: 500))
  }

  @Test("the conversion goes both ways, also on a log axis", arguments: [AxisScale.linear, .log])
  func transform(scale: AxisScale) {
    let axes = makeAxes()
    axes.plot([1, 100], [1, 100])
    axes.setXScale(scale)
    let transform = axes.dataTransform
    let (px, py) = transform.dataToPixel(x: 20, y: 30)
    #expect(axes.plotArea.plotRect.contains(CGPoint(x: px, y: py)))
    let (x, y) = transform.pixelToData(x: px, y: py)
    #expect(abs(x - 20) < 1e-9 && abs(y - 30) < 1e-9)
    let corner = transform.dataToPixel(
      x: axes.viewLimits.xRange.min, y: axes.viewLimits.yRange.min)
    #expect(corner == (axes.plotArea.plotRect.minX, axes.plotArea.plotRect.maxY))
  }
}

@Suite("Sticky values")
struct StickyValueTests {

  /// Points whose axes margins stop at some values.
  private final class Sticky: Artist {
    var label: String?
    var zorder = 1.0
    var isVisible = true
    var alpha = 1.0
    let limitValues: (x: [Double], y: [Double])
    let stickyValues: (x: [Double], y: [Double])

    init(x: [Double] = [0, 10], y: [Double], sticky: [Double]) {
      limitValues = (x, y)
      stickyValues = ([], sticky)
    }
    func draw(in area: DrawingArea) {}
  }

  private func yRange(_ y: [Double], sticky: [Double], scale: AxisScale = .linear) -> DataRange {
    let axes = makeAxes()
    axes.setYScale(scale)
    axes.addArtist(Sticky(y: y, sticky: sticky))
    return axes.viewLimits.yRange
  }

  @Test("the limits add no margin beyond a sticky value at the end of the data")
  func atTheData() {
    #expect(yRange([0, 7], sticky: []).min < 0)
    #expect(yRange([0, 7], sticky: [0]).min == 0)
    #expect(yRange([0, 7], sticky: [0]).max > 7)
    #expect(yRange([-7, 0], sticky: [0]).max == 0)
    #expect(yRange([0, 7], sticky: [0, 7]) == DataRange(min: 0, max: 7))
  }

  @Test("a sticky value beyond the data stops only a margin that reaches it")
  func beyondTheData() {
    let free = yRange([1, 7], sticky: [])
    #expect(yRange([1, 7], sticky: [0.8]).min == 0.8)
    #expect(yRange([1, 7], sticky: [-100, 100]) == free)
    // The nearest one counts.
    #expect(yRange([1, 7], sticky: [0.75, 0.8, -3]).min == 0.8)
  }

  @Test("a sticky value inside the data changes nothing")
  func insideTheData() {
    #expect(yRange([0, 7], sticky: [3]) == yRange([0, 7], sticky: []))
  }

  @Test("a single value that is sticky still gets a range")
  func singleValue() {
    #expect(yRange([5], sticky: [5]).span > 0)
    #expect(yRange([5], sticky: [5], scale: .log).span > 0)
    #expect(yRange([], sticky: [0.5]) == yRange([], sticky: []))
  }

  @Test("on a log axis only positive sticky values count")
  func log() {
    let free = yRange([2, 500], sticky: [], scale: .log)
    #expect(abs(free.min - 1.517515009234719) <= 1e-9 * 1.517515009234719)
    #expect(abs(free.max - 658.9720654587126) <= 1e-9 * 658.9720654587126)
    #expect(yRange([2, 500], sticky: [2, 600], scale: .log) == DataRange(min: 2, max: 600))
    #expect(yRange([0, 500], sticky: [0, -1], scale: .log)
      == yRange([0, 500], sticky: [], scale: .log))
  }

  @Test("limits that were set ignore sticky values")
  func explicitLimits() {
    let axes = makeAxes()
    axes.addArtist(Sticky(y: [0, 7], sticky: [0, 7]))
    axes.setYLim(-5, 5)
    let plain = makeAxes()
    plain.setYLim(-5, 5)
    #expect(axes.viewLimits.yRange == plain.viewLimits.yRange)
  }

  @Test("a group passes on the sticky values of its parts, and a twin those along x")
  func groupAndTwin() {
    final class StickyX: Artist {
      var label: String?
      var zorder = 1.0
      var isVisible = true
      var alpha = 1.0
      var limitValues: (x: [Double], y: [Double]) { ([0, 7], [0, 1]) }
      var stickyValues: (x: [Double], y: [Double]) { ([0], [0]) }
      func draw(in area: DrawingArea) {}
    }
    let axes = makeAxes()
    axes.plot([1, 2], [1, 2])
    axes.twinx().addArtist(ArtistGroup([StickyX()]))
    #expect(axes.viewLimits.xRange.min == 0)
    #expect(axes.twinx().viewLimits.xRange.min == 0)
  }
}
