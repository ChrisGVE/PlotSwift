//
//  ArtistKindTests.swift
//  PlotSwiftTests
//
//  What the kinds of artist that PlotSwift brings do on their own: their places in the
//  drawing order, their opacity and their samples in the legend. PlotSwift is imported
//  without @testable.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation
import PlotSwift
import Testing

/// Draws a red mark, and has no sample in the legend.
private final class Mark: Artist {
  var label: String? = "mark"
  var zorder: Double
  var isVisible = true
  var alpha = 1.0
  var showsInLegend: Bool
  init(zorder: Double = 1, showsInLegend: Bool = true) {
    (self.zorder, self.showsInLegend) = (zorder, showsInLegend)
  }
  func draw(in area: DrawingArea) {
    area.context.setFillColor(.red)
    area.context.rect(area.rect.midX, area.rect.midY, 5, 5)
    area.context.fillPath()
  }
}

private func makeFigure() -> (figure: Figure, axes: Axes) {
  let figure = Figure(width: 400, height: 300)
  let axes = figure.addAxes()
  axes.setXLim(0, 10)
  axes.setYLim(0, 10)
  return (figure, axes)
}

/// The SVG elements that contain `text`.
private func elements(with text: String, in figure: Figure) -> [String] {
  figure.renderToSVG().components(separatedBy: "\n").filter { $0.contains(text) }
}

@Suite("The drawing order of the kinds of artist")
struct KindOrderTests {

  @Test("each kind has its place, whatever the order in which they were added")
  func kinds() throws {
    let (figure, axes) = makeFigure()
    axes.setTitle("title")
    // From the front to the back, each in its own color.
    let kinds: [(String, any Artist)] = [
      (">note<", Annotation(text: "note", point: (5, 5))),
      ("#000001", axes.axhline(y: 5, color: Color(hex: "#000001")!)),
      ("#000002", ErrorBarData(
        x: [5], y: [5], yerr: .symmetric(1), xerr: nil, color: Color(hex: "#000002")!,
        lineWidth: 1, capsize: 3)),
      ("#000003", axes.plot([1, 9], [1, 9], color: Color(hex: "#000003")!)),
      ("#000004", axes.bar([5], [5], color: Color(hex: "#000004")!)),
      ("#000005", axes.fillBetween([1, 9], [5, 5], color: Color(hex: "#000005")!)),
      ("#000006", PolygonSeries(
        xs: [1, 5, 9], ys: [1, 9, 1], fillColor: Color(hex: "#000006")!)),
      (ColorPalette.viridis.color(at: 0).toHex(), HeatmapData(
        values: [[0]], palette: .viridis, annotate: false, fmt: "", vmin: 0, vmax: 1)),
      ("#000007", axes.axhspan(ymin: 1, ymax: 9, color: Color(hex: "#000007")!)),
    ]
    for (_, artist) in kinds {
      axes.removeArtist(artist)
      axes.addArtist(artist)
    }
    let svg = figure.renderToSVG()
    let places = try ([">title<"] + kinds.map(\.0)).map {
      try #require(svg.range(of: $0), "\($0)").lowerBound
    }
    #expect(places == places.sorted(by: >))
  }

  @Test("an artist at the place of the grid or the frame is drawn before it")
  func besideTheFixedParts() throws {
    let (figure, axes) = makeFigure()
    axes.grid(true, color: Color(hex: "#123456")!)
    let mark = Mark()
    axes.addArtist(mark)
    func isBefore(_ text: String) throws -> Bool {
      let svg = figure.renderToSVG()
      let place = try #require(svg.range(of: "#FF0000")).lowerBound
      return try place < #require(svg.range(of: text)).lowerBound
    }
    // The frame is the first element with a black stroke.
    let (grid, frame) = ("#123456", "stroke=\"#000000\"")
    mark.zorder = 0.5
    #expect(try isBefore(grid) && isBefore(frame))
    mark.zorder = 0.5.nextUp
    #expect(try !isBefore(grid) && isBefore(frame))
    mark.zorder = 1.5
    #expect(try !isBefore(grid) && isBefore(frame))
    mark.zorder = 1.5.nextUp
    #expect(try !isBefore(grid) && !isBefore(frame))
  }
}

@Suite("Properties of the kinds of artist")
struct KindPropertyTests {

  @Test("alpha replaces the opacity of the colour of a filled area and of a band")
  func opacity() {
    let (figure, axes) = makeFigure()
    axes.legend()
    axes.fillBetween([1, 9], [5, 5], color: Color.red.withAlpha(0.5), alpha: 0.4, label: "area")
    axes.axhspan(ymin: 1, ymax: 9, color: Color.blue.withAlpha(0.5), alpha: 0.4).label = "band"
    for color in ["#FF0000", "#0000FF"] {
      let drawn = elements(with: "fill=\"\(color)\"", in: figure)
      // The mark and its sample.
      #expect(drawn.count == 2 && drawn.allSatisfy { $0.contains("fill-opacity=\"0.4\"") })
    }
  }

  @Test("the width set on a histogram holds for all of its bars")
  func histogramWidth() throws {
    let (figure, axes) = makeFigure()
    axes.hist([1, 2, 4, 5, 8], bins: .edges([0, 3, 9]), color: .red)
    let bars = try #require(axes.findArtists(BarSeries.self).first)
    /// The widths of the bars in data units.
    func widths() -> [Double] {
      let left = axes.dataTransform.dataToPixel(x: 0, y: 0).0
      let unit = axes.dataTransform.dataToPixel(x: 1, y: 0).0 - left
      return elements(with: "fill=\"#FF0000\"", in: figure).compactMap { element in
        element.components(separatedBy: " h").dropFirst().first
          .flatMap { Double($0.prefix { $0 != " " }) }.map { ($0 / unit * 1000).rounded() / 1000 }
      }
    }
    #expect(widths() == [3, 6])
    #expect(bars.limitValues.x == [0, 3, 3, 9])
    bars.width = 2
    #expect(widths() == [2, 2])
    #expect(bars.limitValues.x == [0.5, 2.5, 5, 7])
  }

  @Test("a value in the middle of a log axis is drawn in the middle")
  func logTransform() {
    let (_, axes) = makeFigure()
    axes.setXScale(.log)
    axes.setYScale(.log)
    axes.setXLim(1, 100)
    axes.setYLim(0.01, 10000)
    let (x, y) = axes.dataTransform.dataToPixel(x: 10, y: 10)
    let rect = axes.plotArea.plotRect
    #expect(abs(x - rect.midX) < 1e-9 && abs(y - rect.midY) < 1e-9)
    let quarter = axes.dataTransform.dataToPixel(x: 10.0.squareRoot(), y: 10)
    #expect(abs(quarter.0 - (rect.minX + rect.width / 4)) < 1e-9)
  }
}

@Suite("The samples in the legend")
struct LegendSampleTests {

  /// The element that is drawn just before the label `name`.
  private func sample(_ artist: any Artist) throws -> String {
    let (figure, axes) = makeFigure()
    axes.legend()
    artist.label = "name"
    axes.addArtist(artist)
    let drawn = figure.renderToSVG().components(separatedBy: "\n")
    return drawn[try #require(drawn.firstIndex { $0.contains(">name<") }) - 1]
  }

  /// The sample is 20 by 10 points.
  private let box = "h20.0 v10.0 h-20.0"

  @Test("a reference line and error bars show a line of their own colour")
  func lines() throws {
    let line = ReferenceLine(
      axis: .vertical(x: 5), color: .red, lineStyle: .dashed, lineWidth: 3)
    let ofLine = try sample(line)
    #expect(ofLine.contains("stroke=\"#FF0000\" stroke-width=\"3.0\""))
    #expect(ofLine.contains("dasharray") && ofLine.contains("fill=\"none\""))
    let bars = ErrorBarData(
      x: [5], y: [5], yerr: .symmetric(1), xerr: nil, color: .blue, lineWidth: 2, capsize: 3)
    let ofBars = try sample(bars)
    #expect(ofBars.contains("stroke=\"#0000FF\" stroke-width=\"2.0\""))
    // Both are level, and as long as the sample is wide.
    for element in [ofLine, ofBars] {
      let path = try #require(element.components(separatedBy: "d=\"").dropFirst().first)
      let numbers = path.prefix { $0 != "\"" }.split { "ML, ".contains($0) }
        .compactMap { Double($0) }
      try #require(numbers.count == 4)
      #expect(numbers[2] - numbers[0] == 20 && numbers[1] == numbers[3])
    }
  }

  @Test("a band and a polygon show a box of their own colours")
  func boxes() throws {
    let band = ReferenceSpan(axis: .vertical(xMin: 1, xMax: 2), color: .red, alpha: 0.4)
    let ofBand = try sample(band)
    #expect(ofBand.contains(box) && ofBand.contains("fill=\"#FF0000\" fill-opacity=\"0.4\""))
    let polygon = PolygonSeries(
      xs: [1, 5, 9], ys: [1, 9, 1], fillColor: .blue, alpha: 1, edgeColor: .green, edgeWidth: 2)
    var ofPolygon = try sample(polygon)
    #expect(ofPolygon.contains(box) && ofPolygon.contains("fill=\"#0000FF\""))
    #expect(ofPolygon.contains("stroke=\"\(Color.green.toHex())\" stroke-width=\"2.0\""))
    polygon.edgeColor = nil
    ofPolygon = try sample(polygon)
    #expect(ofPolygon.contains(box) && !ofPolygon.contains("stroke=\"#"))
  }

  @Test("a heatmap and an annotation stay out of the legend, others choose")
  func listed() {
    func isListed(_ artist: any Artist) -> Bool {
      let (figure, axes) = makeFigure()
      axes.legend()
      artist.label = "name"
      axes.addArtist(artist)
      return !elements(with: ">name<", in: figure).isEmpty
    }
    #expect(!isListed(Annotation(text: "note", point: (5, 5))))
    #expect(!isListed(HeatmapData(
      values: [[0]], palette: .viridis, annotate: false, fmt: "", vmin: 0, vmax: 1)))
    // An outside artist without a sample is listed unless it says otherwise.
    #expect(isListed(Mark()) && !isListed(Mark(showsInLegend: false)))
  }
}
