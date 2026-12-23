//
//  MorePlotsTests.swift
//  PlotSwiftTests
//
//  Tests for Axes+MorePlots: step, stem, stackplot, twinx, eventplot.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Testing

@testable import PlotSwift

// MARK: - Shared fixture

private func makeAxes() -> Axes {
  Axes(plotArea: PlotArea(bounds: CGRect(x: 0, y: 0, width: 400, height: 300)))
}

// MARK: - Step plot tests

@Suite("Step plot")
struct StepPlotTests {

  @Test("pre placement doubles interior x-values")
  func prePlacement() {
    let ax = makeAxes()
    let series = ax.step([1, 2, 3], [10, 20, 30], where: .pre)
    // Expected, as matplotlib's steps-pre: (1,10),(1,20),(2,20),(2,30),(3,30)
    #expect(series.x == [1, 1, 2, 2, 3])
    #expect(series.y == [10, 20, 20, 30, 30])
  }

  @Test("post placement doubles interior x-values")
  func postPlacement() {
    let ax = makeAxes()
    let series = ax.step([1, 2, 3], [10, 20, 30], where: .post)
    // Expected: (1,10),(2,10),(2,20),(3,20),(3,30)
    #expect(series.x == [1, 2, 2, 3, 3])
    #expect(series.y == [10, 10, 20, 20, 30])
  }

  @Test("mid placement inserts midpoint x-values")
  func midPlacement() {
    let ax = makeAxes()
    let series = ax.step([0, 2, 4], [5, 15, 25], where: .mid)
    // Midpoints: 1.0 and 3.0
    #expect(series.x.contains(1.0))
    #expect(series.x.contains(3.0))
    #expect(series.x.first == 0)
    #expect(series.x.last == 4)
  }

  @Test("step with custom color is stored in series")
  func customColor() {
    let ax = makeAxes()
    let series = ax.step([0, 1], [0, 1], color: .red)
    #expect(series.color == .red)
  }

  @Test("step with single point returns original data unchanged")
  func singlePoint() {
    let ax = makeAxes()
    let series = ax.step([1], [5])
    #expect(series.x == [1])
    #expect(series.y == [5])
  }

  @Test("step adds series to axes")
  func addsToAxes() {
    let ax = makeAxes()
    let before = ax.dataSeries.count
    ax.step([0, 1, 2], [3, 4, 5])
    #expect(ax.dataSeries.count == before + 1)
  }
}

// MARK: - Stem plot tests

@Suite("Stem plot")
struct StemPlotTests {

  @Test("stem adds one series per point plus a scatter series")
  func seriesCount() {
    let ax = makeAxes()
    ax.stem([1, 2, 3], [4, 5, 6])
    // 3 stem lines + 1 scatter = 4 series
    #expect(ax.dataSeries.count == 4)
  }

  @Test("stem with baseline shifts bottom of line segments")
  func baseline() {
    let ax = makeAxes()
    ax.stem([1.0], [5.0], baseline: 2.0)
    // First series is the stem line: y values are [baseline, y[0]]
    let stemLine = ax.dataSeries.first
    #expect(stemLine?.y == [2.0, 5.0])
  }

  @Test("stem with empty arrays produces no series")
  func emptyInput() {
    let ax = makeAxes()
    ax.stem([], [])
    #expect(ax.dataSeries.isEmpty)
  }

  @Test("stem with mismatched arrays produces no series")
  func mismatchedLengths() {
    let ax = makeAxes()
    ax.stem([1, 2], [3])
    #expect(ax.dataSeries.isEmpty)
  }

  @Test("stem label is assigned to the scatter series")
  func labelOnScatterSeries() {
    let ax = makeAxes()
    ax.stem([1.0, 2.0], [3.0, 4.0], label: "events")
    let scatter = ax.dataSeries.last
    #expect(scatter?.label == "events")
  }
}

// MARK: - Stackplot tests

@Suite("Stackplot")
struct StackplotTests {

  @Test("stackplot creates one fill per layer")
  func fillCount() {
    let ax = makeAxes()
    ax.stackplot([0, 1, 2], [[1, 2, 3], [1, 1, 1]])
    #expect(ax.fillBetweens.count == 2)
  }

  @Test("stackplot with empty x produces no fills")
  func emptyX() {
    let ax = makeAxes()
    ax.stackplot([], [[1, 2]])
    #expect(ax.fillBetweens.isEmpty)
  }

  @Test("stackplot with empty ys produces no fills")
  func emptyYs() {
    let ax = makeAxes()
    ax.stackplot([0, 1], [])
    #expect(ax.fillBetweens.isEmpty)
  }

  @Test("stackplot assigns custom colors to layers")
  func customColors() {
    let ax = makeAxes()
    ax.stackplot([0, 1], [[1, 2], [3, 4]], colors: [.red, .blue])
    #expect(ax.fillBetweens[0].color == .red)
    #expect(ax.fillBetweens[1].color == .blue)
  }

  @Test("stackplot assigns labels to layers")
  func customLabels() {
    let ax = makeAxes()
    ax.stackplot([0, 1], [[1, 1]], labels: ["A"])
    #expect(ax.fillBetweens[0].label == "A")
  }

  @Test("second layer y1 is cumulative sum of first two layers")
  func cumulativeSums() {
    let ax = makeAxes()
    ax.stackplot([0.0, 1.0], [[2.0, 4.0], [1.0, 1.0]])
    // Layer 1 fill: y1=[2,4], y2=[0,0]
    // Layer 2 fill: y1=[3,5], y2=[2,4]
    let layer1 = ax.fillBetweens[0]
    let layer2 = ax.fillBetweens[1]
    #expect(layer1.y1 == [2.0, 4.0])
    #expect(layer2.y1 == [3.0, 5.0])
    #expect(layer2.y2 == [2.0, 4.0])
  }
}

// MARK: - Twinx tests

@Suite("Twinx")
struct TwinxTests {

  @Test("twinx returns a new Axes instance")
  func returnsNewAxes() {
    let ax = makeAxes()
    let twin = ax.twinx()
    #expect(twin !== ax)
  }

  @Test("twin shares the same plotArea bounds")
  func sameplotArea() {
    let ax = makeAxes()
    let twin = ax.twinx()
    #expect(twin.plotArea.bounds == ax.plotArea.bounds)
  }

  @Test("twinAxes property is set on original")
  func twinAxesStored() {
    let ax = makeAxes()
    let twin = ax.twinx()
    #expect(ax.twinAxes === twin)
  }

  @Test("twin axes has independent data series")
  func independentSeries() {
    let ax = makeAxes()
    let twin = ax.twinx()
    ax.plot([0, 1], [0, 1])
    twin.plot([0, 1], [10, 20])
    #expect(ax.dataSeries.count == 1)
    #expect(twin.dataSeries.count == 1)
  }
}

// MARK: - Eventplot tests

@Suite("Eventplot")
struct EventplotTests {

  @Test("horizontal eventplot adds axvlines")
  func horizontalAddsReferenceLines() {
    let ax = makeAxes()
    ax.eventplot([1.0, 2.5, 4.0], orientation: .horizontal)
    #expect(ax.referenceLines.count == 3)
  }

  @Test("vertical eventplot adds axhlines")
  func verticalAddsReferenceLines() {
    let ax = makeAxes()
    ax.eventplot([0.5, 1.5], orientation: .vertical)
    #expect(ax.referenceLines.count == 2)
  }

  @Test("empty positions produces no reference lines")
  func emptyPositions() {
    let ax = makeAxes()
    ax.eventplot([])
    #expect(ax.referenceLines.isEmpty)
  }

  @Test("custom color is applied to all reference lines")
  func customColor() {
    let ax = makeAxes()
    ax.eventplot([1.0, 2.0], color: .red)
    #expect(ax.referenceLines.allSatisfy { $0.color == .red })
  }

  @Test("custom lineWidth is applied to all reference lines")
  func customLineWidth() {
    let ax = makeAxes()
    ax.eventplot([1.0, 2.0], lineWidth: 2.5)
    #expect(ax.referenceLines.allSatisfy { $0.lineWidth == 2.5 })
  }
}
