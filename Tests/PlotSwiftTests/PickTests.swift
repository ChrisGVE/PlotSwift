//
//  PickTests.swift
//  PlotSwiftTests
//
//  Finding the artist and the data item drawn at a point. This file imports PlotSwift
//  without @testable: everything here is open to outside code.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation
import PlotSwift
import Testing

// MARK: - Helpers

private struct Plot {
  let figure = Figure(width: 600, height: 400)
  let axes: Axes

  init() {
    axes = figure.addAxes()
    axes.setXLim(0, 10)
    axes.setYLim(0, 10)
  }

  /// Where a pair of values is drawn, moved by some points.
  func position(_ x: Double, _ y: Double, dx: Double = 0, dy: Double = 0) -> CGPoint {
    let (px, py) = axes.dataTransform.dataToPixel(x: x, y: y)
    return CGPoint(x: px + dx, y: py + dy)
  }

  /// What is found at a pair of values, moved by some points.
  func pick(
    _ x: Double, _ y: Double, dx: Double = 0, dy: Double = 0, radius: Double = 5
  ) -> PickResult? {
    figure.makeDrawingContext().pick(at: position(x, y, dx: dx, dy: dy), radius: radius)
  }
}

/// Checks that a search found this artist and this item.
func expect(
  _ found: PickResult?, _ artist: any Artist, item: Int?, _ comment: Comment? = nil,
  sourceLocation: SourceLocation = #_sourceLocation
) {
  #expect(found?.artist === artist, comment, sourceLocation: sourceLocation)
  #expect(found?.item == item, comment, sourceLocation: sourceLocation)
}

// MARK: - One kind at a time

@Suite("Finding a mark and its data item")
struct PickTests {

  @Test("a bar, and nothing beside it")
  func bars() {
    let plot = Plot()
    let bars = plot.axes.bar([2, 4, 6], [5, 8, 3])
    expect(plot.pick(4, 6), bars, item: 1)
    expect(plot.pick(6, 0.5), bars, item: 2)
    #expect(plot.pick(3, 1) == nil && plot.pick(2, 6) == nil)
    // A filled shape and its edge are not found from a distance.
    #expect(plot.pick(4, 8, dy: -2) == nil)
    let across = plot.axes.barh([9], [9])
    expect(plot.pick(8, 9.2), across, item: 0)
  }

  @Test("a line, with the nearest point as the item")
  func line() {
    let plot = Plot()
    let line = plot.axes.plot([1, 5, 9], [5, 5, 9])
    expect(plot.pick(2, 5), line, item: 0)
    expect(plot.pick(4, 5), line, item: 1)
    expect(plot.pick(7.5, 7.5), line, item: 2)
    #expect(plot.pick(2, 9) == nil && plot.pick(0.5, 5, dx: -10) == nil)
  }

  @Test("a line is found within the radius, which is 5 points unless given")
  func radius() {
    let plot = Plot()
    let line = plot.axes.plot([1, 9], [5, 5], lineWidth: 2)
    expect(plot.pick(3, 5, dy: 4.5), line, item: 0)
    #expect(plot.pick(3, 5, dy: 5.5) == nil)
    expect(plot.pick(3, 5, dy: 11, radius: 12), line, item: 0)
    expect(plot.pick(3, 5, dy: 0.8, radius: 0), line, item: 0)
    #expect(plot.pick(3, 5, dy: 1.2, radius: 0) == nil)
    // A line wider than the radius is found over its whole width.
    line.lineWidth = 30
    expect(plot.pick(3, 5, dy: 14), line, item: 0)
  }

  @Test("markers: on one, near one, and nearest of several")
  func markers() {
    let plot = Plot()
    let points = plot.axes.scatter([2, 2.2, 7], [5, 5, 5], markerSize: 4)
    expect(plot.pick(7, 5), points, item: 2)
    expect(plot.pick(7, 5, dx: 6), points, item: 2)
    #expect(plot.pick(7, 5, dx: 8) == nil)
    // Both are near, and the first is nearer, although the second is drawn later.
    expect(plot.pick(2, 5, dx: 0, dy: 3), points, item: 0)
    expect(plot.pick(2.2, 5, dx: 0, dy: 3), points, item: 1)
  }

  @Test("every marker shape is found at its centre or on its strokes")
  func shapes() {
    for marker in MarkerStyle.allShapes {
      let plot = Plot()
      let points = plot.axes.scatter([3, 7], [5, 5], marker: marker, markerSize: 20)
      expect(plot.pick(7, 5, radius: 0), points, item: 1, "\(marker)")
      #expect(plot.pick(7, 5, dx: 13, radius: 0) == nil, "\(marker)")
    }
  }

  @Test("a filled area, with the nearest place on its edge as the item")
  func fill() {
    let plot = Plot()
    let fill = plot.axes.fillBetween([1, 5, 9], [8, 8, 8], [2, 2, 2])
    expect(plot.pick(1.5, 7), fill, item: 0)
    expect(plot.pick(5.5, 3), fill, item: 1)
    #expect(plot.pick(5, 8, dy: -2) == nil)
  }

  @Test("cells of a heatmap and an image count by rows from the top")
  func cells() throws {
    let plot = Plot()
    let map = try #require(plot.axes.heatmap([[1, 2, 3], [4, .nan, 6]], annotate: true))
    expect(plot.pick(2.5, 1.5), map, item: 2)
    expect(plot.pick(1.5, 0.5), map, item: 4)
    plot.axes.removeArtist(map)
    let image = plot.axes.imshow([[1, 2, 3], [4, 5, 6]])
    expect(plot.pick(2.5, 1.5), image, item: 2)
    expect(plot.pick(0.5, 0.5), image, item: 3)
  }

  @Test("reference lines, bands and annotations have no items")
  func referenceItems() {
    let plot = Plot()
    let span = plot.axes.axhspan(ymin: 2, ymax: 4)
    let line = plot.axes.axvline(x: 8)
    let note = plot.axes.annotate(
      "a note", xy: (5, 5), xytext: (1, 8), arrowprops: ArrowProps(), fontsize: 20)
    expect(plot.pick(1, 3), span, item: nil)
    expect(plot.pick(8, 9), line, item: nil)
    // The text starts at its position, and the arrow leads to the point.
    expect(plot.pick(1, 8, dx: 20), note, item: nil)
    expect(plot.pick(3, 6.5), note, item: nil)
    #expect(plot.pick(1, 8, dx: -8, dy: -3) == nil && plot.pick(1, 8, dx: 20, dy: 20) == nil)
  }

  @Test("a series drawn as bars names each bar")
  func seriesOfBars() {
    let plot = Plot()
    let series = DataSeries(x: [2, 5, 8], y: [3, 6, 9], color: .red, seriesType: .bar)
    plot.axes.addArtist(series)
    expect(plot.pick(5, 3), series, item: 1)
  }
}

// MARK: - Groups

@Suite("Finding a plot made of several parts")
struct PickGroupTests {

  @Test("a box plot is found as one, with the dataset as the item")
  func boxplot() {
    let plot = Plot()
    let boxes = plot.axes.boxplot([[1, 2, 3, 4, 5], [], [2, 3, 4, 5, 6, 9.9]])
    expect(plot.pick(3.1, 3.4), boxes, item: 2, "box")
    expect(plot.pick(1, 1.5), boxes, item: 0, "whisker")
    expect(plot.pick(3, 9.9), boxes, item: 2, "outlier")
  }

  @Test("violins, on the body and on the median, but not from a distance")
  func violins() {
    let plot = Plot()
    let violins = plot.axes.violinplot([[2, 3, 3, 4], [5, 6, 6, 7]])
    expect(plot.pick(1.1, 3), violins, item: 0)
    expect(plot.pick(2, 6), violins, item: 1)
    // The widest place is 0.4 from the centre; the edge is one point wide.
    #expect(plot.pick(1.4, 3, dx: 3) == nil)
  }

  @Test("stems, error bars and points name the data point")
  func points() {
    let plot = Plot()
    let stems = plot.axes.stem([1, 2, 3], [4, 5, 6])
    expect(plot.pick(2, 2), stems, item: 1, "stem")
    expect(plot.pick(3, 6), stems, item: 2, "tip")

    let series = plot.axes.errorbar([5, 6, 7], [5, 5, 5], yerr: .symmetric(2), lineStyle: .none)
    let errors = plot.axes.artists[1]
    #expect(errors === series)
    expect(plot.pick(6, 6.5), errors, item: 1, "bar")
    expect(plot.pick(7, 5), errors, item: 2, "marker")

    let sized = plot.axes.scatterplot([1, 2, 3], [9, 9, 9], size: [1, 2, 3])[0]
    expect(plot.pick(3, 9), sized, item: 2, "marker of its own size")
  }

  @Test("a point plot names the category on markers, intervals and line")
  func pointplot() {
    let plot = Plot()
    let points = plot.axes.pointplot(["a", "b", "c"], [[2, 3, 4], [], [6, 7, 8]])
    expect(plot.pick(3, 7), points, item: 2, "marker")
    expect(plot.pick(3, 8), points, item: 2, "interval")
    expect(plot.pick(1.8, 0.6), points, item: 1, "line")
  }

  @Test("arrows, stream lines and events")
  func lines() {
    let plot = Plot()
    let arrows = plot.axes.quiver([1, 5], [1, 1], [2, 2], [0, 0])
    expect(plot.pick(6, 1), arrows, item: 1)
    expect(plot.pick(3, 1), arrows, item: 0)
    let events = plot.axes.eventplot([8, 9], lineWidth: 1)
    expect(plot.pick(9, 5), events, item: 1)
    let field = [[1.0, 1], [1, 1]], still = [[0.0, 0], [0, 0]]
    let streams = plot.axes.streamplot([2, 6], [4, 8], field, still)
    expect(plot.pick(2.02, 8), streams, item: 1)
  }

  @Test("a density curve and its area name the same places")
  func density() throws {
    let plot = Plot()
    plot.axes.setYLim(0, 0.5)
    let density = try #require(plot.axes.kdeplot([3, 4, 5, 6, 7], fill: true))
    let area = try #require(plot.pick(5, 0.01))
    #expect(area.artist === density && area.item != nil)
  }

  @Test("the item that a group names replaces those of the part, at any depth")
  func replacedItem() {
    let plot = Plot()
    let line = DataSeries(x: [1, 9], y: [5, 5], color: .red)
    let inner = ArtistGroup()
    inner.add(line, item: 3)
    let outer = ArtistGroup()
    outer.add(inner)
    plot.axes.addArtist(outer)
    expect(plot.pick(8, 5), outer, item: 3)
    outer.remove(inner)
    outer.add(inner, item: 7)
    expect(plot.pick(8, 5), outer, item: 7)
  }
}

// MARK: - Several marks at one place

@Suite("Finding one of several marks")
struct PickOrderTests {

  @Test("the mark drawn last is found")
  func order() {
    let plot = Plot()
    let below = plot.axes.bar([5], [8])
    let above = plot.axes.bar([5], [4])
    expect(plot.pick(5, 2), above, item: 0)
    expect(plot.pick(5, 6), below, item: 0)
    below.zorder = 1.4
    expect(plot.pick(5, 2), below, item: 0)
  }

  @Test("a hidden or removed artist is not found")
  func hidden() {
    let plot = Plot()
    let below = plot.axes.bar([5], [8])
    let above = plot.axes.bar([5], [4])
    above.isVisible = false
    expect(plot.pick(5, 2), below, item: 0)
    plot.axes.removeArtist(below)
    #expect(plot.pick(5, 2) == nil)
  }

  @Test("a line close to the point is found over a filled shape at the point")
  func nearOverFilled() {
    let plot = Plot()
    plot.axes.bar([5], [8])
    let line = plot.axes.plot([1, 9], [4, 4])
    expect(plot.pick(4.8, 4, dy: 4), line, item: 0)
  }

  @Test("a line or marker at the point is found before a later one close to it")
  func exactBeforeNear() {
    let plot = Plot()
    let line = plot.axes.plot([1, 9], [5, 5], lineWidth: 2)
    let marker = plot.axes.scatter([5], [5], markerSize: 4)
    expect(plot.pick(5, 5, dx: 6), line, item: 1)
    expect(plot.pick(5, 5), marker, item: 0)
    // Between two lines that are both only close, the later one counts.
    let later = plot.axes.axhline(y: 5.3)
    expect(plot.pick(3, 5.15), later, item: nil)
  }

  @Test("the figure's own artists and those of a twin are found")
  func figureAndTwin() {
    let plot = Plot()
    let twin = plot.axes.twinx()
    let line = twin.plot([0, 10], [3, 3])
    let (x, y) = twin.dataTransform.dataToPixel(x: 2, y: 3)
    expect(plot.figure.makeDrawingContext().pick(at: CGPoint(x: x, y: y)), line, item: 0)

    let band = ReferenceSpan(axis: .vertical(xMin: 0, xMax: 0.02))
    plot.figure.addArtist(band)
    expect(plot.figure.makeDrawingContext().pick(at: CGPoint(x: 6, y: 200)), band, item: nil)
  }
}

extension MarkerStyle {
  /// Every marker that draws something.
  fileprivate static let allShapes: [MarkerStyle] = [
    .circle, .square, .diamond, .triangleUp, .triangleDown, .triangleLeft, .triangleRight,
    .plus, .cross, .star, .dot,
  ]
}
