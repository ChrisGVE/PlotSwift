//
//  AxisScaleTests.swift
//  PlotSwiftTests
//
//  Tests for logarithmic axes: limits, ticks and rendered positions.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Testing

@testable import PlotSwift

private func makeAxes() -> Axes {
  Axes(plotArea: PlotArea(bounds: CGRect(x: 0, y: 0, width: 400, height: 300)))
}

private func render(_ axes: Axes) -> [DrawingCommand] {
  let ctx = DrawingContext()
  axes.render(to: ctx)
  return ctx.commands
}

/// Points of every path drawn with the stroke colour `color`.
private func strokedPoints(_ axes: Axes, color: Color) -> [CGPoint] {
  var active = false
  var points: [CGPoint] = []
  for command in render(axes) {
    switch command {
    case .setStrokeColor(let c): active = c == color
    case .moveTo(let x, let y) where active: points.append(CGPoint(x: x, y: y))
    case .lineTo(let x, let y) where active: points.append(CGPoint(x: x, y: y))
    default: break
    }
  }
  return points
}

private func labels(_ axes: Axes) -> [String] {
  render(axes).compactMap { if case .text(let s, _, _, _) = $0 { return s } else { return nil } }
}

/// Whether a range has these limits, with a relative tolerance of 1e-9.
private func isClose(_ range: DataRange, min: Double, max: Double) -> Bool {
  abs(range.min - min) <= 1e-9 * abs(min) && abs(range.max - max) <= 1e-9 * abs(max)
}

@Suite("Log axes")
struct LogAxisTests {

  @Test("powers of ten are evenly spaced on a log y-axis, x stays linear")
  func logYSpacing() {
    let ax = makeAxes()
    ax.plot([0, 1, 2], [1, 10, 100], color: .magenta)
    ax.setYScale(.log)
    let points = strokedPoints(ax, color: .magenta)
    #expect(points.count == 3)
    #expect(abs((points[0].y - points[1].y) - (points[1].y - points[2].y)) < 1e-9)
    #expect(abs((points[1].x - points[0].x) - (points[2].x - points[1].x)) < 1e-9)
    #expect(points[0].y > points[2].y)
  }

  @Test("powers of ten are evenly spaced on a log x-axis")
  func logXSpacing() {
    let ax = makeAxes()
    ax.plot([1, 10, 100], [0, 1, 2], color: .magenta)
    ax.setXScale(.log)
    let points = strokedPoints(ax, color: .magenta)
    #expect(abs((points[1].x - points[0].x) - (points[2].x - points[1].x)) < 1e-9)
  }

  @Test("the scale shows up in SVG, PNG and PDF output")
  func everyFormat() {
    func figure(_ scale: AxisScale) -> Figure {
      let fig = Figure(width: 300, height: 200)
      let ax = fig.addAxes()
      ax.plot([1, 2, 3], [1, 50, 1000])
      ax.setYScale(scale)
      return fig
    }
    #expect(figure(.linear).renderToSVG() != figure(.log).renderToSVG())
    #expect(figure(.linear).renderToPNG() != figure(.log).renderToPNG())
    #expect(figure(.linear).renderToPDF()?.count != figure(.log).renderToPDF()?.count)
  }

  @Test("tick labels sit on decades")
  func decadeLabels() {
    let ax = makeAxes()
    ax.plot([0, 1], [0.01, 1000])
    ax.setYScale(.log)
    let shown = labels(ax)
    for label in ["0.01", "0.1", "1", "10", "100", "1000"] { #expect(shown.contains(label)) }
  }

  @Test("automatic limits leave a margin around the positive data")
  func automaticLimits() {
    let ax = makeAxes()
    ax.setYScale(.log)
    ax.plot([0, 1], [3, 400])
    #expect(
      isClose(ax.effectiveLimits().yRange, min: 2.3489529501640845, max: 510.86591577586745))
  }

  @Test("a single value and data without positive values still give a usable range")
  func degenerateData() {
    let single = makeAxes()
    single.setYScale(.log)
    single.plot([0], [10])
    #expect(
      isClose(single.effectiveLimits().yRange, min: 0.7943282347242815, max: 125.89254117941675))

    let negative = makeAxes()
    negative.setYScale(.log)
    negative.plot([0, 1], [-5, 0])
    #expect(
      isClose(
        negative.effectiveLimits().yRange, min: 0.8912509381337456, max: 11.220184543019636))
  }

  @Test("explicit limits are used as given; a zero lower limit is replaced")
  func explicitLimits() {
    let ax = makeAxes()
    ax.setYScale(.log)
    ax.plot([0, 1], [3, 400])
    ax.setYLim(2, 5000)
    #expect(ax.effectiveLimits().yRange == DataRange(min: 2, max: 5000))
    ax.setYLim(0, 5000)
    #expect(isClose(ax.effectiveLimits().yRange, min: 2.3489529501640845, max: 5000))
    #expect(ax.effectiveLimits().yRange.max == 5000)
    ax.setYLim(0, 0.5)
    #expect(ax.effectiveLimits().yRange == DataRange(min: 0.05, max: 0.5))
  }

  @Test("bars start at the lower plot edge and all have a height")
  func barsOnLogAxis() {
    let ax = makeAxes()
    ax.setYScale(.log)
    ax.bar([1, 2, 3], [1, 10, 100], color: .magenta)
    let bottom = Double(ax.plotArea.plotRect.maxY)
    var active = false
    var bars: [(y: Double, height: Double)] = []
    for command in render(ax) {
      if case .setFillColor(let c) = command { active = c == .magenta }
      if case .rect(_, let y, _, let height) = command, active { bars.append((y, height)) }
      if case .restoreState = command { active = false }
    }
    #expect(bars.count == 3)
    for bar in bars {
      #expect(abs(bar.y + bar.height - bottom) < 1e-9)
      #expect(bar.height > 1)
    }
  }

  @Test("markers without a logarithm are not drawn")
  func nonPositiveMarkers() {
    func markerCount(_ y: [Double]) -> Int {
      let ax = makeAxes()
      ax.setYScale(.log)
      ax.scatter([1, 2, 3], y, color: .magenta)
      return render(ax).filter { if case .marker = $0 { return true } else { return false } }.count
    }
    #expect(markerCount([1, 10, 100]) == 3)
    #expect(markerCount([0, 10, 100]) == 2)
  }

  @Test("very small values keep distinct positions")
  func tinyValues() {
    let ax = makeAxes()
    ax.setYScale(.log)
    ax.plot([0, 1], [1e-30, 1e-20], color: .magenta)
    let points = strokedPoints(ax, color: .magenta)
    #expect(points[0].y - points[1].y > 100)
  }

  @Test("pixel-to-data inverts data-to-pixel with mixed scales")
  func roundTrip() {
    let transform = AxesTransform(
      limits: AxisLimits(
        xRange: DataRange(min: -5, max: 5), yRange: DataRange(min: 1, max: 1000)),
      xScale: .linear, yScale: .log,
      pixelBounds: CGRect(x: 10, y: 20, width: 300, height: 200))
    let (px, py) = transform.dataToPixel(x: -2, y: 50)
    let (x, y) = transform.pixelToData(x: px, y: py)
    #expect(abs(x + 2) < 1e-9)
    #expect(abs(y - 50) < 1e-9)
  }
}

@Suite("Log ticks")
struct LogTickTests {

  private func ticks(_ min: Double, _ max: Double, maxTicks: Int = 10) -> [Double] {
    TickGenerator().generateLogTicks(range: DataRange(min: min, max: max), maxTicks: maxTicks)
  }

  @Test("one tick per decade, bounds included")
  func decades() {
    #expect(ticks(1, 1000) == [1, 10, 100, 1000])
  }

  @Test("many decades are thinned evenly to the maximum")
  func thinned() {
    let result = ticks(1, 1e30)
    #expect(result.count <= 10)
    #expect(result.count >= 5)
  }

  @Test("fewer than two decades use 1-2-5 steps")
  func subdivided() {
    let result = ticks(2, 50)
    #expect(result.count == 5)
    for (tick, expected) in zip(result, [2.0, 5, 10, 20, 50]) {
      #expect(abs(tick - expected) < 1e-9)
    }
  }

  @Test("a very narrow range falls back to even spacing inside the range")
  func narrow() {
    let result = ticks(11, 14)
    #expect(result.count >= 2)
    #expect(result.allSatisfy { $0 >= 11 && $0 <= 14.0001 })
  }

  @Test("labels stay compact, and huge whole numbers do not trap")
  func formatting() {
    #expect(LogTickFormatter().format(1e6) == "1e+06")
    #expect(LogTickFormatter().format(0.01) == "0.01")
    #expect(DefaultTickFormatter().format(1e20) == "1e+20")
  }
}
