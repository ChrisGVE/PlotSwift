//
//  TwinAxesRenderTests.swift
//  PlotSwiftTests
//
//  Checks that axes created with twinx() are drawn with their parent.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Testing

@testable import PlotSwift

@Suite("Twin axes rendering")
struct TwinAxesRenderTests {

  private func makeAxes() -> Axes {
    Axes(plotArea: PlotArea(bounds: CGRect(x: 0, y: 0, width: 400, height: 300)))
  }

  private func texts(_ axes: Axes) -> [(string: String, x: Double, style: TextStyle)] {
    let ctx = DrawingContext()
    axes.render(to: ctx)
    return ctx.commands.compactMap {
      if case .text(let s, let x, _, let style) = $0 { return (s, x, style) }
      return nil
    }
  }

  /// Points of the paths stroked in `color`.
  private func points(_ axes: Axes, color: Color) -> [CGPoint] {
    let ctx = DrawingContext()
    axes.render(to: ctx)
    var active = false
    var result: [CGPoint] = []
    for command in ctx.commands {
      switch command {
      case .setStrokeColor(let c): active = c == color
      case .moveTo(let x, let y) where active: result.append(CGPoint(x: x, y: y))
      case .lineTo(let x, let y) where active: result.append(CGPoint(x: x, y: y))
      default: break
      }
    }
    return result
  }

  @Test("the twin appears in SVG, PNG and PDF exports of the figure")
  func everyFormat() {
    func figure(twin: Bool) -> Figure {
      let fig = Figure(width: 300, height: 200)
      let ax = fig.addAxes()
      ax.plot([0, 1], [0, 1])
      let right = ax.twinx()
      if twin { right.plot([0, 1], [500, 100], color: .magenta) }
      return fig
    }
    #expect(figure(twin: true).renderToSVG().contains(Color.magenta.toHex()))
    #expect(figure(twin: true).renderToPNG() != figure(twin: false).renderToPNG())
    #expect(figure(twin: true).renderToPDF()?.count != figure(twin: false).renderToPDF()?.count)
  }

  @Test("the twin's ticks and label are on the right, inside the axes bounds")
  func rightHandAxis() throws {
    let ax = makeAxes()
    ax.plot([0, 1], [0, 1])
    let twin = ax.twinx()
    twin.plot([0, 1], [100, 500])
    twin.setYLabel("mm")
    let rect = ax.plotArea.plotRect
    let drawn = texts(ax)
    let tick = try #require(drawn.first { $0.string == "300" })
    let label = try #require(drawn.first { $0.string == "mm" })
    #expect(tick.x > Double(rect.maxX))
    #expect(tick.style.anchor == .start)
    #expect(label.x > Double(rect.maxX) && label.x < 400)
    #expect(rect.maxX <= 330)
  }

  @Test("both axes use one x range covering the data of both")
  func sharedXRange() {
    let ax = makeAxes()
    let twin = ax.twinx()
    ax.plot([0, 10], [0, 1], color: .magenta)
    twin.plot([10, 100], [5, 6], color: .cyan)
    #expect(ax.effectiveLimits().xRange == twin.effectiveLimits().xRange)
    #expect(ax.effectiveLimits().yRange != twin.effectiveLimits().yRange)
    // x = 10 is the last point of one series and the first of the other.
    let parentX = points(ax, color: .magenta)[1].x
    let twinX = points(ax, color: .cyan)[0].x
    #expect(abs(parentX - twinX) < 1e-9)
  }

  @Test("x limits, x scale and plot area set on either axes apply to both")
  func sharedState() {
    let ax = makeAxes()
    let twin = ax.twinx()
    twin.setXLim(1, 100)
    twin.setXScale(.log)
    #expect(ax.xLimits == DataRange(min: 1, max: 100))
    #expect(ax.xScale == .log)
    ax.plotArea = PlotArea(bounds: CGRect(x: 5, y: 5, width: 200, height: 100))
    #expect(twin.plotArea.bounds == ax.plotArea.bounds)
    twin.setYScale(.log)
    #expect(ax.yScale == .linear)
  }

  @Test("shared parts are drawn once")
  func drawnOnce() {
    let ax = makeAxes()
    ax.setTitle("Title")
    ax.setXLabel("Across")
    ax.twinx().plot([0, 1], [1000, 2000])
    #expect(texts(ax).filter { $0.string == "Title" }.count == 1)
    #expect(texts(ax).filter { $0.string == "Across" }.count == 1)
  }

  @Test("a title or x label set only on the twin is still drawn")
  func labelsOnTwin() {
    let ax = makeAxes()
    let twin = ax.twinx()
    twin.setTitle("Title")
    twin.setXLabel("Across")
    let drawn = texts(ax).map(\.string)
    #expect(drawn.contains("Title"))
    #expect(drawn.contains("Across"))
  }

  @Test("every twin is drawn, including the twin of a twin")
  func severalTwins() {
    let ax = makeAxes()
    let first = ax.twinx()
    let second = first.twinx()
    first.plot([0, 1], [0, 1], color: .magenta)
    second.plot([0, 1], [0, 1], color: .cyan)
    #expect(points(ax, color: .magenta).count == 2)
    #expect(points(ax, color: .cyan).count == 2)
  }
}
