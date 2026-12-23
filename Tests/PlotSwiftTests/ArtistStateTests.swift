//
//  ArtistStateTests.swift
//  PlotSwiftTests
//
//  What an artist does to the state of the drawing ends with it, and what the caller
//  set before stays. PlotSwift is imported without @testable.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation
import PlotSwift
import Testing

/// Draws by a closure.
private final class Drawn: Artist {
  var label: String?
  var zorder = 1.0
  var isVisible = true
  var alpha = 1.0
  private let body: (DrawingArea) -> Void
  init(_ body: @escaping (DrawingArea) -> Void) { self.body = body }
  func draw(in area: DrawingArea) { body(area) }
  func drawLegendKey(in rect: CGRect, of area: DrawingArea) { body(area) }
}

/// The SVG elements that are drawn: a clip is defined even where nothing uses it.
private func marks(_ svg: String) -> [String] {
  svg.components(separatedBy: "\n").filter { !$0.contains("<defs>") }
}

private func makeFigure() -> (figure: Figure, axes: Axes) {
  let figure = Figure(width: 400, height: 300)
  let axes = figure.addAxes()
  axes.setXLim(0, 10)
  axes.setYLim(0, 10)
  return (figure, axes)
}

@Suite("The state of the drawing around an artist")
struct ArtistStateTests {

  /// Ways to leave the state changed, none of which draws anything.
  static let careless: [(String, @Sendable (DrawingContext) -> Void)] = [
    ("a transform, a clip and an opacity", {
      $0.translate(100, 0)
      $0.clipRect(0, 0, 1, 1)
      $0.setAlpha(0.3)
      $0.setStrokeStyle(.dashed)
    }),
    ("the same inside states that stay open", {
      $0.saveState()
      $0.setAlpha(0.3)
      $0.rotate(1)
      $0.saveState()
      $0.scale(3, 2)
      $0.clipRect(0, 0, 1, 1)
      $0.setStrokeStyle(.dashed)
    }),
    ("states of others ended", {
      for _ in 0..<5 {
        $0.popTransform()
        $0.restoreState()
      }
      $0.setAlpha(0.3)
      $0.translate(100, 0)
    }),
    ("a state ended twice", {
      $0.saveState()
      $0.popTransform()
      $0.popTransform()
      $0.translate(100, 0)
      $0.setStrokeStyle(.dashed)
    }),
  ]

  @Test("whatever an artist leaves open ends with it", arguments: 0..<careless.count)
  func leak(index: Int) {
    let (name, body) = Self.careless[index]
    let (figure, axes) = makeFigure()
    let bars = axes.bar([5], [8], color: .red, label: "bars")
    axes.legend()
    let (svg, png) = (marks(figure.renderToSVG()), figure.renderToPNG())
    let artist = Drawn { body($0.context) }
    axes.addArtist(artist)
    // In front of the bar, and in the legend as well.
    #expect(marks(figure.renderToSVG()) == svg, "\(name)")
    #expect(figure.renderToPNG() == png, "\(name)")
    let context = figure.makeDrawingContext()
    #expect(context.currentTransform == .identity, "\(name)")
    let (x, y) = axes.dataTransform.dataToPixel(x: 5, y: 4)
    expect(context.pick(at: CGPoint(x: x, y: y)), bars, item: 0, "\(name)")
  }

  @Test("an artist cannot end a transform that the caller set", arguments: 0..<careless.count)
  func outerTransform(index: Int) {
    let area = PlotArea(bounds: CGRect(x: 0, y: 0, width: 400, height: 300))
    let outer = CGAffineTransform(translationX: 30, y: 20)
    func draw(_ artists: [any Artist]) -> DrawingContext {
      let context = DrawingContext()
      context.saveState()
      context.pushTransform(outer)
      let axes = Axes(plotArea: area)
      axes.setXLim(0, 10)
      artists.forEach(axes.addArtist)
      axes.axhspan(ymin: 0, ymax: 1).zorder = 2
      axes.render(to: context)
      #expect(context.currentTransform == outer)
      context.popTransform()
      context.restoreState()
      context.rect(0, 0, 10, 10)
      context.fillPath()
      return context
    }
    func svg(_ context: DrawingContext) -> [String] {
      marks(context.renderToSVG(size: CGSize(width: 500, height: 400)))
    }
    let artist = Drawn { Self.careless[index].1($0.context) }
    #expect(svg(draw([artist])) == svg(draw([])))
  }

  @Test("the sample of an artist in the legend leaves nothing behind either")
  func legendKey() {
    let (figure, axes) = makeFigure()
    axes.legend()
    let artist = Drawn { _ in }
    let careless = Drawn { area in
      area.context.setAlpha(0.3)
      area.context.translate(100, 0)
      area.context.saveState()
    }
    let line = axes.plot([1, 2], [1, 2], label: "line")
    (artist.label, careless.label, line.zorder) = ("mark", "mark", 0)
    axes.addArtist(artist)
    let svg = figure.renderToSVG()
    axes.removeArtist(artist)
    axes.addArtist(careless)
    #expect(figure.renderToSVG() == svg)
  }

  @Test("a state that was saved ends together with the transforms inside it")
  func currentTransform() {
    let context = DrawingContext()
    context.translate(5, 0)
    let outer = context.currentTransform
    context.saveState()
    context.scale(2, 2)
    context.popTransform()
    #expect(context.currentTransform == outer)
    context.restoreState()
    #expect(context.currentTransform == outer)
    context.popTransform()
    #expect(context.currentTransform == .identity)
  }

  @Test("an opacity and a transform set before the axes are drawn hold for the artists")
  func before() {
    let (_, axes) = makeFigure()
    let bars = axes.bar([5], [8], color: .red)
    let context = DrawingContext()
    context.setAlpha(0.5)
    context.translate(30, 20)
    axes.render(to: context)
    let svg = context.renderToSVG(size: CGSize(width: 500, height: 400))
    #expect(svg.contains("fill=\"#FF0000\" fill-opacity=\"0.5\""))
    // Beside the edge that the bar would have without the transform.
    let (x, y) = axes.dataTransform.dataToPixel(x: 5.4, y: 4)
    expect(context.pick(at: CGPoint(x: x + 25, y: y)), bars, item: 0)
    let (left, _) = axes.dataTransform.dataToPixel(x: 4.6, y: 4)
    #expect(context.pick(at: CGPoint(x: left + 25, y: y)) == nil)
  }
}
