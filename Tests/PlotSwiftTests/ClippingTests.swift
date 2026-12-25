//
//  ClippingTests.swift
//  PlotSwiftTests
//
//  What lies outside the limits is cut off at the edges of the plot. PlotSwift is imported
//  without @testable.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation
import PlotSwift
import Testing

/// A square around a point of the figure, whatever the limits are.
private final class Square: Artist {
  var label: String?
  var zorder: Double
  var isVisible = true
  var alpha = 1.0
  private let centre: CGPoint
  init(at centre: CGPoint, zorder: Double = 1) { (self.centre, self.zorder) = (centre, zorder) }
  func draw(in area: DrawingArea) {
    area.context.setFillColor(.red)
    area.context.rect(centre.x - 3, centre.y - 3, 6, 6)
    area.context.fillPath()
  }
  func drawLegendKey(in rect: CGRect, of area: DrawingArea) { draw(in: area) }
}

@Suite("Cutting off at the edges of the plot")
struct ClippingTests {

  private func makeFigure() -> (Figure, Axes, CGRect) {
    let figure = Figure(width: 400, height: 300)
    let axes = figure.addAxes(rect: CGRect(x: 0, y: 0, width: 400, height: 300))
    axes.setXLim(0, 10)
    axes.setYLim(0, 10)
    return (figure, axes, axes.plotArea.plotRect)
  }

  /// The clip of every element with `text` in it; `nil` for an element without a clip.
  private func clips(of text: String, in svg: String) -> [String?] {
    var open: String?
    var found: [String?] = []
    for line in svg.components(separatedBy: "\n") where !line.contains("<defs>") {
      if let start = line.range(of: "<g clip-path=\"url(#") {
        open = String(line[start.upperBound...].prefix { $0 != ")" })
      }
      if line.contains(text) { found.append(open) }
      if line.hasSuffix("</g>") { open = nil }
    }
    return found
  }

  @Test("data outside the limits are not shown in any export, and pick does not find them")
  func outside() {
    let (figure, axes, plot) = makeFigure()
    let line = axes.plot([-10, 20], [5, 5], color: .red)
    let bar = axes.bar([5], [50], width: 2, color: .blue)
    let context = figure.makeDrawingContext()
    expect(context.pick(at: CGPoint(x: plot.minX + 9, y: plot.midY)), line, item: 0)
    #expect(context.pick(at: CGPoint(x: plot.minX - 9, y: plot.midY)) == nil)
    #expect(context.pick(at: CGPoint(x: plot.maxX + 9, y: plot.midY)) == nil)
    expect(context.pick(at: CGPoint(x: plot.midX, y: plot.minY + 9)), bar, item: 0)
    #expect(context.pick(at: CGPoint(x: plot.midX, y: plot.minY - 9)) == nil)

    let svg = figure.renderToSVG()
    #expect(clips(of: "stroke=\"#FF0000\"", in: svg) == ["clip1"])
    #expect(svg.contains(
      "<clipPath id=\"clip1\"><rect x=\"\(plot.minX)\" y=\"\(plot.minY)\" "
        + "width=\"\(plot.width)\" height=\"\(plot.height)\"/></clipPath>"))
    // How far a bar goes beyond the edge does not show.
    let png = figure.renderToPNG()
    bar.heights = [500]
    #expect(figure.renderToPNG() == png)
    bar.heights = [9]
    #expect(figure.renderToPNG() != png)
  }

  @Test("the PNG has no paint outside, and the same inside as without the clip")
  func paint() throws {
    let (figure, axes, plot) = makeFigure()
    let empty = figure.renderToPNG()
    let above = Square(at: CGPoint(x: plot.midX, y: plot.minY - 10))
    axes.addArtist(above)
    #expect(figure.renderToPNG() == empty)
    axes.removeArtist(above)
    let inside = Square(at: CGPoint(x: plot.midX, y: plot.midY))
    axes.addArtist(inside)
    let onAxes = figure.renderToPNG()
    axes.removeArtist(inside)
    figure.addArtist(inside)
    #expect(figure.renderToPNG() == onAxes)
    #expect(onAxes != empty)
  }

  @Test("grid, frame, ticks, labels, legend and the artists of the figure are not cut off")
  func fixedParts() {
    let (figure, axes, _) = makeFigure()
    axes.grid(true, color: .green)
    axes.setTitle("Title")
    axes.setXLabel("Across")
    axes.setYLabel("Up")
    axes.colorbar(palette: .viridis, vmin: 0, vmax: 1, label: "Scale")
    let label = "sample"
    let square = Square(at: CGPoint(x: 200, y: 150))
    square.label = label
    axes.addArtist(square)
    axes.legend()
    figure.addArtist(Square(at: CGPoint(x: 5, y: 5)))
    let svg = figure.renderToSVG()
    for text in [Color.green.toHex(), ">Title<", ">Across<", ">Up<", ">10<", ">Scale<", ">sample<"] {
      let found = clips(of: text, in: svg)
      #expect(!found.isEmpty && found.allSatisfy { $0 == nil }, "\(text)")
    }
    // The square on the axes, its sample in the legend, and the one on the figure.
    #expect(clips(of: "fill=\"#FF0000\"", in: svg) == ["clip1", nil, nil])
  }

  @Test("an artist, or a group around it, can say that it is not cut off")
  func unclipped() {
    let (figure, axes, plot) = makeFigure()
    let point = CGPoint(x: plot.minX - 9, y: plot.midY)
    let line = axes.plot([-10, 20], [5, 5])
    let group = ArtistGroup([line])
    axes.removeArtist(line)
    axes.addArtist(group)
    func isFound() -> Bool { figure.makeDrawingContext().pick(at: point) != nil }
    #expect(line.clipsToAxes && group.clipsToAxes && !isFound())
    line.clipsToAxes = false
    #expect(isFound())
    line.clipsToAxes = true
    group.clipsToAxes = false
    #expect(isFound())
  }

  @Test("a text can stand beside the plot")
  func annotation() {
    let (figure, axes, _) = makeFigure()
    let text = axes.annotate("beside", xy: (10.5, 5))
    #expect(clips(of: ">beside<", in: figure.renderToSVG()) == [nil])
    text.clipsToAxes = true
    #expect(clips(of: ">beside<", in: figure.renderToSVG()) == ["clip1"])
  }

  @Test("artists in a row share one clip, also around something that has none")
  func oneClip() {
    let (figure, axes, _) = makeFigure()
    axes.imshow([[1, 2, 3], [4, 5, 6]])
    axes.plot([0, 1], [0, 1])
    axes.plot([0, 1], [1, 0])
    func count(_ command: DrawingCommand) -> Int {
      figure.makeDrawingContext().commands.filter { $0 == command }.count
    }
    let plot = axes.plotArea.plotRect
    let clip = DrawingCommand.clipRect(
      x: plot.minX, y: plot.minY, width: plot.width, height: plot.height)
    // The cells lie under the frame, and the lines over it.
    #expect(count(clip) == 2)
    let svg = figure.renderToSVG()
    #expect(svg.components(separatedBy: "<clipPath").count == 2, "defined once")
    #expect(svg.components(separatedBy: "<g clip-path").count == 3)
    #expect(svg.components(separatedBy: "</g>").count == 3)
  }

  @Test("a clip that an artist sets narrows that of the plot, for itself alone")
  func ownClip() {
    final class Half: Artist {
      var label: String?
      var zorder = 1.0
      var isVisible = true
      var alpha = 1.0
      func draw(in area: DrawingArea) {
        let rect = area.rect
        area.context.clipRect(0, 0, rect.midX, 300)
        area.context.rect(0, 0, 400, 300)
        area.context.fillPath()
      }
    }
    let (figure, axes, plot) = makeFigure()
    let half = Half()
    axes.addArtist(half)
    let square = Square(at: CGPoint(x: plot.maxX - 9, y: plot.midY))
    axes.addArtist(square)
    let context = figure.makeDrawingContext()
    expect(context.pick(at: CGPoint(x: plot.minX + 9, y: plot.midY)), half, item: nil)
    #expect(context.pick(at: CGPoint(x: plot.minX - 9, y: plot.midY)) == nil)
    #expect(context.pick(at: CGPoint(x: plot.midX + 9, y: plot.midY)) == nil)
    expect(context.pick(at: CGPoint(x: plot.maxX - 9, y: plot.midY)), square, item: nil)
    #expect(clips(of: "fill=\"#FF0000\"", in: figure.renderToSVG()) == ["clip1"])
  }

  @Test("the plots of a twin are cut off as well")
  func twin() {
    let (figure, axes, _) = makeFigure()
    let twin = axes.twinx()
    twin.setYLim(0, 1)
    let line = twin.plot([0, 10], [5, 5], color: .red)
    let plot = axes.plotArea.plotRect
    #expect(clips(of: "stroke=\"#FF0000\"", in: figure.renderToSVG()) == ["clip1"])
    #expect(figure.makeDrawingContext().pick(at: CGPoint(x: plot.midX, y: plot.minY - 9)) == nil)
    twin.setYLim(0, 5)
    expect(
      figure.makeDrawingContext().pick(at: CGPoint(x: plot.midX, y: plot.minY + 1)), line,
      item: 0)
  }
}
