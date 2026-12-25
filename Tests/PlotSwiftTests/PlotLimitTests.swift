//
//  PlotLimitTests.swift
//  PlotSwiftTests
//
//  What each kind of plot adds to the automatic limits, and where their margin stops.
//  Unless a test says otherwise, the expected numbers are those of matplotlib 3.11.2 for
//  the same call. PlotSwift is imported without @testable.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import PlotSwift
import Testing

private func makeAxes() -> Axes {
  Axes(plotArea: PlotArea(bounds: CGRect(x: 0, y: 0, width: 400, height: 300)))
}

@Suite("Automatic limits of each kind of plot")
struct PlotLimitTests {

  private static let diagonal: @Sendable (Axes) -> Void = { $0.plot([0, 1], [0, 1]) }

  static let bars: [LimitCase] = [
    LimitCase("bar", x: (0.46, 3.54), y: (0, 4.2)) { $0.bar([1, 2, 3], [1, 4, 2]) },
    LimitCase("bar with a negative height", x: (0.46, 3.54), y: (-1.25, 4.25)) {
      $0.bar([1, 2, 3], [-1, 4, 2])
    },
    LimitCase("bar on a log axis", x: (0.46, 3.54), y: (0.7943282347242815, 125.89254117941675)) {
      $0.setYScale(.log)
      $0.bar([1, 2, 3], [1, 10, 100])
    },
    LimitCase("stacked bars", x: (0.51, 2.49), y: (0, 4.2)) {
      $0.bar([1, 2], [1, 2])
      $0.bar([1, 2], [1, 2], bottom: [1, 2])
    },
    LimitCase("barh", x: (0, 4.2), y: (0.46, 3.54)) { $0.barh([1, 2, 3], [1, 4, 2]) },
    LimitCase("hist", x: (0.85, 4.15), y: (0, 2.1)) { $0.hist([1, 1, 2, 3, 4], bins: .count(4)) },
    LimitCase("bar, margins(y=.2)", x: (0.51, 2.49), y: (0, 2.4)) {
      $0.bar([1, 2], [1, 2])
      try $0.margins(y: 0.2)
    },
    LimitCase("bar without sticky edges", x: (0.51, 2.49), y: (-0.1, 2.1)) {
      $0.bar([1, 2], [1, 2])
      $0.useStickyEdges = false
    },
    LimitCase("bar with a line below its foot", x: (0.51, 2.49), y: (-3.25, 2.25)) {
      $0.bar([1, 2], [1, 2])
      $0.plot([1, 2], [-3, 1])
    },
  ]

  static let areas: [LimitCase] = [
    LimitCase("fill_between", x: (-0.1, 2.1), y: (-0.15, 3.15)) {
      $0.fillBetween([0, 1, 2], [1, 2, 3])
    },
    LimitCase("fill_between two curves", x: (-0.1, 2.1), y: (-0.15, 3.15)) {
      $0.fillBetween([0, 1, 2], [1, 2, 3], [0, 1, 0])
    },
    LimitCase("stackplot", x: (-0.1, 2.1), y: (0, 4.2)) {
      $0.stackplot([0, 1, 2], [[1, 2, 3], [1, 1, 1]])
    },
    LimitCase("a polygon", x: (-0.15, 3.15), y: (-0.2, 4.2)) {
      $0.addArtist(PolygonSeries(xs: [0, 3, 2], ys: [0, 1, 4]))
    },
  ]

  static let marks: [LimitCase] = [
    LimitCase("errorbar", x: (0.9, 3.1), y: (-4.6, 8.6)) {
      $0.errorbar([1, 2, 3], [1, 2, 3], yerr: .symmetric(5))
    },
    LimitCase("axhline", x: (0, 1), y: (4.725, 5.275)) { $0.axhline(y: 5) },
    LimitCase("a line and axhline", x: (-0.05, 1.05), y: (-0.25, 5.25)) {
      diagonal($0)
      $0.axhline(y: 5)
    },
    LimitCase("a line and axvline", x: (-0.25, 5.25), y: (-0.05, 1.05)) {
      diagonal($0)
      $0.axvline(x: 5)
    },
    LimitCase("a line and axhspan", x: (-0.05, 1.05), y: (-0.25, 5.25)) {
      diagonal($0)
      $0.axhspan(ymin: 3, ymax: 5)
    },
    LimitCase("a line and axvspan", x: (-0.25, 5.25), y: (-0.05, 1.05)) {
      diagonal($0)
      $0.axvspan(xmin: 3, xmax: 5)
    },
    LimitCase("a line and a text beside it", x: (-0.05, 1.05), y: (-0.05, 1.05)) {
      diagonal($0)
      $0.annotate("t", xy: (5, 5))
    },
    LimitCase("stem", x: (0.9, 3.1), y: (-0.2, 4.2)) { $0.stem([1, 2, 3], [1, 4, 2]) },
    LimitCase("step", x: (0.9, 3.1), y: (0.85, 4.15)) { $0.step([1, 2, 3], [1, 4, 2]) },
  ]

  static let fields: [LimitCase] = [
    LimitCase("pcolormesh", x: (0, 4), y: (0, 3)) {
      $0.pcolormesh(x: [0, 1, 2, 4], y: [0, 1, 3], [[1, 2, 3], [4, 5, 6]])
    },
    LimitCase("quiver", x: (-0.05, 1.05), y: (-0.05, 1.05)) {
      $0.quiver([0, 1], [0, 1], [1, 1], [1, 1])
    },
    LimitCase("streamplot", x: (0, 3), y: (0, 3)) {
      let ones = Array(repeating: [1.0, 1, 1, 1], count: 4)
      $0.streamplot([0, 1, 2, 3], [0, 1, 2, 3], ones, ones)
    },
  ]

  @Test("they are those of matplotlib", arguments: bars + areas + marks + fields)
  func matplotlib(_ limits: LimitCase) throws { try limits.check() }

  @Test("a twin shares the x limits and what is sticky there, and has its own y limits")
  func twin() {
    let axes = makeAxes()
    axes.plot([1, 2], [1, 2])
    let twin = axes.twinx()
    twin.bar([0, 7], [1, 2])
    #expect(LimitCase.matches(axes.viewLimits.xRange, (-0.79, 7.79)))
    #expect(axes.viewLimits.xRange == twin.viewLimits.xRange)
    #expect(LimitCase.matches(axes.viewLimits.yRange, (0.95, 2.05)))
    #expect(LimitCase.matches(twin.viewLimits.yRange, (0, 2.1)))
  }

  @Test("horizontal error bars count along x, and each side has its own length")
  func errorBars() {
    let axes = makeAxes()
    axes.addArtist(
      ErrorBarData(
        x: [1, 2], y: [10, 20], yerr: nil, xerr: .asymmetric([1, 0], [0, 8]),
        color: .black, lineWidth: 1, capsize: 50))
    #expect(LimitCase.matches(axes.viewLimits.xRange, (-0.5, 10.5)))
    #expect(LimitCase.matches(axes.viewLimits.yRange, (9.5, 20.5)))
  }

  // The rows of an image lie at 0 to its height here, and not at -0.5 as in matplotlib.
  @Test("an image fills the plot, until something else needs more room")
  func image() throws {
    for draw in [
      { _ = $0.imshow([[1, 2, 3], [4, 5, 6]]) }, { _ = $0.heatmap([[1, 2, 3], [4, 5, 6]]) },
    ] as [(Axes) -> Void] {
      let axes = makeAxes()
      draw(axes)
      #expect(axes.viewLimits.xRange == DataRange(min: 0, max: 3))
      #expect(axes.viewLimits.yRange == DataRange(min: 0, max: 2))
      #expect(axes.xLimits == nil && axes.yLimits == nil)
      axes.plot([0, 6], [1, 1])
      #expect(LimitCase.matches(axes.viewLimits.xRange, (0, 6.3)))
      #expect(axes.viewLimits.yRange == DataRange(min: 0, max: 2))

      let zoomed = makeAxes()
      zoomed.setXLim(1, 2)
      draw(zoomed)
      #expect(zoomed.viewLimits.xRange == DataRange(min: 1, max: 2), "set limits stay")
    }
  }

  @Test("density and distribution curves stand on zero, as in seaborn")
  func distributions() {
    for fill in [false, true] {
      let density = makeAxes()
      density.kdeplot([1, 2, 2, 3, 7], fill: fill)
      #expect(density.viewLimits.yRange.min == 0)
      #expect(density.viewLimits.yRange.max > 0)
    }
    let steps = makeAxes()
    steps.ecdfplot([1, 2, 5])
    #expect(steps.viewLimits.yRange == DataRange(min: 0, max: 1))
    #expect(LimitCase.matches(steps.viewLimits.xRange, (0.8, 5.2)))
  }

  @Test("the foot of a box is not sticky, and event lines are covered along their axis")
  func boxAndEvents() {
    let box = makeAxes()
    box.boxplot([[5, 5, 6, 9]])
    #expect(LimitCase.matches(box.viewLimits.yRange, (4.8, 9.2)))
    let events = makeAxes()
    events.eventplot([1, 2, 5])
    #expect(LimitCase.matches(events.viewLimits.xRange, (0.8, 5.2)))
  }

  @Test("plots without data leave the limits as they are")
  func nothing() {
    let axes = makeAxes()
    axes.imshow([])
    axes.heatmap([[]])
    axes.pcolormesh(x: [1], y: [1], [[1]])
    axes.quiver([1], [1], [], [])
    axes.streamplot([], [], [], [])
    axes.stackplot([], [])
    #expect(axes.viewLimits.xRange == DataRange(min: 0, max: 1))
  }
}
