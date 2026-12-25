//
//  ClipEndsPathTests.swift
//  PlotSwiftTests
//
//  A clip that is set while a path waits to be painted. PlotSwift is imported without
//  @testable.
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

@Suite("A clip while a path waits")
struct ClipEndsPathTests {

  private func png(_ body: (DrawingContext) -> Void) -> Data? {
    let context = DrawingContext()
    body(context)
    return context.renderToPNG(size: CGSize(width: 200, height: 200))
  }

  /// The lines of the SVG export, but for the definitions of clips.
  private func svg(_ body: (DrawingContext) -> Void) -> [String] {
    let context = DrawingContext()
    body(context)
    return context.renderToSVG(size: CGSize(width: 200, height: 200))
      .components(separatedBy: "\n").filter { !$0.contains("<defs>") }
  }

  @Test("a clip ends the path that waits, in the exports, the bounds and pick")
  func clip() {
    let clipped: (DrawingContext) -> Void = {
      $0.setStrokeWidth(8)
      $0.moveTo(10, 100)
      $0.lineTo(190, 100)
      $0.clipRect(0, 0, 200, 200)
      $0.strokePath()
      $0.rect(20, 20, 10, 10)
      $0.fillPath()
    }
    let square: (DrawingContext) -> Void = {
      $0.setStrokeWidth(8)
      $0.clipRect(0, 0, 200, 200)
      $0.rect(20, 20, 10, 10)
      $0.fillPath()
    }
    #expect(png(clipped) == png(square))
    #expect(svg(clipped) == svg(square))
    let (one, other) = (DrawingContext(), DrawingContext())
    clipped(one)
    square(other)
    #expect(one.bounds == other.bounds)
    let figure = Figure(width: 200, height: 200)
    let artist = Drawn { clipped($0.context) }
    figure.addArtist(artist)
    let context = figure.makeDrawingContext()
    #expect(context.pick(at: CGPoint(x: 100, y: 100)) == nil)
    expect(context.pick(at: CGPoint(x: 25, y: 25)), artist, item: nil)
  }

  @Test("a clip records nothing more when no path waits")
  func clipAlone() {
    let context = DrawingContext()
    context.rect(0, 0, 10, 10)
    context.fillPath()
    context.clipRect(0, 0, 5, 5)
    #expect(context.commandCount == 3)
  }
}
