//
//  OwnedGroupTests.swift
//  PlotSwiftTests
//
//  A group that an artist from outside owns and draws itself. PlotSwift is imported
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

@Suite("A group drawn by the artist that owns it")
struct OwnedGroupTests {

  private let figure = Figure(width: 400, height: 300)
  private let line = DataSeries(x: [0, 1], y: [0, 1], color: .red)

  /// The opacity of the red line, or `nil` when it is not drawn.
  private func opacity() -> Double? {
    let elements = figure.renderToSVG().components(separatedBy: "\n")
      .filter { $0.contains("stroke=\"#FF0000\"") }
    guard elements.count == 1 else { return nil }
    let value = elements[0].components(separatedBy: "stroke-opacity=\"").dropFirst().first
    return value.map { Double($0.prefix { $0 != "\"" }) ?? .nan } ?? 1
  }

  @Test("it is hidden, and not found, when it is not visible")
  func visibility() {
    let group = ArtistGroup([line])
    let owner = Drawn { group.draw(in: $0) }
    figure.addArtist(owner)
    let middle = CGPoint(x: 200, y: 150)
    #expect(opacity() == 1)
    expect(figure.makeDrawingContext().pick(at: middle), owner, item: 0)
    group.isVisible = false
    #expect(opacity() == nil)
    #expect(figure.makeDrawingContext().pick(at: middle) == nil)
  }

  @Test("its opacity counts once, with that of its owner, its parts and groups inside it")
  func opacityOfAll() {
    let inner = ArtistGroup([line])
    let group = ArtistGroup([inner])
    let owner = Drawn { group.draw(in: $0) }
    figure.addArtist(owner)
    group.alpha = 0.5
    #expect(opacity() == 0.5)
    (owner.alpha, inner.alpha, line.alpha) = (0.5, 0.5, 0.5)
    #expect(opacity() == 0.0625)
    inner.isVisible = false
    #expect(opacity() == nil)
  }

  @Test("on an axes and on a figure the opacity of a group counts once as well")
  func onAnAxes() {
    let group = ArtistGroup([line])
    group.alpha = 0.5
    figure.addArtist(group)
    #expect(opacity() == 0.5)
    figure.removeArtist(group)
    figure.addAxes().addArtist(ArtistGroup([group]))
    #expect(opacity() == 0.5)
    group.isVisible = false
    #expect(opacity() == nil)
  }
}
