//
//  ArtistTests.swift
//  PlotSwiftTests
//
//  Artists seen from outside the module: this file imports PlotSwift without
//  @testable, so that it proves the public API to be enough.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation
import PlotSwift
import Testing

#if canImport(ImageIO)
  import ImageIO
#endif

// MARK: - An artist defined outside PlotSwift

/// A filled box from one corner to another, which PlotSwift does not know.
private final class Box: Artist {
  var from: (Double, Double)
  var to: (Double, Double)
  var color: Color
  var label: String?
  var zorder = 1.0
  var isVisible = true
  var alpha = 1.0

  init(from: (Double, Double), to: (Double, Double), color: Color, label: String? = nil) {
    self.from = from
    self.to = to
    self.color = color
    self.label = label
  }

  var limitValues: (x: [Double], y: [Double]) { ([from.0, to.0], [from.1, to.1]) }

  func draw(in area: DrawingArea) {
    let (a, b) = (area.point(from.0, from.1), area.point(to.0, to.1))
    area.context.setFillColor(color)
    area.context.rect(a.x, b.y, b.x - a.x, a.y - b.y)
    area.context.fillPath()
  }

  func drawLegendKey(in rect: CGRect, of area: DrawingArea) {
    area.context.setFillColor(color)
    area.context.rect(rect.minX, rect.minY, rect.width, rect.height)
    area.context.fillPath()
  }
}

// MARK: - Helpers

private func makePlot() -> (figure: Figure, axes: Axes) {
  let figure = Figure(width: 400, height: 300)
  return (figure, figure.addAxes(rect: CGRect(x: 0, y: 0, width: 400, height: 300)))
}

/// The SVG elements filled with `color`, in drawing order.
private func filled(_ color: Color, in figure: Figure) -> [String] {
  figure.renderToSVG().components(separatedBy: "\n")
    .filter { $0.contains("fill=\"\(color.toHex())\"") && $0.contains("<path") }
}

#if canImport(ImageIO)
  /// Red, green and blue (0 to 255) of one point of the PNG export.
  private func pixel(_ figure: Figure, at point: CGPoint) throws -> [Int] {
    let png = try #require(figure.renderToPNG())
    let source = try #require(CGImageSourceCreateWithData(png as CFData, nil))
    let image = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
    let sRGB = try #require(CGColorSpace(name: CGColorSpace.sRGB))
    var bytes = [UInt8](repeating: 0, count: 4)
    let bitmap = try #require(
      CGContext(
        data: &bytes, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
        space: sRGB,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    let (x, y) = (point.x.rounded(), point.y.rounded())
    bitmap.draw(
      image, in: CGRect(x: -x, y: y - figure.size.height + 1, width: 400, height: 300))
    return bytes.prefix(3).map(Int.init)
  }
#endif

/// Where a pair of values is drawn.
private func position(_ x: Double, _ y: Double, on axes: Axes) -> CGPoint {
  let (px, py) = axes.dataTransform.dataToPixel(x: x, y: y)
  return CGPoint(x: px, y: py)
}

// MARK: - Tests

@Suite("A kind of plot defined outside PlotSwift")
struct OutsideArtistTests {

  @Test("it draws in SVG and PNG")
  func draws() throws {
    let (figure, axes) = makePlot()
    axes.addArtist(Box(from: (0, 0), to: (10, 10), color: .red))
    #expect(filled(.red, in: figure).count == 1)
    #if canImport(ImageIO)
      #expect(try pixel(figure, at: position(5.3, 5.3, on: axes)) == [255, 0, 0])
    #endif
  }

  @Test("it sets the limits, together with the other artists")
  func limits() {
    let (_, axes) = makePlot()
    axes.addArtist(Box(from: (0, 100), to: (10, 200), color: .red))
    #expect(axes.viewLimits.yRange.min >= 50 && axes.viewLimits.yRange.max >= 200)
    axes.plot([-50, 0], [0, 0])
    #expect(axes.viewLimits.xRange.min <= -50 && axes.viewLimits.xRange.max >= 10)
    #expect(axes.viewLimits.yRange.min <= 0)
  }

  @Test("it is listed in the legend with its own key")
  func legend() {
    let (figure, axes) = makePlot()
    axes.addArtist(Box(from: (0, 0), to: (1, 1), color: .red, label: "a box"))
    #expect(!figure.renderToSVG().contains("a box"))
    axes.legend()
    #expect(figure.renderToSVG().contains(">a box<"))
    #expect(filled(.red, in: figure).count == 2)
    // The key is 20 by 10 points.
    #expect(filled(.red, in: figure)[1].contains("h20.0 v10.0"))
  }

  @Test("the default of limits and legend key is none")
  func defaults() {
    final class Nothing: Artist {
      var label: String? = "nothing"
      var zorder = 1.0
      var isVisible = true
      var alpha = 1.0
      func draw(in area: DrawingArea) {}
    }
    let (figure, axes) = makePlot()
    axes.addArtist(Nothing())
    axes.legend()
    #expect(axes.viewLimits == Axes(plotArea: axes.plotArea).viewLimits)
    #expect(figure.renderToSVG().contains(">nothing<"))
  }

  @Test("state it leaves behind does not reach other artists or the frame")
  func isolation() {
    final class Careless: Artist {
      var label: String?
      var zorder = 0.0
      var isVisible = true
      var alpha = 1.0
      func draw(in area: DrawingArea) {
        area.context.setAlpha(0.123)
        area.context.setStrokeStyle(.dashed)
        area.context.clipRect(0, 0, 1, 1)
      }
    }
    let (figure, axes) = makePlot()
    axes.bar([1], [1])
    let before = figure.renderToSVG()
    axes.addArtist(Careless())
    let after = figure.renderToSVG()
    #expect(!after.contains("0.123") && !after.contains("dasharray"))
    #expect(after.components(separatedBy: "clip-path").count == 1)
    #expect(before.components(separatedBy: "\n").allSatisfy(after.contains))
  }
}

@Suite("The artists of an axes")
struct ArtistListTests {

  @Test("every plot function adds the artist it returns")
  func returned() {
    let (_, axes) = makePlot()
    let made: [any Artist] = [
      axes.plot([1, 2], [1, 2]),
      axes.scatter([1, 2], [1, 2]),
      axes.bar([1], [2]),
      axes.barh([1], [2]),
    ]
    #expect(axes.artists.count == made.count)
    #expect(zip(axes.artists, made).allSatisfy { $0 === $1 })
  }

  @Test("artists are found by their type, in the order they were added")
  func find() {
    let (_, axes) = makePlot()
    let line = axes.plot([1, 2], [1, 2])
    let bars = axes.bar([1], [1])
    let markers = axes.scatter([1], [1])
    #expect(axes.findArtists(DataSeries.self).map(ObjectIdentifier.init)
      == [ObjectIdentifier(line), ObjectIdentifier(markers)])
    #expect(axes.findArtists(BarSeries.self).first === bars)
    #expect(axes.findArtists(Annotation.self).isEmpty)
  }

  @Test("a removed artist is no longer drawn and no longer sets the limits")
  func remove() {
    let (figure, axes) = makePlot()
    axes.plot([0, 1], [0, 1])
    let limits = axes.viewLimits
    let before = figure.renderToSVG()
    let box = Box(from: (0, 0), to: (90, 90), color: .red)
    axes.addArtist(box)
    #expect(figure.renderToSVG() != before)
    #expect(axes.removeArtist(box))
    #expect(axes.viewLimits == limits)
    #expect(figure.renderToSVG() == before)
    #expect(!axes.removeArtist(box))
  }

  @Test("a change of the returned artist shows in the next export")
  func change() {
    let (figure, axes) = makePlot()
    let line = axes.plot([0, 1], [0, 1], color: .red)
    #expect(figure.renderToSVG().contains("#FF0000"))
    line.color = .blue
    line.y = [0, 1000]
    #expect(!figure.renderToSVG().contains("#FF0000"))
    #expect(figure.renderToSVG().contains("#0000FF"))
    #expect(axes.viewLimits.yRange.max >= 1000)
  }

  @Test("nextColor continues the cycle of the plot functions")
  func nextColor() {
    let (_, axes) = makePlot()
    let first = axes.plot([1], [1]).color
    let second = axes.nextColor()
    let third = axes.plot([1], [1]).color
    #expect([first, second, third] == Array(ColorPalette.tab10.colors.prefix(3)))
  }
}

@Suite("Order, visibility and opacity")
struct ArtistAppearanceTests {

  /// Two boxes on the same place, the blue one added last.
  private func overlapping() -> (figure: Figure, axes: Axes, red: Box, blue: Box) {
    let (figure, axes) = makePlot()
    let red = Box(from: (0, 0), to: (10, 10), color: .red, label: "red")
    let blue = Box(from: (0, 0), to: (10, 10), color: .blue, label: "blue")
    axes.addArtist(red)
    axes.addArtist(blue)
    return (figure, axes, red, blue)
  }

  @Test("artists of equal order are drawn as they were added, others by their order")
  func order() throws {
    let (figure, axes, red, blue) = overlapping()
    let middle = position(5.3, 5.3, on: axes)
    func colors() -> [String] {
      figure.renderToSVG().components(separatedBy: "\n").compactMap { line in
        ["#FF0000", "#0000FF"].first { line.contains("fill=\"\($0)\"") }
      }
    }
    #expect(colors() == ["#FF0000", "#0000FF"])
    red.zorder = blue.zorder + 1
    #expect(colors() == ["#0000FF", "#FF0000"])
    #if canImport(ImageIO)
      #expect(try pixel(figure, at: middle) == [255, 0, 0])
      red.zorder = blue.zorder
      #expect(try pixel(figure, at: middle) == [0, 0, 255])
    #endif
  }

  @Test("the order places an artist below or above the grid and the frame")
  func fixedParts() {
    let (figure, axes) = makePlot()
    axes.grid(true, color: Color(hex: "#123456")!)
    let box = Box(from: (0, 0), to: (10, 10), color: .red)
    axes.addArtist(box)
    func isBelowGrid() -> Bool {
      let svg = figure.renderToSVG()
      return svg.range(of: "#FF0000")!.lowerBound < svg.range(of: "#123456")!.lowerBound
    }
    #expect(!isBelowGrid())
    box.zorder = 0
    #expect(isBelowGrid())
  }

  @Test("a hidden artist is not drawn and not in the legend, but still sets the limits")
  func hidden() throws {
    let (figure, axes, red, blue) = overlapping()
    axes.legend()
    let limits = axes.viewLimits
    blue.isVisible = false
    #expect(filled(.blue, in: figure).isEmpty && filled(.red, in: figure).count == 2)
    #expect(!figure.renderToSVG().contains(">blue<"))
    #if canImport(ImageIO)
      #expect(try pixel(figure, at: position(5.3, 5.3, on: axes)) == [255, 0, 0])
    #endif
    red.isVisible = false
    #expect(axes.viewLimits == limits)
  }

  @Test("the opacity applies to the artist and its legend key, in SVG and PNG")
  func opacity() throws {
    let (figure, axes) = makePlot()
    let box = Box(from: (0, 0), to: (10, 10), color: .red, label: "box")
    axes.addArtist(box)
    axes.legend(position: .bottomLeft)
    box.alpha = 0.5
    let drawn = filled(.red, in: figure)
    #expect(drawn.count == 2 && drawn.allSatisfy { $0.contains("fill-opacity=\"0.5\"") })
    #if canImport(ImageIO)
      let color = try pixel(figure, at: position(5.3, 7.3, on: axes))
      #expect(color[0] == 255 && abs(color[1] - 128) <= 1 && abs(color[2] - 128) <= 1)
    #endif
  }

  @Test("the opacity multiplies that of the colours")
  func opacityOfColors() {
    let (figure, axes) = makePlot()
    axes.scatter([1], [1], color: .blue, alpha: 0.5).alpha = 0.5
    #expect(figure.renderToSVG().contains("fill-opacity=\"0.25\" stroke=\"#0000FF\""))
  }

  @Test("an opacity outside 0 to 1 counts as the nearest limit")
  func opacityOutOfRange() {
    let (figure, _, red, _) = overlapping()
    red.alpha = -1
    #expect(filled(.red, in: figure)[0].contains("fill-opacity=\"0.0\""))
    red.alpha = 7
    #expect(!filled(.red, in: figure)[0].contains("opacity"))
  }

  @Test("the legend lists from the highest order to the lowest")
  func legendOrder() {
    let (figure, axes) = makePlot()
    axes.addArtist(Box(from: (0, 0), to: (1, 1), color: .red, label: "low"))
    axes.plot([0, 1], [0, 1], label: "first line")
    axes.plot([0, 1], [0, 1], label: "second line")
    axes.legend()
    let svg = figure.renderToSVG()
    let places = [">first line<", ">second line<", ">low<"].compactMap {
      svg.range(of: $0)?.lowerBound
    }
    #expect(places.count == 3 && places == places.sorted())
  }
}

@Suite("Reading the limits and the conversion")
struct ViewLimitsTests {

  @Test("the limits can be read whether they were computed or set")
  func limits() {
    let (_, axes) = makePlot()
    axes.plot([0, 10], [0, 10])
    #expect(axes.viewLimits.xRange.min <= 0 && axes.viewLimits.xRange.max >= 10)
    axes.setYScale(.log)
    axes.setYLim(2, 500)
    #expect(axes.viewLimits.yRange == DataRange(min: 2, max: 500))
  }

  @Test("the conversion goes both ways, also on a log axis", arguments: [AxisScale.linear, .log])
  func transform(scale: AxisScale) {
    let (_, axes) = makePlot()
    axes.plot([1, 100], [1, 100])
    axes.setXScale(scale)
    let transform = axes.dataTransform
    let (px, py) = transform.dataToPixel(x: 20, y: 30)
    #expect(axes.plotArea.plotRect.contains(CGPoint(x: px, y: py)))
    let (x, y) = transform.pixelToData(x: px, y: py)
    #expect(abs(x - 20) < 1e-9 && abs(y - 30) < 1e-9)
    let corner = transform.dataToPixel(
      x: axes.viewLimits.xRange.min, y: axes.viewLimits.yRange.min)
    #expect(corner == (axes.plotArea.plotRect.minX, axes.plotArea.plotRect.maxY))
  }
}

@Suite("Sticky values")
struct StickyValueTests {

  /// Points whose axes margins stop at some values.
  private final class Sticky: Artist {
    var label: String?
    var zorder = 1.0
    var isVisible = true
    var alpha = 1.0
    let limitValues: (x: [Double], y: [Double])
    let stickyValues: (x: [Double], y: [Double])

    init(x: [Double] = [0, 10], y: [Double], sticky: [Double]) {
      limitValues = (x, y)
      stickyValues = ([], sticky)
    }
    func draw(in area: DrawingArea) {}
  }

  private func yRange(_ y: [Double], sticky: [Double], scale: AxisScale = .linear) -> DataRange {
    let (_, axes) = makePlot()
    axes.setYScale(scale)
    axes.addArtist(Sticky(y: y, sticky: sticky))
    return axes.viewLimits.yRange
  }

  @Test("the limits add no margin beyond a sticky value at the end of the data")
  func atTheData() {
    #expect(yRange([0, 7], sticky: []).min < 0)
    #expect(yRange([0, 7], sticky: [0]).min == 0)
    #expect(yRange([0, 7], sticky: [0]).max > 7)
    #expect(yRange([-7, 0], sticky: [0]).max == 0)
    #expect(yRange([0, 7], sticky: [0, 7]) == DataRange(min: 0, max: 7))
  }

  @Test("a sticky value beyond the data stops only a margin that reaches it")
  func beyondTheData() {
    let free = yRange([1, 7], sticky: [])
    #expect(yRange([1, 7], sticky: [0.5]).min == 0.5)
    #expect(yRange([1, 7], sticky: [-100, 100]) == free)
    // The nearest one counts.
    #expect(yRange([1, 7], sticky: [0.2, 0.5, -3]).min == 0.5)
  }

  @Test("a sticky value inside the data changes nothing")
  func insideTheData() {
    #expect(yRange([0, 7], sticky: [3]) == yRange([0, 7], sticky: []))
  }

  @Test("a single value that is sticky still gets a range")
  func singleValue() {
    #expect(yRange([5], sticky: [5]).span > 0)
    #expect(yRange([5], sticky: [5], scale: .log).span > 0)
    #expect(yRange([], sticky: [0.5]) == yRange([], sticky: []))
  }

  @Test("on a log axis only positive sticky values count")
  func log() {
    #expect(yRange([2, 500], sticky: [], scale: .log) == DataRange(min: 1, max: 1000))
    #expect(yRange([2, 500], sticky: [2, 700], scale: .log) == DataRange(min: 2, max: 700))
    #expect(yRange([0, 500], sticky: [0, -1], scale: .log)
      == yRange([0, 500], sticky: [], scale: .log))
  }

  @Test("limits that were set ignore sticky values")
  func explicitLimits() {
    let (_, axes) = makePlot()
    axes.addArtist(Sticky(y: [0, 7], sticky: [0, 7]))
    axes.setYLim(-5, 5)
    let (_, plain) = makePlot()
    plain.setYLim(-5, 5)
    #expect(axes.viewLimits.yRange == plain.viewLimits.yRange)
  }

  @Test("a group passes on the sticky values of its parts, and a twin those along x")
  func groupAndTwin() {
    final class StickyX: Artist {
      var label: String?
      var zorder = 1.0
      var isVisible = true
      var alpha = 1.0
      var limitValues: (x: [Double], y: [Double]) { ([0, 7], [0, 1]) }
      var stickyValues: (x: [Double], y: [Double]) { ([0], [0]) }
      func draw(in area: DrawingArea) {}
    }
    let (_, axes) = makePlot()
    axes.plot([1, 2], [1, 2])
    axes.twinx().addArtist(ArtistGroup([StickyX()]))
    #expect(axes.viewLimits.xRange.min == 0)
    #expect(axes.twinx().viewLimits.xRange.min == 0)
  }
}
