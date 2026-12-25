//
//  OwnerPathTests.swift
//  PlotSwiftTests
//
//  An artist that draws others while it has a path that is not painted yet. PlotSwift is
//  imported without @testable.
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
  var zorder = 0.1
  var isVisible = true
  var alpha = 1.0
  private let body: (DrawingArea) -> Void
  init(_ body: @escaping (DrawingArea) -> Void) { self.body = body }
  func draw(in area: DrawingArea) { body(area) }
}

@Suite("The path of an artist that draws others")
struct OwnerPathTests {

  // The parts paint all their paths, so nothing but the start of a part can end that of
  // the owner.
  @Test("it does not become part of what the others draw")
  func painted() {
    let figure = Figure(width: 200, height: 200)
    let square = Drawn {
      $0.context.setFillColor(.red)
      $0.context.rect(150, 150, 20, 20)
      $0.context.fillPath()
    }
    figure.addArtist(
      Drawn { area in
        area.context.rect(0, 110, 90, 90)
        ArtistGroup([square]).draw(in: area)
      })
    let red = figure.renderToSVG().components(separatedBy: "\n").filter { $0.contains("#FF0000") }
    #expect(red.count == 1)
    #expect(red.first?.contains("d=\"M150.0,150.0 h20.0 v20.0 h-20.0 Z \"") == true)
    #expect(figure.makeDrawingContext().pick(at: CGPoint(x: 50, y: 150)) == nil)
  }
}
