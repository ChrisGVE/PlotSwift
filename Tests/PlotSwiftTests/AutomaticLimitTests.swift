//
//  AutomaticLimitTests.swift
//  PlotSwiftTests
//
//  The limits that follow from the data, with their margins. The expected numbers are
//  those of matplotlib 3.11.2 for the same calls. PlotSwift is imported without
//  @testable.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import PlotSwift
import Testing

/// A call of matplotlib, and the limits that it leaves.
struct LimitCase: CustomTestStringConvertible, Sendable {
  let name: String
  let x: (Double, Double)
  let y: (Double, Double)
  let plot: @Sendable (Axes) throws -> Void
  var testDescription: String { name }

  init(
    _ name: String, x: (Double, Double), y: (Double, Double),
    _ plot: @escaping @Sendable (Axes) throws -> Void
  ) {
    (self.name, self.x, self.y, self.plot) = (name, x, y, plot)
  }

  /// Whether both limits of `range` are the expected ones, but for rounding.
  static func matches(_ range: DataRange, _ expected: (Double, Double)) -> Bool {
    zip([range.min, range.max], [expected.0, expected.1]).allSatisfy { found, value in
      abs(found - value) <= 1e-6 * max(abs(value), abs(expected.1 - expected.0))
    }
  }

  func check() throws {
    let axes = Axes(plotArea: PlotArea(bounds: CGRect(x: 0, y: 0, width: 400, height: 300)))
    try plot(axes)
    let limits = axes.viewLimits
    #expect(Self.matches(limits.xRange, x), "x is \(limits.xRange)")
    #expect(Self.matches(limits.yRange, y), "y is \(limits.yRange)")
  }
}

@Suite("Automatic limits")
struct AutomaticLimitTests {

  private static let line: @Sendable (Axes) -> Void = { $0.plot([0, 1, 2], [0, 7, 3]) }

  private static func log(_ x: [Double], _ y: [Double]) -> @Sendable (Axes) -> Void {
    { axes in
      axes.setYScale(.log)
      axes.plot(x, y)
    }
  }

  static let data: [LimitCase] = [
    LimitCase("no data", x: (0, 1), y: (0, 1)) { _ in },
    LimitCase("no finite data", x: (0, 1), y: (0, 1)) { $0.plot([.nan], [.infinity]) },
    LimitCase("a line", x: (-0.1, 2.1), y: (-0.35, 7.35), line),
    LimitCase("markers", x: (-0.1, 2.1), y: (-0.35, 7.35)) { $0.scatter([0, 1, 2], [0, 7, 3]) },
    LimitCase("one point", x: (4.725, 5.275), y: (4.725, 5.275)) { $0.plot([5], [5]) },
    LimitCase("one point at zero", x: (-0.055, 0.055), y: (-0.055, 0.055)) {
      $0.plot([0], [0])
    },
    LimitCase("a level line", x: (-0.05, 1.05), y: (2.835, 3.165)) { $0.plot([0, 1], [3, 3]) },
  ]

  static let logData: [LimitCase] = [
    LimitCase("no data", x: (0, 1), y: (0.8912509381337456, 11.220184543019636)) {
      $0.setYScale(.log)
    },
    LimitCase("3 to 400", x: (-0.05, 1.05), y: (2.3489529501640845, 510.86591577586745),
      log([0, 1], [3, 400])),
    LimitCase("0 and 500", x: (-0.05, 1.05), y: (89.12509381337456, 1122.0184543019636),
      log([0, 1], [0, 500])),
    LimitCase("10 alone", x: (-0.055, 0.055), y: (0.7943282347242815, 125.89254117941675),
      log([0], [10])),
    LimitCase("nothing positive", x: (-0.05, 1.05), y: (0.8912509381337456, 11.220184543019636),
      log([0, 1], [-5, 0])),
    LimitCase("0 set as the lower limit", x: (-0.1, 2.1), y: (2.8755603, 5000)) {
      log([0, 1, 2], [0, 7, 3])($0)
      $0.setYLim(0, 5000)
    },
  ]

  static let set: [LimitCase] = [
    LimitCase("set_xlim(2, 5)", x: (2, 5), y: (-0.35, 7.35)) { line($0); $0.setXLim(2, 5) },
    LimitCase("set_xlim(left=1)", x: (1, 2.1), y: (-0.35, 7.35)) {
      line($0)
      try $0.setXLim(left: 1)
    },
    LimitCase("set_xlim(5, 2)", x: (5, 2), y: (-0.35, 7.35)) { line($0); $0.setXLim(5, 2) },
    LimitCase("set_xlim(2, 2)", x: (1.9, 2.1), y: (-0.35, 7.35)) { line($0); $0.setXLim(2, 2) },
    LimitCase("invert_yaxis, then plot", x: (-0.1, 2.1), y: (21, -1)) {
      line($0)
      $0.invertYAxis()
      $0.plot([0], [20])
    },
    LimitCase("invert_xaxis, then set_xbound(0, 1)", x: (1, 0), y: (-0.35, 7.35)) {
      line($0)
      $0.invertXAxis()
      try $0.setXBound(lower: 0, upper: 1)
    },
    LimitCase("autoscale after set_xlim(5, 2)", x: (2.1, -0.1), y: (-0.35, 7.35)) {
      line($0)
      $0.setXLim(5, 2)
      $0.autoscale()
    },
    LimitCase("autoscale(tight=True)", x: (0, 2), y: (0, 7)) { line($0); $0.autoscale(tight: true) },
  ]

  static let margins: [LimitCase] = [
    LimitCase("margins(0)", x: (0, 2), y: (0, 7)) { line($0); try $0.margins(0) },
    LimitCase("margins(x=.1, y=.2)", x: (-0.2, 2.2), y: (-1.4, 8.4)) {
      line($0)
      try $0.margins(x: 0.1, y: 0.2)
    },
    LimitCase("margins(-.1)", x: (0.2, 1.8), y: (0.7, 6.3)) { line($0); try $0.margins(-0.1) },
  ]

  @Test("they are those of matplotlib", arguments: data + logData + set + margins)
  func matplotlib(_ limits: LimitCase) throws { try limits.check() }

  @Test("autoscale(false) keeps the limits when data are added, on the chosen axis")
  func fixed() {
    let axes = Axes(plotArea: PlotArea(bounds: CGRect(x: 0, y: 0, width: 400, height: 300)))
    Self.line(axes)
    let before = axes.viewLimits
    axes.autoscale(false, axis: .x)
    axes.plot([9], [9])
    #expect(axes.viewLimits.xRange == before.xRange && axes.xLimits == before.xRange)
    #expect(axes.viewLimits.yRange.max > 9)
    axes.autoscale(axis: .y)
    #expect(axes.viewLimits.xRange == before.xRange, "only y was asked for")
    axes.autoscale(axis: .x)
    #expect(axes.viewLimits.xRange.max > 9)
  }

  @Test("tight takes the margin away, unless the limits are fixed at the same time")
  func tight() throws {
    let axes = Axes(plotArea: PlotArea(bounds: CGRect(x: 0, y: 0, width: 400, height: 300)))
    Self.line(axes)
    let before = axes.viewLimits
    axes.autoscale(false, tight: true)
    #expect(axes.viewLimits == before)
    #expect(axes.margins() == (0.05, 0.05))
    axes.autoscale(axis: .x)
    axes.autoscale(nil, tight: true)
    #expect(axes.margins() == (0, 0))
    #expect(axes.viewLimits.xRange == DataRange(min: 0, max: 2))
    #expect(axes.viewLimits.yRange == before.yRange, "nil leaves it fixed")
  }

  @Test("each margin has its own axis, and one of -0.5 or less is an error")
  func marginErrors() throws {
    let axes = Axes(plotArea: PlotArea(bounds: CGRect(x: 0, y: 0, width: 400, height: 300)))
    try axes.setXMargin(0.1)
    try axes.setYMargin(0.2)
    #expect(axes.margins() == (0.1, 0.2))
    let twin = axes.twinx()
    #expect(twin.margins() == (0.1, 0.05), "a twin shares the x-axis")
    func error(_ name: String) -> PlotError {
      .invalidArgument(name: name, reason: "must be greater than -0.5")
    }
    #expect(throws: error("margin")) { try axes.margins(-0.5) }
    #expect(throws: error("margin")) { try axes.setXMargin(-1) }
    #expect(throws: error("margin")) { try axes.setYMargin(-1) }
    #expect(throws: error("y")) { try axes.margins(x: 0, y: -0.5) }
    #expect(throws: PlotError.self) { try axes.margins(.nan) }
    #expect(axes.margins() == (0.1, 0.2), "an error changes nothing")
  }
}
