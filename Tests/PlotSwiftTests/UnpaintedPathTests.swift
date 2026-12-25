//
//  UnpaintedPathTests.swift
//  PlotSwiftTests
//
//  A path that an artist builds and never paints ends with the artist: nothing drawn
//  afterwards shows it. PlotSwift is imported without @testable.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation
import PlotSwift
import Testing

/// Draws by a closure, and its sample in the legend by another one.
private final class Drawn: Artist {
  var label: String?
  var zorder = 0.1
  var isVisible = true
  var alpha = 1.0
  private let body: (DrawingArea) -> Void
  private let key: (DrawingArea) -> Void
  init(
    _ body: @escaping (DrawingArea) -> Void,
    key: @escaping (DrawingArea) -> Void = { _ in }
  ) {
    (self.body, self.key) = (body, key)
  }
  func draw(in area: DrawingArea) { body(area) }
  func drawLegendKey(in rect: CGRect, of area: DrawingArea) { key(area) }
}

/// Where an artist can be.
private enum Place: CaseIterable {
  case axes, underTheAxes, overTheAxes, group, nestedGroup, twin, legendSample

  /// A plot with an artist at this place that calls `body`.
  func figure(_ body: @escaping (DrawingContext) -> Void) -> Figure {
    let figure = Figure(width: 400, height: 300)
    let axes = figure.addAxes()
    axes.setXLim(0, 10)
    axes.setYLim(0, 10)
    axes.grid(true)
    axes.legend()
    let artist =
      self == .legendSample
      ? Drawn({ _ in }, key: { body($0.context) }) : Drawn { body($0.context) }
    artist.label = "artist"
    switch self {
    case .axes, .legendSample: axes.addArtist(artist)
    case .underTheAxes:
      artist.zorder = -1
      figure.addArtist(artist)
    case .overTheAxes:
      artist.zorder = 1
      figure.addArtist(artist)
      let band = ReferenceSpan(axis: .vertical(xMin: 0, xMax: 0.02))
      band.zorder = 2
      figure.addArtist(band)
    case .group: axes.addArtist(ArtistGroup([artist]))
    case .nestedGroup: axes.addArtist(ArtistGroup([ArtistGroup([artist])]))
    case .twin: axes.twinx().addArtist(artist)
    }
    axes.bar([5], [8], color: .red, label: "bar")
    axes.plot([1, 9], [1, 9], label: "line")
    return figure
  }
}

@Suite("A path that is never painted")
struct UnpaintedPathTests {

  /// Every way to add to a path, across the whole figure.
  static let paths: [(name: String, add: @Sendable (DrawingContext) -> Void)] = [
    ("a line", {
      $0.moveTo(0, 0)
      $0.lineTo(300, 200)
    }),
    ("a curve", {
      $0.moveTo(0, 0)
      $0.curveTo(cp1x: 300, cp1y: 0, cp2x: 0, cp2y: 200, x: 300, y: 200)
    }),
    ("a quadratic curve", {
      $0.moveTo(0, 0)
      $0.quadCurveTo(cpx: 300, cpy: 0, x: 300, y: 200)
    }),
    ("a closed line", {
      $0.moveTo(0, 0)
      $0.lineTo(300, 200)
      $0.lineTo(300, 0)
      $0.closePath()
    }),
    ("a rectangle", { $0.rect(0, 0, 400, 300) }),
    ("an ellipse", { $0.ellipse(cx: 200, cy: 150, rx: 180, ry: 120) }),
    ("an arc", { $0.arc(cx: 200, cy: 150, r: 120, startAngle: 0, endAngle: 4) }),
    ("a rectangle after a painted one", {
      $0.setFillColor(.clear)
      $0.rect(0, 0, 10, 10)
      $0.fillPath()
      $0.rect(0, 0, 400, 300)
    }),
  ]

  @Test("nothing drawn afterwards shows it, wherever the artist is", arguments: 0..<paths.count)
  func leftOver(index: Int) {
    let (name, add) = Self.paths[index]
    let isPainted = name.contains("painted")
    for place in Place.allCases {
      let clean = place.figure {
        guard isPainted else { return }
        $0.setFillColor(.clear)
        $0.rect(0, 0, 10, 10)
        $0.fillPath()
      }
      let figure = place.figure(add)
      #expect(figure.renderToSVG() == clean.renderToSVG(), "\(name), \(place)")
      #expect(figure.renderToPNG() == clean.renderToPNG(), "\(name), \(place)")
    }
  }

  @Test("an arc drawn next starts a path of its own")
  func arcAfterwards() {
    func svg(_ body: @escaping (DrawingContext) -> Void) -> String {
      let figure = Figure(width: 200, height: 200)
      figure.addArtist(Drawn { body($0.context) })
      figure.addArtist(Drawn {
        $0.context.arc(cx: 100, cy: 100, r: 50, startAngle: 0, endAngle: 2)
        $0.context.strokePath()
      })
      return figure.renderToSVG()
    }
    #expect(svg { $0.moveTo(0, 0) } == svg { _ in })
  }

  @Test("an artist that draws others does not paint their paths, nor they its own")
  func artistsInside() {
    let figure = Figure(width: 200, height: 200)
    let careless = Drawn { $0.context.rect(0, 0, 200, 90) }
    let square = Drawn {
      $0.context.setFillColor(.red)
      $0.context.rect(150, 150, 20, 20)
      $0.context.fillPath()
    }
    let owner = Drawn { area in
      area.context.rect(0, 110, 90, 90)
      ArtistGroup([careless, square]).draw(in: area)
    }
    figure.addArtist(owner)
    let red = figure.renderToSVG().components(separatedBy: "\n").filter { $0.contains("#FF0000") }
    #expect(red.count == 1)
    #expect(red.first?.contains("d=\"M150.0,150.0 h20.0 v20.0 h-20.0 Z \"") == true)
    let context = figure.makeDrawingContext()
    expect(context.pick(at: CGPoint(x: 160, y: 160)), owner, item: nil)
    #expect(context.pick(at: CGPoint(x: 50, y: 50)) == nil, "the path of the careless one")
    #expect(context.pick(at: CGPoint(x: 50, y: 150)) == nil, "the path of the owner")
  }

  @Test("the bounds of the drawing leave it out, and keep what was drawn beside it")
  func bounds() {
    func bounds(_ body: @escaping (DrawingContext) -> Void) -> CGRect {
      Place.axes.figure(body).makeDrawingContext().bounds
    }
    let clean = bounds { _ in }
    for (name, add) in Self.paths where !name.contains("painted") {
      #expect(bounds { $0.translate(-900, 0); add($0); $0.popTransform() } == clean, "\(name)")
    }
    let mixed = bounds {
      $0.rect(-900, 0, 10, 10)
      $0.drawMarker(style: .dot, x: -50, y: 10, size: 6)
      $0.moveTo(900, 900)
    }
    #expect(mixed.minX == -53 && mixed.maxX == clean.maxX && mixed.maxY == clean.maxY)
  }

  @Test("only a path that was left over is ended, so that other drawings stay as they are")
  func recorded() {
    let axes = Axes(plotArea: PlotArea(bounds: CGRect(x: 0, y: 0, width: 400, height: 300)))
    axes.legend()
    axes.boxplot([[1, 2, 3, 9]], labels: ["box"])
    axes.fillBetween([1, 2], [1, 2], label: "fill")
    axes.errorbar([1, 2], [3, 4], yerr: .symmetric(1), marker: .circle, label: "error")
    axes.annotate("note", xy: (1, 2), xytext: (2, 3), arrowprops: ArrowProps())
    func ended() -> Int {
      let context = DrawingContext()
      context.rect(0, 0, 10, 10)
      context.clear()
      axes.render(to: context)
      return context.commands.filter { $0 == .beginPath }.count
    }
    #expect(ended() == 0)
    axes.addArtist(Drawn { $0.context.rect(0, 0, 10, 10) })
    #expect(ended() == 1)
  }
}
