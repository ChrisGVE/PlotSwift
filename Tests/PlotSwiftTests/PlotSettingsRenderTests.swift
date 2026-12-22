//
//  PlotSettingsRenderTests.swift
//  PlotSwiftTests
//
//  Checks that horizontal bars, colorbars, legend labels and arrow styles reach
//  the drawing commands, not only the stored values.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Testing

@testable import PlotSwift

private func makeAxes() -> Axes {
  Axes(plotArea: PlotArea(bounds: CGRect(x: 0, y: 0, width: 800, height: 600)))
}

private func commands(_ axes: Axes) -> [DrawingCommand] {
  let ctx = DrawingContext()
  axes.render(to: ctx)
  return ctx.commands
}

private func texts(_ axes: Axes) -> [String] {
  commands(axes).compactMap { if case .text(let s, _, _, _) = $0 { return s } else { return nil } }
}

/// The rectangles drawn with `color` as the fill color.
private func rects(_ axes: Axes, filled color: Color) -> [CGRect] {
  var fill: Color?
  var found: [CGRect] = []
  for command in commands(axes) {
    if case .setFillColor(let c) = command { fill = c }
    if case .rect(let x, let y, let w, let h) = command, fill == color {
      found.append(CGRect(x: x, y: y, width: w, height: h))
    }
  }
  return found
}

@Suite("Horizontal bars")
struct HorizontalBarRenderTests {

  @Test("bars grow to the right from a common left edge")
  func geometry() {
    let ax = makeAxes()
    ax.barh([1, 2], [5, 10], color: .red, edgeWidth: 0)
    let bars = rects(ax, filled: .red)
    // The axes frame follows with the same fill color still set; it is only stroked.
    #expect(bars.count >= 2)
    #expect(abs(bars[0].minX - bars[1].minX) < 1e-9)
    #expect(abs(bars[1].width - 2 * bars[0].width) < 1e-9)
    #expect(abs(bars[1].height - bars[0].height) < 1e-9)
    #expect(bars[1].minY < bars[0].minY)
  }

  @Test("the limits follow the widths on x and the positions on y")
  func limits() {
    let ax = makeAxes()
    ax.barh([1, 2], [50, 100])
    let limits = ax.effectiveLimits()
    #expect(limits.xRange.max >= 100)
    #expect(limits.yRange.max < 10)
  }

  @Test("left shifts the bars")
  func left() {
    let ax = makeAxes()
    ax.setXLim(0, 10)
    ax.barh([1], [2], color: .blue)
    ax.barh([1], [2], left: [2], color: .red)
    let first = rects(ax, filled: .blue)[0]
    let second = rects(ax, filled: .red)[0]
    #expect(abs(first.maxX - second.minX) < 1e-9)
  }

  @Test("on a log x-axis the bars start at the left edge of the plot")
  func logScale() {
    let ax = makeAxes()
    ax.setXScale(.log)
    ax.barh([1], [100], color: .red)
    #expect(abs(rects(ax, filled: .red)[0].minX - ax.plotArea.plotRect.minX) < 1e-9)
  }
}

@Suite("Histogram bins")
struct HistogramRenderTests {

  @Test("bins of unequal width are drawn from edge to edge")
  func unequalBins() {
    let ax = makeAxes()
    ax.hist([0.5, 5, 9], bins: .edges([0, 1, 10]), color: .red)
    let bars = rects(ax, filled: .red)
    #expect(abs(bars[1].width - 9 * bars[0].width) < 1e-6)
    #expect(abs(bars[0].maxX - bars[1].minX) < 1e-6)
    #expect(ax.effectiveLimits().xRange.max >= 10)
  }
}

@Suite("Colorbar beside a plot")
struct ColorbarLayoutTests {

  @Test("a vertical colorbar lies right of the plot, inside the plot area")
  func vertical() throws {
    let ax = makeAxes()
    ax.plot([0, 1], [0, 1])
    let before = ax.layout.area.plotRect
    ax.colorbar(palette: .viridis, vmin: 0, vmax: 1, label: "Heat")
    let after = ax.layout
    let bar = try #require(after.colorbars.first).1
    #expect(after.area.plotRect.width < before.width)
    #expect(after.area.plotRect.height == before.height)
    #expect(bar.minX > after.area.plotRect.maxX)
    #expect(bar.maxX < ax.plotArea.bounds.maxX)
    #expect(bar.height == after.area.plotRect.height)
    #expect(texts(ax).contains("Heat"))
  }

  @Test("a horizontal colorbar lies below the plot, inside the plot area")
  func horizontal() throws {
    let ax = makeAxes()
    ax.colorbar(palette: .viridis, vmin: 0, vmax: 1, orientation: .horizontal)
    let layout = ax.layout
    let bar = try #require(layout.colorbars.first).1
    #expect(bar.minY > layout.area.plotRect.maxY)
    #expect(bar.maxY < ax.plotArea.bounds.maxY)
    #expect(bar.width == layout.area.plotRect.width)
  }

  @Test("the colorbars of twin axes share the layout and do not overlap")
  func twins() {
    let ax = makeAxes()
    let twin = ax.twinx()
    ax.colorbar(palette: .viridis, vmin: 0, vmax: 1, label: "one")
    twin.colorbar(palette: .plasma, vmin: 0, vmax: 1, label: "two")
    let bars = ax.layout.colorbars.map { $0.1 }
    #expect(bars.count == 2)
    #expect(!bars[0].intersects(bars[1]))
    #expect(twin.layout.area.plotRect == ax.layout.area.plotRect)
    #expect(texts(ax).filter { $0 == "one" || $0 == "two" }.count == 2)
  }

  @Test("equal ends give finite coordinates")
  func singleValue() {
    let ax = makeAxes()
    ax.colorbar(palette: .viridis, vmin: 3, vmax: 3)
    for case .text(_, let x, let y, _) in commands(ax) {
      #expect(x.isFinite && y.isFinite)
    }
  }
}

@Suite("Legend entries")
struct LegendEntryRenderTests {

  @Test("bars, histograms, fills and stacks are listed next to lines")
  func labels() {
    let ax = makeAxes()
    ax.plot([0, 1], [0, 1], label: "line")
    ax.bar([1], [2], label: "bar")
    ax.barh([1], [2], label: "barh")
    ax.hist([1, 2, 3], label: "hist")
    ax.fillBetween([0, 1], [1, 2], label: "fill")
    ax.stackplot([0, 1], [[1, 2], [3, 4]], labels: ["s1", "s2"])
    let expected = ["line", "bar", "barh", "hist", "fill", "s1", "s2"]
    #expect(texts(ax).filter(expected.contains).isEmpty)
    ax.legend()
    #expect(texts(ax).filter(expected.contains) == expected)
  }

  @Test("a bar gets a box in its own color")
  func boxSample() {
    let ax = makeAxes()
    ax.bar([1], [2], color: .red, label: "bar")
    ax.legend()
    #expect(rects(ax, filled: .red).contains { $0.width == 20 && $0.height == 10 })
  }

  @Test("no legend box is drawn when nothing has a label")
  func unlabelled() {
    let ax = makeAxes()
    ax.bar([1], [2])
    let plain = commands(ax).count
    ax.legend()
    #expect(commands(ax).count == plain)
  }
}

@Suite("Annotation arrow styles")
struct ArrowStyleRenderTests {

  private func arrow(_ style: ArrowStyle) -> [DrawingCommand] {
    let ax = makeAxes()
    ax.plot([0, 1], [0, 1])
    let plain = commands(ax).count
    ax.annotate("", xy: (1, 1), xytext: (0, 0), arrowprops: ArrowProps(arrowStyle: style))
    return Array(commands(ax).dropFirst(plain))
  }

  @Test("simple is a straight line, fancy a curved one, wedge a filled shape")
  func styles() {
    func hasCurve(_ list: [DrawingCommand]) -> Bool {
      list.contains { if case .quadCurveTo = $0 { return true } else { return false } }
    }
    let simple = arrow(.simple)
    let fancy = arrow(.fancy)
    let wedge = arrow(.wedge)
    #expect(simple.contains(.strokePath) && !simple.contains(.fillPath) && !hasCurve(simple))
    #expect(fancy.contains(.strokePath) && fancy.contains(.fillPath) && hasCurve(fancy))
    #expect(!wedge.contains(.strokePath) && wedge.contains(.fillPath) && !hasCurve(wedge))
  }

  @Test("no arrow is drawn when the text sits on the point")
  func zeroLength() {
    let ax = makeAxes()
    ax.annotate("a", xy: (0.5, 0.5), xytext: (0.5, 0.5), arrowprops: ArrowProps(arrowStyle: .wedge))
    for case .lineTo(let x, let y) in commands(ax) { #expect(x.isFinite && y.isFinite) }
    #expect(texts(ax).contains("a"))
  }
}
