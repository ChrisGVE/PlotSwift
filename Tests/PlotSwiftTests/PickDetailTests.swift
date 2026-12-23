//
//  PickDetailTests.swift
//  PlotSwiftTests
//
//  Which of several items is found, and marks under a transform that stretches them.
//  PlotSwift is imported without @testable.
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

/// The drawing of a figure of 200 by 200 points with one artist.
private func draw(_ body: @escaping (DrawingArea) -> Void) -> (Drawn, DrawingContext) {
  let figure = Figure(width: 200, height: 200)
  let artist = Drawn(body)
  figure.addArtist(artist)
  return (artist, figure.makeDrawingContext())
}

@Suite("Which item is found")
struct PickItemTests {

  @Test("of two nested items the inner one is found")
  func nested() {
    let (artist, context) = draw { area in
      area.item(1) {
        area.context.rect(0, 0, 100, 40)
        area.context.fillPath()
        area.item(2) {
          area.context.rect(50, 0, 100, 40)
          area.context.fillPath()
        }
      }
    }
    expect(context.pick(at: CGPoint(x: 20, y: 20)), artist, item: 1)
    expect(context.pick(at: CGPoint(x: 70, y: 20)), artist, item: 2)
  }

  @Test("a place that is not a number is never the nearest", arguments: [Double.nan, .infinity])
  func placeWithoutPosition(missing: Double) {
    let (artist, context) = draw { area in
      area.context.rect(0, 0, 200, 40)
      area.context.fillPath()
      area.item(0, at: CGPoint(x: missing, y: 20))
      area.item(1, at: CGPoint(x: 100, y: 20))
      area.item(2, at: CGPoint(x: 20, y: missing))
    }
    expect(context.pick(at: CGPoint(x: 10, y: 20)), artist, item: 1)
  }

  @Test("a group drawn by an artist keeps the items it gives its parts")
  func groupInsideAnArtist() {
    // The bars name items of their own, 0 and 1, and the line places of its own.
    let bars = BarSeries(
      x: [0.2, 0.4], heights: [1, 1], width: 0.1, bottom: [0, 0], color: .red,
      edgeColor: .black, edgeWidth: 0, label: nil)
    let line = DataSeries(x: [0.6, 0.9], y: [0.5, 0.5], color: .blue)
    let free = BarSeries(
      x: [0.55], heights: [1], width: 0.05, bottom: [0], color: .red, edgeColor: .black,
      edgeWidth: 0, label: nil)
    let inner = ArtistGroup()
    inner.add(line, item: 9)
    let group = ArtistGroup([free])
    group.add(bars, item: 7)
    group.add(inner, item: 8)
    let (artist, context) = draw { group.draw(in: $0) }
    expect(context.pick(at: CGPoint(x: 80, y: 100)), artist, item: 7, "the item of the part")
    expect(context.pick(at: CGPoint(x: 160, y: 100)), artist, item: 8, "of the outer group")
    expect(context.pick(at: CGPoint(x: 110, y: 50)), artist, item: 0, "none given")

    let (named, whole) = draw { area in area.item(3) { group.draw(in: area) } }
    expect(whole.pick(at: CGPoint(x: 80, y: 100)), named, item: 7, "the inner one of both")
  }

  @Test("a text is found from above its letters to the end of their descenders")
  func textHeight() {
    let (artist, context) = draw {
      $0.context.text("Hg", x: 50, y: 100, style: TextStyle(fontFamily: "Helvetica", fontSize: 100))
    }
    let found = stride(from: 0.0, to: 200, by: 0.5).filter {
      context.pick(at: CGPoint(x: 60, y: $0), radius: 0)?.artist === artist
    }
    // In the PNG export the H begins at y = 58 and the g ends at 152. The line has some
    // space above its letters, and hardly any below.
    let (top, bottom) = (found.first ?? 0, found.last ?? 0)
    #expect(top > 25 && top <= 58)
    #expect(bottom >= 152 && bottom < 155)
  }
}

@Suite("Marks under a transform that stretches")
struct PickStretchedTests {

  /// Draws at the middle of the figure, 8 times as wide as high.
  private func stretched(
    _ body: @escaping (DrawingContext) -> Void
  ) -> (Double, Double) -> Bool {
    let (_, context) = draw {
      $0.context.translate(100, 100)
      $0.context.scale(8, 1)
      body($0.context)
    }
    return { context.pick(at: CGPoint(x: 100 + $0, y: 100 + $1), radius: 0) != nil }
  }

  @Test("a line is as wide as the transform makes its pen")
  func stroke() {
    let across = stretched {
      $0.setStrokeWidth(4)
      $0.moveTo(0, -50)
      $0.lineTo(0, 50)
      $0.strokePath()
    }
    #expect(across(15, 0) && across(-15, 0) && !across(17, 0))
    let along = stretched {
      $0.setStrokeWidth(4)
      $0.moveTo(-10, 0)
      $0.lineTo(10, 0)
      $0.strokePath()
    }
    #expect(along(60, 1.5) && !along(60, 2.5))
  }

  @Test("so is the edge of a filled shape")
  func edge() {
    let found = stretched {
      $0.setStrokeWidth(4)
      $0.rect(-5, -20, 10, 40)
      $0.fillAndStrokePath()
    }
    #expect(found(55, 0) && !found(57, 0) && found(0, 21.5) && !found(0, 22.5))
  }

  @Test("a marker is found on all of its paint, and near its centre from a distance")
  func marker() {
    let found = stretched {
      $0.setStrokeWidth(1)
      $0.drawMarker(style: .square, x: 0, y: 0, size: 20)
    }
    #expect(found(83, 9) && !found(85, 9) && found(0, 10.4) && !found(0, 10.6))
    let plus = stretched {
      $0.setStrokeWidth(2)
      $0.drawMarker(style: .plus, x: 0, y: 0, size: 20)
    }
    #expect(plus(7.5, 5) && !plus(8.5, 5) && plus(70, 0.9) && !plus(70, 1.1))

    let (artist, context) = draw {
      $0.context.scale(8, 1)
      $0.context.setStrokeWidth(0.1)
      $0.context.drawMarker(style: .square, x: 5, y: 50, size: 4)
    }
    // The outline is at 56; the distance is not stretched.
    expect(context.pick(at: CGPoint(x: 60.5, y: 50), radius: 5), artist, item: nil)
    #expect(context.pick(at: CGPoint(x: 62, y: 50), radius: 5) == nil)
  }

  @Test("a transform without an area draws nothing that can be found")
  func flat() {
    let found = stretched {
      $0.scale(0, 1)
      $0.rect(-50, -50, 100, 100)
      $0.fillAndStrokePath()
    }
    #expect(!found(0, 0) && !found(1, 1))
  }
}
