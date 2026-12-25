//
//  AspectTests.swift
//  PlotSwiftTests
//
//  The ratio between both axes, and the settings of `axis`. The boxes and limits of the
//  curve below are those of matplotlib 3.11.2 for a figure of 640 by 480; the others
//  follow from the lengths by hand. PlotSwift is imported without @testable.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation
import PlotSwift
import Testing

/// Axes with the place that matplotlib gives them in a figure of 640 by 480.
private func makeAxes() -> Axes {
  Axes(
    plotArea: PlotArea(
      bounds: CGRect(x: 0, y: 0, width: 640, height: 480),
      margins: EdgeInsets(top: 57.6, bottom: 52.8, left: 80, right: 64)))
}

private func makeCurve() -> Axes {
  let axes = makeAxes()
  axes.plot([0, 1, 2], [0, 7, 3])
  return axes
}

/// The rectangle of the plot, as the drawing shows it.
private func box(_ axes: Axes) -> CGRect {
  let transform = axes.dataTransform
  let limits = axes.viewLimits
  let (left, bottom) = transform.dataToPixel(x: limits.xRange.min, y: limits.yRange.min)
  let (right, top) = transform.dataToPixel(x: limits.xRange.max, y: limits.yRange.max)
  return CGRect(
    x: min(left, right), y: min(top, bottom), width: abs(right - left), height: abs(bottom - top))
}

private func isClose(_ a: CGRect, _ x: Double, _ y: Double, _ width: Double, _ height: Double)
  -> Bool
{
  zip([a.minX, a.minY, a.width, a.height], [x, y, width, height]).allSatisfy {
    abs(Double($0) - $1) < 1e-6
  }
}

@Suite("The ratio between the axes")
struct AspectTests {

  @Test("a box that gives way is as large as its place allows")
  func smallerBox() throws {
    let axes = makeAxes()
    axes.setXLim(0, 10)
    axes.setYLim(0, 5)
    #expect(isClose(box(axes), 80, 57.6, 496, 369.6), "it fills its place")
    try axes.setAspect(.equal)
    #expect(isClose(box(axes), 80, 118.4, 496, 248))
    try axes.setAspect(2)
    #expect(isClose(box(axes), 143.2, 57.6, 369.6, 369.6))
    #expect(axes.viewLimits.xRange == DataRange(min: 0, max: 10))
    #expect(axes.viewLimits.yRange == DataRange(min: 0, max: 5))
    axes.setXLim(10, 0)
    #expect(isClose(box(axes), 143.2, 57.6, 369.6, 369.6), "also for an axis in reverse")
    try axes.setAspect(.auto)
    #expect(isClose(box(axes), 80, 57.6, 496, 369.6))
  }

  @Test("the anchor says where a smaller box stands")
  func anchors() throws {
    let across: [Anchor: Double] = [.west: 80, .center: 143.2, .east: 206.4]
    let down: [Anchor: Double] = [.north: 57.6, .center: 118.4, .south: 179.2]
    let corners: [Anchor: (Anchor, Anchor)] = [
      .northWest: (.north, .west), .north: (.north, .center), .northEast: (.north, .east),
      .west: (.center, .west), .center: (.center, .center), .east: (.center, .east),
      .southWest: (.south, .west), .south: (.south, .center), .southEast: (.south, .east),
    ]
    let axes = makeAxes()
    axes.setXLim(0, 10)
    axes.setYLim(0, 5)
    for anchor in Anchor.allCases {
      let (vertical, horizontal) = try #require(corners[anchor])
      try axes.setAspect(2, anchor: anchor)
      #expect(isClose(box(axes), try #require(across[horizontal]), 57.6, 369.6, 369.6))
      try axes.setAspect(1)
      #expect(isClose(box(axes), 80, try #require(down[vertical]), 496, 248), "it is kept")
    }
    axes.setAnchor(.north)
    #expect(axes.anchor == .north && axes.aspect == 1)
    #expect(isClose(box(axes), 80, 57.6, 496, 248))
  }

  @Test("on a log axis a unit is a factor of ten")
  func logAxis() throws {
    let axes = makeAxes()
    axes.setYScale(.log)
    axes.setXLim(0, 4)
    axes.setYLim(1, 100)
    try axes.setAspect(.equal)
    #expect(isClose(box(axes), 80, 118.4, 496, 248))
    axes.setXLim(0, 2)
    try axes.setAspect(.equal, adjustable: .datalim)
    // One axis becomes longer around its middle, which is 10 on this one, or 1 on x.
    let limits = axes.viewLimits
    let lengths = (limits.xRange.span, log10(limits.yRange.max / limits.yRange.min))
    #expect(abs(lengths.1 / lengths.0 - 369.6 / 496) < 1e-9)
    #expect(abs(limits.yRange.max * limits.yRange.min - 100) < 1e-6)
    #expect(limits.xRange == DataRange(min: 0, max: 2))
  }

  @Test("the box keeps its place when the limits give way")
  func widerLimits() throws {
    let axes = makeCurve()
    try axes.setAspect(.equal, adjustable: .datalim)
    #expect(isClose(box(axes), 80, 57.6, 496, 369.6))
    #expect(LimitCase.matches(axes.viewLimits.xRange, (-4.166667, 6.166667)))
    #expect(LimitCase.matches(axes.viewLimits.yRange, (-0.35, 7.35)))
    axes.invertXAxis()
    #expect(LimitCase.matches(axes.viewLimits.xRange, (6.166667, -4.166667)))
  }

  @Test("the axis that can become shorter does, and set limits give way too")
  func shorterLimits() throws {
    let axes = makeAxes()
    axes.setXLim(0, 10)
    axes.setYLim(0, 10)
    try axes.setAspect(.equal, adjustable: .datalim)
    let half = 5 * 369.6 / 496
    #expect(LimitCase.matches(axes.viewLimits.yRange, (5 - half, 5 + half)))
    // Data that would be cut off: now x becomes longer.
    axes.plot([1, 2], [0.5, 9.5])
    let wide = 5 * 496 / 369.6
    #expect(LimitCase.matches(axes.viewLimits.xRange, (5 - wide, 5 + wide)))
    #expect(axes.viewLimits.yRange == DataRange(min: 0, max: 10))
    // A difference below half a percent is left alone.
    axes.setXLim(0, 10 * 496 / 369.6 * 1.004)
    #expect(axes.viewLimits.yRange == DataRange(min: 0, max: 10))
    #expect(axes.viewLimits.xRange.min == 0)
  }

  @Test("the box can have a ratio of its own")
  func boxAspect() throws {
    let axes = makeAxes()
    axes.setXLim(0, 1000)
    try axes.setBoxAspect(1)
    #expect(isClose(box(axes), 143.2, 57.6, 369.6, 369.6))
    #expect(axes.viewLimits.xRange == DataRange(min: 0, max: 1000))
    try axes.setAspect(.equal)
    #expect(isClose(box(axes), 143.2, 57.6, 369.6, 369.6), "the limits give way")
    #expect(abs(axes.viewLimits.xRange.span - axes.viewLimits.yRange.span) < 1e-9)
    #expect(axes.boxAspect == 1 && axes.aspect == .equal && axes.adjustable == .datalim)
    try axes.setBoxAspect(nil)
    try axes.setAspect(.auto)
    #expect(isClose(box(axes), 80, 57.6, 496, 369.6))
  }

  @Test("a twin has the box of its parent, and only y gives way on either")
  func twin() throws {
    let axes = makeAxes()
    let twin = axes.twinx()
    axes.setXLim(0, 10)
    axes.setYLim(0, 5)
    twin.setYLim(0, 100)
    // The ticks of the twin take 6 points of the width.
    #expect(isClose(box(axes), 80, 57.6, 490, 369.6))
    try axes.setAspect(.equal)
    #expect(isClose(box(axes), 80, 119.9, 490, 245))
    #expect(isClose(box(twin), 80, 119.9, 490, 245))
    #expect(throws: PlotError.self) { try twin.setAspect(.equal) }
    #expect(throws: PlotError.self) { try twin.axis(.scaled) }
    #expect(isClose(box(twin), 80, 119.9, 490, 245), "an error changes nothing")

    try axes.setAspect(.auto)
    try twin.setAspect(.equal, adjustable: .datalim)
    #expect(throws: PlotError.self) { try twin.setAdjustable(.box) }
    let half = 5 * 369.6 / 490
    #expect(LimitCase.matches(twin.viewLimits.yRange, (50 - half, 50 + half)))
    #expect(twin.viewLimits.xRange == DataRange(min: 0, max: 10))
    #expect(axes.viewLimits.yRange == DataRange(min: 0, max: 5))
  }

  @Test("a ratio must be a finite number above zero")
  func errors() throws {
    let axes = makeAxes()
    for value in [0, -1, Double.nan, .infinity] {
      #expect(throws: PlotError.self) { try axes.setAspect(.ratio(value)) }
      #expect(throws: PlotError.self) { try axes.setBoxAspect(value) }
    }
    #expect(isClose(box(axes), 80, 57.6, 496, 369.6))
  }

  @Test("frame, plots, labels and pick follow the smaller box, the colorbar does not")
  func drawing() throws {
    let figure = Figure(width: 640, height: 480)
    let axes = figure.addAxes(rect: CGRect(x: 0, y: 0, width: 640, height: 480))
    axes.setXLim(0, 10)
    axes.setYLim(0, 10)
    axes.setTitle("Title")
    axes.colorbar(palette: .viridis, vmin: 0, vmax: 1)
    let line = axes.plot([0, 10], [0, 10])
    func text(_ text: String) -> (Double, Double)? {
      figure.makeDrawingContext().commands.lazy.compactMap {
        if case .text(text, let x, let y, _) = $0 { return (x, y) }
        return nil
      }.first
    }
    func clip() -> CGRect? {
      figure.makeDrawingContext().commands.lazy.compactMap {
        if case .clipRect(let x, let y, let width, let height) = $0 {
          return CGRect(x: x, y: y, width: width, height: height)
        }
        return nil
      }.first
    }
    let full = box(axes)
    let scale = try #require(text("0.2"))
    try axes.setAspect(.equal, anchor: .west)
    let square = box(axes)
    #expect(square.width < full.width && abs(square.width - square.height) < 1e-9)
    let clipped = try #require(clip())
    #expect(isClose(clipped, square.minX, square.minY, square.width, square.height))
    #expect(abs(try #require(text("Title")).0 - square.midX) < 1e-6)
    #expect(try #require(text("0.2")) == scale)
    expect(
      figure.makeDrawingContext().pick(at: CGPoint(x: square.midX, y: square.midY)), line,
      item: 0)
  }
}

@Suite("The settings of axis")
struct AxisOptionTests {

  @Test("limits and box are those of matplotlib")
  func options() throws {
    let place = CGRect(x: 80, y: 57.6, width: 496, height: 369.6)
    let narrow = CGRect(x: 275.2, y: 57.6, width: 105.6, height: 369.6)
    let square = CGRect(x: 143.2, y: 57.6, width: 369.6, height: 369.6)
    let expected: [(AxisOption, (Double, Double), CGRect, isFixed: Bool)] = [
      (.equal, (-4.166667, 6.166667), place, false),
      (.scaled, (-0.1, 2.1), narrow, true),
      (.image, (-0.1, 2.1), narrow, true),
      (.square, (-0.1, 7.6), square, true),
      (.tight, (-0.1, 2.1), place, true),
      (.auto, (-0.1, 2.1), place, false),
      (.off, (-0.1, 2.1), place, false),
      (.on, (-0.1, 2.1), place, false),
    ]
    #expect(expected.count == AxisOption.allCases.count)
    for (option, x, rect, isFixed) in expected {
      let axes = makeCurve()
      let limits = try axes.axis(option)
      #expect(LimitCase.matches(limits.xRange, x), "\(option)")
      #expect(LimitCase.matches(limits.yRange, (-0.35, 7.35)), "\(option)")
      #expect(
        isClose(box(axes), rect.minX, rect.minY, rect.width, rect.height), "\(option)")
      #expect((axes.xLimits != nil) == isFixed && (axes.yLimits != nil) == isFixed, "\(option)")
      #expect(axes.axis().xRange == limits.xRange && axes.axis().yRange == limits.yRange)
    }
  }

  @Test("an option replaces the one before, and the limits that were set")
  func replacing() throws {
    let axes = makeCurve()
    axes.setXLim(5, 6)
    try axes.setAspect(3, anchor: .west)
    try axes.axis(.scaled)
    #expect(isClose(box(axes), 275.2, 57.6, 105.6, 369.6), "in the middle again")
    try axes.axis(.auto)
    #expect(isClose(box(axes), 80, 57.6, 496, 369.6))
    #expect(LimitCase.matches(axes.viewLimits.xRange, (-0.1, 2.1)))
  }

  @Test("a square plot keeps the direction of its axes")
  func squareInReverse() throws {
    let axes = makeCurve()
    axes.invertXAxis()
    let limits = try axes.axis(.square)
    #expect(LimitCase.matches(limits.xRange, (2.1, -5.6)))
    #expect(LimitCase.matches(limits.yRange, (-0.35, 7.35)))
  }

  @Test("each limit can be given on its own")
  func limits() throws {
    let axes = makeCurve()
    let all = try axes.axis(xmin: 0, xmax: 1, ymin: 2, ymax: 3)
    #expect(all.xRange == DataRange(min: 0, max: 1) && all.yRange == DataRange(min: 2, max: 3))
    let one = try axes.axis(ymax: 9)
    #expect(one.xRange == DataRange(min: 0, max: 1) && one.yRange == DataRange(min: 2, max: 9))
    #expect(throws: PlotError.self) { try axes.axis(xmin: 5, ymax: .nan) }
    #expect(axes.viewLimits.xRange == DataRange(min: 0, max: 1), "an error changes nothing")
  }

  @Test("off hides background, frame, ticks, grid and labels, and on shows them again")
  func hiding() throws {
    let figure = Figure(width: 640, height: 480)
    let axes = figure.addAxes(rect: CGRect(x: 0, y: 0, width: 640, height: 480))
    axes.setTitle("Title")
    axes.setXLabel("Across")
    axes.setYLabel("Up")
    axes.grid(true, color: .green)
    axes.plot([0, 1], [0, 1], color: .red, label: "line")
    axes.legend()
    let shown = figure.renderToSVG()
    func has(_ text: String) -> Bool { figure.renderToSVG().contains(text) }
    let hidden = [">Across<", ">Up<", ">0.2<", Color.green.toHex()]
    let kept = [">Title<", ">line<", Color.red.toHex()]
    #expect((hidden + kept).allSatisfy(has))
    /// Background and frame, both the rectangle of the plot.
    func outlines() -> Int {
      let plot = axes.plotArea.plotRect
      return figure.makeDrawingContext().commands.filter {
        $0 == .rect(x: plot.minX, y: plot.minY, width: plot.width, height: plot.height)
      }.count
    }
    #expect(outlines() == 2)
    try axes.axis(.off)
    #expect(!hidden.contains(where: has))
    #expect(kept.allSatisfy(has))
    #expect(outlines() == 0)
    try axes.axis(.on)
    #expect(figure.renderToSVG() == shown)
  }
}
