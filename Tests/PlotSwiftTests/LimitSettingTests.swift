//
//  LimitSettingTests.swift
//  PlotSwiftTests
//
//  Limits that are set, on one side or both, and axes that run from high to low.
//  PlotSwift is imported without @testable.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import PlotSwift
import Testing

private func makeAxes() -> Axes {
  let axes = Axes(plotArea: PlotArea(bounds: CGRect(x: 0, y: 0, width: 400, height: 300)))
  axes.plot([0, 1, 2], [0, 7, 3])
  return axes
}

private func isClose(_ range: DataRange, _ low: Double, _ high: Double) -> Bool {
  abs(range.min - low) < 1e-12 * abs(high - low)
    && abs(range.max - high) < 1e-12 * abs(high - low)
}

@Suite("Limits that are set")
struct LimitSettingTests {

  @Test("they are shown exactly, in the direction in which they are given")
  func exact() {
    let axes = makeAxes()
    axes.setXLim(2, 5)
    axes.setYLim(0.123, -4.56)
    #expect(axes.viewLimits.xRange == DataRange(min: 2, max: 5))
    #expect(axes.viewLimits.yRange == DataRange(min: 0.123, max: -4.56))
    #expect(!axes.xAxisInverted && axes.yAxisInverted)
    #expect(axes.xLimits == DataRange(min: 2, max: 5))
  }

  @Test("two equal limits are moved apart, as matplotlib does")
  func equal() {
    let axes = makeAxes()
    axes.setXLim(2, 2)
    axes.setYLim(0, 0)
    #expect(isClose(axes.viewLimits.xRange, 1.9, 2.1))
    #expect(isClose(axes.viewLimits.yRange, -0.05, 0.05))
    axes.setYScale(.log)
    axes.setYLim(10, 10)
    #expect(isClose(axes.viewLimits.yRange, 1, 100))
    axes.setYLim(20, 20)
    #expect(isClose(axes.viewLimits.yRange, 10, 100))
  }

  @Test("a side that is left out goes on following the data")
  func oneSide() throws {
    let axes = makeAxes()
    let automatic = axes.viewLimits
    let inUse = try axes.setXLim(left: 1)
    #expect(inUse == DataRange(min: 1, max: automatic.xRange.max))
    #expect(axes.viewLimits.xRange == inUse)
    #expect(axes.xLimits == nil, "only one side is set")
    axes.plot([90], [0])
    #expect(axes.viewLimits.xRange.min == 1 && axes.viewLimits.xRange.max >= 90)
    try axes.setXLim(right: 4)
    #expect(axes.xLimits == DataRange(min: 1, max: 4))
    try axes.setXLim()
    #expect(axes.xLimits == DataRange(min: 1, max: 4), "nothing given, nothing changed")

    try axes.setYLim(top: 5)
    #expect(axes.viewLimits.yRange == DataRange(min: automatic.yRange.min, max: 5))
    try axes.setYLim(bottom: -1, top: 6)
    #expect(axes.yLimits == DataRange(min: -1, max: 6))
  }

  @Test("bounds keep the direction, in whatever order they are given")
  func bounds() throws {
    let axes = makeAxes()
    axes.setXLim(5, 2)
    try axes.setXBound(lower: 0, upper: 1)
    #expect(axes.viewLimits.xRange == DataRange(min: 1, max: 0))
    try axes.setXBound(lower: 9, upper: 3)
    #expect(axes.viewLimits.xRange == DataRange(min: 9, max: 3))
    try axes.setXBound(upper: 12)
    #expect(axes.viewLimits.xRange == DataRange(min: 12, max: 3))
    try axes.setXBound(lower: 20)
    #expect(axes.viewLimits.xRange == DataRange(min: 20, max: 12), "beyond the other")

    axes.setYLim(0, 10)
    try axes.setYBound(lower: 4)
    #expect(axes.viewLimits.yRange == DataRange(min: 4, max: 10))
    try axes.setYBound(upper: 1)
    #expect(axes.viewLimits.yRange == DataRange(min: 1, max: 4))
    axes.yLimits = nil
    let automatic = axes.viewLimits.yRange
    try axes.setYBound(upper: 5)
    #expect(axes.viewLimits.yRange == DataRange(min: automatic.min, max: 5))
    #expect(axes.yLimits == nil, "the lower one still follows the data")
  }

  @Test("a limit that is not a finite number is an error, and changes nothing",
    arguments: [Double.nan, .infinity, -.infinity])
  func notFinite(value: Double) {
    let axes = makeAxes()
    let before = axes.viewLimits
    func error(_ name: String) -> PlotError {
      .invalidArgument(name: name, reason: "must be a finite number")
    }
    #expect(throws: error("left")) { try axes.setXLim(left: value) }
    #expect(throws: error("right")) { try axes.setXLim(left: 1, right: value) }
    #expect(throws: error("bottom")) { try axes.setYLim(bottom: value) }
    #expect(throws: error("top")) { try axes.setYLim(bottom: 1, top: value) }
    #expect(throws: error("lower")) { try axes.setXBound(lower: value) }
    #expect(throws: error("upper")) { try axes.setYBound(lower: 1, upper: value) }
    #expect(axes.viewLimits == before)
    #expect(error("left").localizedDescription == "left must be a finite number")
  }

  @Test("a log axis replaces a limit that it cannot show, on that side")
  func log() throws {
    let axes = Axes(plotArea: PlotArea(bounds: CGRect(x: 0, y: 0, width: 400, height: 300)))
    axes.plot([0, 1], [3, 400])
    axes.setYScale(.log)
    let automatic = axes.viewLimits.yRange
    axes.setYLim(-1, 5000)
    #expect(axes.viewLimits.yRange == DataRange(min: automatic.min, max: 5000))
    axes.setYLim(5000, 0)
    #expect(axes.viewLimits.yRange == DataRange(min: 5000, max: automatic.min))
    axes.setYLim(-2, -1)
    #expect(axes.viewLimits.yRange == automatic)
    axes.yLimits = nil
    try axes.setYLim(bottom: 0)
    #expect(axes.viewLimits.yRange == automatic)
  }
}

@Suite("Axes that run from high to low")
struct InvertedAxisTests {

  @Test("inverting turns set and automatic limits round, and back")
  func invert() throws {
    let axes = makeAxes()
    let automatic = axes.viewLimits
    axes.invertXAxis()
    #expect(axes.xAxisInverted && !axes.yAxisInverted)
    #expect(
      axes.viewLimits.xRange
        == DataRange(min: automatic.xRange.max, max: automatic.xRange.min))
    axes.plot([90], [0])
    #expect(axes.viewLimits.xRange.min >= 90, "it follows the data")
    try axes.setXLim(right: 1)
    axes.invertXAxis()
    #expect(!axes.xAxisInverted && axes.viewLimits.xRange.min == 1)

    axes.setYLim(1, 6)
    axes.yAxisInverted = true
    axes.yAxisInverted = true
    #expect(axes.yLimits == DataRange(min: 6, max: 1))
    axes.yLimits = nil
    #expect(
      axes.viewLimits.yRange
        == DataRange(min: automatic.yRange.max, max: automatic.yRange.min),
      "automatic again, in the same direction")
    axes.yAxisInverted = false
    #expect(axes.viewLimits.yRange == automatic.yRange)
  }

  @Test("a twin shares the x-axis, also its direction")
  func twin() throws {
    let axes = makeAxes()
    let twin = axes.twinx()
    twin.plot([5], [1])
    twin.invertXAxis()
    #expect(axes.xAxisInverted && axes.viewLimits.xRange == twin.viewLimits.xRange)
    try axes.setXLim(left: 3)
    #expect(twin.viewLimits.xRange.min == 3)
    twin.invertYAxis()
    #expect(twin.yAxisInverted && !axes.yAxisInverted)
  }

  /// The commands of `artist` on an axes that `configure` sets up.
  private func commands(
    of artist: any Artist, _ configure: (Axes) -> Void
  ) -> (commands: [DrawingCommand], plot: CGRect) {
    let axes = Axes(plotArea: PlotArea(bounds: CGRect(x: 0, y: 0, width: 400, height: 300)))
    configure(axes)
    let recorder = Recorder(artist)
    axes.addArtist(recorder)
    axes.render(to: DrawingContext())
    return (recorder.commands, axes.plotArea.plotRect)
  }

  @Test("lines and bands across the plot are the same marks in both directions",
    arguments: [AxisScale.linear, .log])
  func acrossThePlot(scale: AxisScale) {
    func sameEitherWay(_ artist: any Artist, inverting: (Axes) -> Void) -> Bool {
      let set: (Axes) -> Void = {
        ($0.xScale, $0.yScale) = (scale, scale)
        $0.setXLim(1, 100)
        $0.setYLim(1, 100)
      }
      let inverted = commands(of: artist) { set($0); inverting($0) }.commands
      return !inverted.isEmpty && inverted == commands(of: artist, set).commands
    }
    for artist in [
      ReferenceLine(axis: .horizontal(y: 20), lineStyle: .dashDot),
      ReferenceSpan(axis: .horizontal(yMin: 10, yMax: 20)),
    ] as [any Artist] {
      #expect(sameEitherWay(artist) { $0.invertXAxis() })
      #expect(!sameEitherWay(artist) { $0.invertYAxis() })
    }
    for artist in [
      ReferenceLine(axis: .vertical(x: 20), lineStyle: .dashDot),
      ReferenceSpan(axis: .vertical(xMin: 10, xMax: 20)),
    ] as [any Artist] {
      #expect(sameEitherWay(artist) { $0.invertYAxis() })
      #expect(!sameEitherWay(artist) { $0.invertXAxis() })
    }
  }

  @Test("on an inverted log axis a bar starts at the smaller limit, at the top")
  func logBar() throws {
    let bar = BarSeries(
      x: [1], heights: [10], width: 1, bottom: [0], color: .red, edgeColor: .red, edgeWidth: 0,
      label: nil)
    let (drawn, plot) = commands(of: bar) {
      $0.setYScale(.log)
      $0.setYLim(100, 1)
    }
    let rect = try #require(
      drawn.compactMap { command -> CGRect? in
        if case .rect(let x, let y, let w, let h) = command {
          return CGRect(x: x, y: y, width: w, height: h)
        }
        return nil
      }.first)
    #expect(abs(rect.minY - plot.minY) < 1e-9)
    #expect(abs(rect.maxY - plot.midY) < 1e-9)
  }

  @Test("the ticks have the same labels, at the mirrored places",
    arguments: [AxisScale.linear, .log])
  func ticks(scale: AxisScale) {
    func labels(inverted: Bool) -> [String: Double] {
      let axes = Axes(plotArea: PlotArea(bounds: CGRect(x: 0, y: 0, width: 400, height: 300)))
      axes.setXScale(scale)
      axes.setXLim(1, 100)
      axes.setYLim(-3, -2)
      axes.xAxisInverted = inverted
      let context = DrawingContext()
      axes.render(to: context)
      var found: [String: Double] = [:]
      for case .text(let label, let x, _, let style) in context.commands
      where style.anchor == .middle { found[label] = x }
      return found
    }
    let (normal, inverted) = (labels(inverted: false), labels(inverted: true))
    #expect(normal.count >= 3)
    #expect(Set(normal.keys) == Set(inverted.keys))
    let plot = PlotArea(bounds: CGRect(x: 0, y: 0, width: 400, height: 300)).plotRect
    for (label, x) in normal {
      #expect(abs(x + (inverted[label] ?? 0) - 2 * plot.midX) < 1e-9, "\(label)")
    }
  }

  @Test("a range from high to low covers the same values")
  func range() {
    let (up, down) = (DataRange(min: 2, max: 8.5), DataRange(min: 8.5, max: 2))
    #expect(down.contains(3) && down.contains(2) && !down.contains(9))
    #expect(down.union(with: DataRange(min: 0, max: 4)) == DataRange(min: 0, max: 8.5))
    #expect(down.expanded(by: 0.1).min > 9 && down.expanded(by: 0.1).max < 2)
    let (nice, spacing) = down.niceExpanded()
    #expect(nice == DataRange(min: 10, max: 2) && spacing == 2)
    #expect(TickGenerator().generateTicks(range: down) == TickGenerator().generateTicks(range: up))
    #expect(
      TickGenerator().generateLogTicks(range: DataRange(min: 1000, max: 1)) == [1, 10, 100, 1000])
  }
}

/// Draws another artist, and keeps the commands that this takes.
private final class Recorder: Artist {
  var label: String?
  var zorder = 1.0
  var isVisible = true
  var alpha = 1.0
  private(set) var commands: [DrawingCommand] = []
  private let artist: any Artist
  init(_ artist: any Artist) { self.artist = artist }
  func draw(in area: DrawingArea) {
    let start = area.context.commandCount
    artist.draw(in: area)
    commands = Array(area.context.commands[start...])
  }
}
