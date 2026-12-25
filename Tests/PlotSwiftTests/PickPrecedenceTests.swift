//
//  PickPrecedenceTests.swift
//  PlotSwiftTests
//
//  Which item is found when several are named for the same mark. PlotSwift is imported
//  without @testable.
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
}

@Suite("Which of several names of an item counts")
struct PickPrecedenceTests {

  private func draw(_ artist: any Artist) -> DrawingContext {
    let figure = Figure(width: 200, height: 200)
    figure.addArtist(artist)
    return figure.makeDrawingContext()
  }

  @Test("the item that an outer group names replaces that of a group further in")
  func outerItem() {
    // An artist that owns a group, and is itself a part of another one.
    let square = Drawn {
      $0.context.rect(0, 0, 100, 100)
      $0.context.fillPath()
    }
    let inner = ArtistGroup()
    inner.add(square, item: 1)
    let part = Drawn { area in
      inner.draw(in: area)
      area.context.rect(100, 0, 100, 100)
      area.context.fillPath()
    }
    let outer = ArtistGroup()
    outer.add(part, item: 7)
    let owner = Drawn { outer.draw(in: $0) }
    for listed in [outer, owner] as [any Artist] {
      let context = draw(listed)
      expect(context.pick(at: CGPoint(x: 50, y: 50)), listed, item: 7, "in the inner group")
      expect(context.pick(at: CGPoint(x: 150, y: 50)), listed, item: 7, "after the inner group")
    }
  }

  @Test(
    "a place counts only when both of its coordinates are numbers",
    arguments: [Double.nan, .infinity, -.infinity])
  func placeWithoutPosition(missing: Double) {
    /// The item found on a band with these places.
    func item(_ places: [CGPoint]) -> Int? {
      let artist = Drawn { area in
        area.context.rect(0, 0, 200, 40)
        area.context.fillPath()
        for (index, place) in places.enumerated() { area.item(index, at: place) }
      }
      let found = draw(artist).pick(at: CGPoint(x: 10, y: 20))
      #expect(found?.artist === artist)
      return found?.item
    }
    let far = CGPoint(x: 190, y: 20)
    for unplaced in [CGPoint(x: 10, y: missing), CGPoint(x: missing, y: 20)] {
      #expect(item([unplaced, far]) == 1 && item([far, unplaced]) == 0, "\(unplaced)")
      #expect(item([unplaced]) == nil, "\(unplaced)")
    }
  }
}
