//
//  StyleRenderTests.swift
//  PlotSwiftTests
//
//  Checks that the active PlotStyle reaches rendered output.
//  XCTest rather than Swift Testing: these tests change PlotStyle.current, and
//  XCTest cases in one process run one after the other.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import XCTest

@testable import PlotSwift

final class StyleRenderTests: XCTestCase {

  override func setUp() {
    super.setUp()
    PlotStyle.current = PlotStyle()
  }

  override func tearDown() {
    PlotStyle.current = PlotStyle()
    super.tearDown()
  }

  private func commands(_ axes: Axes) -> [DrawingCommand] {
    let ctx = DrawingContext()
    axes.render(to: ctx)
    return ctx.commands
  }

  private func fillColors(_ axes: Axes) -> [Color] {
    commands(axes).compactMap { if case .setFillColor(let c) = $0 { return c } else { return nil } }
  }

  private func strokeColors(_ axes: Axes) -> [Color] {
    commands(axes).compactMap {
      if case .setStrokeColor(let c) = $0 { return c } else { return nil }
    }
  }

  private func strokeWidths(_ axes: Axes) -> [Double] {
    commands(axes).compactMap {
      if case .setStrokeWidth(let w) = $0 { return w } else { return nil }
    }
  }

  private func textStyles(_ axes: Axes) -> [String: TextStyle] {
    var styles: [String: TextStyle] = [:]
    for case .text(let string, _, _, let style) in commands(axes) { styles[string] = style }
    return styles
  }

  private func sampleFigure() -> Figure {
    let fig = Figure()
    fig.addAxes().plot([0, 1, 2], [0, 1, 4])
    return fig
  }

  // MARK: Every export format

  func testStyleChangesEveryExportFormat() throws {
    let plain = sampleFigure()
    setStyle(.darkgrid)
    let styled = sampleFigure()

    XCTAssertNotEqual(plain.renderToSVG(), styled.renderToSVG())
    XCTAssertNotEqual(
      try XCTUnwrap(plain.renderToPNG()), try XCTUnwrap(styled.renderToPNG()))
    XCTAssertNotEqual(
      try XCTUnwrap(plain.renderToPDF()).count, try XCTUnwrap(styled.renderToPDF()).count)
  }

  // MARK: Individual settings

  func testBackgroundColorFillsFigureAndPlotArea() {
    setStyle(.darkgrid)
    let fig = Figure()
    XCTAssertEqual(fig.backgroundColor, PlotStyle.darkgrid.backgroundColor)
    XCTAssertEqual(fillColors(fig.addAxes()).first, PlotStyle.darkgrid.backgroundColor)
  }

  func testFigureSizeIsTheDefaultSize() {
    PlotStyle.current.figureSize = (300, 200)
    XCTAssertEqual(Figure().size, CGSize(width: 300, height: 200))
    XCTAssertEqual(subplots().0.size, CGSize(width: 300, height: 200))
    XCTAssertEqual(AnimationScene().addFrame { _ in }.size, CGSize(width: 300, height: 200))
    XCTAssertEqual(Figure(width: 50, height: 60).size, CGSize(width: 50, height: 60))
  }

  func testGridFollowsStyle() {
    PlotStyle.current.gridVisible = true
    PlotStyle.current.gridColor = .magenta
    PlotStyle.current.gridLineWidth = 3.25
    PlotStyle.current.gridLineStyle = .dotted
    let ax = Figure().addAxes()
    XCTAssertTrue(strokeColors(ax).contains(.magenta))
    XCTAssertTrue(strokeWidths(ax).contains(3.25))
    XCTAssertEqual(ax.gridLineStyle, .dotted)
  }

  func testAxisLinesAndTickLabelsFollowStyle() {
    PlotStyle.current.axesColor = .purple
    PlotStyle.current.axesLineWidth = 2.75
    let ax = Figure().addAxes()
    XCTAssertEqual(Set(strokeColors(ax).map { $0.toHex() }), [Color.purple.toHex()])
    XCTAssertEqual(Set(strokeWidths(ax)), [2.75])
    XCTAssertTrue(textStyles(ax).values.allSatisfy { $0.color == .purple })
  }

  func testTypographyFollowsStyle() {
    PlotStyle.current.fontFamily = "Courier"
    PlotStyle.current.titleFontSize = 31
    PlotStyle.current.labelFontSize = 21
    PlotStyle.current.tickFontSize = 7
    let ax = Figure().addAxes()
    ax.setTitle("Title")
    ax.setXLabel("Across")
    ax.setYLabel("Up")
    ax.setXLim(0, 10)
    let styles = textStyles(ax)
    XCTAssertEqual(styles["Title"]?.fontSize, 31)
    XCTAssertEqual(styles["Across"]?.fontSize, 21)
    XCTAssertEqual(styles["Up"]?.fontSize, 21)
    XCTAssertEqual(styles["0"]?.fontSize, 7)
    XCTAssertTrue(styles.values.allSatisfy { $0.fontFamily == "Courier" })
  }

  func testSeriesDefaultsFollowStyle() {
    PlotStyle.current.lineWidth = 4
    PlotStyle.current.markerSize = 11
    PlotStyle.current.palette = .set1
    let ax = Figure().addAxes()
    let line = ax.plot([0, 1], [0, 1])
    let points = ax.scatter([0, 1], [0, 1])
    XCTAssertEqual(line.lineWidth, 4)
    XCTAssertEqual(points.markerSize, 11)
    XCTAssertEqual(line.color, ColorPalette.set1.colors[0])
    XCTAssertEqual(points.color, ColorPalette.set1.colors[1])
    ax.lineplot([0, 1], [0, 1])
    ax.kdeplot([1, 2, 3])
    ax.ecdfplot([1, 2, 3])
    ax.step([0, 1], [0, 1])
    XCTAssertTrue(ax.dataSeries.filter { $0.seriesType == .line }.allSatisfy { $0.lineWidth == 4 })
  }

  // MARK: Precedence and capture

  func testExplicitArgumentsWinOverStyle() {
    PlotStyle.current.lineWidth = 4
    PlotStyle.current.titleFontSize = 31
    let ax = Figure().addAxes()
    XCTAssertEqual(ax.plot([0, 1], [0, 1], color: .red, lineWidth: 0.25).lineWidth, 0.25)
    ax.setTitle("Title", style: TextStyle(fontSize: 9))
    XCTAssertEqual(textStyles(ax)["Title"]?.fontSize, 9)
  }

  func testExistingAxesKeepTheStyleTheyWereCreatedWith() {
    let ax = Figure().addAxes()
    let before = fillColors(ax)
    setStyle(.darkgrid)
    XCTAssertEqual(fillColors(ax), before)
    XCTAssertFalse(ax.showGrid)
  }
}
